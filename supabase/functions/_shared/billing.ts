import { createClient } from "npm:@supabase/supabase-js@2";

export function setting(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error("Missing server configuration");
  return value;
}
export function admin() {
  return createClient(setting("SUPABASE_URL"), setting("SUPABASE_SERVICE_ROLE_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false }
  });
}
export function apiBase() {
  const env = setting("PADDLE_ENV");
  if (env !== "sandbox" && env !== "live") throw new Error("Invalid environment");
  return env === "sandbox" ? "https://sandbox-api.paddle.com" : "https://api.paddle.com";
}
export async function paddle(path: string, method = "GET", body?: unknown) {
  const response = await fetch(apiBase() + path, {
    method,
    headers: { Authorization: "Bearer " + setting("PADDLE_API_KEY"), "Content-Type": "application/json" },
    body: body === undefined ? undefined : JSON.stringify(body)
  });
  if (!response.ok) throw new Error("Payment service request failed");
  const payload = await response.json();
  return payload.data;
}
export function validId(value: unknown, prefix: string): value is string {
  return typeof value === "string" && new RegExp("^" + prefix + "_[a-z0-9]{26}$").test(value);
}
export async function rpc(db: ReturnType<typeof admin>, name: string, args: Record<string, unknown>) {
  const { data, error } = await db.rpc(name, args);
  if (error) throw new Error("Database request failed");
  return data;
}
export function json(data: unknown, status = 200, headers: Record<string,string> = {}) {
  return new Response(JSON.stringify(data), {
    status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store", ...headers }
  });
}
