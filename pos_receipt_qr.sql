-- Nidaa (نداء) — Dynamic Receipt QR Support (?branch=demo-cafe&order=105)
-- Finds an existing ticket by order number (e.g. "#105" or "105") or creates it automatically
-- with zero duplicates when a customer scans the QR printed on their paper receipt.

create unique index if not exists idx_tickets_branch_code_active
  on public.tickets (branch_id, code)
  where status in ('waiting', 'ready');

create or replace function public.get_or_create_order_ticket(
  p_branch_slug text,
  p_order_number text
)
returns public.tickets
language plpgsql
security definer
as $$
declare
  v_branch public.branches;
  v_clean text;
  v_code text;
  v_ticket public.tickets;
begin
  select * into v_branch
  from public.branches
  where slug = p_branch_slug
  limit 1;

  if not found then
    raise exception 'Branch "%" not found', p_branch_slug;
  end if;

  v_clean := trim(coalesce(p_order_number, ''));
  if v_clean = '' then
    raise exception 'Order number cannot be empty';
  end if;

  -- Normalize code using the branch prefix (e.g. "105" -> "#105" for restaurant, "A-105" for office)
  if left(v_clean, length(v_branch.prefix)) = v_branch.prefix then
    v_code := v_clean;
  else
    v_code := v_branch.prefix || v_clean;
  end if;

  -- Return existing active ticket if it already exists
  select * into v_ticket
  from public.tickets
  where branch_id = v_branch.id
    and code = v_code
    and status in ('waiting', 'ready')
  order by created_at desc
  limit 1;

  if found then
    return v_ticket;
  end if;

  -- Otherwise create it immediately (zero cashier taps!)
  insert into public.tickets (branch_id, code, status, note)
  values (v_branch.id, v_code, 'waiting', '')
  returning * into v_ticket;

  return v_ticket;
end;
$$;

grant execute on function public.get_or_create_order_ticket(text, text) to anon, authenticated;
