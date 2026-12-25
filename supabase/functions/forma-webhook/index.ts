import { admin, json, paddle, rpc, setting, validId } from "../_shared/billing.ts";

async function verify(raw: string, header: string | null) {
  if (!header) return false;
  const parts = header.split(";").map(s => s.trim().split("="));
  const ts = parts.find(([k]) => k === "ts")?.[1];
  if (!ts || !/^\d+$/.test(ts) || Math.abs(Date.now() / 1000 - Number(ts)) > 5) return false;
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey("raw", enc.encode(setting("PADDLE_WEBHOOK_SECRET")),
    { name: "HMAC", hash: "SHA-256" }, false, ["verify"]);
  for (const [name, hex] of parts) {
    if (name !== "h1" || !/^[0-9a-f]{64}$/i.test(hex || "")) continue;
    const bytes = Uint8Array.from(hex.match(/../g)!, x => parseInt(x, 16));
    if (await crypto.subtle.verify("HMAC", key, bytes, enc.encode(ts + ":" + raw))) return true;
  }
  return false;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "Method denied" }, 405);
  try {
    const raw = await req.text();
    if (raw.length > 1000000 || !await verify(raw, req.headers.get("Paddle-Signature")))
      return json({ error: "Invalid signature" }, 401);
    const event = JSON.parse(raw);
    const db = admin();
    let subId: string, userId: string;
    if (event.event_type === "transaction.completed") {
      if (!validId(event.data?.id, "txn") || !validId(event.data?.subscription_id, "sub")) return json({ ok: true });
      const checkout = await rpc(db, "forma_billing_lookup", {
        p_transaction: event.data.id, p_subscription: null, p_user: null
      });
      if (!checkout?.user_id) return json({ ok: true });
      userId = checkout.user_id;
      subId = event.data.subscription_id;
      const transaction = await paddle("/transactions/" + event.data.id);
      if (transaction.status !== "completed" || transaction.subscription_id !== subId ||
        !transaction.items?.some((i: any) => i.price?.id === setting("PADDLE_PRICE_ID"))) throw new Error("Invalid transaction");
    } else if (typeof event.event_type === "string" && event.event_type.startsWith("subscription.")) {
      if (!validId(event.data?.id, "sub")) return json({ ok: true });
      subId = event.data.id;
      const existing = await rpc(db, "forma_billing_lookup", {
        p_transaction: null, p_subscription: subId, p_user: null
      });
      if (!existing?.user_id) return json({ ok: true });
      userId = existing.user_id;
    } else return json({ ok: true });
    const sub = await paddle("/subscriptions/" + subId);
    if (!validId(sub.customer_id, "ctm") || !sub.updated_at) throw new Error("Invalid subscription");
    const matches = sub.items?.some((i: any) => i.price?.id === setting("PADDLE_PRICE_ID"));
    await rpc(db, "forma_apply_subscription", {
      p_id: subId, p_user: userId, p_customer: sub.customer_id,
      p_status: matches ? sub.status : "unavailable",
      p_until: sub.current_billing_period?.ends_at || null, p_updated: sub.updated_at
    });
    return json({ ok: true });
  } catch (_) {
    return json({ error: "Processing failed" }, 503);
  }
});
