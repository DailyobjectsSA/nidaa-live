-- Nidaa (نداء) — Production Multi-Branch Auth Upgrade
-- Run this in Supabase SQL Editor ONLY when you are ready to switch from
-- open demo mode to authenticated staff logins (so each business only sees its own branch).

create table if not exists public.branch_members (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'staff' check (role in ('owner', 'staff')),
  created_at timestamptz not null default now(),
  unique (branch_id, user_id)
);

alter table public.branch_members enable row level security;

create policy "members_read_own_branches" on public.branch_members
  for select using (auth.uid() = user_id);

-- Replace open demo ticket mutation policies with staff-only policies:
-- (Keep public SELECT so customers can still track their own ticket link with no login!)
drop policy if exists "demo_insert_tickets" on public.tickets;
drop policy if exists "demo_update_tickets" on public.tickets;
drop policy if exists "demo_delete_tickets" on public.tickets;

create policy "staff_insert_tickets" on public.tickets
  for insert with check (
    exists (
      select 1 from public.branch_members bm
      where bm.branch_id = tickets.branch_id and bm.user_id = auth.uid()
    )
  );

create policy "staff_update_tickets" on public.tickets
  for update using (
    exists (
      select 1 from public.branch_members bm
      where bm.branch_id = tickets.branch_id and bm.user_id = auth.uid()
    )
  ) with check (
    exists (
      select 1 from public.branch_members bm
      where bm.branch_id = tickets.branch_id and bm.user_id = auth.uid()
    )
  );

create policy "staff_delete_tickets" on public.tickets
  for delete using (
    exists (
      select 1 from public.branch_members bm
      where bm.branch_id = tickets.branch_id and bm.user_id = auth.uid()
    )
  );
