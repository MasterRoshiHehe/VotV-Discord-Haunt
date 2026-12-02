# Haunting several players with one bot

One Discord bot (the host's) can haunt everyone in the group who plays at the same time. Each player runs the game
with Haunt **and** HauntBot on his own PC, because scares reach the game through a small file on that PC.

## Setup

**Host** (the person who made the bot, see DISCORD-SETUP.md):
1. In HauntBot, step 2: **Your name** = your own name (e.g. `Glarthon`). **All players (host)** = everyone who can
   be haunted, comma separated, yourself included (e.g. `Glarthon, Bob, Alice`). Press **Save**.
2. Send each player the bot token **privately** (a direct message, not a channel).

**Each other player:**
1. Install the mod (README) and start HauntBot.
2. Step 1: paste the token from the host and press Save token. Don't press "Add the bot to my server": it is
   already there.
3. Step 2: **Your name** = exactly the name the host typed for you. Leave **All players** empty. Press **Save**.

## Using it

- `/scare type:<scare> player:<name or everyone>`. Only that player's game reacts; with *everyone*, every player whose
  HauntBot is running does. Each answer starts with `[name]`.
- `/haunt-panel player:<name or everyone>` posts a button panel for that player (or for everyone).
- `/voice`, `/haunt-status` and `/haunt-panic` have the same player option (empty = everyone for status and panic).
- Fear budget, cooldowns, the surprise log, PANIC, soundboard muting and the game's test buttons stay separate per PC.
- The host doesn't need to be online. Only when the player list changes does the host start HauntBot once, so
  Discord gets the new names.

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
