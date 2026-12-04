# Haunting several players with one bot

One Discord bot (the host's) can haunt everyone in the group who plays at the same time. Each player runs the game
with Haunt **and** HauntBot on his own PC, because scares reach the game through a small file on that PC.

## Setup

**Host** (the person who made the bot, see DISCORD-SETUP.md):
1. In HauntBot, step 2: **Your name** = your own name (e.g. `Glarthon`). Press **Save**.
2. Send each player the bot token **privately** (a direct message, not a channel).

**Each other player:**
1. Install the mod (README) and start HauntBot.
2. Step 1: paste the token from the host and press Save token. Don't press "Add the bot to my server": it is
   already there.
3. Step 2: **Your name** = your own name. Press **Save**.

Nobody types anyone else's name. The `player:` choice of the `/spook` commands lists only the players whose HauntBot is
running right now (1.9.33). This needs the `#haunt-bus` channel (see Player board below); without it each HauntBot only
knows its own name.

## Using it

- `/spook type:<search> player:<name or everyone>` searches every scare at any price (1.9.33): type a word, pick from the list.
- `/spook1` ... `/spook10` (one per price) `type:<scare> player:<name or everyone>`. Leave `player:` out and it goes to the player you
  picked last time (HauntBot remembers it per friend, in `hauntbot_targets.txt`). Only that player's game reacts; with *everyone*, every player whose
  HauntBot is running does. Each answer starts with `[name]`.
- `/haunt-panel player:<name or everyone>` posts a button panel for that player (or for everyone).
- `/voice`, `/haunt-status` and `/haunt-panic` have the same player option (empty = everyone for status and panic).
- Spook Points are per haunter, not per player (1.9.36): one wallet for every player you haunt, shared through
  `#haunt-bus` (newest wins) and kept across restarts. Cooldowns, the surprise log, PANIC, soundboard muting and the game's test buttons stay separate per PC.
- The host doesn't need to be online.
- A player drops out of the board about 40 s and out of Discord's `player:` list about 2 min after their HauntBot stops (1.9.35). Renaming replaces the old name (each PC has a
  fixed id, `player_id` in hauntbot.txt). Picking someone who is not online says so and lists who is.

## Player board (HauntBot 1.9.4)

The **Player board** button turns the HauntBot window into a live list of every player on the bot, with buttons for
scares, in-game emails and PANIC. One-time setup by the server owner: make a **private** text channel named
`haunt-bus` (Server > Create Channel > Private), and add the bot to it with View Channel, Send Messages and Read
Message History. Then each player presses Stop and Start in step 2. Each HauntBot keeps one message there with its
game's state and updates it every 10 s; scares from the board are short messages that the right HauntBot runs (the
same way as a friend's /scare: budget, cooldowns and waiting while asleep apply) and that are deleted after 30 s.

## Fear pots and votes (1.9.7)

Kept secret from the player being haunted. Pot messages go only to the friend who started it (a message only
they see) and by DM to friends who typed `/haunt-notify on:True`. Every player types `/haunt-iam player:<own name>`
once, so they are never told about pots for their own game. The pot lives in the haunted player's HauntBot (it
writes nothing about it in its window). Other players' Player boards show open pots, which travel hex-encoded
through `haunt-bus`, so a glance at that channel shows nothing readable.

## How it works, and the one thing to know

Every HauntBot logs in as the same bot. Discord sends each command to every running copy. A copy only acts when the
command names its player or *everyone*. The first copy to answer Discord shows the reply, and the others add theirs
as extra messages. No server, no open ports, no new service: HauntBot still talks only to Discord (and GitHub, if
updates are ticked).

**The bot token is shared with the players.** Anyone who has it can log in *as the bot*. They can use it wherever
the bot was invited: post messages where the server lets it, see the server's channel and role list and who is in
voice channels, and change or remove its commands. They can't read your messages, and they can't log in as you. So:
- Only give it to friends you trust, and only in a private message.
- If it leaks, or a player leaves the group: Developer Portal > your app > Bot > **Reset Token**. Paste the new
  token in your HauntBot and send it to the players who still play. The old one stops working at once.
- Keep the bot's server permissions at none (the "Add the bot" link asks for none).

## Not tested yet

Running several copies at once needs two PCs and a friend. The routing logic has an offline self-check. Discord's
"every copy receives every command" behaviour is well documented by bot developers, but not yet proven with
HauntBot. If a command reaches the wrong player, or nobody, check `%LOCALAPPDATA%\VotV\hauntbot.log` on each PC.
