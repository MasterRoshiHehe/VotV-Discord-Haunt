# Discord setup (HauntBot)

HauntBot lets friends in your Discord server scare you. Only **you (the player)** run it, on the PC that runs the
game. Friends need nothing but Discord.

## Host: one-time setup (about 5 minutes)

1. Open <https://discord.com/developers/applications> and sign in. **New Application**, name it e.g. "Haunt".
2. Left menu **Bot** > **Reset Token** > **Copy**. Keep it secret: it logs in as your bot. You need no
   "Privileged Gateway Intents" (leave them off).
3. Start `HauntBot.exe` (from the HauntBot zip). Windows may say "Windows protected your PC" because the file is
   new and unsigned: **More info > Run anyway**. In step 1 of its window press **Paste**, then **Save token**. It is
   saved only on your PC (`%LOCALAPPDATA%\VotV\haunt_discord.txt`).
4. The invite page opens (or press **Add the bot to my server**): pick your server, **Authorize**. The bot needs no
   permissions.
5. In your server: **Server Settings > Roles > Create Role**, name it **Haunter**, and give it to the friends who
   may scare you. Server admins can always scare.
6. In any channel type `/haunt-panel` to post a button panel (admins only).

## Every session

1. Start the game (r2modman **Start modded**), load your save.
2. Turn **Haunt mod** on: F7 in flat play, or VR menu (hold left grip + B) > Haunt > Haunt mod.
3. Start `HauntBot.exe` and leave its window open. Close it to stop all Discord scares.
   "Start with the game" (ticked by default) makes HauntBot start hidden in the tray with Windows and stay connected to Discord
   (friends get "the game is not running" while you don't play), so you only do this once. Untick it to remove the Windows startup entry.

## Friends

- One command per price: `/spook1 type:<scare>` lists the scares that cost 1 Spook Point, `/spook2` the 2-point ones,
  and so on up to `/spook10` for the most expensive (a price with more than 25 scares gets `/spook2b` and so on).
  Each command's description shows what's in it. `/spook-random` sends a random scare. Or press a button on the
  panel. Only you see the answer ("Done", "Did not happen: fear
  budget too low", ...).
- **Soundboard:** join any voice channel of the server and play a soundboard sound (Discord's stock sounds, the
  server's own, or your other servers' sounds with Nitro). It plays in the player's game from a random spot
  around them. Friends hear it in Discord as usual. The player can stay in the call: with **Mute Discord during
  soundboard** on (Haunt menu, default on), HauntBot mutes Discord on the player's PC for those few seconds
  (voices too), so the player hears the sound only in the game. One sound per friend every 3 s reaches the game.
- `/voice clip:<file>`: attach an audio file (mp3, wav or m4a; record one on your phone). The first 10 seconds
  play from a random spot in the player's game.
- `/haunt-email subject:<line> text:<your words>`: the player gets an email in the game's own mail, from no
  sender. Type `
` in the text for a new line. Counts as a scare (Spook Points, cooldown, can be delayed).
- **Delay:** add `delay:` to any `/spook` command, `/voice` or `/haunt-email` (`30s`, `2m`, `1m30s`, up to 10 min) and it happens later instead
  of right away. Spook Points is checked when it happens. Up to 3 waiting scares per friend; `/haunt-cancel`
  cancels yours; PANIC cancels all. Change the limits with `max_delay=` (seconds, at most 840) and
  `queue_per_friend=` in `haunt_discord.txt`.
- `/haunt-email subject: text: [from:]`: `from:` picks which of the game's 10 email senders it shows (e.g. Dr_Bao,
  the boss, with his photo). Empty = the player's menu setting.
- `/haunt-pot type:<scare>`: open a fear pot. Friends press **+1 point** to chip in their own Spook Points; the
  scare happens as soon as the price is reached. `/haunt-vote first: second: [third:]`: friends put points on one
  scare; when time is up the one with the most points that reached its price happens. Nobody pays unless it happens.
  **Pool-only spooks** (marked POOL, 13-18 points) are bought only with `/haunt-pot`: when the price is reached a
  second friend (not the one who opened the pot) presses **Confirm**. One at a time, then a cooldown.
- `/haunt-notify on:True`: get a DM when a friend opens a pot or vote (with the buttons to join). Also DMs each new mission (a challenge that pays extra points). `on:False` stops it.
- `/haunt-iam [player:]`: tell the bot which player you are. **Every player who is also in the server should do this
  once**: you then never get pot DMs about your own game, can't join pots for yourself, and `/haunt-status` doesn't
  tell you who sent your waiting scares.
- `/haunt-ritual`: start a ritual. Everyone with the Haunter role can press **Join** within 30 s; enough friends
  unlock one big scare (which one stays a surprise). No Spook Points; it has its own cooldown.
- `/haunt-status`: is the game running, how much of **your** Spook Points is left. Every friend has his own
  Spook Points (same size and refill for everyone); cooldowns per scare are shared.
- Each friend can scare once every 10 seconds (change `cooldown=` in `haunt_discord.txt`). Spook Points,
  cooldowns and "max per minute" in the player's menu still apply to everyone.
- Admins only: `/haunt-panel`, `/haunt-panic` (stops everything and turns Haunt off).

## Stop it / remove it

- Close the HauntBot window, or turn **Allow Discord friends** off in the Haunt menu, or PANIC.
- To remove the bot for good: Developer Portal > your app > delete it. Delete
  `%LOCALAPPDATA%\VotV\haunt_discord.txt`.

## Something is wrong or the game crashed

Press **Bug report** in the HauntBot window. It saves `Haunt-bugreport-<date>.txt` on your desktop with versions,
settings, the last lines of the Haunt and HauntBot logs, UE4SS errors and Windows' crash records for the game. Your
Windows user name and anything that looks like a token are masked; the bot token is never read. Nothing is uploaded:
send the file to whoever runs the mod for you.

## Live voice (not possible yet)

Discord encrypts every voice call end to end (DAVE, required since March 2026), so a small bot like HauntBot can't
listen to someone talking live. Voice clips (`/voice`) are the closest thing for now.

## What HauntBot does on your PC

It connects only to Discord (including `cdn.discordapp.com` to download soundboard sounds and attached clips into
`%LOCALAPPDATA%\VotV\haunt_sounds\`), plays them with Windows' media player, writes lines like `fx flicker from=discord:Bob id=12` into
`%LOCALAPPDATA%\VotV\haunt_inbox.txt`, reads `haunt_status.txt` for the replies, and logs to `hauntbot.log` in the
same folder (no token, no message content). Its full source is `bot/HauntBot.cs`.
