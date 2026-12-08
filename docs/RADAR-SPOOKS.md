# Radar spooks: blips from Haunt scares on the base radar

Study 2026-12-08, research only, nothing built. Game build CL-18319896. Dumps read: `test/analogDScreenTest`,
`objects/components/comp_radarPoint`, `objects/radarSpot`, `objects/misc/fakeRadarWalker`, `main/mainGamemode`
(addRadar/removeRadar/radarObjects), `umg/components/ui_radarPoint`, `umg/windows/ui_radar`, `objects/panel_radar`,
`umg/interfaces/ui_handradar`, `main/mainPlayer` (radarPoint defaults), plus the obelisk/meteorite/ufo users of `important`.

## Verdict

Feasible, easy, and done the game's own way. The radar draws whatever is in one public list,
`mainGamemode.radarObjects`. Anything with a `comp_radarPoint_C` component adds itself on BeginPlay and removes itself
when destroyed. The game even ships a ready "blip only" actor, `radarSpot_C` (scene root + radarPoint + editor billboard,
nothing visible in the world, not saved), and a fake blip walker `fakeRadarWalker_C` (no Blueprint spawns it; may be
placed in a level). So Haunt spawns one `radarSpot_C`, moves it with `K2_SetActorLocation`, and destroys it at the end. No hooks,
no UI drawing, no saved state.

## How the radar works (from the dumps)

- Screen: the base radar is part of the control room screens actor `analogDScreenTest_C`, widget `umg_radar` (`ui_radar_C`),
  blips are `ui_radarPoint_C` widgets added to `canvas_points`.
- Feed: `mainGamemode.radarObjects` (Array of Actor). `comp_radarPoint_C` BeginPlay -> `gamemode:addRadar(owner)`, owner
  OnDestroyed -> `removeRadar(owner)`. Its fields: `active` (default true), `important` (default false), `color` (default red).
- Sweep: `calculate_radar` turns `radar_angle` 0..1 each turn, one turn every 5 s (2 s with speed upgrades). Not while
  `gamemode.isSleep`. When the sweep line passes an object it creates a blip at that moment; the blip then fades out
  (`ui_radarPoint` dissolve). So a moving object shows as a dot that jumps to its new place once per sweep: exactly the
  classic "something moving on the radar" look, no extra work.
- Scale: centred on world (0,0), radius 700 m (70,000 uu) on a 500 px screen, so about 0.36 px per metre (x3 at max zoom).
  Objects beyond 700 m only with the "radius" module.
- Colour: only with the colours module (`radar_hasColors`); otherwise every blip is red. Player = yellow, kerfurs = green.
- `important = true`: bigger blip AND the sweep calls the base alarm trigger (`gamemode getObjectFromKey alarmTrigger
  -> runTrigger`). Used by UFOs, meteorites, obelisk, teleport chamber.
- Beep: `panel_radar.radarBeep` (buttonshort15, quiet) plays for each new blip if `radar_SoundActiveEnt` (default on).
- Log: after every turn, the radar log line shows the game time and goes red when more objects were seen than last turn.
  One extra blip = a red log entry.
- Tracks module (`has_radarDraw`): draws a line from the last position to the new one, so a moving blip leaves a trail.
- The handheld radar (`ui_handradar`) is NOT this radar: it only shows dirt-hole items around the player. Not usable.

## The catch: scale

The whole base is only about 15-20 px across on the radar (about 50 px at full zoom). A blip "walking through the base"
moves 1-3 px per sweep and sits right on the player's yellow dot. Readable, but subtle. What reads well:
1. A blip far out (100-600 m) that comes toward the base over 30-90 s, then the in-base spook starts.
2. A second dot right on top of / next to the player's own dot (the player sees "two of us").
3. The red log entry and the beep, which the player notices even without staring at the screen.
4. The trail line (only with the tracks module).
And the radar is only seen when the player is in the control room looking at that screen. `where.lua` already knows
"at the radar computer" (`ui_radar_C` focus), so a spook can wait for that.

Unknown to check in the first build (one log line): whether the radar keeps sweeping during Haunt's power cut. Haunt only
switches the light channel (`setPower(calc, downl, coords, play, light)`), so it most likely does; a real generator
failure (all channels) most likely stops it.

## How Haunt would hook in (4 tools, all from the code as it is now)

