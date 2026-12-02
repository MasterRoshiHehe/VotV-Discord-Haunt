# Haunt: big scares like HUNT (research, 2026-12-02)

> SPOILERS. This file is for the friends who run the scares, and for the build threads. The player should not read it.
> Research only: nothing here is built. Every idea follows the Haunt rules: no damage, no camera moving (VR sickness),
> save-safe, undone by PANIC and mod off, an on/off row and a test row each, never picked by random mode when cost ≥ 6.

## 1. How HUNT works today (main.lua `fx_hunt`)
18-28 s timeline built from smaller pieces:
- light groups within `flicker_radius` stutter (off 0.05-0.5 s, on 0.15-1.6 s), then a 2.5 s blackout;
- 2D heartbeat that speeds up (1.1 s → 0.45 s) and gets louder;
- `stalk()` footsteps from 25 m to 2.5 m behind;
- just before the lights come back: shadow figure or Kel 3-4.5 m in front; then `scare(0)` sting; silence.
Cost 8 of a 10-point budget, cooldown 300 s.

What makes it work (and what the new ones should copy): a long build-up the player can read (lights, heartbeat,
steps), a clear peak, then silence. The player knows "something is coming" but not where.

## 2. Game systems found in the dumps that can be reused
| System | File (dumps/blueprints/…) | Use | Danger |
|---|---|---|---|
| Hallucination corpse that **walks to the player** (`MoveTo` player, attacks at 2 m, dissolves after 60 s) | objects/npc/npc_insanity_corpse | a real chaser | its attack spawns `focusPlayer_C` (turns the camera) and `scare(0.05)` (sanity). Must be removed at ~2.5 m or its attack timer cleared |
| Door jam (`jam(autoCancel)`, `jamCancel(duration)`, `openJammed` wiggle) | objects/door | doors refuse to open | `jammed` is saved with the door: always undo |
| Alarm lamp `setActive(bool)` | objects/alarmLamp | red spinning lights | saved actor (`actor_save_C`): restore old state |
| Lightning: `daynightCycle.ligh()` flashes the `lightning` sky light + `thunder_Cue` | objects/misc/daynightCycle | flash reveal | bright flash: photosensitivity toggle |
| Eyes in the dark `eyer_C` (two glowing eyes, grin `showTeeth()`, `isLooking()`, dash) | objects/eyer, tickers/ticker_eyers | watcher | `killsphere` does 60 damage, and it opens `ui_blackout` (2D). Needs collision off and dash blocked, or only its look copied |
| Vent crawling sounds `footstepVent_Cue`, `break_metal_1`, `eff_metalBreak` | objects/ventCrawler | something in the ceiling | never spawn `ventCrawler` itself: it is a story event (`setEvent`, opens/locks base doors). Use the sounds only |
| Mannequin props `prop_mannequin`, `prop_mannequin1`, `prop_poseableMannequin` | objects/ | moves when unseen | spawned props get saved: destroy them at the end |
| Ghost detector reacts to any actor with `comp_paranormal` (overlap sphere, strength / distance) | components/comp_emf, prop_gdetec | invisible presence | none known; only scary if the player owns the detector |
| Zombie with `damage = 0` | objects/npc/npc_zombie_noDmg | fast chaser (runs 1000) | it's a saved character, still plays hit sounds/knockback logic; **check** |
| Fog events `fogEvent()`, `superFogEvent()`, `blackFog_C` (2D `blackFog_thump`) | daynightCycle, blackFog, superFog | fog rolls in | game events, may spoil lore or do more than fog: **check** before use |
| Red sky `redSkyEvent.set(isred)` (swaps sky colour curves) | objects/redSkyEvent | omen | lore event, likely a spoiler for a new player |
| Footsteps that match the floor, `heartbeat()`, `scare(0)`, `trySpawnFigure`, `trySpawnGhost` | tickers/ticker_lightsanity | already used by Haunt | – |

## 3. Horror references used
- **Phasmophobia hunts**: lights blink, footsteps, the ghost's voice, doors lock, electronics go wild, a "cursed" hunt with no warning. EMF/detectors react before a hunt.
- **SCP-173 / Weeping Angels**: it only moves when you don't look. A rule the player can learn = agency = dread.
- **Lethal Company Bracken**: stands behind you; staring at it too long makes it attack. **Skinwalkers mod**: monsters speak with your friends' recorded voices.
- **Five Nights at Freddy's**: power runs out, a melody plays in the dark, eyes in the doorway.
- **P.T. / Paranormal Activity**: long nothing, one wrong thing, the false alarm. Silence is a tool.
- **Dead by Daylight**: heartbeat "terror radius" tells distance.
- **VR horror rules** (Phasmophobia VR, The Exorcist VR, Layers of Fear VR): personal space under 1 m is the strongest trigger; sound behind the head beats anything in front; never take over the camera; flashes are worse in a headset.

