# Changelog

## 1.4.0
- Scares 5 and 6 no longer vanish the moment they appear (the game removes them at once for a calm player; Haunt now
  keeps them until you see them). Random spot you can see from where you stand, distance range in the menu.
- HauntBot: friends can delay a scare or voice clip (`/scare type:... delay:2m`, up to 10 min); no delay = right away.
  `/haunt-cancel` cancels your waiting ones, PANIC cancels all. The HauntBot window lists waiting scares
  (only the count while Surprise is on).

## 1.3.0
- HauntBot is now a window instead of a command prompt: token (Paste / Save / open Developer Portal), Start / Stop,
  "Add the bot to my server", game status and fear budget, mute toggle, surprise log, PANIC.

## 1.2.1
- HauntBot first start explains every step, opens the Developer Portal (press O) and the invite page, Ctrl+V works.

## 1.2.0
- Mute Discord during soundboard (Haunt menu, on by default): HauntBot mutes Discord's sound on your PC while a
  friend's soundboard sound plays in your game, so you can stay in the voice channel and still be surprised.

## 1.1.0
- Discord soundboard in 3D: when a friend with the Haunter role plays a soundboard sound in a voice channel (stock,
  the server's own, or another server's with Nitro), it plays in your game from a random spot around you.
- `/voice clip:<audio file>`: a friend's voice clip plays from a random spot (first 10 s, adjustable).
- Both follow your head as you turn and walk (left/right and distance), respect the fear budget, cooldowns and PANIC.

## 1.0.0
- 15 scare types (list with spoilers: docs/SCARES.md). Random placement, distance, pitch and volume every time.
- Surprise mode: your menu shows numbers instead of scare names.
- Optional Discord companion HauntBot: `/scare`, button panel, Haunter role, per-friend cooldown.
- Fear budget, per-scare cooldowns, max per minute, PANIC.
