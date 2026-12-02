# Haunt: scare list (SPOILERS)

## Menu numbers (surprise mode shows only these)

| # | Scare | Cost | Cooldown | What happens (random every time) |
|---|---|---|---|---|
| 1 | sound | 1 | 8 s | Whisper, footsteps, scream, sob, laugh, metal, snap, shuffle, crackle or bang, 2-25 m away, any direction |
| 2 | flicker | 2 | 30 s | Lights within reach: blinks, a 2-10 s blackout (bulb may spark) or a dying light |
| 3 | door | 2 | 30 s | A plain door 3-20 m away slams shut or opens |
| 4 | spawn | 2 | 20 s | A creepy item 1.5-3.5 m behind you |
| 5 | figure | 3 | 60 s | The game's shadow figure (or Kel) 8-25 m away, watching |
| 6 | ghost | 3 | 60 s | The game's ghost 6-20 m away, walks, whispers, fades |
| 7 | sting | 2 | 45 s | The game's jump-scare sting and screen pulse (no sanity lost) |
| 8 | breath | 1 | 30 s | Whisper 40-70 cm behind your head |
| 9 | stalker | 3 | 60 s | Footsteps walk from 12-22 m to right behind you over 6-11 s; sometimes a breath after |
| 10 | switch | 2 | 60 s | The nearest room's light switch flips off (stays off until you switch it on) |
| 11 | power | 3 | 120 s | Base lights power off for 5-20 s, then back |
| 12 | throw | 2 | 30 s | A loose item 1.5-6 m away gets flung sideways (never at you) |
| 13 | knock | 1 | 30 s | 2-4 knocks, or the doorbell, at a door near you |
| 14 | email | 1 | 120 s | An email from nobody |
| 15 | hunt | 8 | 300 s | 18-28 s: stuttering lights, heartbeat speeding up, footsteps closing in, blackout, a figure right in front of you, sting. Never in random mode |

| 16 | soundboard | 1 | 2 s | Discord only: a friend's soundboard sound from a random spot, follows your head |
| 17 | voice | 2 | 20 s | Discord only: a friend's `/voice` clip (first 10 s) from a random spot |
| 18 | lights_out | 4 | 180 s | Every lit room with a wall switch within the reach (default 30 m, Haunt > Scare types > More scare types > Scare types 18-25 > Scare 18 reach) gets its switch flipped off with the game's own switch (click, switch flips). Stays off until you switch it back on |
| 19 | trip | 8 | 600 s | You fall over with the game's own ragdoll (like the ragdoll key) and get up after 4-7 s. Never when sitting, driving, on a ladder, climbing, in water, in a menu/screen, asleep, or with no ground within 2 m around you (drop edge). No damage. Never in random mode. PANIC gets you up |
| 20 | flashlight_flicker | 2 | 45 s | Your flashlight blinks / blacks out in the Flicker page's style, then is exactly as the game has it. Only when the flashlight is on |
| 21 | tip | 2 | 40 s | A loose item 0.6-2.3 m above the floor, 1.5-7 m away, slides off its shelf towards you (never thrown at you, just tipped off) |
| 22 | moved | 2 | 90 s | A loose item behind you (that you are not looking at and was not on screen) turns 70-160 deg and shifts 25-50 cm. Notice it when you turn round |
| 23 | bang | 1 | 30 s | 1-3 loud bangs (door hit / metal / bang) from another room 8-18 m away, behind a wall |
| 24 | cupboard | 2 | 30 s | One kitchen cupboard, fridge/microwave door or locker within 15 m opens by itself (half the time it slams shut again 1.5-3.5 s later), or an open one slams shut. Slams 40% louder |
| 25 | cupboards | 5 | 120 s | 3-6 cupboards, fridge doors and lockers within 15 m open one after another, then each slams shut 1.2-2.5 s later. Slams 40% louder. Needs at least 2 nearby |

Fixed in 1.5.0: scare 11 (power cut) left every room switched off after the power came back (the game's own
`trigger_lightRoot.powerChanged` switches all rooms off on power loss and never back on). Haunt now saves each room's
switch state before the cut and puts it back afterwards (also on PANIC and when the mod is turned off).

Ideas checked and not added (1.5.0): a door slamming/creaking open (already scare 3), a whisper or breath right
behind you (already scares 1 and 8), an electronic device turning on by itself (`prop_radio` has no logic, the
`prop_radioNew` / `prop_tv2` ones need internet media links, cords and channels, so no safe, restorable toggle).

