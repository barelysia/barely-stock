// Barely Stock Monitor, Cloudflare Workers version.
// One self-contained file: dashboard, API, and icon proxy.
// Storage is D1 (binding DB). Token comes only from the STOCK_TOKEN
// Worker secret. There is deliberately no fallback token in this code:
// if the secret is not set, /api/stock returns 500 and nothing is served.

const MAX_BODY_BYTES = 1024 * 1024; // 1 MB
const RBX_ASSET_ICON = /^rbxassetid:\/\/(\d+)$/;
const ICON_FETCH_TIMEOUT_MS = 8000;

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, x-stock-token",
};

function jsonResponse(status, obj, cors) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      ...(cors ? CORS_HEADERS : {}),
    },
  });
}

function isPlainObject(v) {
  return v !== null && typeof v === "object" && !Array.isArray(v);
}

function validateSnapshot(body) {
  if (!isPlainObject(body)) return "Body must be a JSON object.";
  if (typeof body.account !== "string" || body.account.trim() === "") {
    return "Field account must be a non-empty string.";
  }
  if (body.account.length > 100) return "Field account is too long.";
  if (typeof body.userId !== "number" || !Number.isFinite(body.userId)) {
    return "Field userId must be a number.";
  }
  if (body.currencies !== undefined) {
    if (!isPlainObject(body.currencies)) {
      return "Field currencies must be an object of name to number.";
    }
    for (const [name, value] of Object.entries(body.currencies)) {
      if (typeof value !== "number" || !Number.isFinite(value)) {
        return "Currency " + name + " must be a number.";
      }
    }
  }
  if (body.items !== undefined) {
    if (!Array.isArray(body.items)) return "Field items must be an array.";
    if (body.items.length > 5000) return "Field items has too many entries.";
    for (const item of body.items) {
      if (!isPlainObject(item)) return "Each item must be an object.";
      if (typeof item.name !== "string" || item.name.trim() === "") {
        return "Each item needs a non-empty name string.";
      }
      if (typeof item.count !== "number" || !Number.isFinite(item.count)) {
        return "Item " + item.name + " needs a numeric count.";
      }
      if (item.rarity !== undefined && typeof item.rarity !== "string") {
        return "Item " + item.name + " rarity must be a string.";
      }
      if (item.category !== undefined && typeof item.category !== "string") {
        return "Item " + item.name + " category must be a string.";
      }
      if (item.icon !== undefined && typeof item.icon !== "string") {
        return "Item " + item.name + " icon must be a string.";
      }
      if (typeof item.icon === "string" && item.icon.length > 500) {
        return "Item " + item.name + " icon is too long.";
      }
      if (item.iconAlt !== undefined && typeof item.iconAlt !== "string") {
        return "Item " + item.name + " iconAlt must be a string.";
      }
      if (typeof item.iconAlt === "string" && item.iconAlt.length > 500) {
        return "Item " + item.name + " iconAlt is too long.";
      }
      if (item.limited !== undefined && typeof item.limited !== "boolean") {
        return "Item " + item.name + " limited must be a boolean.";
      }
      if (item.raw !== undefined) {
        if (!isPlainObject(item.raw)) {
          return "Item " + item.name + " raw must be an object.";
        }
        if (Object.keys(item.raw).length > 100) {
          return "Item " + item.name + " raw has too many keys.";
        }
      }
    }
  }
  if (body.debug !== undefined && !isPlainObject(body.debug)) {
    return "Field debug must be an object when present.";
  }
  if (body.ts !== undefined && typeof body.ts !== "number") {
    return "Field ts must be a number when present.";
  }
  return null;
}

function tokenMatches(candidate, expected) {
  if (typeof candidate !== "string" || candidate.length !== expected.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < candidate.length; i++) {
    diff |= candidate.charCodeAt(i) ^ expected.charCodeAt(i);
  }
  return diff === 0;
}

// Lazily create tables once per isolate. Also in schema.sql for anyone
// who prefers applying it up front, but this makes first deploy work
// with zero manual SQL.
let schemaReady = null;
function ensureSchema(env) {
  if (!schemaReady) {
    schemaReady = env.DB.batch([
      env.DB.prepare(
        "CREATE TABLE IF NOT EXISTS accounts (account TEXT PRIMARY KEY, snapshot TEXT NOT NULL)"
      ),
      env.DB.prepare(
        "CREATE TABLE IF NOT EXISTS icons (asset_id TEXT PRIMARY KEY, bytes BLOB NOT NULL)"
      ),
    ]).catch((err) => {
      schemaReady = null; // allow retry on next request
      throw err;
    });
  }
  return schemaReady;
}

function configError(env) {
  if (!env.STOCK_TOKEN) {
    return "Server is not configured: STOCK_TOKEN secret is not set.";
  }
  if (!env.DB) {
    return "Server is not configured: D1 binding DB is missing.";
  }
  return null;
}

async function handlePostStock(req, env) {
  const problem0 = configError(env);
  if (problem0) return jsonResponse(500, { ok: false, error: problem0 }, true);
  if (!tokenMatches(req.headers.get("x-stock-token"), env.STOCK_TOKEN)) {
    return jsonResponse(401, { ok: false, error: "Invalid or missing x-stock-token." }, true);
  }
  const text = await req.text();
  if (text.length > MAX_BODY_BYTES) {
    return jsonResponse(413, { ok: false, error: "Body exceeds 1 MB limit." }, true);
  }
  let body;
  try {
    body = JSON.parse(text);
  } catch {
    return jsonResponse(400, { ok: false, error: "Body is not valid JSON." }, true);
  }
  const problem = validateSnapshot(body);
  if (problem) return jsonResponse(400, { ok: false, error: problem }, true);

  const account = body.account.trim();
  const items = (body.items || []).map((item) => {
    const out = { name: item.name, count: item.count };
    if (item.rarity) out.rarity = item.rarity;
    if (item.category) out.category = item.category;
    if (item.icon) {
      // Exact in-game icons arrive as rbxassetid strings. Point them at
      // the icon proxy route, which resolves and caches on first view.
      const match = item.icon.match(RBX_ASSET_ICON);
      out.icon = match ? "/icons/cache/" + match[1] + ".png" : item.icon;
    }
    if (item.iconAlt) {
      const matchAlt = item.iconAlt.match(RBX_ASSET_ICON);
      out.iconAlt = matchAlt ? "/icons/cache/" + matchAlt[1] + ".png" : item.iconAlt;
    }
    if (item.limited) out.limited = true;
    if (item.raw) out.raw = item.raw;
    return out;
  });

  const snapshot = {
    account,
    userId: body.userId,
    currencies: body.currencies || {},
    items,
    clientTs: typeof body.ts === "number" ? body.ts : null,
    receivedAt: Date.now(),
  };
  if (isPlainObject(body.debug)) {
    const keys = Array.isArray(body.debug.playerDataKeys)
      ? body.debug.playerDataKeys.filter((k) => typeof k === "string").slice(0, 80)
      : undefined;
    snapshot.debug = {
      gearFieldFound: body.debug.gearFieldFound === true,
      ...(keys ? { playerDataKeys: keys } : {}),
    };
  }
  try {
    await ensureSchema(env);
    await env.DB.prepare(
      "INSERT INTO accounts (account, snapshot) VALUES (?1, ?2) " +
        "ON CONFLICT(account) DO UPDATE SET snapshot = excluded.snapshot"
    ).bind(account, JSON.stringify(snapshot)).run();
  } catch (err) {
    console.error("[StockMonitor] D1 write failed:", err.message);
    return jsonResponse(500, { ok: false, error: "Failed to persist snapshot." }, true);
  }
  return jsonResponse(200, { ok: true }, true);
}

async function handleGetStock(req, env) {
  const problem0 = configError(env);
  if (problem0) return jsonResponse(500, { ok: false, error: problem0 }, true);
  if (!tokenMatches(req.headers.get("x-stock-token"), env.STOCK_TOKEN)) {
    return jsonResponse(401, { ok: false, error: "Invalid or missing x-stock-token." }, true);
  }
  try {
    await ensureSchema(env);
    const { results } = await env.DB.prepare(
      "SELECT snapshot FROM accounts ORDER BY account ASC"
    ).all();
    const accounts = results.map((row) => JSON.parse(row.snapshot));
    accounts.sort((a, b) => a.account.localeCompare(b.account));
    return jsonResponse(200, { ok: true, serverTime: Date.now(), accounts }, true);
  } catch (err) {
    console.error("[StockMonitor] D1 read failed:", err.message);
    return jsonResponse(500, { ok: false, error: "Failed to read snapshots." }, true);
  }
}