- **A. Dot on the thing itself.** `AddComponentByClass(comp_radarPoint_C)` on the spook's own actor (Haunt already adds
  components this way to Sikke's body, `sikke.lua M.body_spawn`). The game's component then adds the dot and removes it
  by itself when the actor is destroyed, so every existing cleanup path already cleans the dot. Hide early with
  `comp.active = false`. Three shared places cover most scares:
  `main.lua figure_setup()` (every game shadow figure / Kel / ghost / corpse Haunt spawns, main + more + fnaf),
  `sikke.lua M.body_spawn()` (every Sikke body), `interference.lua spawn_figure()` (Slender man).
- **B. Ghost dot.** For sounds with nothing visible: spawn the game's `radarSpot_C` and move it with the sound's walker
  point. Destroyed in the scare's own cleanup, plus a 3 min safety timeout.
- **C. Afterimage.** When a spook ends, a ghost dot stays where it was for `radar_linger` min (default 3), then walks off
  toward the woods and vanishes (like the game's own `fakeRadarWalker_C`, which hops 20 m every 2-5 s and is gone once the
  player is within 100 m). This is what makes the radar worth checking: you come back to the control room and
  something is still out there where the scare happened.
- **D. Colour.** Only shows with the colours module; otherwise all red. Default: red for everything (looks like any
  creature). Never yellow (that is the player) unless a spook wants "two of you".
- Menu: Haunt > Scare types > Radar: Radar dots on/off, Afterimage (min), Ghost dots for sounds on/off, Alarm on
  important dots (default off). Effective values logged at start. `radar.lua` holds A-D and a registry for PANIC/mod off.

## Already on the radar today (nobody planned it)

The game's `eyer_C` and `kerfurOmega_C` carry their own radar component, so these already put a dot on the radar:
- 36 eyes, 86 showtime, 88 showtime_short: the eyes are a red dot while they are there.
- 90 friend_turns, 92 friend_glance: the kerfur is always a green dot (normal). With the colours module, turning its dot
  red for the length of the spook is a nice small touch.
The game's shadow figure, Kel, ghost and hallucination corpse have NO radar component, nor do Sikke and Slender man.

## Every scare that can use it

Size of the gain: High = the radar adds a real new beat; Med = nice extra; Low = barely visible (in-base, few px).

### Sikke (all through A on his body; B for his voice when no body is there)
| Scare | Radar | Gain |
|---|---|---|
| 97 sk_shock | B at the "What?" hiding spot from the moment he speaks (he is there before you see him), A on the crouch body, dot gone when found; A again on the charge body. Haunt's power cut only switches the light channel (main.lua `setPower(..., light)`), so the radar most likely keeps running in the dark: a player who runs to the control room sees a dot in the base with them. Then C. | High |
| 98 sk_peek | A at his door spot | Low |
| 100 sk_window | A outside the wall (dot just outside the base outline) | Med |
| 101 sk_behind | A: second dot on the player's dot for one sweep, or none (gone in 1 s; only seen if at the screen) | Low |
| 102 sk_screen | A: he stands behind the player while they use a computer. If that screen is the radar, the extra dot appears on top of theirs before they turn. Best match of all. | High |
| 103 sk_closer, 104 sk_creep | A: his dot steps onto the player's dot, one sweep at a time | Med |
| 105 sk_hide | A on his crouch spot for the whole 90 s: the radar becomes a real way to find him. Dot gone when he bolts. | High |
| 106 sk_field | Outside, best scale: B on the circling footsteps (a dot circling yours), A on the sprint body | High |
| 107 sk_copy | B jumps to each room he switches off, so the dot visits the rooms one by one | Med |

### Slender man (42 interference)
| What | Radar | Gain |
|---|---|---|
| Each appearance | A on the figure (40 m at first, 6 m at the last stage; outdoors 40 m = a clear separate dot). "Moves once when unseen" = the dot jumps. | High |
| Between appearances | C, but tied to its progress: every few minutes, while the save has progress > 0, a dot shows for one sweep at the current stage distance from the player (no figure). Slowly closer across sessions, reset with the 2 h auto reset. Not a new spook: it is the same figure being tracked. | High |
| Static | Optional: while it is near, blips flicker (comp.active toggled each sweep) | Med |

