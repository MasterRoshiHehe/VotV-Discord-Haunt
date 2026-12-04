# Haunting from several Discord servers (study, 2026-12-04)

Question (user): can friends from different Discord communities all spook me?
Answer: **yes, and most of it already works today.** One thing is missing for safety: a list of servers you approved.
No code changed in this study. Checked: `bot/HauntBot.cs` 1.9.35 (Dispatch, RegisterCommands, PriceLoop,
MemberMayScare, OnInteraction, BusFind, pots/rituals), docs/DISCORD-SETUP.md, docs/MULTIPLAYER.md.

## How it works now (what matters here)

- HauntBot runs on **your** PC and logs in with **your** bot's token (`%LOCALAPPDATA%\VotV\haunt_discord.txt`).
  The token never leaves your PC. Friends only use Discord.
- Every server the bot is in sends `GUILD_CREATE`; HauntBot then registers the commands **in that server**
  (guild commands, `PUT /applications/<app>/guilds/<server>/commands`) and looks for that server's **Haunter** role.
- Who may scare is checked **per server**: Haunter role in that server, or admin of that server.
- Spook Points, cooldown and "last player picked" are keyed by the friend's **Discord user id**, which is the same
  in every server. So one friend in two servers still has one budget.
- Pots, votes, rituals and panels are buttons on a message, so they live in the channel/server where they were opened.

So: invite your bot into a second server (Developer Portal > your app > OAuth2 invite link, or the
"Add the bot to my server" button), make a **Haunter** role there, and `/spook` works there too.

## What does not fit yet

| # | Gap | Why it matters |
|---|---|---|
| 1 | **No server approval.** Any server the bot is in is trusted, and **admins of any server can always scare and PANIC.** | If the bot is "Public Bot" in the Developer Portal (the default), anyone who learns its id can add it to their own server, be admin there, and spook you or turn Haunt off. Biggest issue. |
| 2 | **#haunt-bus only in the first server found.** | The player board / cross-PC player list (several players on one bot) works through one server only. Fine if that is your home server; just needs to be chosen, not "first found". |
| 3 | Friends can't tell which server a scare came from (log, `/haunt-status` "waiting" list). | Moderation: if someone abuses it you can't see from which community. |
| 4 | Pots/votes/rituals count only people in the server where they were opened. | Fine as a "team = one server" rule. A cross-server pot would need the bus; not worth it. |
| 5 | Blocklist is missing (per friend or per server). | With many communities you need "this person / this server: no". |
| 6 | Same role name `Haunter` everywhere, same prices and cooldowns everywhere. | Fine for now; per-server price multiplier is a later nice-to-have. |

## Discord limits (from Discord's developer docs)

- **Under 100 servers: no verification needed.** At 100 a bot must be verified (owner ID check) to grow. Not
  an issue for friends' communities.
- No privileged intents needed (HauntBot uses GUILDS, GUILD_VOICE_STATES, GUILD_MESSAGES only for its own
  #haunt-bus messages; no Message Content).
- Guild commands update instantly per server. Limit: 200 command **creates** per day per server. HauntBot
  re-sends its commands when prices or the online player list change; with a handful of servers that's far
  below any limit. Global commands (one list for all servers) would save calls but can't hold a different
  player list per server and the bot already does guild commands, so keep them.
- Normal API rate limits: HauntBot already waits on HTTP 429 (`retry_after`).
- Inviting a bot into a server needs **Manage Server** in that server, so each community's owner/mod adds it.
  If "Public Bot" is **off**, only you (the app owner) can add it, and only to servers where you have Manage Server.

## Options

| Option | How | Effort | Notes |
|---|---|---|---|
| **A. Approved servers (recommended)** | Invite your bot into each community. HauntBot keeps a list of servers you approved; new servers wait for your OK in the HauntBot window. | Small: about half a day | No new network, no new program, token stays on your PC. |
| B. One hub server | Make one "Haunt" server, friends from all communities join it. | None (works today) | Simplest, but friends must join another server. Good fallback. |
| C. Relay / webhook bridge | A bot or webhook copies commands from other servers into yours. | Medium | Needs a second bot or a hosted service; webhooks can't receive slash commands. No gain over A. |
| D. Invite code without Discord | A web page / code in the app that talks to your PC. | Large | Needs a server on the internet or an open port on your PC: network surprise for the public build, abuse risk. Not recommended. |

## Recommended: A, rough build plan (one change per build)

1. **Approved servers list** in `haunt_discord.txt` (`servers=<id>,<id>`), shown in the HauntBot window:
   each server the bot is in with **Approve / Block / Leave**. A new server is "waiting": no commands
   registered there, any command answers "This server isn't approved by the player yet". Existing servers
   at first start of the new version = approved (nothing breaks for you).
2. **Home server** choice (for #haunt-bus and `/haunt-panic` by admins): admins of other servers can scare
   (if you want) but PANIC only from your home server or by you.
3. **Where it came from:** log and `/haunt-status` show the server name with each friend's scare (not the
   scare itself, no spoilers).
4. **Blocklist:** `/haunt-block user:` (home admins) and Block in the window, per friend and per server.
5. Docs: DISCORD-SETUP.md "Add more servers" section with exact clicks; tip to turn **Public Bot off**
   if you are admin in every server you use (then nobody else can add it at all).

## Privacy and safety

- Token: never shipped, never sent to friends' servers. Server owners only see a normal bot.
- No new network traffic: still only your PC to Discord. Public build unchanged in that respect.
- Friends' communities see your bot's name and commands; your player name shows in `player:` lists.
- The bot reads no chat messages in any server (only its own #haunt-bus posts).

## Questions for the user

1. Can admins of other servers scare without the Haunter role, or must everyone there have the role?
2. PANIC from other servers: only yours (home server), or any approved server's admins too?
3. Same prices everywhere, or should a "guest" server pay more (e.g. x1.5)?
4. Should the bot be "Public Bot" (community owners add it themselves, you approve in HauntBot) or private
   (you add it yourself, needs Manage Server there)?
