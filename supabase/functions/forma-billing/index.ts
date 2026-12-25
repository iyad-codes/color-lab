import { admin, json, paddle, rpc, setting, validId } from "../_shared/billing.ts";

Deno.serve(async (req: Request) => {
  try {
    const origin = setting("FORMA_SITE_ORIGIN");
    const cors = { "Access-Control-Allow-Origin": origin, "Vary": "Origin",
      "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
      "Access-Control-Allow-Methods": "POST, OPTIONS" };
    if (req.headers.get("Origin") !== origin) return json({ error: "Origin denied" }, 403);
    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
    if (req.method !== "POST") return json({ error: "Method denied" }, 405, cors);
    const token = req.headers.get("Authorization")?.match(/^Bearer (.+)$/i)?.[1];
    if (!token) return json({ error: "Sign in required" }, 401, cors);
    const db = admin();
    const { data: { user }, error } = await db.auth.getUser(token);
    if (error || !user) return json({ error: "Sign in required" }, 401, cors);
    const body = await req.json();
    if (body.action === "portal") {
      const sub = await rpc(db, "forma_billing_lookup", { p_transaction: null, p_subscription: null, p_user: user.id });
      if (!validId(sub?.customer_id, "ctm") || !validId(sub?.subscription_id, "sub"))
        return json({ error: "No subscription" }, 404, cors);
      const session = await paddle("/customers/" + sub.customer_id + "/portal-sessions", "POST",
        { subscription_ids: [sub.subscription_id] });
      const url = session.urls?.general?.overview;
      if (typeof url !== "string" || !url.startsWith("https://")) throw new Error("Invalid portal URL");
      return json({ url }, 200, cors);
    }
    if (body.action !== "checkout") return json({ error: "Invalid action" }, 400, cors);
    const existing = await rpc(db, "forma_billing_lookup", { p_transaction: null, p_subscription: null, p_user: user.id });
    if (existing && existing.status !== "canceled")
      return json({ error: "Manage your existing subscription" }, 409, cors);
    const priceId = setting("PADDLE_PRICE_ID");
    if (!validId(priceId, "pri")) throw new Error("Invalid price");
    const price = await paddle("/prices/" + priceId);
    if (price.status !== "active" || price.unit_price?.amount !== "4000" ||
      price.unit_price?.currency_code !== "USD" || price.billing_cycle?.interval !== "month" ||
      price.billing_cycle?.frequency !== 1 || price.trial_period) throw new Error("Invalid price configuration");
    const transaction = await paddle("/transactions", "POST", {
      items: [{ price_id: priceId, quantity: 1 }], collection_mode: "automatic"
    });
    if (!validId(transaction.id, "txn")) throw new Error("Invalid transaction");
    const url = new URL(transaction.checkout?.url);
    if (url.origin !== origin || !url.pathname.endsWith("/checkout.html") ||
      url.searchParams.get("_ptxn") !== transaction.id) throw new Error("Invalid checkout configuration");
    await rpc(db, "forma_checkout_record", { p_transaction: transaction.id, p_user: user.id });
    return json({ url: url.href }, 200, cors);
  } catch (_) {
    return json({ error: "Billing unavailable" }, 503, {
      "Access-Control-Allow-Origin": Deno.env.get("FORMA_SITE_ORIGIN") || "null", "Vary": "Origin"
    });
  }
});