### The game's figures and creatures (A through figure_setup, one change)
| Scare | Radar | Gain |
|---|---|---|
| 5 figure, 6 ghost | dot where it stands / walks | Med |
| 15 hunt, 31 lockdown | B on the closing footsteps from far out, A on the final figure | High |
| 29 chase | A on the corpse. It is invisible until 5 m, but the radar sees it walking in from 12-18 m | High |
| 30 false_hunt, 58 fake_out | B comes in with the steps... and the dot just vanishes. Nothing comes | High |
| 32 storm | A on each flash figure (20, 12, 6 m); the last flash shows nothing, but the radar still has a dot | Med |
| 33 dont_look | A 1.5 m behind: second dot on yours | Low |
| 34 mannequin | A on the mannequin (game prop mann1): dot hops closer each time | Med |
| 47 watcher | A just outside the window, stays up to 120 s | Med |
| 55 shadow_corner, 56 jerky | A only during the light blinks | Low |
| 57 lurker, 60 lurker_finale | A on each appearance (outdoors 60-80 m reads well); C between appearances during the 10-15 min session | High |
| 59 long_night | gets whatever its pieces have | Med |
| 63 wake_visitor | A in front of the bed for 1 s; C after | Low |
| 64 back_screen | A behind the player when they leave a screen; if it was the radar, they see it first | High |
| 75 lying_guide, 77 | A on the payoff figure | Low |

### Invisible things (B ghost dots: nothing in the world, only the radar knows)
| Scare | Radar | Gain |
|---|---|---|
| 9 stalker | dot walks from 12-22 m onto the player's dot with the steps | High |
| 68 runner | dot sprints in; stops at the closed door with the bangs | High |
| 70 runner_past | dot runs past to the side | Med |
| 94 shut_in | the unseen walker's dot hunts the player for 30-40 s; hiding behind a door, it stops at the door | High |
| 37 presence | invisible thing 2-4 m behind (already shows on the ghost detector); now also on the radar | Med |
| 38 fog_hunt | dots circling in the fog, three dots for the three figures | High |
| 79 static_follow | dot hops room to room toward the player with the static | Med |
| 35 ceiling | dot moves through the vents to the player | Low |
| 49 mimic_steps | dot 3 m behind, moving only when the player moves | Low |
| 71 door_breath, 73 | dot on the far side of the door | Low |
| 72 hello, 74 | dot at the voice spot | Low |
| 67 echo, 69 | dot at each copied sound | Low |
| 41 atv_engine | outdoors, a second vehicle dot 40 m behind the player's ATV, following it | High |
| 40 atv_moved | the parked ATV's own dot moves on the radar (already happens, nothing to add) | - |

### Not worth it
Sound-only or object scares without a "someone": 1-4, 7, 8, 10-14, 16-28, 39, 43-46, 48, 50-54, 61, 62, 65, 66,
76, 78, 80-84, 85/87 (toy: a still item; could get A, low), 89/91, 93, 95, 96, 99.

## Cost / effort

- Build 1: `radar.lua` + menu page + tool A in the three shared places (figure_setup, Sikke body_spawn, Interference
  spawn_figure). That alone covers every Sikke body, Slender man and all game-figure scares at once.
- Build 2: tool C (afterimage) + Slender man's between-appearances dot + lurker session dots.
- Build 3+: tool B ghost dots, 3-10 lines per scare, in batches (start with 9 stalker, 15 hunt, 30 false_hunt, 68 runner,
  94 shut_in, 41 atv_engine, then Sikke's voice spots).
- No new assets, no Discord bot change (no new scare ids). Mod-only change = new Haunt version number (VERSION RULE).

## Risks

- Stuck blip: a spot not destroyed stays on the radar forever (not saved, so gone after reload). Fix: registry + clear on
  every exit path + a 3 min safety timeout per blip.
- `important = true` runs the base alarm trigger: real game alarm, maybe player effects; default off until tested.
- Colours: without the colours module everything is red (fine); with it, picking yellow would fake the player, green a kerfur.
- Players without the radar screen in view never see it: it's a bonus layer, so no scare should depend on it.
- Spawning during sleep/dreams: radar doesn't run while asleep; follow the dream guard as usual.
- Adding a component to the game's figures: harmless (they are Haunt-spawned and never saved), but one test that their
  dissolve/destroy still removes the dot.
- Do not touch `radarObjects` directly (no addRadar on our own actors without the component): a destroyed entry would
  make the radar code read a dead actor every sweep.