async function handleDeleteStock(req, env) {
  const problem0 = configError(env);
  if (problem0) return jsonResponse(500, { ok: false, error: problem0 }, true);
  if (!tokenMatches(req.headers.get("x-stock-token"), env.STOCK_TOKEN)) {
    return jsonResponse(401, { ok: false, error: "Invalid or missing x-stock-token." }, true);
  }
  const account = new URL(req.url).searchParams.get("account") || "";
  if (!account) return jsonResponse(400, { ok: false, error: "Missing account." }, true);
  try {
    await ensureSchema(env);
    const res = await env.DB.prepare("DELETE FROM accounts WHERE account = ?1").bind(account).run();
    return jsonResponse(200, { ok: true, deleted: account, changes: res.meta?.changes ?? null }, true);
  } catch (err) {
    console.error("[StockMonitor] D1 delete failed:", err.message);
    return jsonResponse(500, { ok: false, error: "Failed to delete account." }, true);
  }
}

// Icon proxy: resolves a Roblox asset id to its thumbnail PNG once, then
// serves the cached bytes from D1. Private or broken assets report
// Completed with a placeholder URL, those get a 404 so the dashboard
// falls back to its built-in icons or initials.
async function handleIcon(assetId, env) {
  if (env.DB) {
    try {
      await ensureSchema(env);
      const row = await env.DB.prepare(
        "SELECT bytes FROM icons WHERE asset_id = ?1"
      ).bind(assetId).first();
      if (row && row.bytes) {
        return new Response(new Uint8Array(row.bytes), {
          headers: {
            "Content-Type": "image/png",
            "Cache-Control": "public, max-age=86400",
          },
        });
      }
    } catch (err) {
      console.warn("[StockMonitor] Icon cache read failed:", err.message);
    }
  }
  // Try thumbnail variants before giving up: some assets only resolve
  // at certain sizes or circular crops. Private/broken placeholders are
  // skipped per variant; the dashboard fallback chain handles the rest.
  const variants = [
    ["150x150", "false"], ["420x420", "false"],
    ["150x150", "true"], ["352x352", "false"], ["110x110", "false"],
  ];
  for (const [size, circular] of variants) {
    try {
      const apiUrl =
        "https://thumbnails.roblox.com/v1/assets?assetIds=" + assetId +
        "&returnPolicy=PlaceHolder&size=" + size +
        "&format=Png&isCircular=" + circular;
      const apiRes = await fetch(apiUrl, {
        signal: AbortSignal.timeout(ICON_FETCH_TIMEOUT_MS),
      });
      if (!apiRes.ok) continue;
      const apiBody = await apiRes.json();
      const entry = Array.isArray(apiBody.data) ? apiBody.data[0] : null;
      if (!entry || entry.state !== "Completed" || typeof entry.imageUrl !== "string") continue;
      if (
        entry.imageUrl.includes("/PrivateImage/") ||
        entry.imageUrl.includes("/BrokenImage/")
      ) continue;
      const imgRes = await fetch(entry.imageUrl, {
        signal: AbortSignal.timeout(ICON_FETCH_TIMEOUT_MS),
      });
      if (!imgRes.ok) continue;
      const bytes = new Uint8Array(await imgRes.arrayBuffer());
      const pngMagic = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
      if (bytes.length < pngMagic.length || !pngMagic.every((b, i) => bytes[i] === b)) continue;
      if (env.DB) {
        try {
          await env.DB.prepare(
            "INSERT INTO icons (asset_id, bytes) VALUES (?1, ?2) " +
              "ON CONFLICT(asset_id) DO UPDATE SET bytes = excluded.bytes"
          ).bind(assetId, bytes).run();
        } catch (err) {
          console.warn("[StockMonitor] Icon cache write failed:", err.message);
        }
      }
      return new Response(bytes, {
        headers: {
          "Content-Type": "image/png",
          "Cache-Control": "public, max-age=86400",
        },
      });
    } catch (err) {
      console.warn("[StockMonitor] Icon variant failed:", err.message);
    }
  }
  return jsonResponse(404, { ok: false, error: "Icon not found." });
}

