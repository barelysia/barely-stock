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
  if (body.level !== undefined && (typeof body.level !== "number" || !Number.isFinite(body.level))) {
    return "Field level must be a number when present.";
  }
  if (body.phase !== undefined && typeof body.phase !== "string" && !isPlainObject(body.phase)) {
    return "Field phase must be a string or object when present.";
  }
  if (body.statusLine !== undefined && typeof body.statusLine !== "string") {
    return "Field statusLine must be a string when present.";
  }
  if (body.story !== undefined && !isPlainObject(body.story)) {
    return "Field story must be an object when present.";
  }
  if (body.raid !== undefined && !isPlainObject(body.raid)) {
    return "Field raid must be an object when present.";
  }
  if (body.team !== undefined) {
    if (!Array.isArray(body.team) || body.team.length > 12) {
      return "Field team must be an array of at most 12 entries.";
    }
    for (const member of body.team) {
      if (!isPlainObject(member)) return "Each team member must be an object.";
    }
  }
  if (body.power !== undefined && (typeof body.power !== "number" || !Number.isFinite(body.power)) && !isPlainObject(body.power)) {
    return "Field power must be a number or object when present.";
  }
  if (body.economy !== undefined && !isPlainObject(body.economy)) {
    return "Field economy must be an object when present.";
  }
  if (body.buff !== undefined && !isPlainObject(body.buff)) {
    return "Field buff must be an object when present.";
  }
  if (body.events !== undefined && !isPlainObject(body.events)) {
    return "Field events must be an object when present.";
  }
  if (body.scriptVersion !== undefined && typeof body.scriptVersion !== "string") {
    return "Field scriptVersion must be a string when present.";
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

  const now = Date.now();
  const snapshot = {
    account,
    userId: body.userId,
    currencies: body.currencies || {},
    items,
    clientTs: typeof body.ts === "number" ? body.ts : null,
    receivedAt: now,
  };
  if (typeof body.level === "number" && Number.isFinite(body.level)) {
    snapshot.level = body.level;
  }
  if (typeof body.phase === "string" || isPlainObject(body.phase)) {
    snapshot.phase = body.phase;
  }
  if (typeof body.statusLine === "string") {
    snapshot.statusLine = body.statusLine.slice(0, 240);
  }
  if (isPlainObject(body.story)) snapshot.story = body.story;
  if (isPlainObject(body.raid)) snapshot.raid = body.raid;
  if (Array.isArray(body.team)) snapshot.team = body.team.slice(0, 4);
  if (typeof body.power === "number" || isPlainObject(body.power)) {
    snapshot.power = body.power;
  }
  if (isPlainObject(body.economy)) snapshot.economy = body.economy;
  if (isPlainObject(body.buff)) snapshot.buff = body.buff;
  if (isPlainObject(body.events)) snapshot.events = body.events;
  if (typeof body.scriptVersion === "string") {
    snapshot.scriptVersion = body.scriptVersion.slice(0, 64);
  }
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
    // Auto-detect new Secret/Divine/Limited drops compared to the previous
    // snapshot if the client did not send an explicit lastSecretDrop event.
    if (!snapshot.events || !snapshot.events.lastSecretDrop) {
      const prevRow = await env.DB.prepare(
        "SELECT snapshot FROM accounts WHERE account = ?1"
      ).bind(account).first();
      if (prevRow && prevRow.snapshot) {
        try {
          const prev = JSON.parse(prevRow.snapshot);
          const prevCounts = new Map();
          for (const it of (prev.items || [])) {
            const r = String(it.rarity || "").toLowerCase();
            if (r === "secret" || r === "divine" || it.limited === true) {
              prevCounts.set(String(it.name || "").toLowerCase(), Number(it.count) || 0);
            }
          }
          let detectedDrop = null;
          for (const it of items) {
            const r = String(it.rarity || "").toLowerCase();
            if (r === "secret" || r === "divine" || it.limited === true) {
              const key = String(it.name || "").toLowerCase();
              const before = prevCounts.get(key) || 0;
              if ((Number(it.count) || 0) > before) {
                detectedDrop = {
                  name: it.name,
                  rarity: it.rarity || (it.limited ? "Limited" : "Secret"),
                  delta: (Number(it.count) || 0) - before,
                  ts: now,
                  ...(it.icon ? { icon: it.icon } : {}),
                };
                break;
              }
            }
          }
          if (detectedDrop) {
            snapshot.events = { ...(snapshot.events || {}), lastSecretDrop: detectedDrop };
          } else if (prev.events && prev.events.lastSecretDrop) {
            snapshot.events = { ...(snapshot.events || {}), lastSecretDrop: prev.events.lastSecretDrop };
          }
        } catch {
          // Ignore malformed previous snapshot.
        }
      }
    }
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
<meta name="theme-color" content="#06080c">
<title>Barely Stock: Anime Pixel Legends Monitor</title>
<meta name="description" content="Live multi-account telemetry, Secret hero stacks, currencies, and farm phase monitor for Anime Pixel Legends.">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Chakra+Petch:wght@400;500;600;700&family=JetBrains+Mono:wght@500;700&family=Russo+One&display=swap" rel="stylesheet">
<style>
  :root {
    --bg: #06080c;
    --bg-elev: #0c1017;
    --panel: rgba(13, 18, 28, 0.82);
    --panel-strong: rgba(16, 22, 34, 0.92);
    --panel-border: rgba(255, 255, 255, 0.08);
    --panel-border-hi: rgba(240, 184, 73, 0.34);
    --text: #f3f5f8;
    --text-dim: #c5cedb;
    --muted: #8492a6;
    --gold: #f0b849;
    --gold-soft: rgba(240, 184, 73, 0.14);
    --secret: #2ee6d6;
    --secret-soft: rgba(46, 230, 214, 0.14);
    --divine: #ffffff;
    --mythic: #ff4d6d;
    --legendary: #f5b83d;
    --epic: #f472b6;
    --rare: #38bdf8;
    --online: #34d399;
    --idle: #f59e0b;
    --offline: #7c8aa0;
    --danger: #ff4d6d;
    --font-display: "Russo One", "Chakra Petch", system-ui, sans-serif;
    --font-ui: "Chakra Petch", system-ui, -apple-system, "Segoe UI", sans-serif;
    --font-mono: "JetBrains Mono", ui-monospace, SFMono-Regular, Consolas, monospace;
    --radius-lg: 18px;
    --radius-md: 12px;
    --radius-sm: 8px;
    --ease-out: cubic-bezier(0.22, 1, 0.36, 1);
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  html { scroll-behavior: smooth; }
  body {
    font-family: var(--font-ui);
    background: var(--bg);
    color: var(--text);
    min-height: 100vh;
    overflow-x: hidden;
    line-height: 1.45;
    -webkit-font-smoothing: antialiased;
  }
  .skip-link {
    position: absolute; left: -9999px; top: 12px; z-index: 100;
    background: var(--gold); color: #090b10; font-weight: 700;
    padding: 10px 16px; border-radius: var(--radius-sm); text-decoration: none;
  }
  .skip-link:focus { left: 16px; outline: 2px solid #fff; outline-offset: 2px; }

  /* Obsidian cinematic backdrop + drifting ember canvas */
  .backdrop {
    position: fixed; inset: 0; z-index: -2; pointer-events: none;
    background:
      radial-gradient(960px 520px at 88% -8%, rgba(240, 184, 73, 0.11), transparent 62%),
      radial-gradient(860px 540px at 8% 18%, rgba(46, 230, 214, 0.08), transparent 60%),
      radial-gradient(740px 520px at 52% 112%, rgba(255, 77, 109, 0.07), transparent 64%),
      linear-gradient(180deg, #090d14 0%, #06080c 55%, #040609 100%);
  }
  .backdrop-grid {
    position: fixed; inset: 0; z-index: -2; pointer-events: none;
    background-image:
      linear-gradient(rgba(255, 255, 255, 0.022) 1px, transparent 1px),
      linear-gradient(90deg, rgba(255, 255, 255, 0.022) 1px, transparent 1px);
    background-size: 56px 56px;
    mask-image: radial-gradient(ellipse 80% 60% at 50% 15%, #000 20%, transparent 80%);
    -webkit-mask-image: radial-gradient(ellipse 80% 60% at 50% 15%, #000 20%, transparent 80%);
  }
  #bg-canvas {
    position: fixed; inset: 0; z-index: -1; pointer-events: none;
    width: 100%; height: 100%; opacity: 0.72;
  }

  .wrap { max-width: 1320px; margin: 0 auto; padding: 0 20px; }

  /* Header & Command Strip */
  .site-header {
    padding: 28px 0 18px;
    animation: riseIn 0.65s var(--ease-out) both;
  }
  .header-top {
    display: flex; flex-wrap: wrap; align-items: flex-end; justify-content: space-between; gap: 18px;
  }
  .brand-block { display: flex; flex-direction: column; gap: 6px; }
  .eyebrow {
    display: inline-flex; align-items: center; gap: 8px;
    font-size: 11px; font-weight: 700; letter-spacing: 0.24em; text-transform: uppercase;
    color: var(--gold);
  }
  .eyebrow-dot {
    width: 7px; height: 7px; border-radius: 50%; background: var(--secret);
    box-shadow: 0 0 12px var(--secret);
    animation: pulseDot 2.2s ease-in-out infinite;
  }
  h1 {
    font-family: var(--font-display);
    font-size: clamp(28px, 4.4vw, 46px);
    line-height: 1.04; letter-spacing: 0.03em; text-transform: uppercase;
    background: linear-gradient(95deg, #ffffff 12%, #f7d98e 52%, #2ee6d6 92%);
    background-size: 200% 100%;
    -webkit-background-clip: text; background-clip: text; color: transparent;
    animation: titleSheen 9s ease-in-out infinite;
  }
  .header-sub {
    color: var(--muted); font-size: 14px; max-width: 580px;
  }

  /* KPI Strip */
  .kpi-strip {
    display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 12px;
    margin-top: 20px;
    animation: riseIn 0.65s 0.06s var(--ease-out) both;
  }
  .kpi {
    position: relative; overflow: hidden;
    background: var(--panel); border: 1px solid var(--panel-border);
    border-radius: var(--radius-md); padding: 14px 16px;
    backdrop-filter: blur(12px);
    transition: transform 0.25s var(--ease-out), border-color 0.25s;
  }
  .kpi:hover { transform: translateY(-2px); border-color: rgba(255, 255, 255, 0.16); }
  .kpi::before {
    content: ""; position: absolute; inset: 0 0 auto 0; height: 2px;
    background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.2), transparent);
  }
  .kpi.kpi-secret::before { background: linear-gradient(90deg, transparent, var(--secret), transparent); }
  .kpi.kpi-gems::before { background: linear-gradient(90deg, transparent, var(--gold), transparent); }
  .kpi-label {
    display: flex; align-items: center; gap: 7px;
    font-size: 11px; font-weight: 700; letter-spacing: 0.16em; text-transform: uppercase;
    color: var(--muted);
  }
  .kpi-label svg { width: 14px; height: 14px; flex: none; opacity: 0.85; }
  .kpi-value {
    font-family: var(--font-mono); font-size: clamp(20px, 2.3vw, 26px);
    font-weight: 700; margin-top: 6px; font-variant-numeric: tabular-nums;
    color: var(--text);
  }
  .kpi.kpi-secret .kpi-value { color: var(--secret); text-shadow: 0 0 18px rgba(46, 230, 214, 0.26); }
  .kpi.kpi-gems .kpi-value { color: var(--gold); text-shadow: 0 0 18px rgba(240, 184, 73, 0.24); }
  .kpi-sub { font-size: 12px; color: var(--muted); margin-top: 2px; }

  /* Command Toolbar */
  .toolbar {
    display: flex; flex-wrap: wrap; gap: 10px; align-items: center;
    margin-top: 14px;
    animation: riseIn 0.65s 0.12s var(--ease-out) both;
  }
  .search-wrap {
    position: relative; flex: 1 1 260px; min-width: 200px;
  }
  .search-wrap svg {
    position: absolute; left: 14px; top: 50%; transform: translateY(-50%);
    width: 17px; height: 17px; color: var(--muted); pointer-events: none;
  }
  .search-wrap input {
    width: 100%; min-height: 46px; border-radius: var(--radius-md);
    border: 1px solid var(--panel-border); background: var(--panel-strong);
    color: var(--text); padding: 0 16px 0 42px; font-family: var(--font-ui);
    font-size: 15px; outline: none;
    transition: border-color 0.2s, box-shadow 0.2s;
  }
  .search-wrap input::placeholder { color: #64748b; }
  .search-wrap input:focus {
    border-color: var(--gold);
    box-shadow: 0 0 0 3px rgba(240, 184, 73, 0.16);
  }
  .btn {
    display: inline-flex; align-items: center; justify-content: center; gap: 8px;
    min-height: 46px; padding: 0 16px; border-radius: var(--radius-md);
    border: 1px solid var(--panel-border); background: var(--panel-strong);
    color: var(--text); font-family: var(--font-ui); font-size: 14px; font-weight: 700;
    letter-spacing: 0.04em; cursor: pointer;
    transition: transform 0.18s var(--ease-out), border-color 0.2s, background 0.2s, color 0.2s, box-shadow 0.2s;
  }
  .btn svg { width: 16px; height: 16px; flex: none; }
  .btn:hover { border-color: rgba(240, 184, 73, 0.55); transform: translateY(-1px); }
  .btn:active { transform: translateY(0) scale(0.98); }
  .btn:focus-visible { outline: 2px solid var(--gold); outline-offset: 2px; }
  .btn:disabled { opacity: 0.55; cursor: wait; transform: none; }
  .btn-primary {
    background: linear-gradient(135deg, rgba(240, 184, 73, 0.22), rgba(240, 184, 73, 0.08));
    border-color: rgba(240, 184, 73, 0.52); color: #fde6a8;
  }
  .btn-primary:hover {
    background: linear-gradient(135deg, rgba(240, 184, 73, 0.32), rgba(240, 184, 73, 0.14));
    box-shadow: 0 0 22px rgba(240, 184, 73, 0.2);
  }
  .btn-icon { padding: 0 13px; }
  .btn.spinning svg { animation: spin 0.85s linear infinite; }
  .segmented {
    display: inline-flex; border-radius: var(--radius-md); overflow: hidden;
    border: 1px solid var(--panel-border); background: var(--panel-strong);
  }
  .segmented .btn {
    border: none; border-radius: 0; min-height: 44px; padding: 0 14px; background: transparent;
  }
  .segmented .btn:hover { transform: none; background: rgba(255, 255, 255, 0.05); }
  .segmented .btn.active {
    background: rgba(240, 184, 73, 0.18); color: #fde6a8;
    box-shadow: inset 0 -2px 0 var(--gold);
  }

  /* Main content flow */
  main { padding: 20px 0 64px; display: flex; flex-direction: column; gap: 20px; }

  /* Secret Drop Event Spotlight */
  .drop-banner {
    position: relative; overflow: hidden;
    display: flex; align-items: center; gap: 16px; flex-wrap: wrap;
    padding: 16px 20px; border-radius: var(--radius-lg);
    border: 1px solid rgba(46, 230, 214, 0.5);
    background: linear-gradient(110deg, rgba(11, 36, 42, 0.92) 0%, rgba(15, 23, 36, 0.92) 55%, rgba(36, 28, 12, 0.9) 100%);
    box-shadow: 0 18px 44px rgba(0, 0, 0, 0.5), 0 0 32px rgba(46, 230, 214, 0.16);
    animation: dropEntrance 0.7s var(--ease-out) both;
  }
  .drop-banner::after {
    content: ""; position: absolute; inset: 0; pointer-events: none;
    background: linear-gradient(105deg, transparent 30%, rgba(46, 230, 214, 0.14) 48%, rgba(240, 184, 73, 0.12) 52%, transparent 70%);
    transform: translateX(-100%);
    animation: sweepLight 4.5s ease-in-out infinite;
  }
  .drop-icon-ring {
    position: relative; width: 58px; height: 58px; flex: none;
    border-radius: 14px; border: 2px solid var(--secret);
    background: radial-gradient(circle, rgba(46, 230, 214, 0.24), rgba(6, 10, 18, 0.95));
    display: flex; align-items: center; justify-content: center;
    box-shadow: 0 0 22px rgba(46, 230, 214, 0.32);
  }
  .drop-icon-ring img { width: 46px; height: 46px; object-fit: contain; image-rendering: pixelated; }
  .drop-icon-ring .drop-init { font-family: var(--font-display); font-size: 18px; color: var(--secret); }
  .drop-info { flex: 1; min-width: 200px; z-index: 1; }
  .drop-kicker {
    display: inline-flex; align-items: center; gap: 6px;
    font-size: 11px; font-weight: 700; letter-spacing: 0.2em; text-transform: uppercase;
    color: var(--secret);
  }
  .drop-title { font-family: var(--font-display); font-size: 20px; margin-top: 2px; color: #fff; }
  .drop-meta { font-size: 13px; color: var(--text-dim); margin-top: 2px; }
  .drop-meta b { color: var(--gold); }

  /* Glass Panels */
  .panel {
    position: relative; overflow: hidden;
    background: var(--panel); border: 1px solid var(--panel-border);
    border-radius: var(--radius-lg); padding: 20px 22px;
    backdrop-filter: blur(14px);
    box-shadow: 0 20px 48px rgba(0, 0, 0, 0.44);
    transition: border-color 0.25s, box-shadow 0.25s;
  }
  .panel::before {
    content: ""; position: absolute; inset: 0 0 auto 0; height: 1px;
    background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.22), transparent);
  }
  .panel-secret {
    border-color: rgba(46, 230, 214, 0.34);
    background: linear-gradient(180deg, rgba(12, 26, 34, 0.9) 0%, rgba(11, 15, 24, 0.9) 100%);
    box-shadow: 0 24px 56px rgba(0, 0, 0, 0.52), 0 0 36px rgba(46, 230, 214, 0.08);
  }
  .panel-secret::before {
    background: linear-gradient(90deg, transparent, rgba(46, 230, 214, 0.6), rgba(240, 184, 73, 0.5), transparent);
  }
  .panel.flash {
    outline: 2px solid var(--gold); outline-offset: 3px;
    box-shadow: 0 0 36px rgba(240, 184, 73, 0.28);
  }
  .panel.fresh { animation: freshPulse 1.6s ease-out; }

  .section-head {
    display: flex; flex-wrap: wrap; align-items: baseline; justify-content: space-between; gap: 10px;
  }
  .section-title {
    font-family: var(--font-display); font-size: 20px; letter-spacing: 0.03em;
    text-transform: uppercase; color: var(--text);
    display: inline-flex; align-items: center; gap: 10px;
  }
  .section-title svg { width: 20px; height: 20px; color: var(--gold); flex: none; }
  .panel-secret .section-title svg { color: var(--secret); }
  .section-sub { font-size: 13px; color: var(--muted); margin-top: 3px; }

  /* Badges */
  .badge {
    display: inline-flex; align-items: center; gap: 6px;
    font-size: 11px; font-weight: 700; letter-spacing: 0.08em; text-transform: uppercase;
    padding: 4px 10px; border-radius: 999px; border: 1px solid; white-space: nowrap;
  }
  .badge .dot { width: 7px; height: 7px; border-radius: 50%; flex: none; }
  .badge.live { color: var(--online); border-color: rgba(52, 211, 153, 0.45); background: rgba(52, 211, 153, 0.1); }
  .badge.live .dot { background: var(--online); animation: blink 1.8s ease-in-out infinite; }
  .badge.idle { color: var(--idle); border-color: rgba(245, 158, 11, 0.45); background: rgba(245, 158, 11, 0.1); }
  .badge.idle .dot { background: var(--idle); }
  .badge.offline { color: var(--offline); border-color: rgba(124, 138, 160, 0.35); background: rgba(124, 138, 160, 0.08); }
  .badge.offline .dot { background: var(--offline); }
  .badge.stale { color: #fb923c; border-color: rgba(251, 146, 60, 0.48); background: rgba(251, 146, 60, 0.1); }

  /* Phase pills */
  .phase-pill {
    display: inline-flex; align-items: center; gap: 6px;
    font-size: 11px; font-weight: 700; letter-spacing: 0.07em; text-transform: uppercase;
    padding: 4px 10px; border-radius: 6px; border: 1px solid; white-space: nowrap;
  }
  .phase-story { color: #38bdf8; border-color: rgba(56, 189, 248, 0.4); background: rgba(56, 189, 248, 0.1); }
  .phase-raid { color: #f5b83d; border-color: rgba(245, 184, 61, 0.45); background: rgba(245, 184, 61, 0.1); }
  .phase-summoning { color: #fde68a; border-color: rgba(253, 230, 138, 0.45); background: rgba(253, 230, 138, 0.1); }
  .phase-secret_boss {
    color: #fff; border-color: rgba(255, 77, 109, 0.8);
    background: linear-gradient(90deg, rgba(255, 77, 109, 0.32), rgba(240, 184, 73, 0.25));
    box-shadow: 0 0 16px rgba(255, 77, 109, 0.32);
    animation: bossPulse 1.8s ease-in-out infinite;
  }
  .phase-idle { color: var(--muted); border-color: rgba(132, 146, 166, 0.3); background: rgba(132, 146, 166, 0.08); }

  /* Active Bots Roster */
  .bot-list { display: flex; flex-direction: column; gap: 8px; margin-top: 14px; }
  .bot-row {
    width: 100%; text-align: left; font: inherit; color: inherit; cursor: pointer;
    display: grid; grid-template-columns: minmax(180px, 1.2fr) minmax(200px, 1.4fr) auto;
    align-items: center; gap: 12px;
    padding: 12px 14px; border-radius: var(--radius-md);
    border: 1px solid rgba(255, 255, 255, 0.06);
    background: rgba(255, 255, 255, 0.025);
    transition: transform 0.2s var(--ease-out), border-color 0.2s, background 0.2s;
  }
  .bot-row:hover {
    transform: translateY(-2px);
    border-color: rgba(240, 184, 73, 0.38);
    background: rgba(255, 255, 255, 0.05);
  }
  .bot-row:focus-visible { outline: 2px solid var(--gold); outline-offset: 2px; }
  .bot-id-col { display: flex; flex-direction: column; gap: 5px; min-width: 0; }
  .bot-name-line { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
  .bot-name { font-weight: 700; font-size: 16px; color: var(--text); word-break: break-word; }
  .bot-lvl {
    font-family: var(--font-mono); font-size: 11px; font-weight: 700;
    color: var(--gold); background: var(--gold-soft); border: 1px solid rgba(240, 184, 73, 0.28);
    padding: 1px 7px; border-radius: 5px;
  }
  .bot-power {
    font-family: var(--font-mono); font-size: 12px; color: var(--text-dim);
  }
  .bot-phase-col { display: flex; flex-direction: column; gap: 4px; min-width: 0; }
  .bot-phase-top { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
  .bot-status-line {
    font-size: 12.5px; color: var(--text-dim);
    white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
  }
  .bot-metrics {
    display: flex; flex-wrap: wrap; gap: 6px; justify-content: flex-end; align-items: center;
  }
  .chip {
    display: inline-flex; align-items: center; gap: 5px;
    font-size: 12px; color: var(--muted);
    background: rgba(255, 255, 255, 0.04); border: 1px solid rgba(255, 255, 255, 0.08);
    border-radius: 7px; padding: 4px 9px; white-space: nowrap;
  }
  .chip b { font-family: var(--font-mono); color: var(--text); font-weight: 700; }
  .chip.chip-gems { border-color: rgba(240, 184, 73, 0.34); background: rgba(240, 184, 73, 0.08); }
  .chip.chip-gems b { color: var(--gold); }
  .chip.chip-secret { border-color: rgba(46, 230, 214, 0.34); background: rgba(46, 230, 214, 0.08); }
  .chip.chip-secret b { color: var(--secret); }
  .chip.chip-buff { border-color: rgba(52, 211, 153, 0.34); background: rgba(52, 211, 153, 0.08); color: #a7f3d0; }
  .chip.chip-buff b { color: var(--online); }

  /* Group divider */
  .group-title {
    margin-top: 18px; font-size: 11px; letter-spacing: 0.2em; text-transform: uppercase;
    color: var(--muted); font-weight: 700; display: flex; align-items: center; gap: 10px;
  }
  .group-title .group-count {
    font-family: var(--font-mono); color: var(--text-dim); font-size: 11px;
  }
  .group-title::after { content: ""; flex: 1; height: 1px; background: rgba(255, 255, 255, 0.08); }

  /* HipHub-style Item Cards (Large mode default card grammar, Compact mode overrides below) */
  .items {
    display: grid; grid-template-columns: repeat(auto-fill, minmax(156px, 1fr));
    gap: 12px; margin-top: 12px;
  }
  .secret-items { grid-template-columns: repeat(auto-fill, minmax(182px, 1fr)); gap: 14px; }
  .item {
    --rarity-color: #64748b;
    position: relative; overflow: hidden; text-align: center;
    border: 2px solid var(--rarity-color); border-radius: 12px;
    background: linear-gradient(180deg, #111824 0%, #0b1018 58%, #080b11 100%);
    padding: 16px 10px 12px;
    box-shadow: inset 0 0 26px color-mix(in srgb, var(--rarity-color) 16%, transparent), 0 10px 24px rgba(0, 0, 0, 0.4);
    transition: transform 0.24s var(--ease-out), box-shadow 0.24s, border-color 0.24s;
  }
  .item::after {
    content: ""; position: absolute; inset: 0; pointer-events: none;
    background: linear-gradient(115deg, transparent 35%, rgba(255, 255, 255, 0.14) 50%, transparent 65%);
    transform: translateX(-120%); transition: transform 0.6s var(--ease-out);
  }
  .item:hover {
    transform: translateY(-2px);
    box-shadow: inset 0 0 32px color-mix(in srgb, var(--rarity-color) 24%, transparent),
      0 14px 30px rgba(0, 0, 0, 0.5),
      0 0 20px color-mix(in srgb, var(--rarity-color) 38%, transparent);
  }
  .item:hover::after { transform: translateX(120%); }
  .item.r-rare { --rarity-color: var(--rare); }
  .item.r-epic { --rarity-color: var(--epic); }
  .item.r-legendary { --rarity-color: var(--legendary); }
  .item.r-mythic { --rarity-color: var(--mythic); }
  .item.r-secret { --rarity-color: var(--secret); }
  .item.r-divine {
    --rarity-color: var(--divine);
    background: linear-gradient(155deg, #1b2230 0%, #0d1420 50%, #0a1f24 100%);
    box-shadow: inset 0 0 34px rgba(255, 255, 255, 0.16), 0 10px 26px rgba(0, 0, 0, 0.46);
  }
  .item.r-divine .name {
    background: linear-gradient(90deg, #ffffff, #f0b849, #2ee6d6, #ffffff);
    background-size: 200% 100%;
    -webkit-background-clip: text; background-clip: text; color: transparent;
    animation: titleSheen 4.5s ease-in-out infinite;
  }
  .item.secret-highlight {
    animation: secretGlow 2.4s ease-in-out infinite;
  }
  .item.quiet { opacity: 0.82; }
  .item.quiet:hover { opacity: 1; }
  .item .count-badge {
    position: absolute; top: 8px; right: 10px; z-index: 2;
    font-family: var(--font-mono); font-size: 15px; font-weight: 700; color: #fff;
    text-shadow: 0 2px 8px rgba(0, 0, 0, 0.9);
  }
  .item .limited-badge {
    position: absolute; top: 8px; left: 8px; z-index: 2;
    font-size: 9px; font-weight: 700; letter-spacing: 0.12em; text-transform: uppercase;
    color: #090b10; background: linear-gradient(90deg, #fde68a, #f0b849);
    padding: 2px 7px; border-radius: 999px;
  }
  .item .icon-area {
    position: relative; width: 98px; height: 98px; margin: 12px auto 8px;
    border-radius: 14px; overflow: hidden;
    border: 1.5px solid color-mix(in srgb, var(--rarity-color) 52%, rgba(255, 255, 255, 0.12));
    background: radial-gradient(circle at 50% 35%,
      color-mix(in srgb, var(--rarity-color) 24%, #101827) 0%,
      #080c14 78%);
    box-shadow: inset 0 0 22px color-mix(in srgb, var(--rarity-color) 20%, transparent),
      0 8px 18px rgba(0, 0, 0, 0.52);
    display: flex; align-items: center; justify-content: center;
  }
  .secret-items .icon-area { width: 112px; height: 112px; }
  .item .icon-area img {
    position: absolute; inset: 0; margin: auto;
    width: 88%; height: 88%; object-fit: contain;
    image-rendering: pixelated;
    filter: drop-shadow(0 6px 12px rgba(0, 0, 0, 0.65));
    transition: transform 0.25s var(--ease-out);
  }
  .item .icon-area img.img-crop {
    width: 100%; height: 100%; object-fit: cover;
    transform: scale(1.18);
  }
  .item:hover .icon-area img { transform: scale(1.06); }
  .item:hover .icon-area img.img-crop { transform: scale(1.24); }
  .item .icon-area img.img-fill { width: 100%; height: 100%; object-fit: cover; }
  .item:hover .icon-area img.img-fill { transform: scale(1.06); }
  .item .placeholder {
    width: 100%; height: 100%;
    display: flex; align-items: center; justify-content: center;
    padding: 16%;
  }
  .item .placeholder svg {
    width: 100%; height: 100%;
    filter: drop-shadow(0 4px 10px color-mix(in srgb, var(--rarity-color) 45%, rgba(0, 0, 0, 0.7)));
  }
  .item .name {
    font-size: 14.5px; font-weight: 700; line-height: 1.25; word-break: break-word;
    color: var(--text); margin-top: 6px;
  }
  .item .item-meta {
    display: flex; align-items: center; justify-content: center; gap: 6px; margin-top: 4px;
  }
  .item .rarity {
    font-size: 10px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase;
    color: var(--rarity-color);
  }
  .item .gear-lvl {
    font-family: var(--font-mono); font-size: 10px; font-weight: 700;
    color: var(--gold); background: rgba(240, 184, 73, 0.12);
    padding: 1px 5px; border-radius: 4px;
  }

  /* Per-Account Cards */
  .accounts-grid { display: grid; grid-template-columns: 1fr; gap: 16px; }
  .account-head-btn {
    width: 100%; background: none; border: none; color: inherit; cursor: pointer;
    text-align: left; padding: 0; font: inherit;
  }
  .account-head-btn:focus-visible { outline: 2px solid var(--gold); outline-offset: 4px; border-radius: 8px; }
  .account-top {
    display: flex; justify-content: space-between; align-items: flex-start; gap: 12px; flex-wrap: wrap;
  }
  .account-title-row { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
  .account-name { font-family: var(--font-display); font-size: 21px; letter-spacing: 0.02em; }
  .account-sub { font-family: var(--font-mono); font-size: 12px; color: var(--muted); margin-top: 3px; }
  .collapse-chevron {
    display: inline-flex; align-items: center; justify-content: center;
    width: 28px; height: 28px; border-radius: 8px;
    border: 1px solid rgba(255, 255, 255, 0.1); color: var(--muted);
    transition: transform 0.2s var(--ease-out), border-color 0.2s;
  }
  .collapse-chevron.open { transform: rotate(180deg); color: var(--gold); border-color: rgba(240, 184, 73, 0.4); }
  .account-status-bar {
    display: flex; flex-wrap: wrap; align-items: center; gap: 8px; margin-top: 10px;
    padding: 10px 12px; border-radius: var(--radius-sm);
    background: rgba(255, 255, 255, 0.03); border: 1px solid rgba(255, 255, 255, 0.06);
  }
  .account-status-text { font-size: 13px; color: var(--text-dim); flex: 1; min-width: 180px; }

  /* Team Role Composition Strip */
  .team-strip {
    display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 10px; margin-top: 14px;
  }
  .team-slot {
    padding: 10px 12px; border-radius: var(--radius-sm);
    border: 1px solid rgba(255, 255, 255, 0.08);
    background: rgba(8, 12, 20, 0.72);
    display: flex; flex-direction: column; gap: 4px;
  }
  .team-slot-top { display: flex; justify-content: space-between; align-items: center; gap: 6px; }
  .role-tag {
    font-size: 10px; font-weight: 700; letter-spacing: 0.12em; text-transform: uppercase;
    padding: 2px 6px; border-radius: 4px;
    background: rgba(255, 255, 255, 0.07); color: var(--text-dim);
  }
  .role-tag.role-dps { color: #ff6b81; background: rgba(255, 77, 109, 0.14); }
  .role-tag.role-support { color: #38bdf8; background: rgba(56, 189, 248, 0.14); }
  .role-tag.role-healer { color: #34d399; background: rgba(52, 211, 153, 0.14); }
  .role-tag.role-tank { color: #f5b83d; background: rgba(245, 184, 61, 0.14); }
  .dupe-pill {
    font-family: var(--font-mono); font-size: 11px; font-weight: 700; color: var(--gold);
  }
  .hero-name { font-weight: 700; font-size: 14px; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .hero-stats {
    display: flex; align-items: center; gap: 8px; flex-wrap: wrap;
    font-family: var(--font-mono); font-size: 11.5px; color: var(--muted);
  }
  .hero-crest {
    font-size: 11px; color: var(--text-dim);
    white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
  }

  /* Currencies Row: Gems lead */
  .currencies { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 14px; }
  .currency {
    display: inline-flex; align-items: baseline; gap: 7px;
    background: rgba(255, 255, 255, 0.035); border: 1px solid rgba(255, 255, 255, 0.08);
    border-radius: 10px; padding: 7px 12px; font-size: 12.5px;
  }
  .currency b { font-family: var(--font-mono); font-size: 14.5px; font-weight: 700; color: var(--text); }
  .currency span { color: var(--muted); text-transform: capitalize; }
  .currency.currency-gems {
    background: linear-gradient(135deg, rgba(240, 184, 73, 0.16), rgba(240, 184, 73, 0.05));
    border-color: rgba(240, 184, 73, 0.45);
  }
  .currency.currency-gems b { color: var(--gold); font-size: 15.5px; }

  .no-items { color: var(--muted); font-size: 13.5px; margin-top: 12px; }

  /* Empty / Auth Gate States */
  .empty-state {
    text-align: center; padding: 54px 24px;
    border: 1px dashed rgba(255, 255, 255, 0.16);
    border-radius: var(--radius-lg); background: var(--panel);
    backdrop-filter: blur(12px);
  }
  .empty-state h2 { font-family: var(--font-display); font-size: 24px; margin-bottom: 10px; }
  .empty-state p { color: var(--muted); max-width: 520px; margin: 0 auto; font-size: 14.5px; }
  .empty-state code {
    display: inline-block; margin-top: 16px; padding: 10px 16px; border-radius: 10px;
    background: rgba(0, 0, 0, 0.45); border: 1px solid rgba(255, 255, 255, 0.1);
    font-family: var(--font-mono); font-size: 13px; color: var(--gold);
  }

  /* Token Modal */
  .modal-backdrop {
    position: fixed; inset: 0; z-index: 90;
    background: rgba(3, 5, 10, 0.78); backdrop-filter: blur(8px);
    display: flex; align-items: center; justify-content: center; padding: 20px;
  }
  .modal-backdrop[hidden] { display: none; }
  .modal-card {
    width: 100%; max-width: 440px; padding: 24px;
    border-radius: var(--radius-lg); border: 1px solid var(--panel-border-hi);
    background: #0d131f; box-shadow: 0 28px 64px rgba(0, 0, 0, 0.7);
  }
  .modal-card h2 { font-family: var(--font-display); font-size: 20px; margin-bottom: 6px; }
  .modal-card p { font-size: 13.5px; color: var(--muted); margin-bottom: 16px; }
  .modal-card label { display: block; font-size: 12px; font-weight: 700; letter-spacing: 0.1em; text-transform: uppercase; color: var(--text-dim); margin-bottom: 6px; }
  .modal-card input {
    width: 100%; min-height: 46px; border-radius: var(--radius-sm);
    border: 1px solid rgba(255, 255, 255, 0.16); background: #070a10;
    color: var(--text); padding: 0 14px; font-family: var(--font-mono); font-size: 14px;
  }
  .modal-card input:focus { outline: none; border-color: var(--gold); box-shadow: 0 0 0 3px rgba(240, 184, 73, 0.18); }
  .modal-error { color: var(--danger); font-size: 13px; margin-top: 8px; min-height: 18px; }
  .modal-actions { display: flex; justify-content: flex-end; gap: 10px; margin-top: 16px; }

  .btn-live-on {
    border-color: rgba(52, 211, 153, 0.6);
    background: linear-gradient(135deg, rgba(52, 211, 153, 0.2), rgba(16, 185, 129, 0.08));
    color: #a7f3d0;
    box-shadow: 0 0 18px rgba(52, 211, 153, 0.2);
  }
  .btn-live-on .live-dot {
    width: 8px; height: 8px; border-radius: 50%; background: var(--online);
    box-shadow: 0 0 10px var(--online); animation: blink 1.6s ease-in-out infinite;
  }
  .btn .live-dot {
    width: 8px; height: 8px; border-radius: 50%; background: var(--muted); flex: none;
  }
  .toast-stack {
    position: fixed; right: 18px; bottom: 18px; z-index: 95;
    display: flex; flex-direction: column; gap: 10px; max-width: 360px; pointer-events: none;
  }
  .toast {
    pointer-events: auto; padding: 13px 16px; border-radius: 12px;
    border: 1px solid rgba(46, 230, 214, 0.55);
    background: rgba(9, 15, 24, 0.96); backdrop-filter: blur(12px);
    box-shadow: 0 16px 40px rgba(0, 0, 0, 0.65), 0 0 24px rgba(46, 230, 214, 0.22);
    animation: dropEntrance 0.35s var(--ease-out) both;
  }
  .toast.toast-boss {
    border-color: rgba(255, 77, 109, 0.72);
    box-shadow: 0 16px 40px rgba(0, 0, 0, 0.65), 0 0 24px rgba(255, 77, 109, 0.28);
  }
  .toast-kicker { font-size: 10px; font-weight: 700; letter-spacing: 0.18em; text-transform: uppercase; color: var(--secret); }
  .toast.toast-boss .toast-kicker { color: var(--danger); }
  .toast-msg { font-size: 13.5px; color: var(--text); margin-top: 3px; font-weight: 600; }

  footer {
    text-align: center; color: #64748b; font-size: 12.5px;
    padding: 0 20px 36px; max-width: 1320px; margin: 0 auto;
  }

  /* Compact density mode (default) */
  body.compact .panel { padding: 16px 18px; border-radius: 14px; }
  body.compact .items,
  body.compact .secret-items {
    grid-template-columns: repeat(auto-fill, minmax(205px, 1fr)); gap: 8px;
  }
  body.compact .item {
    display: flex; align-items: center; gap: 10px; text-align: left;
    padding: 8px 10px; border-width: 1.5px; border-radius: 10px;
  }
  body.compact .item .icon-area { height: 42px; width: 42px; border-radius: 9px; flex: none; margin: 0; order: 1; }
  body.compact .item .placeholder { padding: 14%; }
  body.compact .item .name { flex: 1; font-size: 13.5px; margin: 0; text-align: left; order: 2; }
  body.compact .item .item-meta { display: none; }
  body.compact .item .count-badge { position: static; order: 3; font-size: 14px; flex: none; }
  body.compact .item .limited-badge { position: static; order: 0; flex: none; }
  body.compact .group-title { margin-top: 14px; }

  /* Responsive breakpoints */
  @media (max-width: 1024px) {
    .kpi-strip { grid-template-columns: repeat(2, minmax(0, 1fr)); }
    .bot-row { grid-template-columns: 1fr; gap: 8px; }
    .bot-metrics { justify-content: flex-start; }
    .team-strip { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  }
  @media (max-width: 640px) {
    .wrap { padding: 0 14px; }
    .site-header { padding: 20px 0 14px; }
    .kpi-strip { grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 8px; }
    .kpi { padding: 12px; }
    .toolbar { gap: 8px; }
    .team-strip { grid-template-columns: 1fr; }
    .items, .secret-items { grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px; }
    body.compact .items, body.compact .secret-items { grid-template-columns: 1fr; }
  }
  @media (max-width: 360px) {
    .kpi-strip { grid-template-columns: 1fr; }
    .items, .secret-items { grid-template-columns: 1fr; }
  }

  /* Keyframes */
  @keyframes riseIn {
    from { opacity: 0; transform: translateY(14px); }
    to { opacity: 1; transform: translateY(0); }
  }
  @keyframes titleSheen {
    0%, 100% { background-position: 0% 0; }
    50% { background-position: 100% 0; }
  }
  @keyframes pulseDot {
    0%, 100% { opacity: 1; transform: scale(1); }
    50% { opacity: 0.55; transform: scale(0.85); }
  }
  @keyframes blink {
    0%, 100% { opacity: 1; box-shadow: 0 0 0 0 rgba(52, 211, 153, 0.5); }
    50% { opacity: 0.55; box-shadow: 0 0 0 6px rgba(52, 211, 153, 0); }
  }
  @keyframes bossPulse {
    0%, 100% { box-shadow: 0 0 12px rgba(255, 77, 109, 0.3); }
    50% { box-shadow: 0 0 24px rgba(255, 77, 109, 0.65); }
  }
  @keyframes dropEntrance {
    from { opacity: 0; transform: translateY(-8px) scale(0.99); }
    to { opacity: 1; transform: translateY(0) scale(1); }
  }
  @keyframes sweepLight {
    0% { transform: translateX(-100%); }
    45%, 100% { transform: translateX(130%); }
  }
  @keyframes secretGlow {
    0%, 100% { box-shadow: inset 0 0 28px rgba(46, 230, 214, 0.2), 0 0 16px rgba(46, 230, 214, 0.25); }
    50% { box-shadow: inset 0 0 40px rgba(46, 230, 214, 0.34), 0 0 28px rgba(46, 230, 214, 0.55); }
  }
  @keyframes freshPulse {
    0% { box-shadow: 0 0 0 0 rgba(240, 184, 73, 0.5), 0 20px 48px rgba(0, 0, 0, 0.44); border-color: var(--gold); }
    100% { box-shadow: 0 0 0 18px rgba(240, 184, 73, 0), 0 20px 48px rgba(0, 0, 0, 0.44); }
  }
  @keyframes spin { from { transform: rotate(0deg); } to { transform: rotate(360deg); } }

  @media (prefers-reduced-motion: reduce) {
    *, *::before, *::after {
      animation-duration: 0.01ms !important;
      animation-iteration-count: 1 !important;
      transition-duration: 0.01ms !important;
      scroll-behavior: auto !important;
    }
    #bg-canvas { display: none; }
  }
  .account-delete { margin: 10px 0 0; background: none; cursor: pointer; font: inherit; font-size: 12px; color: #ff8a8a; border: 1px solid rgba(255,138,138,0.35); border-radius: 999px; padding: 4px 10px; }
  .account-delete:disabled { opacity: 0.5; cursor: wait; }
</style>
</head>
<body class="compact">
<a class="skip-link" href="#main">Skip to main content</a>
<div class="backdrop" aria-hidden="true"></div>
<div class="backdrop-grid" aria-hidden="true"></div>
<canvas id="bg-canvas" aria-hidden="true"></canvas>

<div class="wrap">
  <header class="site-header">
    <div class="header-top">
      <div class="brand-block">
        <div class="eyebrow"><span class="eyebrow-dot"></span>Anime Pixel Legends: Live Telemetry</div>
        <h1>Barely Stock</h1>
        <p class="header-sub">Active bot phases, Secret and Divine stacks, notable pets, and best gear across your accounts.</p>
      </div>
    </div>

    <div class="kpi-strip" aria-label="Fleet summary">
      <div class="kpi">
        <div class="kpi-label">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a8 8 0 0 0 0-6M4.6 9a8 8 0 0 0 0 6M15 4.6a8 8 0 0 0-6 0M9 19.4a8 8 0 0 0 6 0"/></svg>
          Online Bots
        </div>
        <div class="kpi-value" id="stat-online">0 / 0</div>
        <div class="kpi-sub" id="stat-online-sub">Waiting for snapshots</div>
      </div>
      <div class="kpi kpi-secret">
        <div class="kpi-label">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg>
          Secret &amp; Divine
        </div>
        <div class="kpi-value" id="stat-secret">0</div>
        <div class="kpi-sub">Bag stacks across accounts</div>
      </div>
      <div class="kpi kpi-gems">
        <div class="kpi-label">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M6 3h12l4 6-10 13L2 9z"/></svg>
          Combined Gems
        </div>
        <div class="kpi-value" id="stat-gems">0</div>
        <div class="kpi-sub" id="stat-pulls-sub">0 session pulls</div>
      </div>
      <div class="kpi">
        <div class="kpi-label">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/></svg>
          Last Sync
        </div>
        <div class="kpi-value" id="stat-sync">Never</div>
        <div class="kpi-sub">Manual refresh only</div>
      </div>
    </div>

    <div class="toolbar" role="region" aria-label="Dashboard controls">
      <div class="search-wrap">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/></svg>
        <input id="search" type="search" aria-label="Search accounts, heroes, pets, gear, or phase" placeholder="Search Soul King, Cursed Queen, Raid, account..." autocomplete="off">
      </div>
      <button class="btn btn-primary" id="refresh-btn" type="button">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" aria-hidden="true"><polyline points="23 4 23 10 17 10"/><polyline points="1 20 1 14 7 14"/><path d="M3.51 9a9 9 0 0 1 14.85-3.36L23 10M1 14l4.64 4.36A9 9 0 0 0 20.49 15"/></svg>
        <span>Refresh</span>
      </button>
      <button class="btn" id="live-btn" type="button" aria-pressed="false" title="Toggle 15s auto-sync and Secret Boss / Drop alerts">
        <span class="live-dot" aria-hidden="true"></span>
        <span id="live-label">Live Watch: Off</span>
      </button>
      <div class="segmented" role="group" aria-label="Card density">
        <button class="btn active" id="layout-compact" type="button" aria-pressed="true">Compact</button>
        <button class="btn" id="layout-large" type="button" aria-pressed="false">Large</button>
      </div>
      <button class="btn btn-icon" id="token-btn" type="button" aria-label="Set monitor token" title="Set monitor token">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M21 2l-2 2m-7.61 7.61a5.5 5.5 0 1 1-7.778 7.778 5.5 5.5 0 0 1 7.777-7.777zm0 0L15.5 7.5m0 0l3 3L22 7l-3-3m-3.5 3.5L19 4"/></svg>
      </button>
      <button class="btn btn-icon" id="motion-btn" type="button" aria-label="Pause ambient motion" aria-pressed="false" title="Pause ambient motion">
        <svg id="motion-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><rect x="6" y="4" width="4" height="16"/><rect x="14" y="4" width="4" height="16"/></svg>
      </button>
    </div>
  </header>

  <main id="main" tabindex="-1"></main>
</div>

<footer>Manual refresh by default. Enable Live Watch for 15s auto-sync plus Secret Drop and Secret Boss alerts. Online: synced within 2.5m, Idle within 10m.</footer>
<div class="toast-stack" id="toast-stack" aria-live="polite"></div>

<div class="modal-backdrop" id="token-modal" hidden role="dialog" aria-modal="true" aria-labelledby="token-modal-title">
  <div class="modal-card">
    <h2 id="token-modal-title">Connect Monitor Token</h2>
    <p>Enter your private x-stock-token to pull snapshots from Cloudflare D1. Saved only in this browser.</p>
    <form id="token-form">
      <label for="token-input">Monitor Token</label>
      <input id="token-input" type="password" autocomplete="off" placeholder="Paste your x-stock-token">
      <div class="modal-error" id="token-error" role="alert"></div>
      <div class="modal-actions">
        <button class="btn" id="token-cancel" type="button">Cancel</button>
        <button class="btn btn-primary" type="submit">Save &amp; Sync</button>
      </div>
    </form>
  </div>
</div>

<script>
  const ONLINE_MS = 150000;
  const STALE_MS = 300000;
  const IDLE_MS = 600000;
  const RARITY_ORDER = ["Divine", "Secret", "Mythic", "Legendary", "Epic", "Rare", "Common"];
  const CATEGORY_ORDER = ["Heroes", "Pets", "Gear", "Items", "Currencies", "Other"];
  const CURRENCY_ORDER = [
    "gems", "paidgems", "ore", "cresttokens", "mythictokens",
    "peteggs", "beasteggs", "revivetokens", "elemkeys"
  ];
  const CURRENCY_LABELS = {
    gems: "Gems",
    paidgems: "Paid Gems",
    ore: "Ore",
    cresttokens: "Crest Tokens",
    mythictokens: "Mythic Tokens",
    peteggs: "Pet Eggs",
    beasteggs: "Beast Eggs",
    revivetokens: "Revive Tokens",
    elemkeys: "Elem Keys"
  };
  const NOTABLE_PETS = new Set(["cursed queen", "ten-tails", "wish dragon"]);
  const HIDDEN_CATEGORIES = new Set(["ingredients", "scrolls"]);
  const JUNK_GEAR_NAMES = new Set([
    "hp", "atk", "def", "l", "r", "s", "t", "sp", "spd", "en",
    "crit", "critdmg", "heal", "dr", "ls", "dmg", "dodge", "level", "rarity"
  ]);

  function visibleItems(account) {
    return (account.items || []).filter((i) => {
      const cat = String(i.category || "").toLowerCase();
      const rarity = String(i.rarity || "").toLowerCase();
      const nameLow = String(i.name || "").trim().toLowerCase();
      const count = Number(i.count);
      if (!Number.isFinite(count) || count <= 0 || !Number.isInteger(count)) return false;
      if (i.raw && i.raw.source === "owned") return false;
      if (cat === "gear" && (JUNK_GEAR_NAMES.has(nameLow) || /^[gp]\d+$/i.test(nameLow))) return false;
      return true;
    });
  }

  let accounts = [];
  let lastReceivedByAccount = {};
  let prevSecretCounts = {};
  let prevPhaseByAccount = {};
  let newlyDroppedNames = new Set();
  let liveWatch = localStorage.getItem("stockLiveWatch") === "1";
  let liveTimer = null;

  function playAlertTone(kind) {
    try {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return;
      const ctx = new AC();
      const notes = kind === "boss" ? [523.25, 659.25, 783.99] : [587.33, 880, 1174.66];
      notes.forEach((freq, idx) => {
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = "triangle";
        osc.frequency.value = freq;
        gain.gain.setValueAtTime(0.08, ctx.currentTime + idx * 0.11);
        gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + idx * 0.11 + 0.28);
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(ctx.currentTime + idx * 0.11);
        osc.stop(ctx.currentTime + idx * 0.11 + 0.3);
      });
    } catch {}
  }

  function triggerAlert(kind, title, message) {
    const stack = document.getElementById("toast-stack");
    if (stack) {
      const el = document.createElement("div");
      el.className = "toast" + (kind === "boss" ? " toast-boss" : "");
      el.innerHTML = '<div class="toast-kicker">' + escapeHtml(title) +
        '</div><div class="toast-msg">' + escapeHtml(message) + "</div>";
      stack.appendChild(el);
      setTimeout(() => el.remove(), 9000);
    }
    playAlertTone(kind);
    if ("Notification" in window && Notification.permission === "granted") {
      try { new Notification("Barely Stock: " + title, { body: message }); } catch {}
    }
  }
  let query = "";
  let layout = localStorage.getItem("stockLayout") === "large" ? "large" : "compact";
  let collapsed = new Set(JSON.parse(localStorage.getItem("stockCollapsed") || "[]"));
  let authFailed = false;

  const fmt = (n) => new Intl.NumberFormat("en-US").format(Number(n) || 0);

  function escapeHtml(s) {
    return String(s == null ? "" : s).replace(/[&<>"']/g, (c) => ({
      "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"
    }[c]));
  }

  function relativeTime(ts) {
    if (!ts) return "Never";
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

  function formatDuration(totalSec) {
    const s = Math.max(0, Math.floor(Number(totalSec) || 0));
    if (s <= 0) return "Expired";
    const h = Math.floor(s / 3600);
    const m = Math.floor((s % 3600) / 60);
    const sec = s % 60;
    if (h > 0) return h + "h " + m + "m";
    if (m > 0) return m + "m " + sec + "s";
    return sec + "s";
  }

  function presence(receivedAt) {
    const age = Date.now() - (receivedAt || 0);
    if (age <= ONLINE_MS) return { key: "live", label: "Online", stale: false };
    if (age <= IDLE_MS) return { key: "idle", label: "Idle", stale: age > STALE_MS };
    return { key: "offline", label: "Offline", stale: true };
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

  // Fallback icons saved locally, mapped by item name.
  // Exact in-game icons arrive in the payload icon field as local
  // /icons/cache/<assetId>.png paths and win over this map for pets.
  const GEAR_CANNON_ICON = "data:image/png;base64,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";
  const GEAR_SCYTHE_ICON = "data:image/png;base64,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";
  const GEAR_SCEPTER_ICON = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAF8AAABcCAYAAAAI2GlbAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAD3CSURBVHhexZ0HeJvV9biP5aW9h21ZtmzLsmR5ySvecWIndpzE2XvvxZ6BQAh7pLQUCHvvTaGllFJWoUBC2aO0/KB0F0qB0tJBad//c7/P8lAGFGj/fZ73kWVn8d6rc88999yv0uU9hHbvZtp9G0dQ7/dBm2/ftHo3fSFaPBs1mt0bNJpc6zUa3Ws1mjxrNJo1VtHiXU2Ld+UwzZ4VY2hyL9dodC0bQ7173yRdS8ZQ51i8N86Fw9Q7FPOpc+rUOuaNocY+l4R9zhhizhmEnX0EnB3YbXU4jVH8EsIjBUiXfz3t/tW0+1eOQr3fm7bAvmn1r/pMRkv7THmepTR6Fw+xkEb3Aho984aYPUyDe9YBSf26eu++SXpmjaHONXMs7sE0pg1T65pKrWca1e6pGpX2vmESzikknH3EnBMIO9vwexqxuuvIdtZSkJnknpmX8eFhu5FO31pdeGD5Z9KWt29a/cs+kxbf0rH4F9PsXUSzb8EwTZ6FOr5FJN1zaPTNp8EzlQZvG43eWhp9cRr95dQHymn0lzHOG6LDHWC820GX20Ozp5yku5mkaxJ1ngEavH0aSe9Ukp7pezFapvr1ta4pe+PuG0ONa/IwVa7JJFw9VLl7tVclW6G+TrgmUOFsI+RKYnIUY/NG8ebU0iTtPNxwER8MPoh0uLfQ7h8agDTaAjqt/hWfwd6yNQJLNMnpKLlN/gU0+efQFJhFo39QxzebRt9cmv2LqXXMobVgOfWeduImYXxYGKgWvn50Dfdds5h/vr0L/nAR7F4Lz8+Gl9Zy2pIICbuRSmcz1e4p1Pm6SHrG6xKdM6h1TddIzeTUe52p1DgH0ugfQ5VrBDWz4/ZeKh09GgnnJGJONQApJlDh6CbsaSLD6sJvK6RTkrx/1Iuw/ic8PeVWpN15CO0+FXr+F/IXauji5w3Jn0Gjf9oQM7XvqQFI+vqo9Sep8zuYFheevG6Ad55Zyqdvb4ZfHg4/P5QfneXl5HZha1J47FTh+RsaWNvnIuEJUmptpDbQQnNw4pD8WfoAOGcMh5Wx8qd/LvlKeopKxySNuH2iNgBj5fdo8kv94zC78/Bn+pgqjXy06Tn+svDHPDPzW0r+Qf+TmT86xKhwojN3CDXjh/DP1MXnVXDmCZP4+oklPHxZK7dtd3PnTjsPXZzPy5dWs+fkEp4+OsT71zXx76fjvPtDDx/uqeHvr29mWV8ZRdYA+dlFlJqSenz+iuWnxKfkj0b7NKgQ5Oqk3NuEKSefwuwymqWaZxZ/h/cX7+bNvvuQNuemLy0/PZ5/fvmjB0EXr8JP0juFZLCCE4+s45xtTh64sJLrjrZz+dFOHjmviWfPauflk1t54ZRG3rullz8+Xs9vHg/x6Us1/P35SZy1wU5vXCjNzaXalaTaOYkax0xqHIMaqUEYlu6YplHtmJJG3xjGzvbeUYyVr9OtxfxSewNeYzleKSUmNbRLA9c37OTXq3+oy2/zrtlL6Fi5yz+DtMU0fVH1LtIXUu98jX2LH6Qx0K+FnzrPHKo8XdSX+ljQ6+D8w8s4enoW/UXCxsYStrdXcOWSJPecUMkrt7bwxr2VPH6pkZ/dFuajh5P884cxeHYeR0wMUJnhoNbeScI+gyrnYBrTNBKOqTpaljLCaOnpM/7zye+g1N5EnrkSd1YEf3aMIqlkin8Ky8rmIy2uDUPp4N7SP6/8Zu+SMexT/pD4lPz69AEYmvVavPcsI+GYTsRewbhiH2etb2VTu5cZ7ny2hMextbSKgwM5rAkKp04SzlksnLZAuGCF8OMLffCYB/YkuOOICLPDHpK2Riptg9qfOZYh6UOMThe1lNE+SWNsiNGFx6w9w6SLj9kmELONJ+poJ+IchyOzXJMfyk7QGx5gqreXbmOzkr9uSP4+YvYQKZnN/v2QLj8VakZlNkryaPF1/qEBUHm8yuc9S6n3rKbes5Y65xpqXfNJuDup9ZQzu6qcBaEA32yczsvLT+L3W47lqQndXOUwcWKuMN0izI4KmxqFC5YKv/lWgH89VcG7d4xnfY3QaIsdUH7cqZiiydWFK/Ep+Xo2k2KsYJ10+VH7eKL2TqKOVsrcTbgtcfIM5TRJgmc23cV7Bz/My4tuQlrcqZCzt/QvKj812zX5SnzefA01EEp0nW8x9b6FQ9mNynIGqQ/MpC4wl6R3AUn3PC3Pr8ubRmOgg9ocP7NN+ewZPBi+fjd87Ur+OLiE56OtXGAM0CXC1GIfx3YHOLhR2HNRFv/4UZybDxJm5gn1jggxlQq6e4i7J1DtGk+1yse1UDJFE6/Jt/WOkq+LT8lPFzxafjrlti7KbR2U25sJOxpwmCvwZ5bTIJWcmL+CPZMu54/rH0K0bft+4nZKbpNvSRqLxjAsOw0lviGwgIb8+dQHFlAfWEKtcykJ6zJtprf4e6m2VRI2FlLhKyUaKCSQ7SRmqtTy87rCQSqdnTRnl7POUsbvZ26EbefDEWfx8/Fz+GGkibOsfnpzcphebue8hSFO7BJevEjgxXYuX2dncr5QaQ0RstYSdEUJOUIUGtzELKVUOloot3RqwtRao4RXWSdrVNuGZr29W4vfOrp0fWbvH02+vU2TX2yv12a+Kiv4MmKEJcpBpSvY1XHSf0d+aqeaCjG1vtlUemZQ451Fc3AG1ZZ6kvYSGj1mjlk4kR1rZ3LeEYs5c8MUzlrbw6H9VUQMQqWnlHJzOcnMMMuywvwo3snHrdP5bcNUfljayFWBIg6xZJIUYWVTDt/elmTnNOHliz38+6kBjuoRZlYIsxrDLO1rYfGUBo5ZNZmzNk9nWUc5HSEPbUVhorkhKi1J6t0DVFkU/UOzf0S+iuGpmb1P2aOIWNuJWFuJ2JoosdVTYKvFaUlgNlXgyI5RLJVEpAxp8g7J38dOVIWN4bjtW0SDXyddvr5pGkVqcR2a+WrW1wVmUuFppcRiYdvSMGdvMrF9tfCXV46Cv9zNM99YzMunzeeFHV3wo7kcPyjMrhOmxPOpNPsYLx4uNBbxQrCenwTruduWzzoRpuUK6+LC1xfkcNVGN3dvjXDDocVcd3iEZUnhxPlZfPeCZvbcPMCrty3it9/fwl+eO4ZnburnplMLuOiIEG0BocbspdI4nmrrPKrt0/VFN7WBUgNgVfJ19pbfMYZSWzulNiV/nJbtFNsb9QGwVWE3xfDmxMjPjiOqavhl5afn7WOzmoUk3Au17XZvdT3HLqvm1Xsn8auHqnn36Wr42Qx+ecs0rp1r59uzzDyzxQw/iPHxDxM8cVGMu8+axNrJCTpNZtaIhW/k5HORWDknJ5MjKzO54YgqHjs1wg3rszm+VzhtTh6r6g30h4Sdq3J45Y4m/vjEOH7/QCXv3tXEM+eX8dglMf7w9CD8ejZ/e2WQO3c2sXV+O5XGeq0SWWHvp8I+eTizqbRN3Ev+2NmuS9dnfDsl1pYRbM0aRbZ68q11+Mw1uHJjeMwJJX8dzd5le4UOLXyk5GoZyUJNpLZQDr0fZj/yFWpxLXev0FKuI+ZU8Ma35/PKLR28fksFr96QC7vbeOyYIt48p5Of7SiAZ2fzwV0V/P2RBnh2PB891MuN22ro9AtxEcbnWhnMzGQgQzhqkvDctW28c0cb9x+Tx/ET/Ex0CUvr7WydZeXJK+P84ZEq3r3fyz8eKYTH6/i/60u544xidt89Gd5dB79bAh8cwR3f6CNuLSDh7ifinKhRMZRSxq0ThuWnhJfZVXjpHEKXPiK/TaPYpmjRCFsaKTM3UmpqoDgnqSFNng1fWn69ZwH1nnnDjB6Eeu9S6go2E7U3s6HHy+07EnxzbR6nzM9m+wLhkQsa+fZx7fzlnkP5yz2T4alBnj2viJd2FfPJw0188sMO3r5nAsfOyaE6KJS5jUwscTCvSrjk6DyevibB905yccE8Axsb7GxqDXPTCf386PIBXr+9mT2X2HnzRjefPFINz0zkZ9dVctdJER7eNYEbTgxy5VYrD11axi1ntVChQo+3j7BrvEbE0UnM3jksPjXjlfhSW0p8J6WWtjGELS0UWVoIWXWKrM2ETU3EspuozGoiktlAWVYD0ujaqNfT97Vgpksekq/LHkHV21MDkPSOoA2EdzFJ9wqq7RMY53Zx+uoBOkMOavN9FBWUMjh9LgNtddx+/hZ+dOMcHrmgngdPjnPtWhu7L2rhpRua+Xh3L49fUcnKPjeBTGFGs4N7zp/Dzx9cwE0nuDljfhabxwmHTzRx/85+/vDISt57aD5vXDuJ2w/1cvuRXu7bUcqDZ1Vx1ToH5w4Il850sr5AWF0k7Fqex7lrGoibI4QtfQRdvQTdXZQ5G4naG4nZ28fIV+JLLB2UDpMm39xGyNxK0DJOI2QeR1nuOKoN46jJGEcks4lwZuNXJX/R0ADMI+mbTa1/po5vtpa317uX0J4/l0ZbJRPCjdQEO/B7eglE17Fu2/cJ16ykNtlNT5OVLdMMfO+UBNsmCN9cU8g317l5+GtuXri+hguPa2LFQB6X7JjIp2+ey4s3j+fYAWFRnbCmXbhtR4w/P7GE165Nsuf8Kr57TC0n92Rw+Vo3p88QTukXjmgUnj61l8cPG8/17Xlc3OzjoCoDfcU2IrlVFJn6KHJMJuzootRVT5mzTtupRu0TiNp6KLd2a/I16eau/covNrVq0lOU5DZTkalTnN1EKHtIvnZylBa3RzM6pIwJLwp1ypSS751NjW86NXn9xPP7iObPIBaYR41vCfWOGbQaW6g2tlJRvplg4mhO3vUq33sBxs3fjTm0jXGxTrYvifPCdfV0WITVjcLmcRlcucLJlWudbFtWwKuPn8AHr57AP149lN2XVrGiVmgvFE5e4+a9x7p5775Kvne0kVvWuDm5x8F0r/Ds5VVculy4YlB4+DAv/Oxu/nDDCfx+SwHvHFLIuopMqhxeSszNlJj6qTRPpNLSQdjVTJG7kVJHG+XWiZRb+omYJxGxjNekR0zdRExdRMwdRMxtGmWmFsKmcRSbxmmvIWMzIVMjhaZGCsyN5Fsa8dka8ZnrkXr3+i8nf3gAdPl13iH5eVMoz59DRd4ikvmLafHNod0+mTrbVBKVx+CNb+N7L8EjP4fWhe9gD+1iXHk3uw6fzGvfXkCFQVjZLKyqzuSSuUHOmWHm4FlZ8NHFfPLW4Xz68lp+cEaYZZVCSYZw4bFePtnTyVvXerlxhXD5PD+Ht4UY7xBevrGNazcIdy0W3jg1BB/8AO4/nb8fZub9Q+wc05xPzFRMWE0M2wAJky4/5G4h6Gmh1NGhzfhyy+RR8nXZUdNYlPzUbNcGIVeXHzQ24Lck8diSeO31+5efLjkdtfVXNLh0Rp+vJtVmyjeDhGc2le7lJDzLSPpmUu/up9baR9TSSyw0i7zSdXSufYkZx/6Twsr7KPIfRoM/m6duPIjBpgCVDmFWtZ31jSbOnR5gR79w1zcb4a9nwZ+O5c17J3DBUjMnDwjf3CTsub6S39/TyHe2ZnHBAuH4HiszyyM0WLK4+KAoP791Ap/c28krW82wqwtOrOQXC4U3NxezpcxLTPKIGFqJmPuIWCZQ7Ggn4Gklz92qpZExS5cecqzjKbF0aZ+SqKmGmLGGuLGZuLGNCmMbJeYW8mzj8FmbtdlelKuymwaKcpMUGpMETbUUmusoyKlFVCFLK2x9KfmjDrVd6mfz9AMLby813kYS7mIqbC5KjVaC2Q58WQU47F1kh7YxaemzeKwnEDT0U54rTKqwEbaVEPPXUeWy02QRNtdmctxE4f7L6+HPx8Avl/DyTY2cM8fBRcsKeGJXOS9fH9UOWS5faeKkASvLkwGa3TEqjEV0h0zMjQmLI8Jco/D7Exr4+cYSdiWEMxuyaM8QSkSImdWhh59Sbx7FvgIK/GUUemops7cRtXYPZTl6Hh+21lNmrSRiqSRqbh4OOyrTKbCOI98yWn6Souw6Qjk1FOXWUmzSvxa9krhon3I/D0py0jmdetcgDY7ZJM1zSObOpjI7yYLOGN+5Zh0vPHwcLz6ymZ88sYwnv72GlliQiK+KImc15Z5OgtJCpbVfO8GKu3u0Ba/I1UPIXkOVw8/aOj/zwsLWRQK/WQ5vz+CNO5o4dbqTC5eU8dCZZfx4V5S7twY5qstAjyuLpLGAmKWBhGci1b5O4vYmrYRQYwzTYTPR686kxZ5La8DEqYdM4sXHzuDlx3fw8hNb2f3oZm67bhHz+qMU2l1EAt0U2icRNHdq4aPM3YA3J0Keo5qArYZCVyvu3CRWiZOf20ipcRz5Uq2Fm5ClCY/E9I1Wbq2GV6LaAEi9Z+WXkq9aLtRpUEfhPDryplOV20iJBElacljeLbz9o5Xwzsnwp+3wwTr+9dIyusNCJFuIilCTJTQ7M+gsKKGjoJmkt5X6wgnUFU3En1VJrSvCqqoiBvOEQweFT9+aD2/08fy1EU6eYeWCFeXsuaCel66s585tFWzpsDPeHaQqN0aZOU7EXUs8P0mpM0HEXEMkt5hKj5ESq5CfI1R4hcvPaYU/ngPv7YTf7IBPdvLSfTNYP9VAvgjlDgsVnkrKva0U25rx54Qpc1URNtcSNTZTItXU53ZQJDHKpYGS7CZi1g5KpZaIVNGc3UJUqijMTODLjOOUCBFLI1LvX6Gng19AvjpxUtS6Z1PrVkd15SQswpQq4fEbpvHJz46Hd88CbuT2VZl8s0n49PpmPrxzPL/9Vhfvfa+HJuPQRz5bqBKhWISQCBUmoSrHQ1O2h4215RzebmFdt/DOU5P49IV2XrmxhJ3LLZy7MsDD51Ww+6okN++oY3NvHh15+VTbCqmwm4gFhCK3EDILsQwhpv5sg3D8QuGdJ+bz64cm8P7jrfztux3c3iM8vzLKGzua4U+Xwv8dyU3bfSSGJkmJyUMsv4N8cyn5kk+dVDJBalkoDayQZmZLkh5pwSVxjFJGnVQxRft5PbOkhRKpxJxdQZ5nHCVShVQHln5p+aXGAaKWegZrgpywPMh3rmjiw9fX8PErm/jhrnq+f0Ixl/QJDy0TuGcyr5/r5KUL7Ty9M5t/PNHFHx5RtZcmfn9Hkr8+OJ13H1rD+ZtjnL2kkVMGa1lXY2RxTNjYLVy11ceey/Lh+UGevKSFHXOE7TOEC9Zlc+I8I1MqhMUt+azvi3PmphZuOns87zy/nt89OYMPH57Knx7o5Z0Hunj3wVaeusjOUxdm8pcHwvBgE1zUw1U1wsVdwhsXjocXDuIvj87g4+928chZjSyZ0IErI0w4O0yJ+Liq+wx+uv57vL3lO/zmoPv51Yr72WpfRkzq8UiYKzpO52fL7uIPR/2AX576GHPK5+KUUoozVf9OPRIPLKLGq4ePz8vori416+sLFlHji3L68nw+enYVFx5fyNwu4etH2fjw2TXwwRnwiyPhpWX87dEZXLcpi8uWC5csEl7fNY6fXlTNq+dX8LMLa/jJRVX85IYqeHsNHz09k3cfmcmt2/I5tFuYG8vWZq7azf7y7jZ+elsbZy8QTu8Trliex4ywcPh04cHLO3n9uzP5x/Nr+cdTq/n1HTN44+peXru0gecvLOW5C/N47oIirlgjXLZCeHVXAJ6fBj9dBe8eD78+jhe/NY8tLcLxHcLBcWHHFGF+eyOFWeUkpYQrJm3nvcOfZlfseBIS1T4FTw/eyjvrnmSlfRpX9p/Oh2sf44bgUUyQGOMy49y09hKOr9vCREly5/SLkLLAXKp9X0b+TGr8s6n2lrGyVdh1cC7P37Oa7Wv9TIgKW6YKJ80XZlcJxy8TvrZJOHeRgYsWOTmsUfj6oI0blli4dr5w/WIj1ywTbjhEePoSE09eYeSJyyz85LYYd50SY2GNn9pMYXqB8IMzi3jp2gSXrxd2zXazskQ4Zorw68fm88dnp/P+7om8eWuCR07yaH/+NfOsXL0kiyuXC1ctF65fLZwzVbT6/9VLhUvWCts2Cok6oX6ysGhdBi0R4fBeI/x4I7ceEaYoJ5M8QwU1EuPc9qP4zebHODNvE0WST1jyebDxIj7Z/DyHBWZy4/TT+PeWPfzzoD1sKZ5NSCxct+RrHB9bRZfE+eGWu5FS/yyqfXsLPhDp8uvy51DpqmNOfZBvbG7kR9etYefGEJPLhKNmCNvnCLMTwvbV2Zyz0cuuRblcusjFylrhwjXNXLk0zNULfVy7pJCrlrm4dlMGey4O8fRlIV68Nsy791Vxx4luFre5qbUJM4qF+08u5o2bW7l0rYELF4VZUy0c1C+8/v1O/vrqIP/48TR+e9M4nj6hhLtWFHDL4iA3Ly/kphV5XL/UwuXzc/naVAun9wqXzhauOlTYuEVwtQsyWSjbIHhahTnzhI92D3LjkUHKLC4CljaMUkS5lHNpx3beOfxx/nLcc/zriBdh8dNw+B5mBdpoM1fy6NRL+cv6x7khdhSHW/tY7O2iJbeSoIRJBjqR8sBM7YQpXfCBGC2/zjuDKvd04s42yk2FVOYKi+otnLehjO9+rZZfP9DPxz+cwu7LovSWCOdsKOTiVWVctLKJikwhYRQaRWgVoUOENlU2NgnfWCacM1+4ZLVoG6ff3TuFy46qpNomTC0T7j41zjNXNLCuSagV4cz5Fn7z0GxeurOBu06zcNuxNm5arwbUw2yL0C9Ct+h/l/o71OviaA5LyoV7j42wvl8wxYRDvtPOovs6OfGtdcy8IUbnBuG0TQbWNwrVngoC1vGYjdXkG6uYau9hnrSyWjo5Sibx04ar+ethTzLd10aHJ8nB3tkcKpN5ZfBq3j/y++ysWceqskHizmacOeVILE8/3tun3L26dPfucax2TSfunkbMNYUaVy+N7jpiBuH2HZPgl8fBr1bBL5fBI12saRQeu3QKMyrdtAXLKXWUU+n202gVuh1Cn1/o9QptZv3rbyzM5eszrVw6x811y828fWsVvDKfK0+OctRiI49e28rONcIFa4W3bunhwR1Bzp8v7JwjnLfIx4pqA502ocsqTLAI06xCe6ZKcx1aQ1PcFacp38lFR7dy2EEmbJOFXe8fxHX/Pofz/34iM56swLdGKHcKLWKjLLOKgLGdfHsLAfNQXV4iWsw/3LOS15Y8yB1N36RPkly5+GyWBKdQJ35u6T6JX6z5Fh9veJQ/HP00S8qX4pOIWnC/vPwKzzQq3INUOWbT4JhItcnDri0dfPjQZH53i4cPbwvyf1eEmVUuRHOFuD2f/KyoljtX5zmYFBX+9uLx/OOlo+BPanHewMPnB5nkFHrMQm+ucEhS+O7xAq82cuvZ+Ry7IpMfXN3KdSfaefWGGm4+RLSa/tZ2YV6R0GkRevzCeeuDvL97Orw+Hd5ax3e+Np7WshD5ljghS4wCk4diu2D1CzJOOPon0zni9VnMe7QFzxmCDAhBm41qqSOc2UxebjPOzEr8OQlq3F20OSYyYJ3M1bN38d3ld7HWvowaibNj4nFsql3OdGMLy6WDg6Sbl8dfyy9WfZ9Z9imMd/ciVaplY39hZR+yR7fXKRKuaUS804h6Bqm1z6TRNpm4pYJ5STs/Pt/CB3cI798S4OKVQlOhUOQsJeHtoNIaJ2YSztqYhI8uh3fPgN+eDb85kd89Nl474uMn4/nF/Z1snmplfEi4d4fA02W8fENAG5xHLqzhzu0BXr68jPtP8nFEt5F6kzpk8bP72gQfPtABL8+DXx3Cv359JP969wT45y7+/tZ2fEN7iojFTyzYjC3oR+qEyTflUXuTMPBgAcUbc5Cg4LCHyctuIpDThM9Yi8cWwSMBzu7dzpPr7ua5lbfx2tHfY05gtrbBMmfEcEiUM3tP4ZmDvs3LG+7jqfk38aOlN7HFNYtxEufMxacgCf+sr0a+d5omP2kfIGZvpSdSwANnlvLKZT5evDjBqYsKqCuNEA40ELUXU63CQJlw644wvH8Ov3psGe/+YDl/eng+f32qB347g09fbeCPe7o549AC+hPCNUcIH95fzY/PM/L0uTaevTTOfTsCvHRRgqs2WVnZLgzUCFefGeb5u6r48w9q4cV+eHsD7/54GR++upFfPj6Tf70+h/lVwpKkMDWWRSDHjic/hPiEiaeVUXWOsOzuWpoWxjA7AzisCdzGJny5DQSM1bjNxUQtUcZJJX1SzTJpYVAaiUgMW24cMcUwZlTSIOMYkHamSRuD0kWjxGmSKuISodZUi1R61e50bIhJlz3CVI0q18AwCfcAcQ097Gh4phK1JpjbXMWhM5IcNrOR1iIrJW47dWEHg0lhfq3w50d74Q9b4GfHcMZU4YIe4YIJAs9N5+NHx/HbB9v43Q/7+eXD/Zy7TpgXEY7vFs6dIjy308v79ya4d6uwa5GJ5dXC1qXCG7vn8v5PD+GdPav58JG5/PquNj59ZhL3bRcePUY4r0d46ZISeGctvNjCv56frP17SlxCwOXA6LTgSQjzNnXhsjvIN0XJy60mL6dWI5CTwJdVRl5GKSVSQVQqiEsFESknX8pwG8qwZ8ZxZVQTkrqhEkOttqNV5YegRCmUOHkSQxI+VR744vJTA6A+AQnnbBLOuVS6ZxFzT6LQVE1BTglFxjARq5f2qJtTNzfx5A3TefHmTl6/tpFf3jLAzcc28fR5c3h2ex3cv4hfXVbJteuF0xbqe4SHvubm/25rZefCgJalqE3P8zsL+PXtJZy/UtjSJuzaFOLF2xt5+9GJXHRskO2LbRzVL1yxycSrV8b4671dcP8S3jqvm2uOCPPGfTN56Soney428KPrKjhikZcCsVJiqcdvcmOSDIqMpYSzqwhlVWsEs6spyEpouX4gQ92tKh9FGX4p0V69EscrCXxSg1eqta89UqkV2BSp91IVmPeZ8ofDzFDfeno3rzrx1wdgkIRzJlF7P3UF07UT+ypfp9Z1FjXms7HXw7UnVHPkjGztoGRO0MxR4yewfflKjl8+h+1zq7j1mHHcdlAxx3UJa5sz2NwpXLBYeO3SJHdurdTkLwwJu88L8fz1FWxbKCzrEb799WpevrCK65dncEyXgSMnOZkbF76xwsFlSzxcMr+Q8+YmOWlRLxs3zWXWrGZ6C4VFUeHoucLDN80nnGPWpKp1qdBeRLk9oc3mwqw4QUOlRn5m5X7kpwZAtYMr+XF8GZV4pULDI9EhRslXMb/Ws/9s5vPLHxqAVBjy9Osn/JbxxG2TqTQWMxgVzlnpYVNXDstri2mQUpZVbKE7sIhoZgNNrmJWNOZz85FVHNUttLuFuVELp04Wbtnk4ZtLvNSLsKhMePz8Kh69PMmJa4RjVgvXbQ9yz2Y7l0/N4shxblY12Gm1CzccXcmpA36mFQhN4QAVNfX0b95KZMJMPI4C4qrVpEc4aUOQUFYWgYwIbkMxrowQASkmX0rIkygFGXENFS6U+H3L10kJ9xmieLX35XhELdL6AKiB0eV7B7V08UCy0y8MjG6Z1rq6XH1DqK9VQ+okKpyKKcQcU4gZJxDPKaW7KJMdC2OcM6+eU/um0WcZ4IjkpRwTu5lZhuOZZl7N2kQb3zmznEMGhLZ8AxODhRzTlsclCyo4ZTCitQZO8wu3H5fkW19r5vjlmWxdZuDSIwu5epWDbR2qadbKhMIsag3Ct8+o5ayVFXQnneRW5FGyYBGrL7+N2g0nIhVdSDifJbP9rOi1UGjI0bqJUzM3MBTH/RLRpGviZX+zfgTVk6lhiI4ZAJ2KoU9EHFGzVF1l/Hzy9csC+5Y/SesAVlRoN/H6qLDPJKYyIOd0aqwN1HvczKku5uyZg5zdt56dPVfz/HZ4ZOm/+FrFk5wYvUUrOj1x5VTWDQgluQZimWHmFBZwZGuELV2lNJuFqT7hwlWl3HvuBLYuNLKsS5UxrBwx0UqPR6ixOIkZ9SLct87q55QNHcxb3ot7/gArH3mMO4F5d+3GecwuareewZQpNZQahKJMx9DMVQceSQLqcEQq8EtUlz70dbrsdA4sX/+5Jr/SO0XLTlL3SRV7LaijbmakbmdoLddD6OJ7iHs6NSrc44fkzyVmXahlQDXq9+TGqc4pY2FkGnOdC7h95o/53YnwwPRPOafkGc6O389E6eOkZRPpjAshQ5BaawcJCTC7tJxlLYX0RYTT5rr5/hltvHjjfK7cWsXSTmFhh5ee0hBV5kKKpIQGdz0RMTKjrppVc/qZsXkV1vWbWfPWO2z7GBrufQ7bJY9SufNOcs0BomIhkluiLag+acQrTfi1AUjg1+K0kqiTLnsvuUPS9yc/9QmQmLtPi9NjZY+N6ekzXbXRaa10wwMwdAfV3a4RdXYRdUwmaptJ1DqX4hw1EP1ErR2UZNbRZGtnonEmGx072VX7I7YHH2S+nMsS0zYapJW2UJSw00W+oYqyzHE02MppdGSxdrKPhy+dw0OndnPbhgquXFDMQzv6uHfnFDZOLSDuMFLpiGo3QGLWFmLGekpyKygPxSlr70ZaJ1N41mX0vfAOsuVMZOBQjP0HY8+Na1XJ4sxyXFKqzfoR+Spb+Wrl6/E/gqjYvH/56Tfv9n1RoMKhk7oErK5A6gM0mYitjzJrP2FrDyFHJ8XOJCX2MKUZZUzMWcpR1VexJXYF1TKbRnX8llVIqbWMkLWaAks7xZZqSoxCJFc4fLbAuxfy+rkLuH5ChPt6x/Pq4Qvgra9x+upMSnOFYLZQYAzgVocWxkb8hgR2YwkiLoz2MFnNg0x57k9I3xbEFqPcXEahFFMgZRRoYtVimdDwS0ILPep7+vdTjJWZPhhq0Vb4DBG8GWUaHinFlaGjDlTUv0+Tr2L2mJmeupe01+Wvfd/KSMlPoXV3DaHaLcps3RTbx1Po7KTQ1YTfHCSQEaTe1Mu8yBHMLDmEiIwjbi0nYgsTNicJWlrJs7ZTbC/h4FkJLjkiwvVb3dy6wcl3plfw+vy5/GLmer7dlOCO1dlce6xwyfFBvnn8RDpi5eRlllGYWa0deDst1ZgMIYKZQXxFLTSffx9SMpG8nDDVYqdYiodjuh7XRxj9/quS75BiXFI8In80o+O54kByFQf6udZY6mgh7BhHsb2TYnW5wDNJb7XIbKDG1EKrt5tyQx3R3BZKs9sI53Zq7XZBawMVVh8HdTrYfU47z52bZGW2cJk3i9/2L+CNjrmcbxGWGIXvnp7Fo1ckuPSEeiZGgxRlBCmVuNYz4zYlsWbFtV2p2rHGWmcgmQV4cqrwSNkY8eny08W7M/aWn85nybdLES4JIVFH75eWfyBSd5PUJQGt58XSrbXkqe6vcmsTZeYKIsYo5cZaorm9lGROpjirXev0Uu0VcZOfXqewrU148Wu1vHlyAy9Pb+Th8gg3ep08OS3Ky2cWs+fSYo6dLXQUCaXGTO2AuyxLbYyqcOXU4cqpocBQTp7k4RU3LsnHLHFsUjeUVu5f/mjxn0e+vtnSpe9bfqEuX838kUUzdW19rGyd7mHSr8Okvx97RWaof93SorVLaK/GXkpNvVovS7GjmrCtStsNq+8VZ0/UZmtpbg2lOY1U5MRoNLtYHM/kia/H4P8O4Zdb27gqITw4181vL2jnFzc3cs2xHnpKhaAhA39OPq7MMq0O4zVU4smsxp9VRYGhjJCEKZQybePkkHKc2mKqJO8dPtIXVHeGTrrsdEbLV9JTjJ35xUjMkZrpB5I/In5f8seK7tzre+rSWdSs+t/rqTA1EzVOpMQ8kUJHMwWuWoKOGkK2RopMPYRzJ1CSW09ZdrUWliJZSSqscdrz7Zw+x8AblzXw7uXTuWuZg3u2GPnLdwd44psV7JjnoMltJ5RRgi+rAk9WXHtVfTI+Q7X2mpdZQl5GmAKp0DZMLonizNCzkXThX0a+um2uGC1+n/LVFcjPkr/3HaR9S98XWkOpmu2mRuI5zcSz24jkdlNk7sLvbMTjqcPnrCbP1kDI1ElxThel2S2a+ApDkrLspPazEmshc4PC1UtKuevoBG/eMYOf39PDPTsC7JyVy8Yam9bjUyFxgqJKARUEDcWabDX71QGIM7sUV2bx0IyMYM+IaXzVM/+z5A8vuCqr+e/Lbx6S3zIkv0PrYc9zNOJz1xFw1FKg5JtbKc7p0OSXZTURzUxSkt2Ax9xMsSXCVJtwXH0Oh3cLt53eyCNX9rK8WRhwCZMtqgPOSVgqCakByCgnlDFWviM7giOrRCv7uv4/y1dxXyqt+sWvsbLTF859y99b9OjbGiOXBspMzRqRIUqNTdo1mUJzPQWWOkKWJCGLmvmN+kKbo1ruFOruUgPF1g7KsvNYUixcvThf68ecWiRajF/SlsdxU0sYKDISlhB+qR2qw6h6jH73Vcl3GdRiqctR4WY06nupOJ2qTI6WntoUjTBW6uiFdYQSDbdhLK7MEhwZRTjUgqsu/P6v5JdYGjXUpTDtYpixXiNsatAImfT3qp1a6+xVbdW5DdoRXqH4WBDL4fpDWjm2P0ZVthDJEVZM9LFzQxmz6gwUZOXjlDoCQ/IDUolPqjT5KkvRpVbg0uK9qq2rKmMkTfxXIX//4hVOQ1irnA7P/LHPDkhPFw8cZtKll5jadMwtGmqW6+iSU9JTKMn7Q22S8m0d2j3WUpubKq+LxlCchiIP0xqEO88P86sn+9gyU8jLMeOS2iH5qhimqocJ3BnxoRke0coD/7/kDw9ChjoTLkVUrT29XPD/W34op45gdq1GXo5acMdhyYhgERcBs4eA1cvsieV878pW3nhgHE/ckGDpeCGYa8cpVZp0TX6GvslR4eZ/LV/1airJinT5KuT4MsNI1DZpr9Cyb9kj90zTL4ClJI/I1q/E6DRpNRad/ctOkZJekKWO7HTUjY6wVW1uDBRZhEktVh64cSm/fWwBl2zM4ZBOE+1eM6HcMA6t5l6lh52sPHxZefp/9Kiwoz4JiuFSwfBsTZeoky47nb1/bXiM/BQq3ChUzA/Z4kiZtVe/b7SX7LEZy+eXrd9D0hiSrm5n6Owte7Tw0dJVRTOFEpYvDiZGjOw8pJa7LpvA/deMZ+NEYVpI6MgVEuInaIgNz/yAoRRfth9vjl+LsyPyVcYyaqc6JlTsLf6LyndLEc4h0uUrkpHxSJlt4lcgPxVWdMbKP/BM/yz5eZn6ghnKyWVSkWqCEr59UT7fv7aDFZN89EXyqRUzUfFpdXdPZpI8Q1yXn1WIN6tQ2+2q0HNg+fsnXXY66fFcEy2FGo6MQu1IUiOzGKchRIEtxpT2BYh2xfErkj8SXkbCzL6Ej5adLn5YekZCQ5WEs6SIgqwsDuoV3n9yLo9c08KSSUJ3Iqz1TyYyCygWH15VJMuu1Wrow4WtzAgug56fp2K6vgaMxO502emky05nb/mhYfEK7WsJDsuvyG9i9qSVSLl5wn8c04vNTRranaN9oGL0aIK5dUPU6GSPtGGko7oD9A4B9XSmuCbfpA6xs7x0FQvbllQzf0KMrqoEC3qWEnXUETGVUpwdxG8Iaj01SpiW32dU6Rj0Iz01IEq+Ej9a/t6MXVjdWhjRQ8nocDI2rAzNbiXeMEJqAKxSoMk3Sx4DHQuZM3kVUm4Z/5XJVzm5Lrx2iBHx6upjQY7q49lbekr4aOkqXVSow2a3OtjICJEnQpnJQCJQRf+4hUxrmUN7WTXjS10knII306aJ0E6QMlSOX4M3o2ZIfkQLRaq3ZuRAQ5f65eWPiE+Xr7BJEIuoYl8xYXcN07uXMGfyCiV/rPgDy2/W2Ft+vcbIbE/Jrx2e7cPiv5D8Wq2xNmZ1UecKEHMmmVI/i0lVCc7e1M5HTy/juDmCW0SrYOZJFQVq0dV+v9rhRrXwM1Z+SugXka+HkmHSZDszg9hHod5bJU97HV8/VRM/t28lovLyLys/PbyMlq9kK/n52QkN9V5JHi0/JXy09BEqKchWZ6rFBMVBxBQg7qpnbuc05rc4ueqYIP/e08Gpc4TCbAOOjKQmv3Boo5WK+/9L+aPFK1xZITw5xQTtFcPi5w6sQFSBS5fcMkxKcor0bGbvmT5Wfkp0SnZeVuXwe78hrskfI3ioCWk0qcxE9c4UaqWCIB7xUGQqImQtpb++jDvPruWvT/Tz4b1t7BgQinN82KRBOxApkBICWuteuVZIU+jtfLp8RUruSC4+UvwaQWUu6aHmP5OvZrxN8qmPdbFocC0zJy9lTv9yRD2gYbT4LyJ/bFyvHSNfoeSnUPLTZ3hK9L5QAgszS4mYi4hYbIRNQmWBgdsvXMFfntnAXcdZ2T5JGCgU7YzWJtXa78lXRbYMVT5WWcgXlZ9KG7+cfDXzC2xR+rvmMm/qSmZMWsLsvmX/qfyRAtj/Sr7KXNw5ZfhNJhryhfmtwmUnBXnr0RVcfkgFc8v1e7VBEbxqUVMlBLVhMoTwZubjNQS1FFD9Of+/5KuZ31DepYlX0oflq2cF7F92ev6ulwfSpeer/DyrWtsQKZTg0Qx3cA2hCx99RqpqLiOMlq9yclNWBHuWcMig8LfnZvHnF/o4/9BsGm1Cu9ej3XRRFU2H5JGfo35fiT7rMwMaqoL4v5Kv0kqboUDDkRXSXgPmUmb2LNWkq1g/2LuIGX1L1SarVRO7V8o4nDaOztNTM1zPWvY3ww8k//O0XowucqmdaI6omx7CZtW7/+MefvHdcZy83EZTQR6lljillkIKsgLajFcLuOqBD4paXAN4DL6hFFAdcIQ1RuTrNZi95e4PXXYqdx/eRA3NboUjo2AYe1a+hor1mvD/hvx06ekzfaTf5fP1vaTLN2dU4srIYpW6/PytCdx6UpTBKmGgfhJ1hT0UZbsJG934s8pwS4wCiWmLtF/y8RgC/zP5KraPxpoRwJ0bort52nCoUUybsICpkxYhZUZV4v288sfm7P8T+eqmR2457hwHzQXCycuSLO4qZ3J1FYu7F1FpK6fSkkNRpmhhxy5R8qSSfC2EBfFk5A+HlP+2/NGz351dhEX8RArqtJmupKsMR2U6U7vnM9C7ENFPjIZkDxHMqdfRcvaktogeSP7+pH818ktw5JTizvFrD7crs2QTcRcys32Qgco25tUnOGVVLX0JtclyYNH+fLWm6LV6Jdk5JPu/JX90qFHkiHs47HQ1TBkz61XYUe8HpyxBVKFrdK6eHmaU3FSuPjzDM9WDmfXmf30rvz/JOunNR3vLH32QkUJfHNWCaDdEcGaH8ee6CFo9lPpjDDT3MiVcxPnrm/joxYWcsFZwZwrGoZYQ/cCkTkO1hxxYfrrM/5Sx8k3i1V4rCuu1Wa9mu2JG32JmDSxlcPIiXb4+m9Njup4y7iu07Et+SurIzYsvK18Xr1BZilmKyDOr6zpF5Ns8lASK6amu4IjJJfzkhjl88sIAJ60SvAbBklGDzRDVuhLUee7/Qr7aQI1GiVcxf3zTgDbLR8tXTJ+0gGlTFiPqGvtwtXEfdZix8mMa/7n89LCyL+Gjy7j6GejIWaieNgYyjOQZhFKngU2D5fzklpn84tbxPHZmgk3tOfgyrNhyajFlxrBkqgHQm6KcGXr4+V/JN0mAAkeFJn6sfJ3pkxYxbcpSJM8YJ5g7dgBGy1fSh+P6XtJTs3f/8lU4UhfIxubve4s/kPyCXFVecFLnMjF/nJ8T1lTx7N3LeeWmTs6eLayoFLq8JrwZPq0h1pyhi9fLxrr4/6Z8VTRT0tWrWfxafl9f0c30noVpYWdE/vT+pUhBbnRoRo/dhaZkq58p0SnxY2J92swfmekpyjXxBVnqApjeSKQkq+1/YExo2TepnanKXoJiZ7xXOGu5i/suLeHj15Zx31lJJuULFUbVueDTFjhbhloYlXSV9agN3cjCmy5/dKFMhYr0Gbw/rBkjWCRPm+kpcsVLyJ2gu2mQqUr+5CXD0keHHfUqwZwDy9+37LEx+0DyFfrOtVS7bKZkK/GfW76UUyBVRMTKxnHCaze287vHJvDARRUsqRdavNkEzV6cxmJtK69q56oVLyAR7bKDOkj/b8pXpKSrV/VvqCvvpK9jnjbD08XP6F/I9EnzdPlFOaqOrsfy9Jj+xeWPje36UZzqLCjEO1TwSqFaKLwqphuKtdiuM3Isp35vvpQTy8jgyPHCb+9s41vbEyyqFqZEAiR9hQRNfjy5Qzm2hLT2a48U4pMCfFI4FF50+errr1K+Kh+o2Z8jHu29ivXjx03TxOuzfkS6znymT56jvYq6Ya1Cw4Fkp/P55evxW8lQctfPOYyIu1oveg2h5HvSToKGz0NV14FBP0ONZGRpF5ZvO7KYcxbGOXRyguOX9NMdCxMyO7W2cE2s1oSajzvDryN5w7FdDbz+d4W13D+Vv+ux+z+Tr6SnXkfP/NJALZO7Zo+a9enyF47IVw9b085Kv5T8vdFmWkaJ9o/1ZhWxctYW3nzuN9x/8yPaoxbdmUEN9TOXYdQOcUyFUJdk1w403HR6A/QX2mjwCMeuqOPea6Yz0CIUqGucWSqEVWCVYhwSwGZwYctQ9X2V+umS3VKooQsf2TypUJUu+EA4c4qGZ7xR/MPi1UI7vnEaAxMXaczoW75X2FF5/txpy7VcX4ozVP175M7ovuT+J/JTp0BaFVHtTDNDrJ69mdd2v8k/P4C/fwD33/kwJb4KzOqGiKpGGvJGbVJGVwmH5GvXawIkcnKpyhLCIpywKo8nb+9gsEEIZYv2/MuCDCW3BLv4sRp8mA0BbXZqf+ZXJF/7hAxVLVMLrnpVg6BmvZI/tWcxvR3zqI/3UOyvo8CdIOStGabQU03AHkNCWnfXVydfoR9elGixdPmsTby2++f84wP491+Bf8A/P4Z7b/0uAXsIt1H/6NoMqhRbqGcro5qL7JkhcjNUCifMrBK+c3oRz1/Zxus3jOcn1zTwwvV13Pz1IIOdglOd4YrKu0OYM0KYMvMxZapPwReUnxEYYfj76jBcF67+3WqB9ZpKtO9VFDaSjHbRXj+NSHAcLmNEe5yXToX2f9fhNibwmKrxqEe+BLW+xq9WvvqPV/JXzzuMl5/UxX/6Mdr/PlGvn8Knf4UH7n0Yp2lIfkbRMKPlOzPzCdjczJsY4paTfXz6RA/v3dTDE0eEeXRNAT89p56P90zlzm+q56RFqPYVa4JyDSXkfi75e2+S9i9fHYTrMd4iBdjU2awxjM9aiMfoI99aQL6tmICtHL+tAp+tFK/ZS5HRoF1nLTQLBSYhaMyg0JSFqINmdeaZLvCApDcWpf3cLiGi/kZuveJ+/vYe8Ff48x/+rdtX7v+uD8A/P/4365YfhCWzEIshjC0jjN2gwoyOCjleg4ukz8jFR3Tw6AVV3LYlm/sWVvL25mWw9VhujTo5Nizce0yQqw6uY5xftHifnankBzFn6Z+qfclPLbTOIVT4S8m2il+rSiq0WT4kX5/5BVgMRdhzK/BYSgm4XARsmVp5I6CeXGIuwmMNYzVZOWpdDx88ugF+vIA/PrOIj17bxHtPr+bPPz4IKdJu4O1D8IE4kPwM1ZSkelXyqQl3cM9ND8PH8MlHetj51z8ANQ7/hMM3H4PJ4B6Sr8/6dPn+DJf2RMFZUf3Jsd8/ppgfLu3irkQNt7uL+X5lMS9ujvHtg/I5sttAlW1IvqEMkyGonyhpkkdXJb+YfIeGnhS4c8pxGWtxW0L0dZVw5rYpfGPbdHrq8vFZC3DawtjNBo5fXw27J8GeCN+7UDhni3DxYcL5G+W/I1/P6YNki4eqonHccd33+Pv7+gAo1Kw/fMNW/NawdtiQivkqvtszxzaUqsOQoiwbU8odnDzLwiPb4tw3r4jr60xcF8ngtgbh8Y12bt7oZs0EHyUOszY7zVKuL7QZajH/ovLzRuL7kHz169xZYby5Cdw5TeTZCjh8TTH/98wK3nvtIFbOtmFz+TE74riNwklr4/zruWnwWg2reoVSqxA1CZGM/4J81SejTpRcojY8en9ivLCJ+255jL//EfgbHLZ+m/Yf6s7WDyL2znJGsh3tuTeZhdrDrWeqZ7JtivLUEbU8vNTPdZ3C2ydX85vLWjhpmhC1C16TH5uoHnh1qlWg5fkp4XvX4/UMKyV/dIxPyVev+vd8OAx+nJkBXIZ8bV8RsvipcAqnbDbwq6c7+eeb89g8Vwh4BKfLjN8onLi6lQ+f3ASvLuHjNxbw7iuz+NPPlvKPt1TriBbz9yH4QKTLH4WS7zPoOb5eIlB5d5BEcByP3fMsx244WUs/hxl6sNDwYfXoxXYo1VStfV5xak8OPLLTyUWzrbx8Rg0/PaeMx7f5uXaTh7lVgk+dZmWpv68Yt9rYiQ+3+PRZPdSwOiJ/35sqVRxTwlPYxYtbXLjEhS3LjT3bhSfLxoREASevKuTCgzN44jI/nzw7AV6axsPn53PBsWa+fnySeCCXqY1NnL1uDjvX9HDa2ha2r6vj1IMaOf3g8BeU/xkDoBhdky/ILteuwdQVtQ+XE/bu7B0hXb5F250GqbJ4Wd4Y4piJWbx4SQfv3d3JdQfnsHN9BT1xN16x6OUJCWjiveLBLZ59yNdn/L7F70d+hgOrwYM926M9g23R5CTfv24hf9yzDF6dB89Mgmen8vFTg7y7eyU/33MaHTVleilcnBRpz3gwE84ykZeVoT2/X8IS02one9fbRzO6WJZeu9kXqcqlqkiqUnIpVglo7XoeKdILXMMDNaqnPW3Wq/iv1gFdjkr33BRl5NDgEm7cVsWzl9UwL6bObgW7WAiIC4+Y8IkJr4ZjzMxPDzefJd+S4cWS4caW4RneLWutf7n52HIdWOw2jCLs3GDjkz2z4a2VHDJVCJgFu9WBKduBy5xHgamQYFYRhaq4qDagmRFiPoua+erWR7q8dP4z+SnxCiXep9VWVIGraET+UHlZyU/VXvb9CVBdACprKdQ2byXWAqp9wvmH1/LYrlamRgSfMQePOY5Pm/Fm7RPgyrDgEo9eahhKEUfYO9yky1fiVSaWQst6tB6dsFZBNeUWY/LWY3e6OPugav60ex387BBW9wmFDj8FnjYCjlIqi4roTgZpLXNRZS/QHsjhkQIidlHy1cMg9JLvSOOS2kgp0t+nfz+FXqvfG72Eq0vXK5paVVMjrKEVu7SB2TcqJzdLGRZ1eTijAJ8hh3CucNqaBq45pok6q+AxmPWfDx2Gj5QA1EFHSMMihdog6qjimNoojaSTCpP4NLSvh+TnZrrJNXi1XbZJ9JTYmhPCagljsZbiMJs5ZGGCH1y9gKduX8K6AQ9xm5d8CVJpL+GktVN464kl/P2NdZyyKqLtQ1rzhYmlwv8D00jsuFyU8wcAAAAASUVORK5CYII=";
  const ICON_MAP = {
    "soul king": "data:image/webp;base64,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",
    "number one hero": "data:image/webp;base64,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",
    "final moon fang": "data:image/webp;base64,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",
    "crimson lioness": "data:image/webp;base64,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",
    "absolute despair": "data:image/webp;base64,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",
    "cursed queen": "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD/4Qw9aHR0cDovL25zLmFkb2JlLmNvbS94YXAvMS4wLwA8P3hwYWNrZXQgYmVnaW49Iu+7vyIgaWQ9Ilc1TTBNcENlaGlIenJlU3pOVGN6a2M5ZCI/PiA8eDp4bXBtZXRhIHhtbG5zOng9ImFkb2JlOm5zOm1ldGEvIiB4OnhtcHRrPSJYTVAgQ29yZSA0LjQuMC1FeGl2MiI+IDxyZGY6UkRGIHhtbG5zOnJkZj0iaHR0cDovL3d3dy53My5vcmcvMTk5OS8wMi8yMi1yZGYtc3ludGF4LW5zIyI+IDxyZGY6RGVzY3JpcHRpb24gcmRmOmFib3V0PSIiIHhtbG5zOkF0dHJpYj0iaHR0cDovL25zLmF0dHJpYnV0aW9uLmNvbS9hZHMvMS4wLyIgeG1sbnM6ZGM9Imh0dHA6Ly9wdXJsLm9yZy9kYy9lbGVtZW50cy8xLjEvIiB4bWxuczp4bWw9Imh0dHA6Ly93d3cudzMub3JnL1hNTC8xOTk4L25hbWVzcGFjZSIgeG1sbnM6cGRmPSJodHRwOi8vbnMuYWRvYmUuY29tL3BkZi8xLjMvIiB4bWxuczp4bXA9Imh0dHA6Ly9ucy5hZG9iZS5jb20veGFwLzEuMC8iIHBkZjpBdXRob3I9IkdhbXVycyIgeG1wOkNyZWF0b3JUb29sPSJDYW52YSAoTWV0YWwpIGRvYz1EQUc3TXJSS1VwayB1c2VyPVVBRnh6QVhQNWFnIGJyYW5kPUJBRnh6QVBDajhJIj4gPEF0dHJpYjpBZHM+IDxyZGY6U2VxPiA8cmRmOmxpIEF0dHJpYjpDcmVhdGVkPSIyMDI2LTEyLTA1IiBBdHRyaWI6RGF0YT0ieyZxdW90O2RvYyZxdW90OzomcXVvdDtEQUc3TXJSS1VwayZxdW90OywmcXVvdDt1c2VyJnF1b3Q7OiZxdW90O1VBRnh6QVhQNWFnJnF1b3Q7LCZxdW90O2JyYW5kJnF1b3Q7OiZxdW90O0JBRnh6QVBDajhJJnF1b3Q7fSIgQXR0cmliOkV4dElkPSJtZXRhbC1lZjEwZjU2NC1kNzAzLTQ2ZjQtOTc3My1jYzc2ZDYxNGJmYjkiIEF0dHJpYjpGYklkPSI1MjUyNjU5MTQxNzk1ODAiIEF0dHJpYjpUb3VjaFR5cGU9IjIiLz4gPC9yZGY6U2VxPiA8L0F0dHJpYjpBZHM+IDxkYzp0aXRsZT4gPHJkZjpBbHQ+IDxyZGY6bGkgeG1sOmxhbmc9IngtZGVmYXVsdCI+SWtvbmljZSAoTmUgbWVuamFqIGltZSEpIC0gMTwvcmRmOmxpPiA8L3JkZjpBbHQ+IDwvZGM6dGl0bGU+IDwvcmRmOkRlc2NyaXB0aW9uPiA8L3JkZjpSREY+IDwveDp4bXBtZXRhPiAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIDw/eHBhY2tldCBlbmQ9InciPz7/2wBDAAYEBQYFBAYGBQYHBwYIChAKCgkJChQODwwQFxQYGBcUFhYaHSUfGhsjHBYWICwgIyYnKSopGR8tMC0oMCUoKSj/2wBDAQcHBwoIChMKChMoGhYaKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCj/wgARCAA4ADgDASIAAhEBAxEB/8QAGgAAAgMBAQAAAAAAAAAAAAAAAAUDBAYBAv/EABcBAQEBAQAAAAAAAAAAAAAAAAECAwD/2gAMAwEAAhADEAAAAczV4y1mwwkhmps9sFPKkrGpX0GfbwMWqdlFO88mUczgazXkj5M7S5nfEaXsg2rMegNGeuHHOAPegl4Br//EACEQAAMAAQQCAwEAAAAAAAAAAAIDBAEABRQzEzQGERIk/9oACAEBAAEFAqaGk/zN0id5gW3vxibclFmryofA9vMd3SQHQt0g3Yh/goVtxcysmBJD7ru7GDsmxNElongWT14YHyAlmuH3Xd0DgGbb4CajMxq15czm5mWsh913dKIHRc5UxAeciz9NTqH3Xdyvz5d3pF2V3llcFhSlWQnRD7tEb8P4lGuLRrEtX1xKNcSjUUrhq//EABgRAAMBAQAAAAAAAAAAAAAAAAABEAIR/9oACAEDAQE/AahTRmsycnBH/8QAFxEBAQEBAAAAAAAAAAAAAAAAAQAREP/aAAgBAgEBPwFbYYnhE8Isss5//8QAMBAAAgIBAQQHBwUAAAAAAAAAAQIAAxESBCExchMyM0FRkrEQFCNCUmFxIjSCocH/2gAIAQEABj8CcmxuPjO0fzQPbtBqQ7wWJgdNqNtfzaM5nu5q+G24NnJjp0lhUNgHPGVDWxDMFIJ4iPzGdIWFdP1GL7vta2OgxpxBU2o2t1qsS3aEwM50A9xl1W1hMgjo/GUc49Y/MZs2z0sFXgw/0zSNoc2/UhELWYstHA47plcERDj4mr+pRzj1j8xl9Wejsf5/tHKpUz54vvEP6lJA4N1YQAdDdU54TU2ZRzj1j8xlaWnCE7zPdaga28Qd00qNSd+N8e+tNaqfZRzj1j8xia+rnfMitPD7/n8YhUd8wrYGreT4RmQAA9w8ZRzj1j4qdhncVGQZ2FvlM/b2+UzsLB/Cdhb5TOwt8srd62REOoswwBP/xAAkEAACAgEEAQUBAQAAAAAAAAABEQAhMUFRYfAQcYGhsfGRwf/aAAgBAQABPyHP5wACAAn7aAvPYRG8zm+RIHA1jKQW89zWG7xOlDDdhAIUQp3m8yzTWxmov7LkGPWGW3EJhe0AZREG2awYkATItv78fd5vBCTZODr01gELTVEfRfEx0MVVzHcTFUKjhRKwFBvS/nx92m8w4tEUDsemv9lUFAanhfcBopzcQViyT0Q5EAJDZow+NwZa8fd5vD814INhhJcAd+Y8PKjL7F8xBjhV6E8h/wCwY8fd5vMhS/Y5jg5qtsNqUKkVTqqUDBiatyAEVJQnAEv58fOlBkqBuD4S3iCTjIyjEAgpX62CtxKgBeTP/9oADAMBAAIAAwAAABBMUgEBEANJ7MOOIEL/xAAZEQEBAQEBAQAAAAAAAAAAAAABABEhMRD/2gAIAQMBAT8Q6sEjnbsvWQSwvEew3XbxYgw+Bl//xAAbEQADAAMBAQAAAAAAAAAAAAAAAREhMUEQUf/aAAgBAgEBPxCGxu+mTHlfg5oWs1OhKoxcNRpSaQJQ/8QAIRABAQACAgICAwEAAAAAAAAAAREAITFRQfBhcaGxwZH/2gAIAQEAAT8QCxhjAoADADPSf7lVHgPBigCyVF5kyWYWwcrRFvi3zHCZG7oqApavY08TAlIqwHW7zOfm4ZFcYyQmJHPadsdnUp7dA64qhcX2EE1AG1OJw8+MklJnpaYIoRtkutGakZAH8k1zYFN8tMB7XWoqXyRSs2pM9v0z2nbPE69Br9BWnaPMyWs5opJ2fb4uT3bdhK+RBILuKsHbh1BuwLS/JxfMxi3hDkSL1o/a57fpnvO2cCbTQ57vbz9DHBFvIpo8ny8ChyJiIoZ9PEgaXaTx7aZBYF2bdgW0Y46gvDUe7z2/TPadsNxp0ENwrorC+LlMEVxwjG1zenba3FgbrAAF7aCx22w2YGzw1w2oH6AVtc3BADYTPb9M9p2woOQf0X8ZFouvCEWnRbBvGq2xMT5H6POFXagkJfALvZtZ85EmloopP9Z7fplIvIAaAIiOelfzJI7hrVfF1xkod8r9ZNI/O78Z6H/MYQ3lMSgHBn//2Q==",
    "ten-tails": "data:image/webp;base64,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",
    "wish dragon": "data:image/webp;base64,UklGRh4RAABXRUJQVlA4WAoAAAAEAAAANwAANwAAVlA4INoEAABwEwCdASo4ADgAPm0qk0akIiGhLB1ZmIANiWwAnTKz99yBKy/ndj2LjCj24fmO81T0J7yvvNP+PoHHNo0QxZMoJx8m1xAaVyZd46Pq72D/1v6xas2ik0Qduu2dRX31YvXPSDrD7pPKGhTAdhiMRzSeMZ0cm4T1VACqh/ZX1eM7ZFawj5P4PnV0eY1dfLYpFGtm5v4CyuEBrTSXBjMCHoa+zgIBAAD+9MbF4Maln6TPWpaCjn2CEcfBNgp0EJjull+eeyKPfNtL5AQpiEGu9UEsxkCKRtBvir5p3ONttfK6tvHe+am8WW9CFTop26jGFWHol9/W+rF/32qCLKz4SmQu4PHv5DOHI7rXFdKhFEvZwm8SE8sJ3uouqZrTAmyDd00cLnTSjwjJ8mMeG7LjQf01PuPnI/G/e7cfTsKGN0vU4S2Rm8IDWeMinnLMrJ79Gtj2Z3xCN3/dAy6fIBNP8SanCNeLXugE7RIgaR2xmuQ9/LpheNzaUgItNgraZ0BGigZHpBe+Y1uG02XHczUdGC2/oVkWBE6urEBeGGuG1pUBzZs9iZsnPqseOUXnB8izO/vn4mZpWRX+RLaxmg59Vj/Tq8i1sBxHVv7tGDHU7AMvM0t0gHwuzUNZhUkHKojBINjuvuYdpazOgn0I86Rhlcgoaer9oCtNcShhbE/5GGST535n35vdhmKUwExOGCxXAvGCddyQNbqn3/cDTXFmCwdZOtXHiwC1zURAR94mkkfI82MEbTnByzVJLTVSODXURE58oq2Fgauzobusr3Efx8tHl/8eQ27dNtr6nVOkG/CK1sTwdauxFo2sgEKnujzloPltf33pQtJN/jbna0mYXnfRmez6BYxTtHWUcEegBZUy+LtZr5gmaNEujKYaL0Z2vt9K7yE17BiTjVjkifnivsPRyhrYz2fg6KZqELuW0epfKWDUraPa/lMvTdToZPKhVjpO0oHQzpwz8eV2cfQPjAn/C2bPhaelcH4FQ8ojyXJIFw6pITjxNXPtcnw4IyGvINDAxdVV2z3V5uQLl+1ADOJ4LENR4pjw1iNP0zX4GviTGppri9pb4Cvn+W+pIlCf8C3ss/ClJ9U3dkk45P/dd/p0hNfbtqfN0YDKm4SwfzKFcnvhhrK7+MnzfTNpV6Q9YPksDxGxv4/5XV2zwn6sPd3IEIII9D00lvXW7PZ9eF/a2KHE0hCFuVu0MrLF/7geNkK2v+Me4ydhXWGRbrTVdtr9nSNr0CV2t1y9uJeOp9UM+8NOe3ErtvmvIvIYASV4M9xBwSin8xJVUiOVZJ3yGcEwbivFoyMByExbf5cubtsP9Po0oe34Yst5z8O6QgQ4rsHM6J7Wxbmd9+WIc2Wh0Vlmfnxv4ml4iSkMTeST4EGq1YErEjVZ4zCmIeijHJVCXJvowOqiueTNoMB2+cp2b0Po4uTWD5kktikMOu4fLmhKtxnQcQHpjHypwpncVaQj+hwi3VAAty5InWBO74pvPLChsAjWce6h07zInmf/gjDQy1vN6fKh00bVoWyFOh3NeeunK6+86R2S+b1k8EH5sm0O33/X8m2DXakr93ZZ6jaJdMcV9FjEzlzZEPsxk9WM47c3ufyeSfSdYAcN7lVU8Bi5y4VzZs1thbv9gVZtwXkAf2S3kkHj3AWAAABYTVAgHgwAADw/eHBhY2tldCBiZWdpbj0i77u/IiBpZD0iVzVNME1wQ2VoaUh6cmVTek5UY3prYzlkIj8+IDx4OnhtcG1ldGEgeG1sbnM6eD0iYWRvYmU6bnM6bWV0YS8iIHg6eG1wdGs9IlhNUCBDb3JlIDQuNC4wLUV4aXYyIj4gPHJkZjpSREYgeG1sbnM6cmRmPSJodHRwOi8vd3d3LnczLm9yZy8xOTk5LzAyLzIyLXJkZi1zeW50YXgtbnMjIj4gPHJkZjpEZXNjcmlwdGlvbiByZGY6YWJvdXQ9IiIgeG1sbnM6QXR0cmliPSJodHRwOi8vbnMuYXR0cmlidXRpb24uY29tL2Fkcy8xLjAvIiB4bWxuczpkYz0iaHR0cDovL3B1cmwub3JnL2RjL2VsZW1lbnRzLzEuMS8iIHhtbG5zOnhtbD0iaHR0cDovL3d3dy53My5vcmcvWE1MLzE5OTgvbmFtZXNwYWNlIiB4bWxuczpwZGY9Imh0dHA6Ly9ucy5hZG9iZS5jb20vcGRmLzEuMy8iIHhtbG5zOnhtcD0iaHR0cDovL25zLmFkb2JlLmNvbS94YXAvMS4wLyIgcGRmOkF1dGhvcj0iR2FtdXJzIiB4bXA6Q3JlYXRvclRvb2w9IkNhbnZhIChNZXRhbCkgZG9jPURBRzdNclJLVXBrIHVzZXI9VUFGeHpBWFA1YWcgYnJhbmQ9QkFGeHpBUENqOEkiPiA8QXR0cmliOkFkcz4gPHJkZjpTZXE+IDxyZGY6bGkgQXR0cmliOkNyZWF0ZWQ9IjIwMjYtMTItMDUiIEF0dHJpYjpEYXRhPSJ7JnF1b3Q7ZG9jJnF1b3Q7OiZxdW90O0RBRzdNclJLVXBrJnF1b3Q7LCZxdW90O3VzZXImcXVvdDs6JnF1b3Q7VUFGeHpBWFA1YWcmcXVvdDssJnF1b3Q7YnJhbmQmcXVvdDs6JnF1b3Q7QkFGeHpBUENqOEkmcXVvdDt9IiBBdHRyaWI6RXh0SWQ9Im1ldGFsLTE0NGNmNzA4LTMyZDktNGM5NS1iOWNlLTA0OTFmOWUyNmFhNCIgQXR0cmliOkZiSWQ9IjUyNTI2NTkxNDE3OTU4MCIgQXR0cmliOlRvdWNoVHlwZT0iMiIvPiA8L3JkZjpTZXE+IDwvQXR0cmliOkFkcz4gPGRjOnRpdGxlPiA8cmRmOkFsdD4gPHJkZjpsaSB4bWw6bGFuZz0ieC1kZWZhdWx0Ij5Ja29uaWNlIChOZSBtZW5qYWogaW1lISkgLSAxPC9yZGY6bGk+IDwvcmRmOkFsdD4gPC9kYzp0aXRsZT4gPC9yZGY6RGVzY3JpcHRpb24+IDwvcmRmOlJERj4gPC94OnhtcG1ldGE+ICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgPD94cGFja2V0IGVuZD0idyI/Pg==",
    "gun devil's maw": GEAR_CANNON_ICON,
    "gun devils maw": GEAR_CANNON_ICON,
    "hellfire fang": GEAR_CANNON_ICON,
    "fused devil scythe": GEAR_SCYTHE_ICON,
    "twin devil scythe": GEAR_SCYTHE_ICON,
    "abyssal carapace": GEAR_SCYTHE_ICON,
    "eclipse scepter": GEAR_SCEPTER_ICON,
    "serpent scepter": GEAR_SCEPTER_ICON,
  };

  function qualifiesCore(item) {
    const rarity = String(item.rarity || "").toLowerCase();
    const cat = String(item.category || "").toLowerCase();
    const nameLow = String(item.name || "").trim().toLowerCase();
    return rarity === "secret" || rarity === "divine" || item.limited === true ||
      cat === "gear" || NOTABLE_PETS.has(nameLow);
  }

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

  function resolveIconChain(item) {
    const chain = [];
    const nameLow = String(item.name || "").trim().toLowerCase();
    const cat = String(item.category || "").toLowerCase();
    const localIcon = ICON_MAP[nameLow];
    // Pets resolve to real in-game art via proxy; heroes use local wiki art first.
    if (cat === "pets") {
      if (validIcon(item.icon)) chain.push(item.icon);
      if (localIcon && !chain.includes(localIcon)) chain.push(localIcon);
      if (validIcon(item.iconAlt) && !chain.includes(item.iconAlt)) chain.push(item.iconAlt);
    } else {
      if (localIcon) chain.push(localIcon);
      if (validIcon(item.icon) && !chain.includes(item.icon)) chain.push(item.icon);
      if (validIcon(item.iconAlt) && !chain.includes(item.iconAlt)) chain.push(item.iconAlt);
    }
    return chain;
  }

  const CROP_WIKI_ICONS = new Set(["final moon fang", "number one hero"]);
  const FILL_GEAR_ICONS = new Set(["gun devil's maw", "gun devils maw", "hellfire fang", "fused devil scythe", "twin devil scythe", "abyssal carapace", "eclipse scepter", "serpent scepter"]);

  function fallbackSvg(item) {
    const nameLow = String(item.name || "").trim().toLowerCase();
    const cat = String(item.category || "").toLowerCase();
    if (nameLow.includes("fang") || nameLow.includes("blade") || nameLow.includes("sword")) {
      return '<svg viewBox="0 0 32 32" fill="none" aria-hidden="true"><path d="M25 5l-5 1-10 10 6 6 10-10 1-5-2-2z" fill="currentColor" opacity="0.22"/><path d="M25 5l-5 1-10 10 6 6 10-10 1-5-2-2z" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/><path d="M8 18l6 6M6 26l5-5" stroke="#f0b849" stroke-width="2.2" stroke-linecap="round"/></svg>';
    }
    if (nameLow.includes("carapace") || nameLow.includes("armor") || nameLow.includes("shield")) {
      return '<svg viewBox="0 0 32 32" fill="none" aria-hidden="true"><path d="M16 4l10 4v7c0 6.5-4.3 10.6-10 13-5.7-2.4-10-6.5-10-13V8l10-4z" fill="currentColor" opacity="0.22" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/><path d="M16 9v13M11 13h10" stroke="#f0b849" stroke-width="2" stroke-linecap="round"/></svg>';
    }
    if (nameLow.includes("scepter") || nameLow.includes("staff") || nameLow.includes("wand")) {
      return '<svg viewBox="0 0 32 32" fill="none" aria-hidden="true"><circle cx="20" cy="11" r="5" fill="currentColor" opacity="0.25" stroke="currentColor" stroke-width="2"/><path d="M16 15L7 25" stroke="#f0b849" stroke-width="2.4" stroke-linecap="round"/><circle cx="20" cy="11" r="1.8" fill="#ffffff"/></svg>';
    }
    if (cat === "gear") {
      return '<svg viewBox="0 0 32 32" fill="none" aria-hidden="true"><path d="M16 4l9 4v6.5c0 6-3.9 9.8-9 12-5.1-2.2-9-6-9-12V8l9-4z" fill="currentColor" opacity="0.2" stroke="currentColor" stroke-width="2"/><path d="M12 16l3 3 5-6" stroke="#f0b849" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>';
    }
    if (cat === "pets") {
      return '<svg viewBox="0 0 32 32" fill="none" aria-hidden="true"><circle cx="16" cy="18" r="8" fill="currentColor" opacity="0.22" stroke="currentColor" stroke-width="2"/><path d="M10 12l2-5 4 3 4-3 2 5" stroke="#f0b849" stroke-width="2" stroke-linejoin="round"/><circle cx="13" cy="17" r="1.3" fill="#fff"/><circle cx="19" cy="17" r="1.3" fill="#fff"/></svg>';
    }
    return '<svg viewBox="0 0 32 32" fill="none" aria-hidden="true"><polygon points="16,4 19.6,11.6 28,12.8 22,18.6 23.4,27 16,23 8.6,27 10,18.6 4,12.8 12.4,11.6" fill="currentColor" opacity="0.22" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/></svg>';
  }

  function itemCard(item, opts) {
    const options = opts || {};
    const chain = resolveIconChain(item);
    const nameLow = String(item.name || "").trim().toLowerCase();
    const isSecretHighlight = options.highlight || newlyDroppedNames.has(nameLow);
    const gearLevel = item.raw && typeof item.raw.l === "number" ? item.raw.l : (typeof item.level === "number" ? item.level : null);
    const cropClass = CROP_WIKI_ICONS.has(nameLow) ? ' class="img-crop"' : (FILL_GEAR_ICONS.has(nameLow) ? ' class="img-fill"' : "");

    let html = '<div class="item' + rarityClass(item.rarity) +
      (qualifiesCore(item) ? "" : " quiet") +
      (isSecretHighlight ? " secret-highlight" : "") + '">';
    if (item.limited === true) html += '<span class="limited-badge">Limited</span>';
    html += '<span class="count-badge">x' + fmt(item.count) + "</span>";
    html += '<div class="icon-area">';
    html += '<div class="placeholder" style="color:var(--rarity-color)" aria-hidden="true">' + fallbackSvg(item) + "</div>";
    if (chain.length > 0) {
      html += '<img' + cropClass + ' src="' + escapeHtml(chain[0]) + '" alt="' + escapeHtml(item.name) +
        '" loading="lazy" data-step="0" data-chain="' + escapeHtml(JSON.stringify(chain)) +
        '" onerror="iconFallback(this)">';
    }
    html += "</div>";
    html += '<div class="name">' + escapeHtml(item.name) + "</div>";
    html += '<div class="item-meta"><span class="rarity">' + escapeHtml(item.rarity || "Item") + "</span>";
    if (gearLevel !== null && String(item.category || "").toLowerCase() === "gear") {
      html += '<span class="gear-lvl">+' + fmt(gearLevel) + "</span>";
    }
    html += "</div></div>";
    return html;
  }

  function normalizeCurrencyKey(name) {
    return String(name || "").toLowerCase().replace(/[^a-z0-9]/g, "");
  }

  function sortCurrencies(entries) {
    return [...entries].sort((a, b) => {
      const ka = normalizeCurrencyKey(a[0]);
      const kb = normalizeCurrencyKey(b[0]);
      const ia = CURRENCY_ORDER.indexOf(ka);
      const ib = CURRENCY_ORDER.indexOf(kb);
      if (ia !== -1 || ib !== -1) {
        return (ia === -1 ? 999 : ia) - (ib === -1 ? 999 : ib);
      }
      return a[0].localeCompare(b[0]);
    });
  }

  function formatCurrencyName(name) {
    const key = normalizeCurrencyKey(name);
    if (CURRENCY_LABELS[key]) return CURRENCY_LABELS[key];
    return String(name).replace(/([a-z])([A-Z])/g, "$1 $2");
  }

  function getAccountGems(account) {
    for (const [k, v] of Object.entries(account.currencies || {})) {
      if (normalizeCurrencyKey(k) === "gems") return Number(v) || 0;
    }
    return 0;
  }

  function getAccountPower(account) {
    if (typeof account.power === "number") return account.power;
    if (account.power && typeof account.power.team === "number") return account.power.team;
    return null;
  }

  function resolvePhase(account) {
    const pres = presence(account.receivedAt);
    if (pres.key === "offline") {
      return { key: "idle", label: "Offline", line: account.statusLine || "No recent snapshot received." };
    }
    const rawKey = typeof account.phase === "string"
      ? account.phase
      : (account.phase && account.phase.key) || "";
    const key = String(rawKey).toLowerCase().trim();
    const map = {
      secret_boss: "Secret Boss Active",
      story: "Story First",
      raid: "Raid Loop",
      summoning: "Summoning",
      idle: "Idle"
    };
    const label = (account.phase && account.phase.label) || map[key] || (pres.key === "live" ? "Active" : "Idle");
    let line = account.statusLine || (account.phase && account.phase.status) || "";
    if (!line) {
      if (key === "story" && account.story) {
        const st = account.story;
        const parts = [];
        if (st.label) parts.push("Frontier " + st.label);
        if (typeof st.cleared === "number") parts.push(st.cleared + "/" + (st.totalStages || 65) + " cleared");
        line = parts.join(", ");
      } else if (key === "raid" && account.raid) {
        const rd = account.raid;
        const parts = [];
        if (rd.boss) parts.push(rd.boss);
        if (rd.difficulty) parts.push(rd.difficulty);
        if (typeof rd.wins === "number") parts.push(fmt(rd.wins) + " wins");
        line = parts.join(", ");
      } else if (key === "summoning" && account.economy) {
        line = "Auto Summon x50 active, " + fmt(account.economy.pullsSession || 0) + " pulls this session";
      } else {
        line = pres.key === "live" ? "Connected and syncing snapshots" : "Waiting for next snapshot";
      }
    }
    return { key: map[key] ? key : "idle", label, line };
  }

  function getTaiyakiRemaining(account) {
    if (!account.buff || typeof account.buff.taiyakiSeconds !== "number") return null;
    const elapsed = Math.max(0, Math.floor((Date.now() - (account.receivedAt || Date.now())) / 1000));
    return Math.max(0, Math.floor(account.buff.taiyakiSeconds) - elapsed);
  }

  function matchesQuery(item, q) {
    return !q || item.name.toLowerCase().includes(q) ||
      String(item.rarity || "").toLowerCase().includes(q) ||
      String(item.category || "").toLowerCase().includes(q);
  }

  function accountMatchesQuery(account, q) {
    if (!q) return true;
    if (account.account.toLowerCase().includes(q)) return true;
    const ph = resolvePhase(account);
    if (ph.label.toLowerCase().includes(q) || ph.line.toLowerCase().includes(q)) return true;
    return visibleItems(account).some((i) => matchesQuery(i, q));
  }

  function combinedTotals() {
    const byName = new Map();
    for (const account of accounts) {
      for (const item of visibleItems(account)) {
        const key = String(item.name || "").toLowerCase();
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
        const norm = normalizeCurrencyKey(name);
        if (!totals[norm]) totals[norm] = { name, value: 0 };
        totals[norm].value += Number(value) || 0;
      }
    }
    return sortCurrencies(Object.values(totals).map((t) => [t.name, t.value]));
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

  function latestSecretDrop() {
    let best = null;
    for (const account of accounts) {
      const drop = account.events && account.events.lastSecretDrop;
      if (!drop || !drop.name) continue;
      const ts = Number(drop.ts) || account.receivedAt || 0;
      if (!best || ts > best.ts) {
        best = { ...drop, ts, account: account.account };
      }
    }
    return best;
  }

  function roleClass(role) {
    const r = String(role || "").toLowerCase();
    if (r.includes("dps") || r.includes("damage")) return "role-dps";
    if (r.includes("sup")) return "role-support";
    if (r.includes("heal")) return "role-healer";
    if (r.includes("tank")) return "role-tank";
    return "";
  }

  function renderTeamStrip(team) {
    if (!Array.isArray(team) || team.length === 0) return "";
    let html = '<div class="team-strip" aria-label="Team composition">';
    for (const member of team.slice(0, 4)) {
      const role = member.role || "Slot";
      const dupes = typeof member.dupes === "number" ? "+" + member.dupes : "";
      const lv = typeof member.level === "number" ? "Lv." + member.level : "";
      const awk = member.awakened ? "Awk" : "";
      const crest = member.crest ? (member.crest + (member.crestRarity ? " (" + member.crestRarity + ")" : "")) : "";
      html += '<div class="team-slot">';
      html += '<div class="team-slot-top"><span class="role-tag ' + roleClass(role) + '">' + escapeHtml(role) + "</span>";
      if (dupes) html += '<span class="dupe-pill">' + escapeHtml(dupes) + "</span>";
      html += "</div>";
      html += '<div class="hero-name">' + escapeHtml(member.name || member.id || "Hero") + "</div>";
      html += '<div class="hero-stats">';
      if (lv) html += "<span>" + escapeHtml(lv) + "</span>";
      if (awk) html += '<span style="color:var(--secret)">' + awk + "</span>";
      if (typeof member.gearCount === "number") html += "<span>Gear " + member.gearCount + "/2</span>";
      html += "</div>";
      if (crest) html += '<div class="hero-crest">Crest: ' + escapeHtml(crest) + "</div>";
      html += "</div>";
    }
    html += "</div>";
    return html;
  }

  function renderCurrencies(entries) {
    if (!entries || entries.length === 0) return "";
    const sorted = sortCurrencies(entries);
    let html = '<div class="currencies">';
    for (const [name, value] of sorted) {
      const isGems = normalizeCurrencyKey(name) === "gems";
      html += '<div class="currency' + (isGems ? " currency-gems" : "") + '"><b>' + fmt(value) +
        "</b><span>" + escapeHtml(formatCurrencyName(name)) + "</span></div>";
    }
    html += "</div>";
    return html;
  }

  function render() {
    const main = document.getElementById("main");
    const onlineCount = accounts.filter((a) => presence(a.receivedAt).key === "live").length;
    const totalSecret = accounts.reduce((sum, a) => sum + accountCounts(a).secret, 0);
    const totalGems = accounts.reduce((sum, a) => sum + getAccountGems(a), 0);
    const totalPulls = accounts.reduce((sum, a) => sum + Number((a.economy && a.economy.pullsSession) || 0), 0);
    const lastSync = accounts.reduce((m, a) => Math.max(m, a.receivedAt || 0), 0);

    document.getElementById("stat-online").textContent = fmt(onlineCount) + " / " + fmt(accounts.length);
    document.getElementById("stat-online-sub").textContent = accounts.length === 0
      ? "Waiting for snapshots"
      : (onlineCount === accounts.length ? "All bots reporting live" : fmt(accounts.length - onlineCount) + " idle or offline");
    document.getElementById("stat-secret").textContent = fmt(totalSecret);
    document.getElementById("stat-gems").textContent = fmt(totalGems);
    document.getElementById("stat-pulls-sub").textContent = fmt(totalPulls) + " session pulls";
    document.getElementById("stat-sync").textContent = lastSync ? relativeTime(lastSync) : "Never";

    if (authFailed) {
      main.innerHTML =
        '<div class="empty-state">' +
        "<h2>Monitor Token Required</h2>" +
        "<p>Your browser does not have a valid x-stock-token saved yet. Connect your rotated token to view live bot snapshots.</p>" +
        '<div style="margin-top:18px"><button class="btn btn-primary" type="button" id="open-auth-btn">Enter Monitor Token</button></div>' +
        "</div>";
      return;
    }

    if (accounts.length === 0) {
      main.innerHTML =
        '<div class="empty-state">' +
        "<h2>No Snapshots Yet</h2>" +
        "<p>Enable Monitoring in Barely Hub and press Send Now. Your active bots, phase status, currencies, and Secret stacks will appear here.</p>" +
        "<code>POST /api/stock with header x-stock-token</code>" +
        "</div>";
      return;
    }

    const q = query.trim().toLowerCase();
    const allTotals = combinedTotals();
    const filteredTotals = allTotals.filter((i) => matchesQuery(i, q));
    const secretHeroes = allTotals.filter((i) => {
      const r = String(i.rarity || "").toLowerCase();
      const cat = String(i.category || "").toLowerCase();
      return (cat === "heroes" || r === "secret" || r === "divine" || i.limited === true) &&
        cat !== "gear" && cat !== "pets" && matchesQuery(i, q);
    });
    const notablePets = allTotals.filter((i) => {
      const cat = String(i.category || "").toLowerCase();
      return cat === "pets" && matchesQuery(i, q);
    });
    const gearItems = allTotals.filter((i) => {
      const cat = String(i.category || "").toLowerCase();
      return cat === "gear" && matchesQuery(i, q);
    });
    const totalsCurrencies = combinedCurrencies().filter(
      ([name]) => !q || formatCurrencyName(name).toLowerCase().includes(q)
    );

    let html = "";
    let anyVisible = filteredTotals.length > 0;

    // Secret Drop Spotlight Banner
    const drop = latestSecretDrop();
    if (drop && (!q || drop.name.toLowerCase().includes(q) || drop.account.toLowerCase().includes(q))) {
      const dropChain = resolveIconChain({ name: drop.name, icon: drop.icon, category: "Heroes" });
      html += '<section class="drop-banner" aria-label="Latest Secret drop">';
      html += '<div class="drop-icon-ring">';
      if (dropChain.length > 0) {
        html += '<img src="' + escapeHtml(dropChain[0]) + '" alt="' + escapeHtml(drop.name) +
          '" data-step="0" data-chain="' + escapeHtml(JSON.stringify(dropChain)) + '" onerror="iconFallback(this)">';
      } else {
        html += '<span class="drop-init">' + escapeHtml(initials(drop.name)) + "</span>";
      }
      html += "</div>";
      html += '<div class="drop-info">';
      html += '<div class="drop-kicker">Secret Drop Highlight</div>';
      html += '<div class="drop-title">' + escapeHtml(drop.name) +
        (drop.delta && drop.delta > 1 ? " x" + fmt(drop.delta) : "") + "</div>";
      html += '<div class="drop-meta">Landed on <b>' + escapeHtml(drop.account) + '</b>, ' +
        '<span data-updated="' + drop.ts + '">' + relativeTime(drop.ts) + "</span>" +
        (drop.rarity ? " (" + escapeHtml(drop.rarity) + ")" : "") + "</div>";
      html += "</div></section>";
    }

    // 1. Active Bots (Top of page, freshest first)
    const bots = [...accounts].sort(
      (a, b) => presenceRank(a.receivedAt) - presenceRank(b.receivedAt) ||
        (b.receivedAt || 0) - (a.receivedAt || 0)
    );
    html += '<section class="panel" aria-labelledby="heading-bots">';
    html += '<div class="section-head"><div>';
    html += '<h2 class="section-title" id="heading-bots">' +
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><rect x="3" y="4" width="18" height="12" rx="2"/><line x1="8" y1="20" x2="16" y2="20"/><line x1="12" y1="16" x2="12" y2="20"/></svg>' +
      "Active Bots</h2>";
    html += '<div class="section-sub">' + fmt(onlineCount) + " online of " + fmt(accounts.length) +
      (accounts.length === 1 ? " account" : " accounts") + ". Click any bot to jump to its stock panel.</div>";
    html += "</div></div>";
    html += '<div class="bot-list">';
    for (const account of bots) {
      if (q && !accountMatchesQuery(account, q)) continue;
      anyVisible = true;
      const pres = presence(account.receivedAt);
      const phase = resolvePhase(account);
      const counts = accountCounts(account);
      const power = getAccountPower(account);
      const gems = getAccountGems(account);
      const taiyaki = getTaiyakiRemaining(account);
      const pulls = account.economy && typeof account.economy.pullsSession === "number" ? account.economy.pullsSession : null;

      html += '<button class="bot-row" type="button" data-bot-account="' + escapeHtml(account.account) + '">';
      html += '<div class="bot-id-col"><div class="bot-name-line">';
      html += '<span class="badge ' + pres.key + '" data-presence="' + account.receivedAt + '"><span class="dot"></span>' + pres.label + "</span>";
      if (pres.stale && pres.key !== "offline") html += '<span class="badge stale">Stale</span>';
      html += '<span class="bot-name">' + escapeHtml(account.account) + "</span>";
      if (typeof account.level === "number") html += '<span class="bot-lvl">Lv.' + fmt(account.level) + "</span>";
      html += "</div>";
      if (power !== null) html += '<div class="bot-power">Team Power: ' + fmt(power) + "</div>";
      html += "</div>";

      html += '<div class="bot-phase-col"><div class="bot-phase-top">';
      html += '<span class="phase-pill phase-' + escapeHtml(phase.key) + '">' + escapeHtml(phase.label) + "</span>";
      if (taiyaki !== null) {
        const stockTxt = account.buff && typeof account.buff.taiyakiStock === "number" ? " (" + account.buff.taiyakiStock + ")" : "";
        html += '<span class="chip chip-buff">Taiyaki <b data-taiyaki-base="' + Number(account.buff.taiyakiSeconds) +
          '" data-taiyaki-at="' + account.receivedAt + '">' + formatDuration(taiyaki) + "</b>" + escapeHtml(stockTxt) + "</span>";
      }
      html += "</div>";
      html += '<div class="bot-status-line">' + escapeHtml(phase.line) + "</div>";
      html += "</div>";

      html += '<div class="bot-metrics">';
      html += '<span class="chip chip-gems"><b>' + fmt(gems) + "</b> Gems</span>";
      html += '<span class="chip chip-secret"><b>' + fmt(counts.secret) + "</b> Secret</span>";
      html += '<span class="chip"><b>' + fmt(counts.gear) + "</b> Gear</span>";
      if (pulls !== null) html += '<span class="chip"><b>' + fmt(pulls) + "</b> Pulls</span>";
      html += '<span class="chip"><b data-updated="' + account.receivedAt + '">' + relativeTime(account.receivedAt) + "</b></span>";
      html += "</div></button>";
    }
    html += "</div></section>";

    // 2. Core Stock: Secret, Divine, Notable Pets & Best Gear
    const coreCount = secretHeroes.length + notablePets.length + gearItems.length;
    if (coreCount > 0 || !q) {
      const coreUnits = [...secretHeroes, ...notablePets, ...gearItems].reduce((s, i) => s + i.count, 0);
      html += '<section class="panel panel-secret" aria-labelledby="heading-core">';
      html += '<div class="section-head"><div>';
      html += '<h2 class="section-title" id="heading-core">' +
        '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg>' +
        "Secret, Divine &amp; Core Gear</h2>";
      html += '<div class="section-sub">Aggregated across ' + fmt(accounts.length) +
        (accounts.length === 1 ? " account" : " accounts") + ", " + fmt(coreUnits) + " core items.</div>";
      html += "</div></div>";

      if (coreCount === 0) {
        html += '<p class="no-items">No Secret, Divine, Limited, notable Pets, or Gear reported yet.</p>';
      } else {
        if (secretHeroes.length > 0) {
          html += '<div class="group-title">Secret &amp; Divine Stacks <span class="group-count">' + fmt(secretHeroes.reduce((s, i) => s + i.count, 0)) + "</span></div>";
          html += '<div class="items secret-items">';
          for (const item of secretHeroes) html += itemCard(item);
          html += "</div>";
        }
        if (notablePets.length > 0) {
          html += '<div class="group-title">Notable Pets <span class="group-count">' + fmt(notablePets.reduce((s, i) => s + i.count, 0)) + "</span></div>";
          html += '<div class="items">';
          for (const item of notablePets) html += itemCard(item);
          html += "</div>";
        }
        if (gearItems.length > 0) {
          html += '<div class="group-title">Best &amp; Secret Gear <span class="group-count">' + fmt(gearItems.reduce((s, i) => s + i.count, 0)) + "</span></div>";
          html += '<div class="items">';
          for (const item of gearItems) html += itemCard(item);
          html += "</div>";
        }
      }
      html += "</section>";
    }

    // 3. Per-Account Panels
    html += '<div class="accounts-grid">';
    for (const account of bots) {
      const items = visibleItems(account).filter((i) => matchesQuery(i, q));
      if (q && !accountMatchesQuery(account, q)) continue;
      anyVisible = true;

      const isFresh = lastReceivedByAccount[account.account] === account.receivedAt &&
        account.receivedAt > (render.previousFetchAt || 0);
      const pres = presence(account.receivedAt);
      const phase = resolvePhase(account);
      const counts = accountCounts(account);
      const power = getAccountPower(account);
      const taiyaki = getTaiyakiRemaining(account);
      const pulls = account.economy && typeof account.economy.pullsSession === "number" ? account.economy.pullsSession : null;
      const isCollapsed = !q && collapsed.has(account.account);

      html += '<section class="panel' + (isFresh ? " fresh" : "") + '" data-account-section="' + escapeHtml(account.account) + '">';
      html += '<button class="account-head-btn" type="button" data-toggle-account="' +
        escapeHtml(account.account) + '" aria-expanded="' + String(!isCollapsed) + '">';
      html += '<div class="account-top"><div>';
      html += '<div class="account-title-row">';
      html += '<span class="account-name">' + escapeHtml(account.account) + "</span>";
      if (typeof account.level === "number") html += '<span class="bot-lvl">Lv.' + fmt(account.level) + "</span>";
      html += '<span class="badge ' + pres.key + '" data-presence="' + account.receivedAt + '"><span class="dot"></span>' + pres.label + "</span>";
      if (pres.stale && pres.key !== "offline") html += '<span class="badge stale">Stale</span>';
      html += "</div>";
      html += '<div class="account-sub">UID ' + escapeHtml(fmt(account.userId)) +
        (power !== null ? " · Power " + fmt(power) : "") +
        (account.scriptVersion ? " · " + escapeHtml(account.scriptVersion) : "") +
        ' · Synced <span data-updated="' + account.receivedAt + '">' + relativeTime(account.receivedAt) + "</span></div>";
      html += "</div>";
      html += '<span class="collapse-chevron' + (isCollapsed ? "" : " open") + '" aria-hidden="true">' +
        '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2"><polyline points="6 9 12 15 18 9"/></svg></span>';
      html += "</div>";

      html += '<div class="account-status-bar">';
      html += '<span class="phase-pill phase-' + escapeHtml(phase.key) + '">' + escapeHtml(phase.label) + "</span>";
      html += '<span class="account-status-text">' + escapeHtml(phase.line) + "</span>";
      if (taiyaki !== null) {
        const stockTxt = account.buff && typeof account.buff.taiyakiStock === "number" ? " · Stock " + account.buff.taiyakiStock : "";
        html += '<span class="chip chip-buff">Taiyaki <b data-taiyaki-base="' + Number(account.buff.taiyakiSeconds) +
          '" data-taiyaki-at="' + account.receivedAt + '">' + formatDuration(taiyaki) + "</b>" + escapeHtml(stockTxt) + "</span>";
      }
      if (pulls !== null) html += '<span class="chip"><b>' + fmt(pulls) + "</b> pulls</span>";
      html += '<span class="chip chip-secret"><b>' + fmt(counts.secret) + "</b> Secret</span>";
      html += '<span class="chip"><b>' + fmt(counts.gear) + "</b> Gear</span>";
      html += "</div></button>";
      html += '<button class="account-delete" type="button" data-delete-account="' +
        escapeHtml(account.account) + '">Hapus akun ini</button>';

      if (!isCollapsed) {
        html += renderTeamStrip(account.team);
        html += renderCurrencies(Object.entries(account.currencies || {}));

        if (items.length === 0) {
          html += '<p class="no-items">No visible stock items in this snapshot.</p>';
        } else {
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
              (a, b) => rarityRank(a.rarity) - rarityRank(b.rarity) ||
                b.count - a.count || a.name.localeCompare(b.name)
            );
            html += '<div class="group-title">' + escapeHtml(category) +
              ' <span class="group-count">' + fmt(groupItems.reduce((s, i) => s + i.count, 0)) + "</span></div>";
            html += '<div class="items">';
            for (const item of groupItems) html += itemCard(item);
            html += "</div>";
          }
        }
      }
      html += "</section>";
    }
    html += "</div>";

    // 4. All Accounts Total (Very bottom, per spec)
    if (filteredTotals.length > 0 || !q) {
      const grandTotal = filteredTotals.reduce((s, i) => s + i.count, 0);
      html += '<section class="panel" aria-labelledby="heading-totals">';
      html += '<div class="section-head"><div>';
      html += '<h2 class="section-title" id="heading-totals">' +
        '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M21 16V8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16z"/></svg>' +
        "All Accounts Total</h2>";
      html += '<div class="section-sub">Combined stock across ' + fmt(accounts.length) +
        (accounts.length === 1 ? " account" : " accounts") + ", " + fmt(grandTotal) + " items total.</div>";
      html += "</div></div>";
      html += renderCurrencies(totalsCurrencies);
      if (filteredTotals.length === 0) {
        html += '<p class="no-items">No items reported yet.</p>';
      } else {
        html += '<div class="items">';
        for (const item of filteredTotals) html += itemCard(item);
        html += "</div>";
      }
      html += "</section>";
    }

    if (!anyVisible) {
      html = '<div class="empty-state"><h2>No Matches</h2>' +
        "<p>No account, phase, or item matches your search. Try Soul King, Cursed Queen, Raid, or clear the filter.</p></div>";
    }
    main.innerHTML = html;
    render.previousFetchAt = Date.now();
  }

  // Accessible Token Modal
  const tokenModal = document.getElementById("token-modal");
  const tokenInput = document.getElementById("token-input");
  const tokenError = document.getElementById("token-error");
  const tokenForm = document.getElementById("token-form");

  function openTokenModal(errMsg) {
    tokenInput.value = localStorage.getItem("stockToken") || "";
    tokenError.textContent = errMsg || "";
    tokenModal.hidden = false;
    setTimeout(() => tokenInput.focus(), 20);
  }
  function closeTokenModal() {
    tokenModal.hidden = true;
    tokenError.textContent = "";
  }
  document.getElementById("token-btn").addEventListener("click", () => openTokenModal(""));
  document.getElementById("token-cancel").addEventListener("click", closeTokenModal);
  tokenModal.addEventListener("click", (e) => { if (e.target === tokenModal) closeTokenModal(); });
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && !tokenModal.hidden) closeTokenModal();
  });
  tokenForm.addEventListener("submit", async (e) => {
    e.preventDefault();
    const val = tokenInput.value.trim();
    if (!val) {
      tokenError.textContent = "Please enter your monitor token.";
      return;
    }
    localStorage.setItem("stockToken", val);
    closeTokenModal();
    await refresh();
  });

  async function refresh() {
    const token = localStorage.getItem("stockToken") || "";
    if (!token) {
      authFailed = true;
      render();
      return;
    }
    try {
      const res = await fetch("/api/stock", {
        cache: "no-store",
        headers: { "x-stock-token": token },
      });
      if (res.status === 401) {
        authFailed = true;
        render();
        openTokenModal("Token rejected (401). Please check your x-stock-token.");
        return;
      }
      if (!res.ok) return;
      const data = await res.json();
      authFailed = false;
      const nextAccounts = data.accounts || [];

      // Track Secret/Divine count increments and Secret Boss transitions for live alerts
      const nextDrops = new Set();
      for (const acc of nextAccounts) {
        const ph = resolvePhase(acc);
        const prevPh = prevPhaseByAccount[acc.account];
        if (prevPh !== undefined && prevPh !== "secret_boss" && ph.key === "secret_boss") {
          triggerAlert("boss", "Secret Boss Active", acc.account + ": " + ph.line);
        }
        prevPhaseByAccount[acc.account] = ph.key;

        for (const it of visibleItems(acc)) {
          const r = String(it.rarity || "").toLowerCase();
          if (r === "secret" || r === "divine" || it.limited === true) {
            const key = acc.account + "::" + String(it.name || "").toLowerCase();
            if (prevSecretCounts[key] !== undefined && (Number(it.count) || 0) > prevSecretCounts[key]) {
              const delta = (Number(it.count) || 0) - prevSecretCounts[key];
              nextDrops.add(String(it.name || "").toLowerCase());
              triggerAlert("secret", "Secret Drop Highlight", acc.account + " landed " + it.name + " (+" + delta + ")");
            }
            prevSecretCounts[key] = Number(it.count) || 0;
          }
        }
        lastReceivedByAccount[acc.account] = acc.receivedAt;
      }
      newlyDroppedNames = nextDrops;
      accounts = nextAccounts;
      render();
    } catch {
      // Keep showing the last good data if a refresh fails.
    }
  }

  document.getElementById("search").addEventListener("input", (e) => {
    query = e.target.value;
    render();
  });

  function applyLayout() {
    const isCompact = layout === "compact";
    document.body.classList.toggle("compact", isCompact);
    const btnC = document.getElementById("layout-compact");
    const btnL = document.getElementById("layout-large");
    btnC.classList.toggle("active", isCompact);
    btnL.classList.toggle("active", !isCompact);
    btnC.setAttribute("aria-pressed", String(isCompact));
    btnL.setAttribute("aria-pressed", String(!isCompact));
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
    if (e.target.closest("#open-auth-btn")) {
      openTokenModal("");
      return;
    }
    const bot = e.target.closest("[data-bot-account]");
    if (bot) {
      const name = bot.getAttribute("data-bot-account");
      if (collapsed.delete(name)) {
        localStorage.setItem("stockCollapsed", JSON.stringify([...collapsed]));
      }
      if (query && !document.querySelector('[data-account-section="' + CSS.escape(name) + '"]')) {
        query = "";
        document.getElementById("search").value = "";
      }
      render();
      const target = document.querySelector('[data-account-section="' + CSS.escape(name) + '"]');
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
    refreshBtn.classList.add("spinning");
    refreshBtn.querySelector("span").textContent = "Syncing";
    try { await refresh(); } finally {
      refreshBtn.disabled = false;
      refreshBtn.classList.remove("spinning");
      refreshBtn.querySelector("span").textContent = "Refresh";
    }
  });

  const liveBtn = document.getElementById("live-btn");
  const liveLabel = document.getElementById("live-label");
  function applyLiveWatch() {
    liveBtn.classList.toggle("btn-live-on", liveWatch);
    liveBtn.setAttribute("aria-pressed", String(liveWatch));
    liveLabel.textContent = liveWatch ? "Live Watch: 15s" : "Live Watch: Off";
    document.getElementById("stat-sync").nextElementSibling.textContent = liveWatch
      ? "Auto-sync 15s + alerts on"
      : "Manual refresh only";
    if (liveTimer) { clearInterval(liveTimer); liveTimer = null; }
    if (liveWatch) {
      liveTimer = setInterval(() => {
        if (!document.hidden && !authFailed) refresh();
      }, 15000);
    }
  }
  liveBtn.addEventListener("click", () => {
    liveWatch = !liveWatch;
    localStorage.setItem("stockLiveWatch", liveWatch ? "1" : "0");
    if (liveWatch && "Notification" in window && Notification.permission === "default") {
      Notification.requestPermission().catch(() => {});
    }
    applyLiveWatch();
    if (liveWatch) refresh();
  });
  applyLiveWatch();

  // Live 1-second local ticker for relative times, presence, and Taiyaki countdowns
  setInterval(() => {
    document.querySelectorAll("[data-updated]").forEach((el) => {
      el.textContent = relativeTime(Number(el.getAttribute("data-updated")));
    });
    document.querySelectorAll("[data-presence]").forEach((el) => {
      const pres = presence(Number(el.getAttribute("data-presence")));
      el.className = "badge " + pres.key;
      el.innerHTML = '<span class="dot"></span>' + pres.label;
    });
    document.querySelectorAll("[data-taiyaki-base]").forEach((el) => {
      const base = Number(el.getAttribute("data-taiyaki-base")) || 0;
      const at = Number(el.getAttribute("data-taiyaki-at")) || Date.now();
      const rem = Math.max(0, Math.floor(base - (Date.now() - at) / 1000));
      el.textContent = formatDuration(rem);
    });
    const lastSync = accounts.reduce((m, a) => Math.max(m, a.receivedAt || 0), 0);
    if (lastSync) document.getElementById("stat-sync").textContent = relativeTime(lastSync);
  }, 1000);

  // Ambient drifting gold & cyan embers on obsidian canvas (respects reduced motion + pause button)
  (function initEmbers() {
    const canvas = document.getElementById("bg-canvas");
    const motionBtn = document.getElementById("motion-btn");
    const motionIcon = document.getElementById("motion-icon");
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    let paused = reduced || localStorage.getItem("stockMotionPaused") === "1";
    let w = 0, h = 0, raf = 0;
    const particles = [];
    const COUNT = 38;

    function resize() {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      w = window.innerWidth;
      h = window.innerHeight;
      canvas.width = w * dpr;
      canvas.height = h * dpr;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    }
    function spawn(randomY) {
      const isSecret = Math.random() < 0.42;
      return {
        x: Math.random() * w,
        y: randomY ? Math.random() * h : h + 12,
        r: 1 + Math.random() * 2.1,
        vy: 0.16 + Math.random() * 0.34,
        vx: (Math.random() - 0.5) * 0.18,
        a: 0.18 + Math.random() * 0.42,
        color: isSecret ? "46, 230, 214" : "240, 184, 73"
      };
    }
    resize();
    for (let i = 0; i < COUNT; i++) particles.push(spawn(true));
    window.addEventListener("resize", resize);

    function syncMotionBtn() {
      motionBtn.setAttribute("aria-pressed", String(paused));
      motionBtn.setAttribute("aria-label", paused ? "Resume ambient motion" : "Pause ambient motion");
      motionBtn.title = paused ? "Resume ambient motion" : "Pause ambient motion";
      motionIcon.innerHTML = paused
        ? '<polygon points="5 3 19 12 5 21 5 3"/>'
        : '<rect x="6" y="4" width="4" height="16"/><rect x="14" y="4" width="4" height="16"/>';
    }
    motionBtn.addEventListener("click", () => {
      paused = !paused;
      localStorage.setItem("stockMotionPaused", paused ? "1" : "0");
      syncMotionBtn();
      if (!paused) loop();
      else cancelAnimationFrame(raf);
    });
    syncMotionBtn();

    function loop() {
      if (paused) return;
      ctx.clearRect(0, 0, w, h);
      for (let i = 0; i < particles.length; i++) {
        const p = particles[i];
        p.y -= p.vy;
        p.x += p.vx;
        if (p.y < -12 || p.x < -12 || p.x > w + 12) particles[i] = spawn(false);
        ctx.beginPath();
        ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
        ctx.fillStyle = "rgba(" + p.color + "," + p.a + ")";
        ctx.fill();
      }
      raf = requestAnimationFrame(loop);
    }
    if (!paused) loop();
  })();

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
