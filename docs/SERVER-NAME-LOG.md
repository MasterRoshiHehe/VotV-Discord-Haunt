# Server name in the scare log + big-server safety (study, 2026-12-08)

No code changed. Checked: `bot/HauntBot.cs` 1.9.65 (Dispatch, OnInteraction, FireScare, FireVoice, Soundboard,
MemberMayScare, Waiting/queue, StatusText/WaitingText, Log/LogSpoiler, PriceLoop), `mod/Scripts/main.lua`
(command(), key_of, POOLS, HELD queue, log lines), docs/MULTI-SERVER.md (gaps 1, 3, 5).

## What happens today

- Every Discord interaction carries `guild_id`; HauntBot already keeps `guildNames[gid] = name` (filled on GUILD_CREATE).
  So the server name is free to look up; it is just never passed on.
- HauntBot sends the game `fx <scare> from=discord:<Name>#<userid> id=<n>`. No server in it.
- Logs: `LogSpoiler("<name> -> <scare>: <result>")` goes to hauntbot.log always, to the window only with Surprise off.
  With Surprise on (default) the window shows nothing about who scared.
- Game log (UE4SS.log): `discord:<Name>#<id>: <result> [Spook Points ...]` (has the scare name; already a spoiler log).
- `/haunt-status` "waiting" list: `- <scare>: from <name>, in 2 min`. No server.
- Who may scare: Haunter role in that server, or admin of that server (admins also skip the 10 s cooldown, may PANIC
  and post the panel). Soundboard: role or server owner.
- Every friend gets their own Spook Points (key `u<userid>`), and a new friend starts **full**.

## Your question: "I give everyone Haunter in the big server, then change my mind"

Works today, fastest first:
1. **Game, instant, everyone everywhere:** F7 menu > Discord bot > Allow Discord friends = off. Or /haunt-panic.
2. **Only the big server, instant:** in Discord, Server Settings > Roles > Haunter > Delete Role. Nobody there can
   scare any more; your friends' server is untouched (its own Haunter role). Admins of the big server still can.
3. **Only the big server, fully:** kick the bot there (member list > the bot > Kick). All its commands vanish there.

Gaps today (the build below fixes them):
- Scares already **waiting** (delay up to 10 min, or held while you sleep/pause) still fire after you remove the role:
  the waiting list does not re-check the role and does not know the server.
- **Admins** of the big server keep scare + PANIC rights no matter what.
- After a kick HauntBot does not forget the server (no GUILD_DELETE handling): it keeps trying to update commands
  there and logs errors every time prices or the player list change. Harmless, but noisy.
- Discord has no "give a role to everyone" button. In a big server you'd need a role-on-join bot or hand out
  hundreds of roles, and taking them back is the same work. Hence option "Open" below.

## Big-server risk worth knowing

Hundreds of people, each starting with a **full** Spook Points pool, is far more scare money than the economy was
tuned for (a handful of friends). Per-scare cooldowns are shared, which caps it somewhat, but expect a scare every
few seconds. Also every haunter adds one `pool_u<id>=` line to haunt_status.txt (written several times a second):
500 people = about 15 KB per write. Fine, but watch it. Proposed fix: a per-server setting (below).

## Recommended design (one change per build)

**Build 1: server name everywhere (small, about 1-2 h)**
- HauntBot: `Waiting` gets `Gid`; FireScare/FireVoice/Soundboard/pots/rituals/panel buttons pass the server.
- Game inbox: new token `srv=<Safe(server name)>` (separate token, so `key_of`, Spook Points and missions are untouched).
  The mod strips it in `command()` and adds ` via <server>` to its log lines (done, skipped, queued, dropped).
  An older mod would read the token as a scare argument, so mod + bot ship together (as usual).
- Window log, **no spoiler, shown even with Surprise on**: `Bob (Big Server) scared you.` / `... is waiting to scare you.`
  Full line with scare name stays in hauntbot.log as now, plus `(Big Server)`.
