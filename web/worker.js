// Axolotl Defense on Cloudflare: the game at https://brandonskar.com/axolotl/.
// Other Workers answer the rest of brandonskar.com; this one only gets /axolotl
// (see the route in wrangler.jsonc). Build with npm run build, deploy with npm run deploy.

const SITE = "brandonskar.com";
const BASE = "/axolotl";
// The engine and the game data are stored Brotli-compressed as name + ".br"
// (see build.mjs) and sent as they are, with Content-Encoding: br.
const PACKED = { ".wasm": "application/wasm", ".pck": "application/octet-stream" };

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    // Plain http goes to https, except under npm run dev (which sets LOCAL and serves plain http).
    const local = !!env.LOCAL;
    if (url.protocol === "http:" && !local) {
      return new Response(null, { status: 301, headers: { Location: "https://" + SITE + url.pathname + url.search } });
    }
    const res = await route(request, env, url);
    if (!local) res.headers.set("Strict-Transport-Security", "max-age=31536000");
    return res;
  },
};

async function route(request, env, url) {
  if (url.hostname === "www." + SITE && !env.LOCAL) {
    return new Response(null, { status: 301, headers: { Location: "https://" + SITE + url.pathname + url.search } });
  }
  let p;
  try {
    p = decodeURIComponent(url.pathname);
  } catch (e) {
    return text(400, "Bad address");
  }
  if (p !== BASE && !p.startsWith(BASE + "/")) return text(404, "Not found");
  p = p.slice(BASE.length);
  // The game's address is /axolotl/ (the slash keeps its files' relative paths working).
  if (p === "") return new Response(null, { status: 301, headers: { Location: BASE + "/" + url.search } });
  if (request.method !== "GET" && request.method !== "HEAD") return text(405, "Not allowed");
  return file(request, env, p === "/" ? "/index.html" : p);
}

function text(status, body) {
  return new Response(body, { status, headers: { "Content-Type": "text/plain; charset=utf-8" } });
}

// A file from site/axolotl.
async function file(request, env, p) {
  const ext = p.slice(p.lastIndexOf("."));
  const packed = Object.hasOwn(PACKED, ext);
  const lookup = new Headers();
  const etag = request.headers.get("If-None-Match");
  if (etag) lookup.set("If-None-Match", etag);
  const res = await env.ASSETS.fetch(
    new Request(new URL(BASE + p + (packed ? ".br" : ""), request.url), { method: request.method, headers: lookup })
  );
  if (!res.ok && res.status !== 304) return text(404, "Not found");
  const headers = new Headers(res.headers);
  headers.set("X-Content-Type-Options", "nosniff");
  headers.set("Referrer-Policy", "strict-origin-when-cross-origin");
  // Always check for a newer version (cheap: unchanged files come back as 304), so a new deploy shows up on reload.
  headers.set("Cache-Control", "no-cache");
  if (!packed || res.status === 304) return new Response(res.body, { status: res.status, headers });
  headers.set("Content-Type", PACKED[ext]);
  headers.set("Content-Encoding", "br");
  return new Response(res.body, { status: res.status, headers, encodeBody: "manual" });
}