Added in 1.6.0 (21-25): uses only the game's own functions. Lockers: `locker_C.open(bool)` (the game's timeline and sound; skips locked/blocked ones, the lockerguy locker, scripted lockers and `locker_death`). Cupboards and fridge/microwave doors are `prop_swinger_C` hinge doors: `open(false)` frees the hinge, an angular push swings them, and the game's own tick latches them shut with its close sound. Wardrobes and drawers are UI-only containers with no door to move, so they are skipped. Nothing moves the camera, no damage, items you hold are never touched. PANIC / mod off stops pending slams and resets volumes.

Test buttons use fixed placement; everything else is random each time.

# Research (2026-12-02)

Where the ideas came from:
- **Phasmophobia:** ghost events and hunts. The ghost shows itself, whispers and breathes, lights blink and footsteps
  get louder during a hunt, doors slam, light switches flip, the breaker trips, things get thrown, ghost writing.
- **Daylight** (the Twitch horror game): viewers type words to trigger screamers, light flicker and sounds.
- **Crowd Control / VotV Chaos Mod:** each effect has a price, a cooldown and a "chance" mode.

What VOTV can already do (from the dumps). The game has its own **sanity hallucination system**
(`ticker_lightsanity_C`), and every part of it can be called on its own:

| Game function | What it does |
|---|---|
| `trySpawnFigure(1, npc_insanity_genericFigure_C)` | Smoky shadow figure with glowing eyes stands somewhere near you, whispers, and dissolves when you look at it |
| `trySpawnFigure(1, npc_insanity_genericKel_C)` | Same, as Kel |
| `trySpawnGhost(1)` | Ghost appears, whispers, walks, disappears |
| `scare(0)` | Game's scare sting (`scare2_Cue`) plus a screen pulse. 0 = no sanity lost |
| `playFootsteps(radius, height)` | Footsteps that match the floor (grass, metal, wood) around you |
| `spawnInsanityProp()` | The game's "a thing moved" event (takes a prop from near the panels) |
| `heartbeat()` | Heartbeat sound |

All of these respect the game's own rules (`rule_entities`, `rule_sounds`). None of them hurt you.

## Ranked (scare value vs work). All of 1-10 and 12-13 built in 1.0.0; 11 (PC typing) not built

| # | Scare | Scare | Work | How |
|---|---|---|---|---|
| ✓ | Whisper / footsteps / scream / laugh from a direction | High | Done | build 1 |
| ✓ | Flicker: blinks / blackout / dying light | High | Done | build 2 |
| ✓ | Door slams or opens | High | Done | build 1 |
| ✓ | Creepy item behind you | Med | Done | build 1 |
| 1 | **Shadow figure** watching you (the game's own) | Very high | Easy | trySpawnFigure |
| 2 | **Ghost** walks past and whispers | Very high | Easy | trySpawnGhost |
| 3 | **Jump sting** (sound plus screen pulse) | High | Easy | scare(0) |
| 4 | **Stalker**: footsteps start far away and walk right up behind you, then stop | Very high | Medium | our sounds in steps |
| 5 | **Breath in your ear** (whisper 0.5 m behind your head) | High | Easy | our sound |
| 6 | **Light switch flips off**: the room stays dark until you switch it back | High | Easy | lightswitch / light group isActive |
| 7 | **Power cut**: base power off for 5-20 s, then back on | High | Medium | setPower, restore old state |
| 8 | **Thrown object**: a small item near you gets flung | High | Medium | impulse on a nearby prop |
| 9 | **Knock or doorbell** at the nearest door | Med | Easy | doorbell / doorImpact sound at the door |
| 10 | **HUNT** (Phasmophobia style): 20-30 s of blinking lights, heartbeat, footsteps closing in, a figure at the end, then silence. Never hurts you | Extreme | Medium | combo of 1-7 |
| 11 | Ghost typing on the base PC | High | Check | event_consoleWrite |
| 12 | Creepy email from "???" | Med | Easy | addEmail |
| 13 | Heartbeat during other scares | Med | Easy | heartbeat() |
| later | Discord friends' own sound clips from a direction | Very high | Hard | own audio player |
| later | Fog rolls in / red sky | Med | Check | daynightCycle.fogEvent, spawnRedSky |
| never | Killer wisps, story events, damage, teleport, deleting items | | | soft-lock or save risk |

Proposed builds (one per test): **3** = 1, 2, 3, 5. **4** = stalker, switch flip, power cut. **5** = thrown object,
knock, email. **6** = HUNT. **7** = Discord bot.
