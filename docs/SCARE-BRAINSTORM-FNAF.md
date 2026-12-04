# Haunt: scare brainstorm from Five Nights at Freddy's (2026-12-04, ideas only, not built)

Sources: Game Developer "Fear Complex: how FNAF overcomplicated its scares", Wikipedia FNAF series page, FNAF wiki (Scooping Room, Breaker Room), Gamepressure UCN guide (characters, temperature/ventilation), speedrun.com FNAF3 mechanics guide, Sportskeeda "escape the Mimic" (Secret of the Mimic), plus the games from memory: FNAF 1-4, Sister Location (SL), Pizzeria Simulator (FFPS), Ultimate Custom Night (UCN), Help Wanted 1/2, Security Breach + Ruin, Into the Pit, Secret of the Mimic. Feasibility is a first guess, not checked against the dumps (DECOMPILE RULE applies before any build). Haunt rules apply: no damage, no camera moving, save-safe, PANIC undoes it, nothing permanent. Ideas already in SCARES.md (33 dont_look, 34 mannequin, 36 eyes, 51 lights_toward, 52 dont_move, 55/56 flicker reveal, 31 lockdown, 48 vent_doll ...) or the other brainstorms are left out.

## What FNAF does (mechanic types)

| Type | How FNAF uses it | Games |
|---|---|---|
| **Resource denial** | One meter everything drains (power); running out = lights die, doors open, the enemy comes. Flashlight battery, music box wind, oxygen/ventilation | FNAF1 power, FNAF2 flashlight + music box, FNAF3 vents, UCN power/temperature |
| **Audio as information** | You can't see it, you hear it: kitchen clatter (camera is audio-only), breathing at a door, footsteps, a laugh, a tune that slows | FNAF1 Chica/Freddy, FNAF4 doors, SL Ballora, FFPS |
| **Audio lure / noise** | Play a sound to pull it somewhere else; every noise you make draws it in (noise meter) | FNAF3 audio lure, FFPS noise meter + motion sensor, Mimic speaker standees and wind-up mice |
| **Lights and cameras** | The thing is only seen through a limited window (door light, camera, flashlight beam). It moves when you are not looking, freezes when you are | FNAF1-3 cameras, FNAF2 hall flashlight, FNAF4 flashlight timing, SL Funtime Auditorium |
| **Movement rules** | Each enemy has one learnable rule: rushes if not watched (Foxy), only stopped by a closed door, by a mask, by staying still in the dark, by catching it before it reaches a mark | FNAF1 Foxy, FNAF2 mask, FNAF4 Plushtrap, SL Ballora, Security Breach Sun/Moon |
| **Disguise / the friendly one turns** | Something harmless becomes hostile when lights go out; a costume hides the real thing; a guide lies to you | SB daycare, SL Circus Baby, Secret of the Mimic, Into the Pit |
| **Hallucinations** | Faces and figures that can't hurt you, flashed when a system fails or at random | FNAF1 Golden Freddy, FNAF3 phantoms (vent failure), FNAF4 Nightmare, Help Wanted Glitchtrap |
| **System failure + reboot** | A system breaks at a bad time; fixing it takes 10-15 s of being vulnerable | FNAF3 maintenance panel, SL breaker room, FFPS office tasks |
| **Countdown to safety** | Survive until 6 AM; clock chimes; the relief of the bell (and its betrayal) | All night games, FNAF4 clock chimes, FNAF1 power-out tune |
| **The voice** | A calm recorded voice explains rules, then gets cut off mid-message | FNAF1 Phone Guy (night 4), SL HandUnit, FFPS tapes |
| **Hide and wait** | Get into a closet or behind a door and wait while it searches | FNAF4 closet, SB lockers, Mimic lockers, Help Wanted Night Terrors |

The Game Developer piece's lesson for Haunt: the scariest FNAF is the simplest one. One rule per spook that the player learns instantly beats several systems to juggle.

## Suggested spooks for Voices of the Void

Cost = points (1-20; 12+ only through a pot). Work = rough effort.