const DASHBOARD_HTML = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Stock Monitor: Anime Pixel Legends</title>
<style>
  :root {
    --bg: #07080d;
    --panel: rgba(20, 22, 34, 0.72);
    --panel-border: rgba(255, 255, 255, 0.09);
    --text: #f2f3f8;
    --muted: #9aa0b5;
    --accent: #e8b34b;
    --rare: #4da3ff;
    --epic: #b06bff;
    --legendary: #f5b83d;
    --mythic: #ff4d6d;
    --secret: #2ee6d6;
    --divine: #ffffff;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body {
    font-family: "Segoe UI", system-ui, -apple-system, Roboto, Helvetica, Arial, sans-serif;
    background: var(--bg);
    color: var(--text);
    min-height: 100vh;
    overflow-x: hidden;
  }
  /* Cinematic backdrop: layered radial glows that slowly drift. */
  .backdrop { position: fixed; inset: 0; z-index: -1; overflow: hidden; background:
    radial-gradient(1100px 600px at 85% -10%, rgba(232, 179, 75, 0.14), transparent 60%),
    radial-gradient(900px 700px at -10% 30%, rgba(88, 60, 180, 0.20), transparent 60%),
    radial-gradient(800px 600px at 50% 115%, rgba(255, 77, 109, 0.10), transparent 60%),
    linear-gradient(180deg, #0a0b13 0%, #07080d 55%, #05060a 100%);
  }
  .backdrop::after {
    content: ""; position: absolute; inset: -40%;
    background: radial-gradient(500px 320px at 30% 40%, rgba(46, 230, 214, 0.07), transparent 65%);
    animation: drift 26s ease-in-out infinite alternate;
  }
  @keyframes drift {
    from { transform: translate3d(-4%, -2%, 0) scale(1); }
    to   { transform: translate3d(5%, 4%, 0) scale(1.12); }
  }
  header {
    max-width: 1240px; margin: 0 auto; padding: 40px 22px 8px;
    animation: rise 0.8s cubic-bezier(0.2, 0.8, 0.2, 1) both;
  }
  .eyebrow {
    letter-spacing: 0.32em; font-size: 11px; text-transform: uppercase; color: var(--accent);
    font-weight: 700;
  }
  h1 {
    font-size: clamp(32px, 5vw, 54px); line-height: 1.04; margin-top: 10px; font-weight: 800;
    background: linear-gradient(92deg, #ffffff 20%, #f3d28a 55%, #ffffff 85%);
    background-size: 220% 100%;
    -webkit-background-clip: text; background-clip: text; color: transparent;
    animation: sheen 7s ease-in-out infinite;
  }
  @keyframes sheen { 0%, 100% { background-position: 0% 0; } 50% { background-position: 100% 0; } }
  .sub { color: var(--muted); margin-top: 10px; font-size: 15px; max-width: 640px; line-height: 1.55; }

  .toolbar {
    max-width: 1240px; margin: 26px auto 0; padding: 0 22px;
    display: flex; flex-wrap: wrap; gap: 14px; align-items: stretch;
    animation: rise 0.8s 0.08s cubic-bezier(0.2, 0.8, 0.2, 1) both;
  }
  .stat {
    background: var(--panel); border: 1px solid var(--panel-border); border-radius: 16px;
    padding: 14px 20px; min-width: 160px; backdrop-filter: blur(14px);
    box-shadow: 0 18px 40px rgba(0, 0, 0, 0.35);
  }
  .stat .label { font-size: 11px; letter-spacing: 0.18em; text-transform: uppercase; color: var(--muted); }
  .stat .value { font-size: 26px; font-weight: 800; margin-top: 4px; font-variant-numeric: tabular-nums; }
  .search-wrap { flex: 1 1 260px; display: flex; }
  .search-wrap input {
    width: 100%; border-radius: 16px; border: 1px solid var(--panel-border);
    background: var(--panel); color: var(--text); padding: 0 20px; font-size: 16px;
    backdrop-filter: blur(14px); outline: none; transition: border-color 0.25s, box-shadow 0.25s;
  }
  .search-wrap input::placeholder { color: #6d738c; }
  .search-wrap input:focus {
    border-color: rgba(232, 179, 75, 0.65);
    box-shadow: 0 0 0 4px rgba(232, 179, 75, 0.14);
  }

  main { max-width: 1240px; margin: 0 auto; padding: 26px 22px 70px; }
  .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(360px, 1fr)); gap: 20px; }
  @media (max-width: 480px) { .grid { grid-template-columns: 1fr; } }

  .card {
    background: var(--panel); border: 1px solid var(--panel-border); border-radius: 22px;
    padding: 22px; backdrop-filter: blur(16px);
    box-shadow: 0 24px 50px rgba(0, 0, 0, 0.42);
    animation: rise 0.7s cubic-bezier(0.2, 0.8, 0.2, 1) both;
    transition: transform 0.35s cubic-bezier(0.2, 0.8, 0.2, 1), border-color 0.35s;
    position: relative; overflow: hidden;
  }
  .card:hover { transform: translateY(-4px); border-color: rgba(255, 255, 255, 0.18); }
  .card::before {
    content: ""; position: absolute; inset: 0 0 auto 0; height: 1px;
    background: linear-gradient(90deg, transparent, rgba(255,255,255,0.35), transparent);
  }
  .card.fresh { animation: freshPulse 1.6s ease-out; }
  @keyframes freshPulse {
    0% { box-shadow: 0 0 0 0 rgba(232, 179, 75, 0.55), 0 24px 50px rgba(0,0,0,0.42); border-color: rgba(232,179,75,0.8); }
    100% { box-shadow: 0 0 0 22px rgba(232, 179, 75, 0), 0 24px 50px rgba(0,0,0,0.42); }
  }
  @keyframes rise {
    from { opacity: 0; transform: translateY(18px); }
    to { opacity: 1; transform: translateY(0); }
  }
  .card-head { display: flex; justify-content: space-between; gap: 12px; align-items: flex-start; }
  .account-name { font-size: 22px; font-weight: 800; word-break: break-word; }
  .account-id { color: var(--muted); font-size: 13px; margin-top: 3px; font-variant-numeric: tabular-nums; }
  .badge {
    flex: none; font-size: 11px; font-weight: 700; letter-spacing: 0.08em; text-transform: uppercase;
    padding: 6px 11px; border-radius: 999px; border: 1px solid;
  }
  .badge.live { color: #5eeaa0; border-color: rgba(94, 234, 160, 0.45); background: rgba(94, 234, 160, 0.08); }
  .badge.live .dot {
    display: inline-block; width: 7px; height: 7px; border-radius: 50%; background: #5eeaa0;
    margin-right: 6px; vertical-align: 1px; animation: blink 1.8s ease-in-out infinite;
  }
  @keyframes blink { 0%, 100% { opacity: 1; box-shadow: 0 0 0 0 rgba(94,234,160,0.5);} 50% { opacity: 0.55; box-shadow: 0 0 0 6px rgba(94,234,160,0);} }
  .badge.stale { color: #ffb35c; border-color: rgba(255, 179, 92, 0.5); background: rgba(255, 179, 92, 0.09); }
  .updated { color: var(--muted); font-size: 13px; margin-top: 8px; }

  .currencies { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 16px; }
  .currency {
    background: rgba(255, 255, 255, 0.045); border: 1px solid rgba(255, 255, 255, 0.08);
    border-radius: 12px; padding: 8px 12px; font-size: 13px;
  }
  .currency b { font-variant-numeric: tabular-nums; font-size: 15px; }
  .currency span { color: var(--muted); margin-left: 6px; }

  .group-title {
    margin-top: 20px; font-size: 11px; letter-spacing: 0.22em; text-transform: uppercase;
    color: var(--muted); font-weight: 700; display: flex; align-items: center; gap: 10px;
  }
  .group-title::after { content: ""; flex: 1; height: 1px; background: rgba(255,255,255,0.08); }
  .items { display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: 12px; margin-top: 11px; }
  /* Item cards follow the reference layout: dark navy panel, rarity border,
     large centered icon, count badge top right, name centered below. */
  .item {
    --rarity-color: #7a6fd0;
    position: relative; overflow: hidden; text-align: center;
    border: 2px solid var(--rarity-color); border-radius: 10px;
    background: linear-gradient(180deg, #1d1845 0%, #171233 55%, #120e2a 100%);
    padding: 16px 10px 13px;
    box-shadow: inset 0 0 34px rgba(88, 60, 180, 0.22), 0 10px 24px rgba(0, 0, 0, 0.35);
    transition: transform 0.25s cubic-bezier(0.2, 0.8, 0.2, 1), box-shadow 0.25s;
  }
  .item:hover {
    transform: translateY(-3px);
    box-shadow: inset 0 0 34px rgba(88, 60, 180, 0.30), 0 16px 32px rgba(0, 0, 0, 0.45),
      0 0 18px color-mix(in srgb, var(--rarity-color) 45%, transparent);
  }
  .item .count-badge {
    position: absolute; top: 7px; right: 10px; z-index: 2;
    font-size: 16px; font-weight: 800; color: #ffffff;
    font-variant-numeric: tabular-nums; letter-spacing: 0.01em;
    text-shadow: 0 2px 8px rgba(0, 0, 0, 0.85);
  }
  .item .icon-area {
    position: relative; height: 118px; margin: 6px auto 4px;
    display: flex; align-items: center; justify-content: center;
  }
  .item .icon-area img {
    position: absolute; inset: 0; margin: auto;
    max-width: 100%; max-height: 100%; object-fit: contain;
    filter: drop-shadow(0 10px 16px rgba(0, 0, 0, 0.55));
  }
  .item .placeholder {
    width: 92px; height: 92px; border-radius: 50%;
    display: flex; align-items: center; justify-content: center;
    font-size: 32px; font-weight: 800; letter-spacing: 0.04em; color: #efeaff;
    background: radial-gradient(circle at 50% 38%,
      color-mix(in srgb, var(--rarity-color) 62%, transparent) 0%,
      color-mix(in srgb, var(--rarity-color) 26%, transparent) 52%,
      transparent 74%);
    text-shadow: 0 3px 14px rgba(0, 0, 0, 0.8);
  }
  .item .name {
    font-size: 16px; font-weight: 750; line-height: 1.3; word-break: break-word;
    color: #d6c9ff; text-align: center; margin-top: 6px;
    text-shadow: 0 2px 10px rgba(0, 0, 0, 0.6);
  }
  .rarity {
    display: block; margin-top: 4px; font-size: 10px; font-weight: 800;
    letter-spacing: 0.14em; text-transform: uppercase; color: var(--rarity-color);
  }
  .item.r-rare { --rarity-color: var(--rare); }
  .item.r-epic { --rarity-color: var(--epic); }
  .item.r-legendary { --rarity-color: var(--legendary); }
  .item.r-mythic { --rarity-color: var(--mythic); }
  .item.r-secret { --rarity-color: var(--secret); }
  .item.r-divine {
    --rarity-color: var(--divine);
    background: linear-gradient(160deg, #241d52 0%, #171233 48%, #10202e 100%);
    box-shadow: inset 0 0 38px rgba(255, 255, 255, 0.14), 0 10px 24px rgba(0, 0, 0, 0.35);
  }
  .item.r-divine .name {
    background: linear-gradient(90deg, #fff, #f3d28a, #2ee6d6, #fff);
    background-size: 200% 100%;
    -webkit-background-clip: text; background-clip: text; color: transparent;
    animation: sheen 4s ease-in-out infinite;
  }

  .totals-card { margin-bottom: 20px; }
  .totals-head { display: flex; justify-content: space-between; gap: 12px; align-items: flex-start; flex-wrap: wrap; }
  .totals-title { font-size: 24px; font-weight: 800; }
  .totals-sub { color: var(--muted); font-size: 13px; margin-top: 4px; }
  .totals-items { grid-template-columns: repeat(auto-fill, minmax(164px, 1fr)); }

  /* Secret and Limited is the core stock, so it leads the page, larger. */
  .secret-card {
    margin-bottom: 20px;
    border-color: rgba(46, 230, 214, 0.35);
    background: linear-gradient(180deg, rgba(28, 22, 64, 0.88), rgba(16, 13, 38, 0.82));
    box-shadow: 0 24px 60px rgba(0, 0, 0, 0.5), 0 0 34px rgba(46, 230, 214, 0.10);
  }
  .secret-title { font-size: 28px; font-weight: 850; letter-spacing: 0.01em; }
  .secret-items { grid-template-columns: repeat(auto-fill, minmax(196px, 1fr)); gap: 14px; }
  .secret-items .icon-area { height: 152px; }
  .secret-items .name { font-size: 18px; }
  .secret-items .count-badge { font-size: 19px; }
  .item .limited-badge {
    position: absolute; top: 8px; left: 9px; z-index: 2;
    font-size: 10px; font-weight: 850; letter-spacing: 0.12em; text-transform: uppercase;
    color: #1a1206; background: linear-gradient(90deg, #f3d28a, #e8b34b);
    padding: 3px 8px; border-radius: 999px;
    box-shadow: 0 4px 14px rgba(232, 179, 75, 0.4);
  }
  /* Bonus stock below the core sections reads quieter. */
  .item.quiet { opacity: 0.8; filter: saturate(0.72); }
  .item.quiet:hover { opacity: 1; filter: none; }
  .item .icon-area img { image-rendering: pixelated; }
  .no-items { color: var(--muted); font-size: 14px; margin-top: 14px; }

  .empty {
    text-align: center; padding: 70px 26px; border: 1px dashed rgba(255,255,255,0.16);
    border-radius: 24px; background: var(--panel); backdrop-filter: blur(14px);
    animation: rise 0.8s cubic-bezier(0.2, 0.8, 0.2, 1) both;
  }
  .empty h2 { font-size: 26px; margin-bottom: 12px; }
  .empty p { color: var(--muted); line-height: 1.65; max-width: 560px; margin: 0 auto; }
  .empty code {
    display: inline-block; margin-top: 18px; background: rgba(0,0,0,0.45);
    border: 1px solid rgba(255,255,255,0.12); border-radius: 12px; padding: 12px 18px;
    font-size: 14px; color: #f3d28a; word-break: break-all;
  }
  footer { text-align: center; color: #5d637c; font-size: 12px; padding: 0 22px 36px; }
  .tool-btn {
    background: var(--panel); border: 1px solid var(--panel-border); border-radius: 16px;
    color: var(--text); padding: 0 20px; font-size: 15px; font-weight: 700; cursor: pointer;
    backdrop-filter: blur(14px); min-height: 64px; transition: border-color 0.25s, background 0.25s;
  }
  .tool-btn:hover { border-color: rgba(232, 179, 75, 0.65); }
  .tool-btn:disabled { opacity: 0.55; cursor: wait; }
  .layout-toggle { display: flex; gap: 0; }
  .layout-toggle .tool-btn { border-radius: 0; }
  .layout-toggle .tool-btn:first-child { border-radius: 16px 0 0 16px; }
  .layout-toggle .tool-btn:last-child { border-radius: 0 16px 16px 0; border-left: none; }
  .layout-toggle .tool-btn.active { background: rgba(232, 179, 75, 0.18); border-color: rgba(232,179,75,0.65); color: #f3d28a; }
  .badge.idle { color: #ffb35c; border-color: rgba(255, 179, 92, 0.5); background: rgba(255, 179, 92, 0.09); }
  .badge.idle .dot, .badge.offline .dot {
    display: inline-block; width: 7px; height: 7px; border-radius: 50%;
    margin-right: 6px; vertical-align: 1px;
  }
  .badge.idle .dot { background: #ffb35c; }
  .badge.offline { color: #8a90a8; border-color: rgba(138,144,168,0.4); background: rgba(138,144,168,0.08); }
  .badge.offline .dot { background: #8a90a8; }
  .account-toggle {
    width: 100%; background: none; border: none; color: inherit; cursor: pointer;
    text-align: left; padding: 0; font: inherit;
  }
  .account-delete {
    margin-top: 10px; background: none; cursor: pointer; font: inherit; font-size: 12px;
    color: #ff8a8a; border: 1px solid rgba(255,138,138,0.35); border-radius: 999px; padding: 4px 10px;
  }
  .account-delete:disabled { opacity: 0.5; cursor: wait; }
  .account-summary { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 10px; }
  .summary-chip {
    font-size: 12px; color: var(--muted); border: 1px solid rgba(255,255,255,0.09);
    background: rgba(255,255,255,0.04); border-radius: 999px; padding: 4px 10px;
  }
  .summary-chip b { color: var(--text); font-variant-numeric: tabular-nums; }
  .collapse-arrow { color: var(--muted); font-size: 14px; margin-left: 8px; }
  .debug-note { color: #ffb35c; font-size: 12px; margin-top: 10px; }

  /* Active Bots: compact status list leading the page. */
  .bots-card { margin-bottom: 20px; }
  .bots-title { font-size: 24px; font-weight: 800; }
  .bot-list { display: flex; flex-direction: column; margin-top: 12px; }
  .bot-row {
    display: flex; align-items: center; gap: 12px; width: 100%;
    background: none; border: none; border-top: 1px solid rgba(255,255,255,0.07);
    color: inherit; cursor: pointer; text-align: left; font: inherit;
    padding: 10px 6px; border-radius: 10px; transition: background 0.2s;
  }
  .bot-row:first-child { border-top: none; }
  .bot-row:hover { background: rgba(255,255,255,0.045); }
  .bot-name { font-weight: 750; font-size: 15px; word-break: break-word; flex: 1; min-width: 120px; }
  .bot-meta { display: flex; flex-wrap: wrap; gap: 6px; justify-content: flex-end; }
  .bot-row .badge { flex: none; }
  @media (max-width: 640px) {
    .bot-row { flex-wrap: wrap; }
    .bot-meta { justify-content: flex-start; }
  }
  section.flash { outline: 2px solid rgba(232, 179, 75, 0.75); outline-offset: 3px; }

  /* Compact layout (default): small inline cards, many columns, short page. */
  body.compact .grid { grid-template-columns: 1fr; gap: 14px; }
  body.compact .card { padding: 16px 18px; border-radius: 16px; }
  body.compact .items,
  body.compact .totals-items,
  body.compact .secret-items {
    grid-template-columns: repeat(auto-fill, minmax(190px, 1fr)); gap: 8px;
  }
  body.compact .item {
    display: flex; align-items: center; gap: 10px; text-align: left;
    padding: 7px 10px; border-width: 1px; border-radius: 10px;
  }
  body.compact .item .icon-area { height: 40px; width: 40px; flex: none; margin: 0; order: 1; }
  body.compact .item .placeholder { width: 40px; height: 40px; font-size: 14px; }
  body.compact .item .name { flex: 1; font-size: 13px; margin: 0; text-align: left; order: 2; }
  body.compact .item .rarity { display: none; }
  body.compact .item .count-badge {
    position: static; order: 3; font-size: 14px; flex: none;
  }
  body.compact .item .limited-badge { position: static; order: 0; flex: none; }
  body.compact .secret-title { font-size: 22px; }
  body.compact .group-title { margin-top: 14px; }
</style>
</head>
<body>
<div class="backdrop"></div>

<header>
  <div class="eyebrow">Anime Pixel Legends</div>
  <h1>Stock Monitor</h1>
  <p class="sub">Active bots first, then Secret heroes and Gear. Press Refresh to pull the latest snapshots.</p>
</header>

<div class="toolbar">
  <div class="stat"><div class="label">Accounts</div><div class="value" id="stat-accounts">0</div></div>
  <div class="stat"><div class="label">Total items</div><div class="value" id="stat-items">0</div></div>
  <div class="stat"><div class="label">Last sync</div><div class="value" id="stat-sync" style="font-size:19px;padding-top:5px;">Never</div></div>
  <div class="search-wrap"><input id="search" type="search" placeholder="Search items across accounts, for example Soul King" autocomplete="off"></div>
  <button class="tool-btn" id="refresh-btn" type="button">Refresh</button>
  <div class="layout-toggle" role="group" aria-label="Layout">
    <button class="tool-btn" id="layout-compact" type="button">Compact</button>
    <button class="tool-btn" id="layout-large" type="button">Large</button>
  </div>
</div>

<main id="main"></main>
<footer>Manual refresh only. Online means synced within 2.5 minutes, Idle within 10 minutes.</footer>

<script>
  const ONLINE_MS = 150000;
  const IDLE_MS = 600000;
  const RARITY_ORDER = ["Divine", "Secret", "Mythic", "Legendary", "Epic", "Rare", "Common"];
  const CATEGORY_ORDER = ["Gear", "Heroes", "Pets", "Scrolls", "Ingredients", "Items", "Currencies", "Other"];
  // Owner only wants bag, pets, and items. Materials stay out of the
  // dashboard entirely; the Lua reader still sends them, so this is
  // reversible by removing a name from this set.
  const HIDDEN_CATEGORIES = new Set(["ingredients", "scrolls"]);
  function visibleItems(account) {
    return (account.items || []).filter((i) => {
      if (HIDDEN_CATEGORIES.has(String(i.category || "").toLowerCase())) return false;
      // Owned collection heroes stay hidden; only bag heroes show.
      // Bag heroes arrive as Secret/Divine stacks or Limited, owned
      // collection entries carry no rarity (newer Lua tags them too).
      if (i.raw && i.raw.source === "owned") return false;
      if (String(i.category || "").toLowerCase() === "heroes") {
        const rarity = String(i.rarity || "").toLowerCase();
        return i.limited === true || rarity === "secret" || rarity === "divine";
      }
      return true;
    });
  }
  let accounts = [];
  let lastReceivedByAccount = {};
  let query = "";
  let layout = localStorage.getItem("stockLayout") === "large" ? "large" : "compact";
  let collapsed = new Set(JSON.parse(localStorage.getItem("stockCollapsed") || "[]"));

  const fmt = (n) => new Intl.NumberFormat("en-US").format(n);

  function escapeHtml(s) {
    return String(s).replace(/[&<>"']/g, (c) => ({
      "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"
    }[c]));
  }

  function relativeTime(ts) {
    const diff = Math.max(0, Date.now() - ts);
    const sec = Math.floor(diff / 1000);
    if (sec < 5) return "just now";
    if (sec < 60) return sec + "s ago";
    const min = Math.floor(sec / 60);
    if (min < 60) return min + "m ago";
    const hr = Math.floor(min / 60);
    if (hr < 24) return hr + "h ago";
    return Math.floor(hr / 24) + "d ago";
  }

  function presence(receivedAt) {
    const age = Date.now() - (receivedAt || 0);
    if (age <= ONLINE_MS) return { key: "live", label: "Online" };
    if (age <= IDLE_MS) return { key: "idle", label: "Idle" };
    return { key: "offline", label: "Offline" };
  }

  function rarityRank(rarity) {
    const idx = RARITY_ORDER.findIndex(
      (r) => r.toLowerCase() === String(rarity || "").toLowerCase()
    );
    return idx === -1 ? RARITY_ORDER.length : idx;
  }

  function categoryRank(category) {
    const idx = CATEGORY_ORDER.findIndex(
      (c) => c.toLowerCase() === String(category || "").toLowerCase()
    );
    return idx === -1 ? CATEGORY_ORDER.length : idx;
  }

  function rarityClass(rarity) {
    const key = String(rarity || "").toLowerCase();
    return ["rare", "epic", "legendary", "mythic", "secret", "divine"].includes(key)
      ? " r-" + key
      : "";
  }

  function initials(name) {
    const words = String(name || "").split(/[^A-Za-z0-9]+/).filter(Boolean);
    if (words.length === 0) return "?";
    if (words.length === 1) return words[0].slice(0, 2).toUpperCase();
    return (words[0][0] + words[1][0]).toUpperCase();
  }

  function validIcon(icon) {
    return typeof icon === "string" &&
      (/^https?:\\/\\//i.test(icon) || /^data:image\\//i.test(icon) ||
        /^\\/icons\\/(?:cache\\/\\d+\\.png|[a-z0-9][a-z0-9._-]*)$/i.test(icon));
  }

  // Fallback icons saved locally under public/icons, mapped by item name.
  // Exact in-game icons arrive in the payload icon field as local
  // /icons/cache/<assetId>.png paths and win over this map.
  const ICON_MAP = {
    "soul king": "data:image/webp;base64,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",
    "number one hero": "data:image/webp;base64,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",
    "final moon fang": "data:image/webp;base64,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",
    "crimson lioness": "data:image/webp;base64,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",
    "absolute despair": "data:image/webp;base64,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",
    "cursed queen": "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD/4Qw9aHR0cDovL25zLmFkb2JlLmNvbS94YXAvMS4wLwA8P3hwYWNrZXQgYmVnaW49Iu+7vyIgaWQ9Ilc1TTBNcENlaGlIenJlU3pOVGN6a2M5ZCI/PiA8eDp4bXBtZXRhIHhtbG5zOng9ImFkb2JlOm5zOm1ldGEvIiB4OnhtcHRrPSJYTVAgQ29yZSA0LjQuMC1FeGl2MiI+IDxyZGY6UkRGIHhtbG5zOnJkZj0iaHR0cDovL3d3dy53My5vcmcvMTk5OS8wMi8yMi1yZGYtc3ludGF4LW5zIyI+IDxyZGY6RGVzY3JpcHRpb24gcmRmOmFib3V0PSIiIHhtbG5zOkF0dHJpYj0iaHR0cDovL25zLmF0dHJpYnV0aW9uLmNvbS9hZHMvMS4wLyIgeG1sbnM6ZGM9Imh0dHA6Ly9wdXJsLm9yZy9kYy9lbGVtZW50cy8xLjEvIiB4bWxuczp4bWw9Imh0dHA6Ly93d3cudzMub3JnL1hNTC8xOTk4L25hbWVzcGFjZSIgeG1sbnM6cGRmPSJodHRwOi8vbnMuYWRvYmUuY29tL3BkZi8xLjMvIiB4bWxuczp4bXA9Imh0dHA6Ly9ucy5hZG9iZS5jb20veGFwLzEuMC8iIHBkZjpBdXRob3I9IkdhbXVycyIgeG1wOkNyZWF0b3JUb29sPSJDYW52YSAoTWV0YWwpIGRvYz1EQUc3TXJSS1VwayB1c2VyPVVBRnh6QVhQNWFnIGJyYW5kPUJBRnh6QVBDajhJIj4gPEF0dHJpYjpBZHM+IDxyZGY6U2VxPiA8cmRmOmxpIEF0dHJpYjpDcmVhdGVkPSIyMDI2LTEyLTA1IiBBdHRyaWI6RGF0YT0ieyZxdW90O2RvYyZxdW90OzomcXVvdDtEQUc3TXJSS1VwayZxdW90OywmcXVvdDt1c2VyJnF1b3Q7OiZxdW90O1VBRnh6QVhQNWFnJnF1b3Q7LCZxdW90O2JyYW5kJnF1b3Q7OiZxdW90O0JBRnh6QVBDajhJJnF1b3Q7fSIgQXR0cmliOkV4dElkPSJtZXRhbC1lZjEwZjU2NC1kNzAzLTQ2ZjQtOTc3My1jYzc2ZDYxNGJmYjkiIEF0dHJpYjpGYklkPSI1MjUyNjU5MTQxNzk1ODAiIEF0dHJpYjpUb3VjaFR5cGU9IjIiLz4gPC9yZGY6U2VxPiA8L0F0dHJpYjpBZHM+IDxkYzp0aXRsZT4gPHJkZjpBbHQ+IDxyZGY6bGkgeG1sOmxhbmc9IngtZGVmYXVsdCI+SWtvbmljZSAoTmUgbWVuamFqIGltZSEpIC0gMTwvcmRmOmxpPiA8L3JkZjpBbHQ+IDwvZGM6dGl0bGU+IDwvcmRmOkRlc2NyaXB0aW9uPiA8L3JkZjpSREY+IDwveDp4bXBtZXRhPiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIDw/eHBhY2tldCBlbmQ9InciPz7/2wBDAAYEBQYFBAYGBQYHBwYIChAKCgkJChQODwwQFxQYGBcUFhYaHSUfGhsjHBYWICwgIyYnKSopGR8tMC0oMCUoKSj/2wBDAQcHBwoIChMKChMoGhYaKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCj/wgARCAA4ADgDASIAAhEBAxEB/8QAGgAAAgMBAQAAAAAAAAAAAAAAAAUDBAYBAv/EABcBAQEBAQAAAAAAAAAAAAAAAAECAwD/2gAMAwEAAhADEAAAAczV4y1mwwkhmps9sFPKkrGpX0GfbwMWqdlFO88mUczgazXkj5M7S5nfEaXsg2rMegNGeuHHOAPegl4Br//EACEQAAMAAQQCAwEAAAAAAAAAAAIDBAEABRQzEzQGERIk/9oACAEBAAEFAqaGk/zN0id5gW3vxibclFmryofA9vMd3SQHQt0g3Yh/goVtxcysmBJD7ru7GDsmxNElongWT14YHyAlmuH3Xd0DgGbb4CajMxq15czm5mWsh913dKIHRc5UxAeciz9NTqH3Xdyvz5d3pF2V3llcFhSlWQnRD7tEb8P4lGuLRrEtX1xKNcSjUUrhq//EABgRAAMBAQAAAAAAAAAAAAAAAAABEAIR/9oACAEDAQE/AahTRmsycnBH/8QAFxEBAQEBAAAAAAAAAAAAAAAAAQAREP/aAAgBAgEBPwFbYYnhE8Isss5//8QAMBAAAgIBAQQHBwUAAAAAAAAAAQIAAxESBCExchMyM0FRkrEQFCNCUmFxIjSCocH/2gAIAQEABj8CcmxuPjO0fzQPbtBqQ7wWJgdNqNtfzaM5nu5q+G24NnJjp0lhUNgHPGVDWxDMFIJ4iPzGdIWFdP1GL7vta2OgxpxBU2o2t1qsS3aEwM50A9xl1W1hMgjo/GUc49Y/MZs2z0sFXgw/0zSNoc2/UhELWYstHA47plcERDj4mr+pRzj1j8xl9Wejsf5/tHKpUz54vvEP6lJA4N1YQAdDdU54TU2ZRzj1j8xlaWnCE7zPdaga28Qd00qNSd+N8e+tNaqfZRzj1j8xia+rnfMitPD7/n8YhUd8wrYGreT4RmQAA9w8ZRzj1j4qdhncVGQZ2FvlM/b2+UzsLB/Cdhb5TOwt8srd62REOoswwBP/xAAkEAACAgEEAQUBAQAAAAAAAAABEQAhMUFRYfAQcYGhsfGRwf/aAAgBAQABPyHP5wACAAn7aAvPYRG8zm+RIHA1jKQW89zWG7xOlDDdhAIUQp3m8yzTWxmov7LkGPWGW3EJhe0AZREG2awYkATItv78fd5vBCTZODr01gELTVEfRfEx0MVVzHcTFUKjhRKwFBvS/nx92m8w4tEUDsemv9lUFAanhfcBopzcQViyT0Q5EAJDZow+NwZa8fd5vD814INhhJcAd+Y8PKjL7F8xBjhV6E8h/wCwY8fd5vMhS/Y5jg5qtsNqUKkVTqqUDBiatyAEVJQnAEv58fOlBkqBuD4S3iCTjIyjEAgpX62CtxKgBeTP/9oADAMBAAIAAwAAABBMUgEBEANJ7MOOIEL/xAAZEQEBAQEBAQAAAAAAAAAAAAABABEhMRD/2gAIAQMBAT8Q6sEjnbsvWQSwvEew3XbxYgw+Bl//xAAbEQADAAMBAQAAAAAAAAAAAAAAAREhMUEQUf/aAAgBAgEBPxCGxu+mTHlfg5oWs1OhKoxcNRpSaQJQ/8QAIRABAQACAgICAwEAAAAAAAAAAREAITFRQfBhcaGxwZH/2gAIAQEAAT8QCxhjAoADADPSf7lVHgPBigCyVF5kyWYWwcrRFvi3zHCZG7oqApavY08TAlIqwHW7zOfm4ZFcYyQmJHPadsdnUp7dA64qhcX2EE1AG1OJw8+MklJnpaYIoRtkutGakZAH8k1zYFN8tMB7XWoqXyRSs2pM9v0z2nbPE69Br9BWnaPMyWs5opJ2fb4uT3bdhK+RBILuKsHbh1BuwLS/JxfMxi3hDkSL1o/a57fpnvO2cCbTQ57vbz9DHBFvIpo8ny8ChyJiIoZ9PEgaXaTx7aZBYF2bdgW0Y46gvDUe7z2/TPadsNxp0ENwrorC+LlMEVxwjG1zenba3FgbrAAF7aCx22w2YGzw1w2oH6AVtc3BADYTPb9M9p2woOQf0X8ZFouvCEWnRbBvGq2xMT5H6POFXagkJfALvZtZ85EmloopP9Z7fplIvIAaAIiOelfzJI7hrVfF1xkod8r9ZNI/O78Z6H/MYQ3lMSgHBn//2Q==",
    "ten-tails": "data:image/webp;base64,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",
    "wish dragon": "data:image/webp;base64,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ZXI9VUFGeHpBWFA1YWcgYnJhbmQ9QkFGeHpBUENqOEkiPiA8QXR0cmliOkFkcz4gPHJkZjpTZXE+IDxyZGY6bGkgQXR0cmliOkNyZWF0ZWQ9IjIwMjYtMTItMDUiIEF0dHJpYjpEYXRhPSJ7JnF1b3Q7ZG9jJnF1b3Q7OiZxdW90O0RBRzdNclJLVXBrJnF1b3Q7LCZxdW90O3VzZXImcXVvdDs6JnF1b3Q7VUFGeHpBWFA1YWcmcXVvdDssJnF1b3Q7YnJhbmQmcXVvdDs6JnF1b3Q7QkFGeHpBUENqOEkmcXVvdDt9IiBBdHRyaWI6RXh0SWQ9Im1ldGFsLTE0NGNmNzA4LTMyZDktNGM5NS1iOWNlLTA0OTFmOWUyNmFhNCIgQXR0cmliOkZiSWQ9IjUyNTI2NTkxNDE3OTU4MCIgQXR0cmliOlRvdWNoVHlwZT0iMiIvPiA8L3JkZjpTZXE+IDwvQXR0cmliOkFkcz4gPGRjOnRpdGxlPiA8cmRmOkFsdD4gPHJkZjpsaSB4bWw6bGFuZz0ieC1kZWZhdWx0Ij5Ja29uaWNlIChOZSBtZW5qYWogaW1lISkgLSAxPC9yZGY6bGk+IDwvcmRmOkFsdD4gPC9kYzp0aXRsZT4gPC9yZGY6RGVzY3JpcHRpb24+IDwvcmRmOlJERj4gPC94OnhtcG1ldGE+ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgPD94cGFja2V0IGVuZD0idyI/Pg==",
  };

  // Core stock: Secret or Divine, anything limited, and all Gear.
  function qualifies(item) {
    const rarity = String(item.rarity || "").toLowerCase();
    return rarity === "secret" || rarity === "divine" || item.limited === true ||
      String(item.category || "").toLowerCase() === "gear";
  }

  // Icon fallback chain: known local art first, then the in-game asset
  // proxy, then the alternate candidate, then initials. A 404 from the
  // proxy must never hide a good local icon again.
  window.iconFallback = function (img) {
    const chain = JSON.parse(img.getAttribute("data-chain") || "[]");
    const next = Number(img.getAttribute("data-step") || "0") + 1;
    if (next < chain.length) {
      img.setAttribute("data-step", String(next));
      img.src = chain[next];
    } else {
      img.style.display = "none";
    }
  };

  function itemCard(item) {
    const chain = [];
    const localIcon = ICON_MAP[String(item.name || "").trim().toLowerCase()];
    if (localIcon) chain.push(localIcon);
    if (validIcon(item.icon) && !chain.includes(item.icon)) chain.push(item.icon);
    if (validIcon(item.iconAlt) && !chain.includes(item.iconAlt)) chain.push(item.iconAlt);
    let html = '<div class="item' + rarityClass(item.rarity) +
      (qualifies(item) ? "" : " quiet") + '">';
    if (item.limited === true) html += '<span class="limited-badge">Limited</span>';
    html += '<span class="count-badge">x' + fmt(item.count) + "</span>";
    html += '<div class="icon-area">';
    html += '<div class="placeholder" aria-hidden="true">' +
      escapeHtml(initials(item.name)) + "</div>";
    if (chain.length > 0) {
      html += '<img src="' + escapeHtml(chain[0]) + '" alt="' +
        escapeHtml(item.name) + '" loading="lazy" data-step="0" data-chain="' +
        escapeHtml(JSON.stringify(chain)) + '" onerror="iconFallback(this)">';
    }
    html += "</div>";
    html += '<div class="name">' + escapeHtml(item.name) + "</div>";
    html += '<span class="rarity">' + escapeHtml(item.rarity || "Item") + "</span>";
    html += "</div>";
    return html;
  }

  function matchesQuery(item, q) {
    return !q || item.name.toLowerCase().includes(q) ||
      String(item.rarity || "").toLowerCase().includes(q) ||
      String(item.category || "").toLowerCase().includes(q);
  }

  // Sum counts per item name across every account snapshot.
  function combinedTotals() {
    const byName = new Map();
    for (const account of accounts) {
      for (const item of visibleItems(account)) {
        const key = item.name.toLowerCase();
        const existing = byName.get(key);
        if (existing) {
          existing.count += Number(item.count) || 0;
          if (!existing.icon && item.icon) existing.icon = item.icon;
          if (!existing.iconAlt && item.iconAlt) existing.iconAlt = item.iconAlt;
          if (!existing.rarity && item.rarity) existing.rarity = item.rarity;
          if (!existing.category && item.category) existing.category = item.category;
          if (item.limited === true) existing.limited = true;
        } else {
          byName.set(key, { ...item, count: Number(item.count) || 0 });
        }
      }
    }
    return [...byName.values()].sort(
      (a, b) => rarityRank(a.rarity) - rarityRank(b.rarity) ||
        b.count - a.count || a.name.localeCompare(b.name)
    );
  }

  function combinedCurrencies() {
    const totals = {};
    for (const account of accounts) {
      for (const [name, value] of Object.entries(account.currencies || {})) {
        totals[name] = (totals[name] || 0) + (Number(value) || 0);
      }
    }
    return Object.entries(totals);
  }

  function accountCounts(account) {
    const allItems = visibleItems(account);
    return {
      total: allItems.reduce((sum, i) => sum + (Number(i.count) || 0), 0),
      secret: allItems
        .filter((i) => ["secret", "divine"].includes(String(i.rarity || "").toLowerCase()) || i.limited === true)
        .reduce((sum, i) => sum + (Number(i.count) || 0), 0),
      gear: allItems
        .filter((i) => String(i.category || "").toLowerCase() === "gear")
        .reduce((sum, i) => sum + (Number(i.count) || 0), 0),
    };
  }

  function presenceRank(receivedAt) {
    const key = presence(receivedAt).key;
    return key === "live" ? 0 : key === "idle" ? 1 : 2;
  }

  function render() {
    const main = document.getElementById("main");
    const totalItems = accounts.reduce(
      (sum, a) => sum + visibleItems(a).reduce((s, i) => s + (Number(i.count) || 0), 0),
      0
    );
    const lastSync = accounts.reduce((m, a) => Math.max(m, a.receivedAt || 0), 0);
    document.getElementById("stat-accounts").textContent = fmt(accounts.length);
    document.getElementById("stat-items").textContent = fmt(totalItems);
    document.getElementById("stat-sync").textContent = lastSync ? relativeTime(lastSync) : "Never";

    if (accounts.length === 0) {
      main.innerHTML =
        '<div class="empty">' +
        "<h2>No snapshots yet</h2>" +
        "<p>Run your script in game and it will POST each account snapshot to this site. " +
        "Once the first snapshot lands, account cards with currencies and item counts will show up here on their own.</p>" +
        "<code>POST /api/stock with header x-stock-token</code>" +
        "</div>";
      return;
    }

    const q = query.trim().toLowerCase();

    // Secret and Limited core stock first, then combined totals.
    // Same card style throughout, search applies to every section.
    const allTotals = combinedTotals();
    const secretItems = allTotals.filter((i) => qualifies(i) && matchesQuery(i, q));
    const totalsItems = allTotals.filter((i) => matchesQuery(i, q));
    const totalsCurrencies = combinedCurrencies().filter(
      ([name]) => !q || name.toLowerCase().includes(q)
    );
    let html = "";
    let anyVisible = totalsItems.length > 0;

    // Active Bots lead the page: who is running right now, freshest first.
    const bots = [...accounts].sort(
      (a, b) => presenceRank(a.receivedAt) - presenceRank(b.receivedAt) ||
        (b.receivedAt || 0) - (a.receivedAt || 0)
    );
    const onlineCount = bots.filter((a) => presence(a.receivedAt).key === "live").length;
    html += '<section class="card bots-card">';
    html += '<div class="totals-head"><div>';
    html += '<div class="bots-title">Active Bots</div>';
    html += '<div class="totals-sub">' + fmt(onlineCount) + " online of " +
      fmt(accounts.length) + (accounts.length === 1 ? " account" : " accounts") +
      ". Tap a bot to jump to its stock.</div>";
    html += "</div></div>";
    html += '<div class="bot-list">';
    for (const account of bots) {
      const pres = presence(account.receivedAt);
      const counts = accountCounts(account);
      html += '<button class="bot-row" type="button" data-bot-account="' +
        escapeHtml(account.account) + '">';
      html += '<span class="badge ' + pres.key + '" data-presence="' + account.receivedAt +
        '"><span class="dot"></span>' + pres.label + "</span>";
      html += '<span class="bot-name">' + escapeHtml(account.account) + "</span>";
      html += '<span class="bot-meta">';
      html += '<span class="summary-chip"><b>' + fmt(counts.secret) + "</b> Secret</span>";
      html += '<span class="summary-chip"><b>' + fmt(counts.gear) + "</b> Gear</span>";
      html += '<span class="summary-chip"><b>' + fmt(counts.total) + "</b> items</span>";
      html += '<span class="summary-chip">last sync <b data-updated="' + account.receivedAt + '">' +
        relativeTime(account.receivedAt) + "</b></span>";
      html += "</span></button>";
    }
    html += "</div></section>";
    if (secretItems.length > 0 || !q) {
      const secretTotal = secretItems.reduce((s, i) => s + i.count, 0);
      html += '<section class="card secret-card">';
      html += '<div class="totals-head"><div>';
      html += '<div class="secret-title">Secret &amp; Gear</div>';
      html += '<div class="totals-sub">Core stock across ' + fmt(accounts.length) +
        (accounts.length === 1 ? " account" : " accounts") + ", " +
        fmt(secretTotal) + " items in total.</div>";
      html += "</div></div>";
      if (secretItems.length === 0) {
        html += '<p class="no-items">No Secret, Limited, or Gear items reported yet.</p>';
      } else {
        html += '<div class="items secret-items">';
        for (const item of secretItems) html += itemCard(item);
        html += "</div>";
      }
      html += "</section>";
    }
    html += '<div class="grid">';

    for (const account of accounts) {
      const items = visibleItems(account).filter((i) => matchesQuery(i, q));
      if (q && items.length === 0) continue;
      anyVisible = true;

      const isFresh = lastReceivedByAccount[account.account] === account.receivedAt &&
        account.receivedAt > (render.previousFetchAt || 0);
      const pres = presence(account.receivedAt);
      const counts = accountCounts(account);
      const totalCount = counts.total;
      const secretCount = counts.secret;
      const gearCount = counts.gear;
      const isCollapsed = !q && collapsed.has(account.account);

      html += '<section class="card' + (isFresh ? " fresh" : "") +
        '" data-account-section="' + escapeHtml(account.account) + '">';
      html += '<button class="account-toggle" type="button" data-toggle-account="' +
        escapeHtml(account.account) + '" aria-expanded="' + String(!isCollapsed) + '">';
      html += '<div class="card-head"><div>';
      html += '<div class="account-name">' + escapeHtml(account.account) +
        '<span class="collapse-arrow">' + (isCollapsed ? "▸" : "▾") + "</span></div>";
      html += '<div class="account-id">User ID ' + escapeHtml(fmt(account.userId)) + "</div>";
      html += "</div>";
      html += '<span class="badge ' + pres.key + '" data-presence="' + account.receivedAt +
        '"><span class="dot"></span>' + pres.label + "</span>";
      html += "</div>";
      html += '<div class="account-summary">';
      html += '<span class="summary-chip"><b>' + fmt(totalCount) + "</b> items</span>";
      html += '<span class="summary-chip"><b>' + fmt(secretCount) + "</b> Secret</span>";
      html += '<span class="summary-chip"><b>' + fmt(gearCount) + "</b> Gear</span>";
      html += '<span class="summary-chip">last sync <b data-updated="' + account.receivedAt + '">' +
        relativeTime(account.receivedAt) + "</b></span>";
      html += "</div></button>";
      html += '<button class="account-delete" type="button" data-delete-account="' +
        escapeHtml(account.account) + '">Hapus akun ini</button>';
      if (account.debug && account.debug.gearFieldFound === false) {
        html += '<div class="debug-note">Gear field not found yet on this account, ' +
          'data keys captured for the next update.</div>';
      }
      if (isCollapsed) {
        html += "</section>";
        continue;
      }

      const currencies = Object.entries(account.currencies || {});
      if (currencies.length > 0) {
        html += '<div class="currencies">';
        for (const [name, value] of currencies) {
          html += '<div class="currency"><b>' + fmt(value) + "</b><span>" +
            escapeHtml(name) + "</span></div>";
        }
        html += "</div>";
      }

      if (items.length === 0) {
        html += '<p class="no-items">No items reported in this snapshot.</p>';
      } else {
        // Group by category, sort groups by known order, items by rarity then name.
        const groups = new Map();
        for (const item of items) {
          const category = item.category || "Other";
          if (!groups.has(category)) groups.set(category, []);
          groups.get(category).push(item);
        }
        const sortedGroups = [...groups.entries()].sort(
          (a, b) => categoryRank(a[0]) - categoryRank(b[0]) || a[0].localeCompare(b[0])
        );
        for (const [category, groupItems] of sortedGroups) {
          groupItems.sort(
            (a, b) => rarityRank(a.rarity) - rarityRank(b.rarity) || a.name.localeCompare(b.name)
          );
          html += '<div class="group-title">' + escapeHtml(category) + "</div>";
          html += '<div class="items">';
          for (const item of groupItems) html += itemCard(item);
          html += "</div>";
        }
      }
      html += "</section>";
    }
    html += "</div>";

    // All-accounts total sits at the very bottom, below per-account stock.
    if (totalsItems.length > 0 || !q) {
      const grandTotal = totalsItems.reduce((s, i) => s + i.count, 0);
      html += '<section class="card totals-card">';
      html += '<div class="totals-head"><div>';
      html += '<div class="totals-title">All accounts total</div>';
      html += '<div class="totals-sub">Summed across ' + fmt(accounts.length) +
        (accounts.length === 1 ? " account" : " accounts") + ", " +
        fmt(grandTotal) + " items in total.</div>";
      html += "</div></div>";
      if (totalsCurrencies.length > 0) {
        html += '<div class="currencies">';
        for (const [name, value] of totalsCurrencies) {
          html += '<div class="currency"><b>' + fmt(value) + "</b><span>" +
            escapeHtml(name) + "</span></div>";
        }
        html += "</div>";
      }
      if (totalsItems.length === 0) {
        html += '<p class="no-items">No items reported yet.</p>';
      } else {
        html += '<div class="items totals-items">';
        for (const item of totalsItems) html += itemCard(item);
        html += "</div>";
      }
      html += "</section>";
    }


    if (!anyVisible) {
      html = '<div class="empty"><h2>No matches</h2><p>No item matches your search. ' +
        "Try a shorter name, a rarity like Mythic, or a category like Pets.</p></div>";
    }
    main.innerHTML = html;
    render.previousFetchAt = Date.now();
  }

  function getToken(forcePrompt) {
    let token = localStorage.getItem("stockToken") || "";
    if (!token || forcePrompt) {
      token = window.prompt("Masukkan token dashboard lu:") || "";
      if (token) localStorage.setItem("stockToken", token);
    }
    return token;
  }

  async function refresh() {
    try {
      let res = await fetch("/api/stock", {
        cache: "no-store",
        headers: { "x-stock-token": getToken(false) },
      });
      if (res.status === 401) {
        localStorage.removeItem("stockToken");
        res = await fetch("/api/stock", {
          cache: "no-store",
          headers: { "x-stock-token": getToken(true) },
        });
      }
      if (!res.ok) return;
      const data = await res.json();
      accounts = data.accounts || [];
      for (const a of accounts) lastReceivedByAccount[a.account] = a.receivedAt;
      render();
    } catch (err) {
      // Keep showing the last good data if a refresh fails.
    }
  }

  document.getElementById("search").addEventListener("input", (e) => {
    query = e.target.value;
    render();
  });

  function applyLayout() {
    document.body.classList.toggle("compact", layout === "compact");
    document.getElementById("layout-compact").classList.toggle("active", layout === "compact");
    document.getElementById("layout-large").classList.toggle("active", layout === "large");
  }
  function setLayout(next) {
    layout = next;
    localStorage.setItem("stockLayout", next);
    applyLayout();
  }
  document.getElementById("layout-compact").addEventListener("click", () => setLayout("compact"));
  document.getElementById("layout-large").addEventListener("click", () => setLayout("large"));
  applyLayout();

  document.getElementById("main").addEventListener("click", (e) => {
    const bot = e.target.closest("[data-bot-account]");
    if (bot) {
      const name = bot.getAttribute("data-bot-account");
      if (collapsed.delete(name)) {
        localStorage.setItem("stockCollapsed", JSON.stringify([...collapsed]));
      }
      // A search may hide the account section; clear it so the jump lands.
      if (query && !document.querySelector(
        '[data-account-section="' + CSS.escape(name) + '"]')) {
        query = "";
        document.getElementById("search").value = "";
      }
      render();
      const target = document.querySelector(
        '[data-account-section="' + CSS.escape(name) + '"]');
      if (target) {
        target.scrollIntoView({ behavior: "smooth", block: "start" });
        target.classList.add("flash");
        setTimeout(() => target.classList.remove("flash"), 1600);
      }
      return;
    }
    const del = e.target.closest("[data-delete-account]");
    if (del) {
      const name = del.getAttribute("data-delete-account");
      if (!window.confirm("Hapus " + name + " dari monitor? Data stoknya hilang, akun Roblox-nya tidak terpengaruh. Kalau script-nya masih jalan, dia akan muncul lagi saat sync berikutnya.")) return;
      del.disabled = true;
      fetch("/api/stock?account=" + encodeURIComponent(name), {
        method: "DELETE",
        headers: { "x-stock-token": getToken(false) },
      }).then((res) => {
        if (!res.ok) throw new Error("delete failed");
        accounts = accounts.filter((a) => a.account !== name);
        render();
      }).catch(() => {
        del.disabled = false;
        window.alert("Gagal menghapus, coba Refresh dulu.");
      });
      return;
    }
    const btn = e.target.closest("[data-toggle-account]");
    if (!btn) return;
    const name = btn.getAttribute("data-toggle-account");
    if (collapsed.has(name)) collapsed.delete(name); else collapsed.add(name);
    localStorage.setItem("stockCollapsed", JSON.stringify([...collapsed]));
    render();
  });

  const refreshBtn = document.getElementById("refresh-btn");
  refreshBtn.addEventListener("click", async () => {
    refreshBtn.disabled = true;
    refreshBtn.textContent = "Refreshing...";
    try { await refresh(); } finally {
      refreshBtn.disabled = false;
      refreshBtn.textContent = "Refresh";
    }
  });

  // Tick relative times and presence badges every second, local only.
  // No network auto-refresh: data reloads on the Refresh button.
  setInterval(() => {
    document.querySelectorAll("[data-updated]").forEach((el) => {
      el.textContent = relativeTime(Number(el.getAttribute("data-updated")));
    });
    document.querySelectorAll("[data-presence]").forEach((el) => {
      const pres = presence(Number(el.getAttribute("data-presence")));
      el.className = "badge " + pres.key;
      el.innerHTML = '<span class="dot"></span>' + pres.label;
    });
    const lastSync = accounts.reduce((m, a) => Math.max(m, a.receivedAt || 0), 0);
    if (lastSync) {
      document.getElementById("stat-sync").textContent = relativeTime(lastSync);
    }
  }, 1000);

  refresh();
</script>
</body>
</html>
`;

// Personal one-line loader: GET /BarelyStock.lua?key=<STOCK_TOKEN> returns
// the GUI script from the public repo with the server URL and token already
// filled in, so Delta only needs one saved loadstring line. The token never
// lives in the public repo, only in this secret and the owner's Delta.
async function handleGuiScript(req, env) {
  if (!env.STOCK_TOKEN) {
    return jsonResponse(500, { ok: false, error: "Server is not configured." });
  }
  const url = new URL(req.url);
  if (!tokenMatches(url.searchParams.get("key") || "", env.STOCK_TOKEN)) {
    return jsonResponse(401, { ok: false, error: "Invalid or missing key." });
  }
  const raw = await fetch(
    "https://raw.githubusercontent.com/barelysia/barely-stock/main/BarelyStock.lua",
    { cf: { cacheTtl: 300 } }
  );
  if (!raw.ok) {
    return jsonResponse(502, { ok: false, error: "Could not fetch GUI script." });
  }
  const origin = url.origin;
  const script = (await raw.text())
    .split("__STOCK_URL__").join(origin)
    .split("__STOCK_TOKEN__").join(env.STOCK_TOKEN);
  return new Response(script, {
    headers: {
      "Content-Type": "text/plain; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

async function handler(req, env) {
  const url = new URL(req.url);
  if (url.pathname === "/api/stock") {
    if (req.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }
    if (req.method === "POST") return handlePostStock(req, env);
    if (req.method === "GET") return handleGetStock(req, env);
    if (req.method === "DELETE") return handleDeleteStock(req, env);
  }
  if (req.method === "GET" && (url.pathname === "/" || url.pathname === "/index.html")) {
    // Dashboard HTML is static and identical for everyone (data comes
    // from /api/stock with the token), so a short public cache is safe
    // and Cloudflare gzips it automatically. The Deno version used
    // no-store, which made every load re-download the full page.
    return new Response(DASHBOARD_HTML, {
      headers: {
        "Content-Type": "text/html; charset=utf-8",
        "Cache-Control": "public, max-age=300",
      },
    });
  }
  if (req.method === "GET" && url.pathname === "/BarelyStock.lua") {
    return handleGuiScript(req, env);
  }
  const iconMatch = url.pathname.match(/^\/icons\/cache\/(\d+)\.png$/);
  if (req.method === "GET" && iconMatch) return handleIcon(iconMatch[1], env);
  if (req.method === "GET" && url.pathname === "/healthz") {
    return jsonResponse(200, { ok: true });
  }
  return jsonResponse(404, { ok: false, error: "Not found." });
}

export default {
  fetch(req, env) {
    return handler(req, env);
  },
};
