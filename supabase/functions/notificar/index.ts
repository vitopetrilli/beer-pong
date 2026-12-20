// Beer Pong · Notificaciones push de inicio y fin de fecha.
// POST {tipo:'clave'}                → devuelve la clave pública (cualquiera)
// POST {tipo:'inicio'|'fin', fecha}  → manda la notificación a todos (solo el admin logueado)
import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2";

const APP = "https://vitopetrilli.github.io/beer-pong/";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (o: unknown, status = 200) =>
  new Response(JSON.stringify(o), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    let sk = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
    if (!sk) { try { const d = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") || "{}"); sk = d.default || Object.values(d)[0] as string || ""; } catch { /* sin claves */ } }
    const db = createClient(Deno.env.get("SUPABASE_URL")!, sk, {
      auth: { persistSession: false },
    });

    // Claves VAPID: se crean solas la primera vez y quedan guardadas en una tabla privada.
    let { data: k } = await db.from("secretos").select("valor").eq("clave", "vapid").maybeSingle();
    if (!k) {
      const v = webpush.generateVAPIDKeys();
      const ins = await db.from("secretos").insert({ clave: "vapid", valor: v });
      if (ins.error) ({ data: k } = await db.from("secretos").select("valor").eq("clave", "vapid").maybeSingle());
      else k = { valor: v };
      await db.from("config").upsert({ clave: "vapid_pub", valor: k!.valor.publicKey });
    }
    const keys = k!.valor as { publicKey: string; privateKey: string };

    const body = await req.json().catch(() => ({}));
    if (body.tipo === "clave") return json({ publicKey: keys.publicKey });

    // Solo el admin (usuario logueado) puede mandar notificaciones.
    const tok = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
    const { data: u } = await db.auth.getUser(tok);
    if (!u?.user) return json({ error: "no autorizado" }, 401);

    const fecha = String(body.fecha || "");
    if (!["inicio", "fin"].includes(body.tipo) || !/^\d{4}-\d{2}-\d{2}$/.test(fecha)) return json({ error: "datos inválidos" }, 400);

    const { data: f } = await db.from("fechas").select("fecha,sede").eq("fecha", fecha).maybeSingle();
    if (!f) return json({ error: "no existe la fecha" }, 404);
    const sede = (f.sede || "").trim();

    let texto: string;
    if (body.tipo === "inicio") {
      // Número de fecha: las fechas anteriores con partidos jugados, más esta.
      const { data: ps } = await db.from("partidos").select("fecha").lt("fecha", fecha).not("fecha", "is", null);
      const num = new Set((ps || []).map((p: { fecha: string }) => p.fecha)).size + 1;
      texto = `Arrancó la fecha ${num}${sede ? " en " + sede : ""}, seguila en vivo`;
    } else {
      texto = `Terminó la fecha${sede ? " en " + sede : ""}, mirá los resultados`;
    }

    webpush.setVapidDetails(APP, keys.publicKey, keys.privateKey);
    const payload = JSON.stringify({ title: "Beer Pong", body: texto, url: APP + "#fechas", tag: "fecha-" + body.tipo + "-" + fecha });
    const { data: subs } = await db.from("push_subs").select("endpoint,sub");
    let ok = 0, borradas = 0;
    await Promise.all((subs || []).map(async (s: { endpoint: string; sub: any }) => {
      try { await webpush.sendNotification(s.sub, payload, { TTL: 6 * 3600 }); ok++; }
      catch (e) {
        const code = (e as { statusCode?: number }).statusCode;
        if (code === 404 || code === 410) { await db.from("push_subs").delete().eq("endpoint", s.endpoint); borradas++; }
      }
    }));
    return json({ enviadas: ok, total: (subs || []).length, borradas, texto });
  } catch (e) {
    return json({ error: String((e as Error).message || e) }, 500);
  }
});
