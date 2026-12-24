// Nidaa (نداء) — Automatic WhatsApp Alert (Supabase Edge Function)
// Deploy with: supabase functions deploy whatsapp-alert
// Required secrets in Supabase Dashboard -> Edge Functions -> Secrets:
//   WHATSAPP_TOKEN           = your Meta WhatsApp Cloud API permanent access token
//   WHATSAPP_PHONE_NUMBER_ID = your Meta WhatsApp Phone Number ID
//   WHATSAPP_TEMPLATE_NAME   = approved template name (e.g. "order_ready")
//   WHATSAPP_TEMPLATE_LANG   = "ar" or "en_US"

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";

serve(async (req) => {
  try {
    const body = await req.json();
    const record = body.record;
    const oldRecord = body.old_record;

    // Only send when status transitions to 'ready' and a phone number exists
    if (!record || record.status !== "ready" || oldRecord?.status === "ready") {
      return new Response(JSON.stringify({ skipped: true, reason: "Not a new ready event" }), { status: 200 });
    }
    const rawPhone = String(record.phone || "").replace(/\D/g, "");
    if (!rawPhone) {
      return new Response(JSON.stringify({ skipped: true, reason: "No phone number" }), { status: 200 });
    }

    // Format Saudi numbers: 05XXXXXXXX -> 9665XXXXXXXX
    const toPhone = rawPhone.startsWith("05") && rawPhone.length === 10
      ? "966" + rawPhone.slice(1)
      : rawPhone;

    const token = Deno.env.get("WHATSAPP_TOKEN")!;
    const phoneNumberId = Deno.env.get("WHATSAPP_PHONE_NUMBER_ID")!;
    const templateName = Deno.env.get("WHATSAPP_TEMPLATE_NAME") || "order_ready";
    const templateLang = Deno.env.get("WHATSAPP_TEMPLATE_LANG") || "ar";

    const apiRes = await fetch(
      `https://graph.facebook.com/v20.0/${phoneNumberId}/messages`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${token}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          messaging_product: "whatsapp",
          to: toPhone,
          type: "template",
          template: {
            name: templateName,
            language: { code: templateLang },
            components: [
              {
                type: "body",
                parameters: [
                  { type: "text", text: String(record.code || "") },
                ],
              },
            ],
          },
        }),
      }
    );

    const apiData = await apiRes.json();
    return new Response(JSON.stringify(apiData), {
      status: apiRes.ok ? 200 : 400,
      headers: { "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), { status: 500 });
  }
});