## 4. Ranked ideas
Fear cost uses the current 10-point budget. "Feasibility" = how much is already in the game or in Haunt.

### 1. THE CHASE (HUNT variant) ★ best
- **Theme:** it doesn't just appear, it comes for you.
- **How:** HUNT build-up (lights, heartbeat). Then `npc_insanity_corpse` spawns 12-18 m away on the navmesh, walks to the player with its own steps and moan. Lights stay dark except blinks. Haunt checks its distance every 0.1 s; at 2.5 m (or when the player hides behind a closed door for 5 s) it dissolves, sting, lights back.
- **Cost:** 9. Cooldown 600 s.
- **Feasibility:** high. Spawning goes through `trySpawnFigure(1, npc_insanity_corpse_C)` (it is a subclass of the figure Haunt already spawns), or a direct spawn.
- **Risks:** its attack turns the camera (`focusPlayer_C`) and costs sanity: Haunt must clear `timerhandle_attack` right after spawn and end it before 2 m. Navmesh may not reach inside every room (fallback: normal HUNT ending).

### 2. FALSE HUNT (HUNT variant) ★ cheapest high impact
- **Theme:** paranoia. Full HUNT build-up, and then... the lights come back. Nothing. 20-40 s later one knock.
- **How:** `fx_hunt` without the figure and sting; optional single knock later.
- **Cost:** 4. Cooldown 300 s (shares HUNT's cooldown so they can't be told apart).
- **Feasibility:** very high (a flag in `fx_hunt`).
- **Risks:** none. Overuse makes the real HUNT less scary: cap at 1 per 2 real ones.

### 3. LOCKDOWN (HUNT variant)
- **Theme:** Phasmophobia "the doors lock".
- **How:** at the start, every door within 15 m closes and jams (`doorClose(true)` + `jam(false)`), alarm lamps in the base turn on, then normal HUNT. The door wiggles when tried (`openJammed`). At the end: `jamCancel`, doors and lamps back to their old state.
- **Cost:** 10 (whole budget). Cooldown 900 s.
- **Feasibility:** medium. Door functions exist; need the list of doors (Haunt already finds doors for the door scare).
- **Risks:** `jammed` is saved with the door: Haunt must undo on end, PANIC, mod off, quit, and ideally before any save. A player who was outside may be locked out for 30 s: never jam the door the player is standing in.

### 4. STORM REVEAL
- **Theme:** lightning shows what is out there.
- **How:** 3-4 lightning flashes (`ligh()` + thunder) 4-8 s apart. On each flash a figure stands outside, closer every time (20 m, 12 m, 5 m, at the window/door). The last flash shows nothing. Works best at night and outside or near windows.
- **Cost:** 6. Cooldown 300 s.
- **Feasibility:** medium. Need to check `ligh()` does only the flash (no strike damage, no rain change), and timing the figure spawn to the flash frame.
- **Risks:** bright flashes in VR: setting "allow flashes" (default on, off for sensitive players). Daytime it does little: only offered at night.

### 5. DON'T LOOK (rule-based)
- **Theme:** Bracken / Weeping Angel. It's behind you. Don't turn around.
- **How:** whisper behind, then a figure stands 1.5 m behind the player. If the player looks at it for over 2 s: lights die, sting, it's gone. If they don't look for 15 s: a breath, footsteps walking away, done. Friends get the result in Discord ("they looked").
- **Cost:** 5. Cooldown 180 s.
- **Feasibility:** high. Figure spawn and look check already exist in Haunt (ghost uses 35°, 1.5 s).
- **Risks:** none beyond the figure's own. The rule only becomes scary after it's been learned: works better the second time.

### 6. THE MANNEQUIN
- **Theme:** SCP-173. It moves when you don't see it.
- **How:** a mannequin prop appears 10-15 m away facing the player. Each time it's off screen for 1 s it jumps 2-3 m closer, turned toward the player, with a scrape sound. 4-6 jumps. The last one is right behind; when the player turns, it's gone.
- **Cost:** 6. Cooldown 300 s.
- **Feasibility:** medium. Prop spawn exists in Haunt; "off screen" can use `WasRecentlyRendered` or the look angle.
- **Risks:** props are saved: Haunt must destroy it on end/PANIC/mod off and freeze its physics (no knocking the player). The game has its own mannequin event: keep ours visibly different or ask before using, since the user hasn't met them yet.

