# Haunt companion app for Android (plan, 2026-12-04)

Status: step 1, architecture only. Nothing built. Checked: `bot/HauntBot.cs` (Haunt 1.9.37: HauntForm colors,
#haunt-bus protocol `HB1 st/wal/cmd/res`, `MemberMayScare`, update check), docs/PARITY.md, docs/DISCORD-SETUP.md,
docs/MULTI-SERVER.md, docs/DISTRIBUTION.md, docs/ECONOMY.md, `.github/workflows/release.yml`.

## Goal (user, 2026-12-04)

An Android app that looks like the HauntBot window, needs a Discord login, and lets a friend spook players who are
online right now, with everything the HauntBot window and the Discord bot can do (Spook Points wallet, free daily
scare, missions, delay, cancel waiting, teases, PANIC rules, prices/cooldowns, pots, votes, rituals, voice clips,
soundboard, alerts, /haunt-iam, how-to pages). It updates itself from the repo's GitHub releases.

## The core problem: how does a phone reach HauntBot?

HauntBot runs on each player's PC with the group's bot token. Friends reach it only through Discord. A phone app
cannot simply "use Discord" for this:

- A Discord login (OAuth) proves **who** the friend is, but gives no right to post messages, send DMs or press slash
  commands. Doing that with the friend's own account token is self-botting (against Discord's rules, account bans).
- Putting the bot token in the app would hand every friend the key to the bot. Ruled out (release safety).
- HauntBot only talks out to Discord; a phone can't reach a home PC without an open port, a tunnel or a middleman.

So the phone needs a small **relay** that both sides connect *out* to, or a **tunnel** into the PC.

## Options

| | How | Friend needs | Player needs | Verdict |
|---|---|---|---|---|
| **A. Relay (recommended)** | Tiny free service on Cloudflare Workers. Phone logs in with Discord through it; each HauntBot (tick "Phone app", off by default) keeps one outgoing connection to it. Relay passes requests to an online HauntBot of a server the friend is in; HauntBot checks the Haunter role and runs it exactly like a slash command. | App + Discord login | Tick one box | Works on mobile data, no open ports, token stays on PC. Needs one Cloudflare account (yours), free tier. |
| B. Tunnel per PC | HauntBot serves HTTPS locally, exposed by Cloudflare Tunnel / ngrok. | App + the player's tunnel address | Extra tunnel program running | Extra exe on every player's PC (antivirus flags), address changes, open door to the PC. No. |
| C. Tailscale | Phone and PC in one private network. | Tailscale account, join the player's network | Tailscale | Heavy for friends, every friend per player. No. |
| D. Discord Activity | A web app inside Discord's own app. | Nothing new | Same relay as A | Not an Android app, still needs A's backend. Maybe later. |

## Recommended design (A)

```
Phone app ──HTTPS/WebSocket──► Relay (Cloudflare Worker, stateless) ◄──WebSocket (outgoing)── HauntBot "phone gate"
                                                                                          └─ #haunt-bus ─► other players' HauntBots
```

- **Login:** Discord OAuth in the phone's browser (Custom Tab), scopes `identify` and `guilds` only (who you are,
  which servers you're in). No email, no messages, no friends list. The relay swaps the code for a token, reads your
  user id and server ids, then throws the Discord token away and gives the phone its own session key (30 days,
  stored in Android Keystore-encrypted storage). Logout deletes it. The OAuth app is a separate Discord app
  ("Haunt Companion") owned by the maintainer; its client secret lives only in the relay's settings, never in the APK.
- **Relay holds no game state.** It only knows which HauntBots are connected and for which server ids, and
  forwards requests. No logs of scares, no database. Source in the repo (`relay/`), deployable by anyone.
- **HauntBot phone gate** (new file `bot/PhoneGate.cs`, so other threads' `HauntBot.cs` edits don't collide; one
  small hook in HauntBot.cs). Off by default, tick box "Phone app (connects to <relay host>)". It
  - checks the friend with the existing `MemberMayScare` (Haunter role or admin in that server),
  - runs actions through the same code as slash commands, so Spook Points (wallet `discord:<name>#<uid>`, synced by
    `HB1 wal`), free daily scare, cooldowns, delay queue (3 per friend), PANIC rules, missions and heat all apply
    unchanged; scares for another player's game go over #haunt-bus `HB1 cmd`, as the board does today,
  - sends the phone the board data it already has (`HB1 st`: who is online in the last 40 s, Haunt on/off, Spook
    Points, cooldowns, waiting, armed teases, open pots/votes) with no more spoilers than /haunt-status shows.
  - Only one online HauntBot per server needs the tick; with several, the relay picks one.
