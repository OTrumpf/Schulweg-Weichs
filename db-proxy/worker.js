// Kleiner Cloudflare Worker als CORS-Proxy für die DB-Schnittstelle "Timetables" (DB API Marketplace).
// Die Schlüssel liegen als Secrets im Worker, nicht in der Webseite:
//   DB_CLIENT_ID, DB_API_KEY  (Worker → Settings → Variables and Secrets)
//   ALLOW_ORIGIN              (optional, z. B. https://otrumpf.github.io; Vorgabe "*")
// In der Schulweg-Seite unter Einstellungen → Proxy-Adresse die Worker-URL eintragen (z. B. https://schulweg-db.<name>.workers.dev).
const UPSTREAM = "https://apis.deutschebahn.com/db-api-marketplace/apis/timetables/v1";

export default {
  async fetch(req, env) {
    const cors = {
      "Access-Control-Allow-Origin": env.ALLOW_ORIGIN || "*",
      "Access-Control-Allow-Methods": "GET, OPTIONS",
      "Access-Control-Allow-Headers": "Accept, DB-Client-Id, DB-Api-Key",
      "Vary": "Origin"
    };
    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
    if (req.method !== "GET") return new Response("Method not allowed", { status: 405, headers: cors });
    const url = new URL(req.url);
    if (!/^\/(station|plan|fchg|rchg)\/[^?#]+$/.test(url.pathname)) return new Response("Not found", { status: 404, headers: cors });
    const r = await fetch(UPSTREAM + url.pathname, {
      headers: { "DB-Client-Id": env.DB_CLIENT_ID, "DB-Api-Key": env.DB_API_KEY, "Accept": "application/xml" },
      cf: { cacheTtl: url.pathname.startsWith("/plan/") || url.pathname.startsWith("/station/") ? 3600 : 30 }
    });
    return new Response(r.body, {
      status: r.status,
      headers: { ...cors, "Content-Type": r.headers.get("Content-Type") || "application/xml; charset=utf-8" }
    });
  }
};