### 7. IN THE CEILING
- **Theme:** something crawling in the vents above you.
- **How:** vent crawling steps (`footstepVent_Cue`) move along the ceiling 3 m above, from one end of the room to above the player's head over 8-12 s, stop, silence 3 s, then a metal break sound and sparks (`eff_metalBreak`) right above, and a small item drops from the ceiling.
- **Cost:** 5. Cooldown 240 s.
- **Feasibility:** high (sounds + particle + existing spawn). Only inside rooms with a ceiling (line trace up).
- **Risks:** never spawn the game's `ventCrawler` actor (story event). Dropped item must not hit the player hard.

### 8. EYES IN THE DARK
- **Theme:** FNAF / something watching from the dark.
- **How:** during a power cut or blackout, two glowing eyes appear in a doorway 6-10 m away. When looked at, they grin (teeth) and the eyes close. They reappear one doorway closer. Lights back = gone.
- **Cost:** 7 (with the power cut). Cooldown 600 s.
- **Feasibility:** medium-low. `eyer_C` has the look, but its kill sphere does 60 damage and it opens a 2D blackout screen. Safer: copy its eye particles and teeth mesh onto a Haunt actor without the logic.
- **Risks:** damage if the real actor is used unmodified. Needs most testing of all ideas.

### 9. THE MIMIC (Discord)
- **Theme:** Skinwalkers. Your friend's voice, from where nobody is.
- **How:** a friend's `/voice` clip plays behind a closed door near the player, then a knock, then the door opens on its own. Nothing there. Or the voice comes from the stalker's last step.
- **Cost:** 5. Cooldown 120 s.
- **Feasibility:** high (voice + knock + door all exist in Haunt).
- **Risks:** none in game. Only works if the friend recorded something that fits ("hey, open up").

### 10. THE PRESENCE
- **Theme:** Phasmophobia evidence. Nothing to see, but the detector goes wild.
- **How:** an invisible actor with `comp_paranormal` (strength 1-3) follows the player at 2-4 m for 60 s, plus breath and the player's flashlight blinking when it is close. Ends with a door slam.
- **Cost:** 4. Cooldown 180 s.
- **Feasibility:** medium: need to spawn an actor and add the component (or reuse a hidden figure, if it already has one: **check**).
- **Risks:** only half the scare lands if the player doesn't carry the detector. Good as a HUNT warning sign ("the detector spikes 20 s before a hunt").

### 11. FOG HUNT (check first)
- **Theme:** the fog rolls in and something walks in it.
- **How:** game fog event, then stalker steps and figures at the fog's edge, then the fog lifts.
- **Cost:** 7.
- **Feasibility:** unknown: `fogEvent` / `superFogEvent` / `blackFog` may do more than fog (spawns, lore).
- **Risks:** may spoil a real game event for a new player. Read those blueprints fully before deciding.

### Not recommended
- **Real zombie chase** (`npc_zombie_noDmg`): it's a saved character with knockback code and runs at 1000; too risky for a no-harm mod.
- **Red sky omen**: lore event, spoils the game for the player.
- **Writing on the window** (`d_window` draws on a texture): the drawing is saved into the save file.
- **Anything with `focusPlayer_C`, ragdoll during a chase, sleep/dream events, killer wisps.**

## 5. Suggested HUNT family (one menu row each)
| Name | Cost | Pieces |
|---|---|---|
| False hunt | 4 | HUNT build-up, no ending |
| HUNT | 8 | as today |
| The Chase | 9 | HUNT build-up + walking corpse |
| Lockdown | 10 | jammed doors + alarm lamps + HUNT |
| "Cursed" hunt (later) | 10 | no build-up: blackout and the chaser at once (Phasmophobia cursed hunt) |

Add-ons any hunt could use: the detector spikes 20 s before (Presence), a friend's voice during the chase (Mimic).

## 6. Suggested build order (one per test)
1. False hunt + Don't look (both small, reuse existing code).
2. The Chase (biggest win, needs the attack-timer fix proved in logs).
3. In the ceiling + Mimic.
4. Mannequin + Storm reveal.
5. Lockdown (needs save-safety work).
6. Eyes in the dark, Presence, Fog (need more dump reading first).