- **Strangers can't spook:** relay checks Discord says you're in that server; HauntBot checks the role itself
  (relay is never trusted for permissions). Each HauntBot connects with its own random install key; the player
  sees connected phones (name) in the window and can block one. Rate limits: same per-friend cooldown as Discord.
- **Wallets** stay where they are now (player PCs, `haunt_wallets.txt` + `HB1 wal`). The app only shows them.

## Feature map (phone vs today)

| Feature | Phone app | Through |
|---|---|---|
| Player board: online players, status panel | Yes | gate (`HB1 st` data) |
| Spook by price, search, random, tease/payoff/bundle | Yes | gate → same as `/spookN`, `/spook` |
| Delay picker, cancel waiting, email + From: | Yes | gate |
| Spook Points, free daily scare, missions, heat, caught/safe, cooldowns | Shown live | gate |
| PANIC | Admins only (same rule) | gate |
| Fear pots, votes, pool-only spooks, ritual join | Yes (pledge = your Discord id, so it counts with Discord buttons) | gate → same pot/vote/ritual objects |
| Voice clip | Record 10 s on the phone, upload | relay → gate (size cap 1 MB) |
| Soundboard | Pick from the server's soundboard list | gate plays it like a Discord soundboard event |
| Alerts (pots, votes, missions) | Phase 1: Discord DMs as now + in-app list. Phone push later (needs Google Firebase) | gate |
| /haunt-iam | "This is me" in Settings | gate |
| How to haunt pages | Same 7 pages, numbers live from the game settings | gate (HauntHelp text) |
| Auto-update | Yes, see below | api.github.com |

## App build

- **Kotlin + Jetpack Compose**, native, min Android 8. Look: HauntForm colors (bg #0C0812, card #181022, line
  #462864, text #E1D7EB, dim #9687AA, purple #A050DC, eye #EB285A, ecto #6EDCAA, cyan #5AC8EB), Segoe-UI-like
  font (Android default), monospace log like Consolas, haunter logo (fan art, credited; not in public APK unless
  the artist's permission covers it, same as `pack.ps1 -WithLogo`).
- **Where it's built:** this cloud environment can't download the Android SDK (dl.google.com blocked). Options:
  GitHub Actions (Linux runner has the SDK) or Android Studio on your PC. Default: GitHub Actions, like HauntBot.
- **Signing:** one release key, made once, kept as a GitHub Actions secret plus a backup copy you keep. Losing it
  means every phone has to uninstall and reinstall once.
- **Published:** `HauntCompanion-<ver>.apk` on the repo's GitHub Releases with `SHA256SUMS.txt` (same release as
  HauntBot). No Play Store for now (sideload: "Install unknown apps" once).
- **Auto-update:** like HauntBot's: tick "Check for updates (github.com)", asks api.github.com for the latest
  release at start and every 6 h, shows changelog, on Yes downloads the APK + SHA256SUMS, checks the hash, then
  hands it to Android's installer (permission "Install unknown apps" for Haunt Companion; Android also refuses an
  APK signed with a different key). Nothing about the user is sent.

## Safety (README "Is this safe?")

Network: phone talks only to the relay host, discord.com (login) and api.github.com/github.com (updates).
HauntBot's phone gate is off by default and talks only to the relay. No bot token, Discord token or secret in the
app. Source public, APK built by GitHub Actions with provenance, AI-assisted (said in README), credits listed.

## Build order (after answers; one group per build, each with a phone test)

1. Relay + Discord login + phone gate handshake: app shows "Logged in as X, servers with Haunt: …".
2. Player board + status panel (read only).
3. Spooks: price lists, search, random, teases, delay, cancel, email, PANIC.
4. Pots, votes, pool-only, ritual.
5. Voice clips + soundboard.
6. Alerts, /haunt-iam, how-to pages.
7. Auto-update + release workflow.

## Open questions (see thread)

1. Relay host: OK to make a free Cloudflare account for the relay (I give exact clicks), or something else?
2. Build: GitHub Actions on a test branch (needs pushes to a non-main branch) or Android Studio on your PC?
3. Who uses the app: just your friend group (one shared bot, as now), or should it work for any player's bot
   (public release)? Public means one relay for everyone (you run it) and a privacy note.