| # | Spook | What happens | From | Cost | Feasibility (what it touches) |
|---|---|---|---|---|---|
| 1 | **Back from the screen** | When the player leaves a computer (stops using it), a figure stands in the room behind them for ~1 s, gone when looked at. Never twice in a row | Help Wanted Glitchtrap, SB Vanny | 4 | Medium. Needs the game's "using computer" state (check dumps), shadow figure spawn + look check from 5/33 |
| 2 | **Breathing behind the door** | Heavy breathing on the other side of a closed door near the player. Open it while it breathes: lights die + sting. Leave it shut 10 s: steps walk away | FNAF4 doors | 4 | Easy-medium. door_C.isOpened, breath sound placed behind the door (doorside 28 math), flicker + sting |
| 3 | **Noise meter** | 5-min session: running, slamming doors, dropping items fill a hidden meter (friends see it in /haunt-status). Full = bangs on the nearest door, then a small HUNT. Quiet = it fades | FFPS noise meter | 6 | Medium. Reactive signals (isRunning, speed, door_C events, drops), status key, HUNT reuse |
| 4 | **Runner** | Fast footsteps sprint down a corridor toward the player. A closed door between them: 3 hard bangs on that door, then silence. Open path: sting at 1 m, nothing there | FNAF1 Foxy | 6 | Medium. Path/door check between sound and player, stalker 9 sound code, door_C state, sting 7 |
| 5 | **Showtime** | Only during a real or Haunt power cut: a music-box tune plays from a doorway, two eyes blink in the dark there in time with it, tune stops, 3 s silence, sting, power back | FNAF1 power out | 6 | Medium. Hooks power 11/blackout; eyer 36 (harmless) or eye glow; needs a music-box clip (game sound or CC0, credit) |
| 6 | **Wake-up visitor** | After the player sleeps, a figure stands at the foot of the bed for 1-1.5 s on waking, gone with a breath | FNAF4 Nightmare, Help Wanted Night Terrors | 4 | Easy-medium. Wake event (sleep queue already exists), figure spawn in front, look check |
| 7 | **Toy in the dark** | A small doll appears 10 m away in the dark. It moves closer only while the flashlight is off or pointed away. Hold the beam on it 3 s: it falls over and is gone. Reaches 1 m: sting | FNAF4 Plushtrap, SB Faz-Cam | 5 | Medium. Doll model from vent_doll 48, flashlight on + aim check, mannequin 34 step logic |
| 8 | **Kitchen clatter** | Pots, cupboards and cutlery clatter in the kitchen while the player is elsewhere; stops dead the moment they enter or look in | FNAF1 Chica | 2 | Easy. Sound at kitchen spot, room/look check to stop. Differs from tease fridge slam: continuous, then silence |
| 9 | **Lying guide** | An email says something calm and useful ("kitchen lights tripped, please check"). The kitchen lights really are off; when the player gets there, a scare waits (figure in the dark, breath, sting) | SL Circus Baby | 5 | Medium. Email 14, switch flip 10 on the named room, arrival trigger, existing scare as payoff |
| 10 | **Wind the box** | A slow music-box tune starts near the player's desk. Standing next to it keeps it playing; walk away and it slows and detunes. If it stops: lights out + figure behind. Ends after 60-90 s | FNAF2 Puppet | 7 | Medium. Clip + pitch control, distance check, HUNT-lite payoff. Clear rule, no UI needed |
| 11 | **Shut yourself in** | 3 far knocks, then steps searching the base for 30-40 s. Player in a room with all doors shut: steps pass, a handle rattles once, gone. Not: sting behind them | FNAF4 closet, SB/Mimic lockers | 8 | Medium-hard. Room enclosure check (doors of the player's room), stalker steps, door rattle (lockdown wiggle) |
| 12 | **Lights off, it's passing** | A slow dance tune passes from one side of the player to the other over 20 s. Flashlight on during it: the tune stops, sting at the head. Flashlight off: it fades | SL Ballora | 5 | Easy-medium. Moving 3D sound, flashlight state. Rule differs from dont_move 52 (light, not movement) |
| 13 | **Hello?** | A child's "hello?" and giggle from a dark corner, then the flashlight won't turn on for 15-20 s | FNAF2 Balloon Boy | 4 | Medium. Flashlight disable/restore on every exit; needs a child voice clip (check game sounds) |
| 14 | **Static that follows** | Radio static starts in one room, then moves room to room toward the player, loudest when it is in their room; turning on the lights there stops it | FNAF2 Mangle, UCN Phantom Mangle | 3 | Easy-medium. Game's noise_loop (user likes it), room-to-room path, light state check |
| 15 | **Cut-off message** | A calm work email arrives in 3 parts over 2 min. The third stops mid-sentence; a bang and the lights flicker | FNAF1 Phone Guy night 4 | 3 | Easy. Email 14 chain via delay queue, bang 23, flicker 2 |
| 16 | **Slumped in the chair** | Coming back to the desk, something sits slumped in the player's chair; it is gone when looked at for 1 s or approached, with a garbled laugh | FNAF1 Golden Freddy | 5 | Medium. Chair location, seated model (doll or mannequin item as stand-in), look check |
| 17 | **Present** | A gift-like box (or toy) appears on the desk. Pick it up: a jingle, lights stutter, sting. Ignore it: gone later | FFPS lure / salvage | 3 | Easy-medium. Spawn 4 item, grabbed check (stakes "found"), restore |
| 18 | **The friend turns** | During a blackout or power cut, the player's own robot companion (Kerfur, if owned) turns to face them with red/dark eyes and follows a few steps. Lights back: normal | SB Sun/Moon | 5 | Check. Kerfur actor + eye material in dumps; never change its saved state |
| 19 | **Echo of you** | 10-20 s after the player closes a door, flips a switch or drops something, the same sound replays from a room behind them | Secret of the Mimic (copies sounds) | 3 | Easy-medium. Log the player's recent sound events, replay at another spot. Differs from 49 (live steps) |
| 20 | **Drone sighting** | While the player views through the drone, a figure stands near the base in the feed; gone when they come back | FNAF3 Springtrap on cameras | 4 | Check. Drone camera state, figure at a spot only visible from the drone |
| 21 | **Countdown chimes** | A clock chimes 6 times, 5 s apart; one light near the player goes out with each chime; after the 6th, 3 s dark, then all back. Sometimes a figure stands where the last light was | FNAF4 clock, FNAF 6 AM | 5 | Easy-medium. Chime clip (game clock sound? check), lights_toward 51 style; never touch the game clock |
| 22 | **Vent failure** | A loud warning beep, a hiss, then 30 s of "hallucinations": short screen pulses with a face, whispers, the breath at the head. Stops when the player flips any light switch twice | FNAF3 ventilation | 5 | Medium. Screen pulse from sting 7, whisper 8, switch event watch. No real system broken |
| 23 | **Eyes on the feed** | A friend's spook shows two eyes in the drone or computer camera feed of a dark room the player isn't in | FNAF2 hallway light | 3 | Check. Only if the game has a camera feed the mod can place things in front of |
| 24 | **Toreador walk** | During Showtime (5) or a pooled blackout: heavy slow steps cross the room in time with the tune and stop beside the player | FNAF1 Freddy | 12, pool only | Medium. Add-on to 5, stalker steps synced to the clip |
| 25 | **Night shift** | Pool-only session: for 3 min, friends' scares cost 1 less; ends with a calm chime ("6 AM") and lights back. 30 s later one last breath | All FNAF nights | 14, pool only | Medium. Discount window in the bot, chime clip, fake_safe 50 as the last beat |

## Top 10 (scare per effort, fits VotV)

1. **Back from the screen** (1): VotV is a computer game; the moment you turn away from the screen is the moment you're blind.
2. **Breathing behind the door** (2): one clear rule, uses real doors, scary without anything visible.
3. **Noise meter** (3): stakes and anti-habituation; player learns to move quietly; friends watch it fill.
4. **Runner** (4): rule "close doors" is instinctive; the bang on a closed door is a great payoff.
5. **Showtime** (5): the classic FNAF moment, built on power cuts Haunt already has.
6. **Wake-up visitor** (6): sleep is a VotV routine; short, cheap, fits the existing sleep queue.
7. **Toy in the dark** (7): flashlight becomes the weapon; clear win/lose.
8. **Kitchen clatter** (8): cost 2, easy, pure audio, great for random mode.
9. **Lying guide** (9): turns the game's own email into a trap; makes every email suspicious.
10. **Wind the box** (10): simple rule, tension over 60-90 s, clear failure.

## Never
Real power or save changes outside pool-only rules, real input locks, forced camera moves, damage or fake death screens, loud jumpscares without the volume cap, anything copied from FNAF (characters, music, art, voice lines): only the mechanics. Clips must be the game's own sounds or free (credited).

## Next
User picks; picks go in IDEAS.md; coordinator starts a build thread (one spook per build, check dumps first).