- `/haunt-status` waiting list: `- <scare>: from Bob (Big Server), in 2 min`. The player's own view stays count-only.

**Build 2: block per friend and per server + quick troll removal (about half a day)**
- File `%LOCALAPPDATA%\VotV\haunt_blocked.txt`: `u<userid>` and `g<serverid>` lines, with name + date as a comment.
- HauntBot window: "Recent haunters" list (name, server, time, no scare names) with **Block friend** and
  **Block server** buttons; a Blocked list with Unblock.
- Discord: `/haunt-block user:` and `/haunt-unblock user:`, only for you (/haunt-iam linked) and admins of your home server.
- A block takes effect at once: refuses new scares ("You can't haunt this player."), cancels their waiting scares in
  HauntBot, and sends `drop from=<key>` / `drop srv=<id>` so the mod drops their held ones too. Also skips their soundboard.
- Fix: handle GUILD_DELETE (forget the server, cancel its waiting scares) and GUILD_ROLE_DELETE (forget the role id).

**Build 3: per-server mode (about half a day, = MULTI-SERVER.md option A step 1-2)**
- HauntBot window lists each server the bot is in with a mode: **Friends** (Haunter role, today's rule) / **Open**
  (anyone in that server, no role needed) / **Waiting** (new server, not approved yet) / **Off**.
  Switching a server to Off = instant change of mind, one click, also cancels its waiting scares.
- **Home server** choice: only its admins (and you) may PANIC or block; admins of other servers are normal haunters
  (no cooldown skip).
- Optional for big servers: price multiplier (e.g. x1.5) or new haunters there start with an empty pool instead of full.

Total about 1-1.5 days. Effort counts HauntBot + mod + tests; no new network traffic, token stays on your PC.

## Open questions

1. Window line with Surprise on: show "Bob (Big Server) scared you" (name + server, no scare), or only the server?
2. Big server: Friends (role) or Open (anyone there)? Open is easier to switch off.
3. Admins of the big server: normal haunters, or no rights at all unless they have the role?
4. Big server haunters: start with full Spook Points like friends, empty, or pay more (x1.5)?
5. Blocked person: tell them they're blocked, or just "You can't haunt this player"?
6. Who may block from Discord: only you, or also your friends' server admins?

## Built (2026-12-08): 1.9.66, 1.9.67, 1.9.68

User approved all three (2026-12-08). Defaults chosen for the open questions:
1. Window line with Surprise on: friend + server + outcome ("Bob (Big Server) scared you."), never the scare.
2. Every server starts in **Friends** mode (role needed). Open/Off per server in "Servers and blocks".
3. Admin powers (no role, no 10 s wait, panel, PANIC, block) only for admins of a **home** server. Servers the bot was
   in at the first start of 1.9.68 are home; later ones are not.
4. Spook Points unchanged (new haunters start full). No price multiplier yet.
5. Blocked friends see "You can't haunt this player."; an Off server: "Haunting from this server is off for <player>."
6. /haunt-block: the player (/haunt-iam) or a home-server admin.

Shared bot token (two players, one bot): blocks and server settings live on each PC (haunt_blocked.txt,
haunt_servers.txt in %LOCALAPPDATA%\VotV), so each player decides for their own game. Commands stay registered in
every server (the other player may still use it). /haunt-block is answered by the copy of the player who typed it; the
other copies answer "not allowed" 1.5 s later and Discord keeps the first answer.

Interfaces: inbox `fx ... srv=<server id>:<name>` (1.9.66), `drop u<user id>` / `drop g<server id>` (1.9.67).
Tests: test/t_server.lua (mod, 12 checks), test/t_bot.cs (HauntBot helpers via reflection, 21 checks; compile-checked
with mono mcs and a small WPF MediaPlayer stub, the real build is scripts\build-bot.ps1 on Windows).
