# Barely Stock Monitor on Cloudflare Workers

Free hosting, no credit card. The dashboard, API, and icon proxy all run
in one Worker (`worker.js`), snapshots and cached icons live in a D1
database (binding `DB`).

Free plan limits that matter here:

- Workers: 100,000 requests per day. The dashboard refreshes every 10
  seconds while open, and each account script posts its snapshot, so a
  personal monitor stays far below this.
- D1: 100,000 rows written per day and 5 million rows read per day.
  One snapshot post is one row written. This is why D1 is used instead
  of Workers KV, whose free plan only allows 1,000 writes per day.

## Before you start

Pick your token first. It is one password you invent, for example a long
random string. The same token goes in three places: the Worker secret,
the Barely Stock GUI Monitor tab in Delta, and the dashboard prompt in
your browser. Never paste it into `worker.js` or commit it anywhere.

## Option A: Cloudflare dashboard only (no terminal)

1. Create a free account at https://dash.cloudflare.com/sign-up
   (email and password, no card asked).
2. Create the database: in the left sidebar open
   **Storage & Databases > D1 SQL Database**, click **Create database**,
   name it `barely-stock`, and create it. You do not need to run any
   SQL, the Worker creates its tables on first use.
3. Create the Worker: left sidebar **Workers & Pages**, click
   **Create**, choose **Create Worker**, name it `barely-stock`, and
   click **Deploy** (this deploys a placeholder, you replace it next).
4. Replace the code: click **Edit code**, select all, delete, paste the
   entire contents of `worker.js`, then click **Deploy**.
5. Bind the database: go back to the Worker page, open
   **Settings > Bindings**, click **Add binding**, choose **D1 database**,
   set variable name to `DB` (exactly, capital letters), select the
   `barely-stock` database, and save.
6. Set the token secret: still in **Settings**, open
   **Variables and Secrets**, click **Add**, choose type **Secret**,
   name it `STOCK_TOKEN`, paste your token as the value, and deploy/save.
7. Get your URL: on the Worker page the address looks like
   `https://barely-stock.<your-subdomain>.workers.dev`. Open it, the
   dashboard should load and ask for your token.
8. Connect the game script: in Delta, open the Barely Stock GUI
   **Monitor** tab, put the workers.dev URL as the server URL and your
   token as the token, then run it in game. Snapshots should appear on
   the dashboard within seconds.

Quick sanity check any time: open
`https://barely-stock.<your-subdomain>.workers.dev/healthz` and you
should see `{"ok":true}`.

## Option B: wrangler CLI

From this folder, with Node.js installed:

```bash
npx wrangler login
npx wrangler d1 create barely-stock
```

The create command prints a `database_id`. Paste it into `wrangler.toml`
replacing `REPLACE_ME_WITH_YOUR_D1_DATABASE_ID`, then:

```bash
npx wrangler secret put STOCK_TOKEN   # paste your token when asked
npx wrangler deploy
```

Wrangler prints your `https://barely-stock.<your-subdomain>.workers.dev`
URL when the deploy finishes. Then do step 8 above.

Optional: apply the schema up front instead of letting the Worker create
tables lazily:

```bash
npx wrangler d1 execute barely-stock --remote --file schema.sql
```

## Local test

```bash
echo 'STOCK_TOKEN=any-dummy-value' > .dev.vars
npx wrangler dev --local
```

Then open http://localhost:8787 and use the dummy token in the prompt.
`.dev.vars` is gitignored, delete it when done.

## Troubleshooting

- Dashboard loads but stays empty and the API returns 500
  "STOCK_TOKEN secret is not set": step 6 was skipped or the name is
  misspelled. It must be exactly `STOCK_TOKEN`, type Secret.
- API returns 500 "D1 binding DB is missing": step 5 was skipped, or
  the binding variable name is not exactly `DB`. After adding a binding
  in the dashboard, deploy once more if it asks.
- Dashboard asks for the token again every refresh: the token typed in
  the browser does not match the secret. Clear it by opening the
  dashboard, and when prompted, type the exact same token as the secret.
- Script posts but nothing shows: check the Monitor tab URL has no
  trailing path. It should be just
  `https://barely-stock.<your-subdomain>.workers.dev`, the script adds
  `/api/stock` itself.
