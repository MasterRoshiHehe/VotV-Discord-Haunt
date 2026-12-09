# Haunt relay (for the Haunt Companion phone app)

A tiny Cloudflare Worker (free plan) that both the phone app and HauntBot connect **out** to. It lets a friend's phone
reach the HauntBots of a Discord server without opening any port on a PC and without the bot token ever leaving the
player's PC. It decides nothing about scares: every HauntBot checks roles, blocks, Spook Points and cooldowns itself.

## What it keeps

- A phone's login: a signed key (30 days) holding your Discord id, name and the ids/names of the servers you're in.
  The Discord login token is used once to read those and then dropped. Scopes asked: `identify guilds` only.
- Open requests for 20 minutes (so a delayed scare's answer still reaches the phone), voice clips for 20 minutes.
- No scare log, no game data, no analytics.

## Set it up (one time, about 10 minutes)

1. Cloudflare account (free) with a workers.dev subdomain (Workers & Pages).
2. In this folder: `npm install`, then `npx wrangler login` (press Allow in the browser).
3. Put your bot's Application ID (Discord Developer Portal > your app > General Information) into `wrangler.toml`
   as `DISCORD_CLIENT_ID`, then `npx wrangler deploy`. Note the address it prints (`https://haunt-relay.<sub>.workers.dev`).
4. Secrets (never in files):
   - `npx wrangler secret put SESSION_SECRET` : any long random text (signs phone logins).
   - `npx wrangler secret put GATE_KEY` : another long random text. Every player enters it in HauntBot > Phone app.
   - Discord Developer Portal > your app > OAuth2: **Add Redirect** `https://haunt-relay.<sub>.workers.dev/callback`,
     Save, then **Reset Secret**, copy it, and `npx wrangler secret put DISCORD_CLIENT_SECRET`.
5. Open the relay address in a browser: it says "Haunt relay ready."

## Limits (Cloudflare free plan, checked 2026-12-09)

100,000 requests a day; Durable Objects on the free plan use SQLite storage. WebSocket messages count 20:1 and idle
connections hibernate (no cost). A friend group uses a small fraction of this.

## Tests

`npx wrangler dev` with a `.dev.vars` file (see `test/relay.test.mjs` for the values) and `node test/relay.test.mjs`.
