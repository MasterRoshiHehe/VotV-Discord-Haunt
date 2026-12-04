# Haunt FNAF scares: specs, batches 1-5 (SPOILERS)

Read `docs/FNAF-FEASIBILITY.md` first (verdicts, shared rules 1-11, wiring). Game facts are from the dumps of
CL-18319896; paths are `/Game/...` asset paths (append `.Name` for Lua: `/Game/x/y.y`). "Tracked" = `SND.spawn(..., "fnaf")`
and stopped on every exit. "One-shot" = `play_at` / `play_2d`, ends by itself. Every scare has `stop(why, forget)`
that bumps its generation number, stops its tracked sounds, gives back its locks and (unless `forget`) restores what it
changed. Settings are new DEFS keys with the `fn_` prefix (F7: Debug > Scare tuning > FNAF scares).
Test rows: `{ id = "<id>", label = "...", fx = "<id>", num = N }` in `M.TESTS`; tests run with `fx = true` (fixed
placement, shortest waits, no situation check unless stated).

---------------------------------------------------------------------------------------------------------------------
## Batch 1

### 8 `clatter` (61) Kitchen clatter. Cost 2, cd 600. S.
- **Game things**: anchor = first valid of `kitchen_C` (blueprints/objects/misc/kitchen), `prop_fridge_C`,
  `prop_microwave_C` (one scan each at start). Sounds, all one-shot SoundCues under
  `/Game/audio/effects/physics/impact/`: `impact_cup_Cue`, `impact_smallMetal_Cue`, `impact_metalHollow_Cue`,
  `impact_can_Cue`, `impact_bottle_Cue`, `glass_impact_Cue`; plus `/Game/audio/effects/physics/softImpact/softImpact_woodFurniture_Cue`
  (cupboard knock).
- **Flow**: refuse "not usable now: no kitchen found" / "the player is in the kitchen" (camera within `fn_clatter_min_m`
  (8) of the anchor) / "the kitchen is too far" (> 40 m). Plays 1 clatter every 0.25-0.7 s at the anchor +-1.2 m
  (X/Y), Z +40..+110, volume 0.8-1.3, random cue (never the same cue twice in a row), for `fn_clatter_s` (8-14 s).
  Every 0.2 s (chain): stop **dead** (no more sounds; already-playing one-shots are < 1 s) when the camera comes within
  6 m of the anchor, or `view_off(cam, yaw, anchor) < 30` with a clear `trace` from camera to anchor+100 Z.
- **Ends**: time, looked, arrived, stop(). Nothing tracked, nothing changed in the world.
- **Log**: `clatter: N sounds at the kitchen (<class> X m away), stopped after T s: <time|looked|arrived>`.
- **Test**: "kitchen clatter" (num 61), fixed 10 s, ignores the 8 m minimum (still refuses inside 3 m).
- **Bot**: `{ "clatter", "Kitchen clatter (stops when they look)" }`, cost 2.
- **Stakes** (optional): none.

### 15 `cut_off` (62) Cut-off message. Cost 3, cd 1200. S.
- **Game things**: `fx_email(topic, text, from)` = `lib_C.addEmail(pfp, enum_emailChars, topic, text, player)`
  (main.lua). Sender `fn_cutoff_from` (default 2 = Auto). Bang = `FXF.bang(false)` (scare 23: 1-3 bangs behind a
  wall 8-18 m); flicker = `FXF.flicker()` (scare 2, takes the lights lock itself; if busy, skip it and log).
- **Flow**: three emails, part 1 now, part 2 after `fn_cutoff_gap` (40-60 s), part 3 after another gap. Texts are a
  set of 3 chains (pick one, never the last one used), calm work tone, part 3 cut mid-word, e.g.:
  chain A: "Night maintenance 1/3" "Routine check of base doors tonight. Please keep the inner doors closed after 22:00."
  / "Night maintenance 2/3" "If you hear knocking from the storage side, do not answer it. It is the pipes. Usually."
  / "Night maintenance 3/3" "One more thing. If the lights go out, stay where you are and do not op".
  chain B (generator), chain C (signal desk) in the same style. 1.5-3 s after part 3 arrives: bang, then 0.8 s later
  flicker. If blocked() (paused/asleep) when a part is due: wait in 5 s steps (max 10 min), then drop the rest.
- **Ends**: after part 3 + effects (~2.5 min). stop(): pending parts cancelled (gen). Emails already sent stay in the
  game's inbox (same as scare 14; accepted precedent).
- **Log**: `cut_off: part k/3 sent ('<topic>')`, `cut_off: cut-off email, bang <ok|msg>, flicker <ok|msg>`.
- **Test**: "cut-off message (10 s gaps)" num 62.
- **Bot**: `{ "cut_off", "Cut-off message (3 emails, the last one stops)" }`, cost 3.

**Batch 1 also**: create fnaf.lua with the M API, all wiring from FEASIBILITY rule 2, F7 pages `sc_e`
"Scares 61-81 on/off" and `t_fnaf` "FNAF scares", bot entries. Offline check before deploying (see "Testing").

---------------------------------------------------------------------------------------------------------------------
## Batch 2

### 6 `wake_visitor` (63) Wake-up visitor. Cost 4, cd 1200. S-M.
- **Game things**: `gamemode.isSleep` true -> false (mainGamemode: wake sets `SetViewTargetWithBlend(mainPlayer, 0)`
  then `isSleep = false`, instant view, no fade); `gamemode.dreaming`; main.lua `BON.woke` (time of the last wake,
  set in BON.tick) -> pass `H.woke()`. Figure = `/Game/objects/npc/npc_insanity_genericFigure.npc_insanity_genericFigure_C`
  via `spawn_facing` + `figure_setup(a, true)` (no focus/sanity on dissolve, `randomMove=false`, stays when seen);
  breath = `fx_breath(false)`.
- **Flow**: a friend's purchase while asleep is held by main.lua's HELD queue (blocked = "player is asleep") and runs
  after waking. `run()`: if `os.time() - H.woke() <= 15` -> happen; else if asleep/dreaming (direct inbox/test) -> arm
  until the next wake (`fn_visitor_arm_min` 30 min); else refuse "not usable now: only while they sleep or just
  after waking (buy it while they sleep, it waits)". Happen: 0.8-1.4 s after the wake (H.after), figure at the
  floor 1.6-2.3 m in front of the camera (`find_spot(1.6, 2.3, -20, 20)`), facing the player. Stays `fn_visitor_s`
  (1.0-1.5 s) or until looked at for 0.3 s, then `a:dissolve()` and a breath 0.3 s later. If no spot: a breath only
  (logged).
- **Queue order**: in the HELD release loop, run a held `wake_visitor` first (one-line change: sort HELD.list so it
  comes first), else other held scares bury it.
- **Ends**: dissolve; stop() destroys the figure (`K2_DestroyActor`) and cancels the arm.
- **Test**: "wake-up visitor (now, in front)" num 63: happens at once as if just woken.
- **Bot**: `{ "wake_visitor", "Wake-up visitor (buy while they sleep)" }`, cost 4. Status `armed_fnaf=wake_visitor`.
- **NOT_RANDOM**: yes (situational).

### 1 `back_screen` (64) Back from the screen. Cost 4, cd 900. M.
- **Game things**: at a screen = `valid(player().activeInterface)` (mainPlayer `activeInterface` Widget; `Enter
  Interface` / `setActiveInterface` set it; main.lua mission 1 already uses this). Figure as item 6, `figure_setup(a,
  false)` so the game's own dissolve-in-view works.
- **Flow**: `run()` refuses unless at a screen now ("not usable now: they are not at a screen") except tests. Arms
  (max `fn_screen_arm_min` 10 min). A 0.2 s chain watches: the screen must have been open >= 8 s, then on
  `activeInterface` valid -> invalid: 0.15 s later spawn the figure 2.2-3.5 m **behind** the camera
  (`find_spot(2.2, 3.5, 150, 210)`; indoors only, needs a clear line, else 140-220 deg, else refuse at that moment and
  log). It stands until looked at (view_off < 25 for 0.25 s) -> `dissolve()` + jump() quiet (vol 0.6), or 2.5 s unseen
  -> destroyed silently. Never twice in a row: cd + an `fn_screen_last` guard.
- **Ends**: seen, unseen timeout, arm timeout, stop().
- **Test**: "back from the screen (arms for 2 min)" num 64: arms even if not at a screen.
- **Bot**: `{ "back_screen", "Back from the screen (while they use a computer)" }`, cost 4. Status line `screen=1`
  while at a screen so friends can time it; `armed_fnaf=back_screen`.
- **NOT_RANDOM**: yes.

---------------------------------------------------------------------------------------------------------------------
## Batch 3

### Shared: player noise sensor (built here, reused by 3 and 11)
`sense_tick()` every 0.25 s while any user is running (ref count): returns events since last tick, each `{ kind, at, cue }`:
- `door`: a cached `door_C` within 8 m whose `isOpened` changed (cue `/Game/audio/effects/doorSlide1` for open,
  `doorClosed` for close; door_C's AudioComponents audio_doorSlide / audio_doorClosed use these waves);
- `switch`: a cached `trigger_lightRoot_C` within 10 m whose `isActive` changed (cue `/Game/audio/effects/lightswitch`,
  the wave lightswitch_C uses);
- `drop`: `player().grabbing_actor` valid -> not valid; item speed 0.25 s later > 300 cm/s = `throw` (cue = the
  item's impact: generic `/Game/audio/effects/physics/impact/impact_metal_Cue` or `impact_wood_Cue`);
- `run`: body speed > `S.react_run_speed` (550); `land`: `CharacterMovement:IsFalling()` true -> false.
No scans in the tick (door_C / lightRoot lists are cached). Positions captured at event time.

### 19 `echo` (65) Echo of you. Cost 3, cd 900. M.
- **Flow**: session `fn_echo_s` (90 s). Records the first 1-3 door / switch / drop events. Each one is replayed once
  `fn_echo_delay` (10-20 s) after it happened, at a spot 6-12 m from the camera **behind a wall** (12 tries:
  `trace(cam, spot)` blocked at >= 2 m, like scare 23), same cue, volume 0.9. If the player made none in 90 s: one
  quiet footstep behind and end (logged "nothing to copy").
- **Ends**: 3 replays, time, stop(). One-shots only.
- **Test**: "echo of you (60 s, copies 1 thing)" num 65.
- **Bot**: `{ "echo", "Echo: copies a sound they make, from another room" }`, cost 3.

### 4 `runner` (66) Runner. Cost 5, cd 900. M.
- **Game things**: steps `insanityFootstepsFast_Cue` (STEP_FAST); doors `plain_doors(cam, 300, 2000)` (door_C);
  bang `/Game/audio/effects/physics/impact/doorImpact_Cue` + `crematorDoorBang_cue`; sting = `jump()`.
- **Flow**: pick a start 14-20 m away, behind or to the side (find_spot 120-240 deg; a spot with no clear line is
  fine, it is a sound). If a **closed** door_C lies within 1.1 m of the straight line start -> camera (reactive.lua's
  `door_between` logic; copy it), the run ends at that door. Steps every 0.28 s moving 2.2 m per step along the line
  (fast run ~8 m/s). Door case: 3 hard bangs at the door's player-far side (0.45 s apart, vol 1.5), then silence (no
  sting). Open path: at 1.2 m from the camera `jump()` at the head, then nothing (no figure). If the player **opens**
  that door during the run (isOpened -> true): treat as open path from there.
- **Ends**: ~3-5 s. One-shots only.
- **Test**: "runner (from behind)" num 66.
- **Bot**: `{ "runner", "Runner: fast steps sprint at them (close a door!)" }`, cost 5.
- **Reactive note**: user can learn "close the door" (the FNAF rule) — keep it consistent, no random skip here.

---------------------------------------------------------------------------------------------------------------------
## Batch 4

### 2 `door_breath` (67) Breathing behind the door. Cost 4, cd 900. M.
- **Game things**: closed door_C 1.5-6 m away (plain_doors + `not isOpened`); the far side = doorside's (28) axis
  math (copy from `FXF.doorside`: the actor axis the camera is furthest along = doorway normal; spot = door centre
  + normal * 60 cm on the far side, Z +150). Breath: **tracked** `/Game/audio/effects/antibreather_loop_Cue`
  (a looping cue) at vol `fn_breath_vol` (0.9), fallback (`fn_breath_snd` = 1) = whisper one-shots every 2.5-4 s.
  Lights die = take the lights lock on `lit_groups(12)` for 3 s; sting = `jump()`; steps away = 3 `STEP_MED` one-shots
  receding from the spot.
- **Flow**: breathing for up to `fn_breath_s` (20 s). 0.2 s chain: door `isOpened` -> true while breathing: stop the
  loop at once, lights out 3 s (if no lit room: flashlight off 2 s via the flash lock), `jump()` at the spot. Door
  shut for 10 s in a row with the camera within 8 m: stop the loop, steps walk away. Player walks off > 12 m: fade
  (stop) silently.
- **Ends**: every path stops the tracked loop; stop() too; lights back via lights_restore.
- **Risk**: the antibreather loop is a creature sound; the user must hear it once (test row). If it is wrong, set
  `fn_breath_snd` = 1 (whisper) as default.
- **Test**: "breathing behind a door" num 67 (nearest closed door 1-10 m).
- **Bot**: `{ "door_breath", "Breathing behind a closed door near them" }`, cost 4.

### 13 `hello` (68) Hello?. Cost 4, cd 900. S-M.
- **Game things**: voice = `/Game/audio/effects/g_laugh_Cue` (SOUNDS.laugh) and the whisper cue; no child voice
  exists in the game (checked asset index: no child/kid/girl/hello sounds). Flashlight: `player.light_R`
  (SpotLight), `player.flashlight` = the game's state; "dead" = `light_R:SetVisibility(false)` every 0.3 s; end =
  `light_R:SetVisibility(player.flashlight, false)` (stakes.lua flash_start/flash_end, the proven method).
- **Flow**: refuse if flash lock busy or stakes `A.flash` running ("flashlight is busy"). A dark spot 4-8 m away
  (a direction where `trace` hits within 10 m and no lit lightRoot within 6 m of the spot; else any spot behind):
  whisper "hello?"-style (whisper one-shot), 1.2 s later the laugh at the same spot. At the laugh: flashlight dead for
  `fn_hello_dark` (15-20 s) whether it is on or off (pressing the key does nothing, like stakes). End: flashlight back
  to the game's state + the game's click `/Game/audio/effects/flashlight` one-shot.
- **Ends**: timer, stop(), mod off; never leaves light_R hidden (log the effective state at the end).
- **Option later**: a friend's `/voice` clip as the voice (fx_remote path), not in this batch.
- **Test**: "hello? (flashlight 15 s)" num 68.
- **Bot**: `{ "hello", "Hello? A laugh, then their flashlight won't work" }`, cost 4.

---------------------------------------------------------------------------------------------------------------------
## Batch 5

### 9 `lying_guide` (69) Lying guide, part 1 (engine + scenarios 1-6). Cost 5, cd 1200. L.
**Engine**
- Scenario = `{ id, need(), prep(), anchor, arrive_m, email = { from, topic, text }, payoff() }`.
- Room = anchor object + its room light group: the `trigger_lightRoot_C` with the lamp (`lights[i]`) nearest the
  anchor (within 6 m), and that group's `lightswitch_C` (`sw.objects[1] == root`). Anchors (scan once per run):
  kitchen `kitchen_C` / `prop_fridge_C`; bathroom `sink_C` / `prop_shower_C` / `toilet_C`; bedroom `bed_C`; desk
  `laptop_C` / `analogDScreenTest_C`; generator `generator_C`; racks `serverBox_C`; doors `door_C`; clock `prop_gclock_C`.
- `run()`: shuffle scenarios, take the first whose `need()` passes (anchor exists, 10-60 m from the player, its own
  dependencies on and not on cooldown), refuse "not usable now: no scenario fits here" otherwise. `prep()` runs at
  once (it makes the email TRUE), email 3-6 s later, then a 0.5 s chain: arrival = camera within `arrive_m` of the
  anchor AND a clear `trace` to anchor+100 Z (in the room). On arrival: wait 1-2.5 s, `payoff()`. No arrival within
  `fn_guide_wait` (6 min): a short follow-up email "never mind, sorted" and end (prep changes stay, like a real flip).
- Payoffs call the existing scare functions **directly** (not run_effect: no second charge, no cooldown change),
  but skip one whose `fx_<id>` switch is off (fallback: `jump()` + figure 2 m away in view for 1 s).
- Reply text names the scenario (friends see it). Status `armed_fnaf=lying_guide:<scenario>` while waiting.

**Scenarios part 1** (from, topic: text; prep; arrival; payoff)
1. `kitchen_breaker` Auto, "Breaker report": "Kitchen lighting circuit tripped at <hh:mm>. Please reset it at the
   kitchen switch." Prep: kitchen switch `use()` (only if lit; else need() fails). Arrive 3 m. Payoff: shadow figure
   seen only in the blink when they flip the switch: 0.2 s chain waits for the room's `isActive` -> true, then
   lights lock 0.15 s off/on x3 with the figure (FIGURE, figure_setup true) standing 2.5 m in the room (scare 55's
   reveal style), gone before the last blink; if they never flip it within 40 s: breath behind, end.
2. `fridge_alarm` Dr_Max, "fridge": "the fridge door alarm keeps going off on my log, can you close it properly?"
   Prep: one fridge/microwave door opened (`cup_act` on `prop_fridgeDoor_C`, scare 24's swing code). Arrive 3 m.
   Payoff: `fx_cupboards(true, false)` (scare 25: kitchen cupboards burst open and slam).
3. `bathroom_leak` Auto, "Water usage": "Unusual water usage detected in the bathroom. Please check the taps."
   Prep: the bathroom tap on (sink_C `isOn=true` + `updIsOn()`, or shower `running_cold` + `updWater()` when
   `useType == 0`, scare 26's code). Arrive 2.5 m. Payoff: the bathroom switch `use()` (off) + `fx_breath(false)`
   0.6 s later.
4. `desk_frozen` Dr_Bao, "signal desk": "Desk software hung again. Restart it and check today's queue."
   Prep: tease `terminal` clicks at the desk (`FXF.tease` theme terminal, its tease part only). Arrive 2 m.
   Payoff: arms `back_screen` (item 1) for free for 5 min (it fires when they leave the screen); if they never use the
   screen: `FXF.knock(false)` behind.
5. `bedroom_light` Auto, "Power saving": "Bedroom lights were left on. Please switch them off to save power."
   Prep: bedroom switch `use()` to ON (only if dark and powered; scare 27's code). Arrive 3 m. Payoff: as they arrive
   the light goes off by itself (`use()`), 1 s later a figure stands by the bed (bed_C location + 1 m toward the
   room centre, figure_setup true, dissolves in view or after 3 s) + `jump()` quiet.
6. `delivery_door` Dr_Ken, "delivery": "Left a parcel by the inner door for you. Knock twice if you got it :)"
   Prep: none. Arrive = within 2.5 m of the chosen closed door_C (3-25 m away when sent). Payoff: two knocks from the
   other side of that door (KNOCK one-shot at the far side), 1.5 s later the door's jam wiggle (`jammed=true`,
   `doorOpen(false)`, `jammed=false` after 2.5 s: tease door's method, NOT `jam()`), then `doorside` item behind
   it is placed if scare 28 is on.
- **Test rows**: "lying guide: random scenario (anchor any distance)" plus one per scenario
  ("lying guide 1 kitchen breaker" ...), all num 69.
- **Bot**: `{ "lying_guide", "Lying guide: a calm email leads them into a trap" }`, cost 5.
- **Risks**: switch flips and taps persist like scares 10/26/27 (accepted); emails stay in the inbox; every payoff
  path must check the generation number (PANIC mid-wait).

### 21 `chimes` (70) Countdown chimes. Cost 5, cd 1200. M.
- **Game things**: chime = `/Game/audio/effects/gclock_bell` one-shot (prop_gclock plays it with
  PlaySoundAtLocation vol 0.6 on the hour); if a `prop_gclock_C` exists within 40 m play at it, else 2D at vol 0.7.
  Lamps: `ceilingLamp_C` entries of `lit_groups(15)` sorted by distance (farthest first); one lamp off per chime =
  `lamp:setActive(false)` under the lights lock (take the lock with those groups); restore = `lights_restore` (group
  `updLig()`). Figure: FIGURE at the last lamp's floor point.
- **Flow**: needs >= 3 lit lamps within 15 m (else refuse). 6 chimes, `fn_chime_gap` 5 s apart; with chime k the
  k-th lamp goes out (if fewer than 6 lamps: the remaining chimes turn off nothing). After the 6th: all lamps of
  those groups off for 3 s, then restore. `fn_chime_fig` (30 %) of runs: the figure stands under the last lamp during
  the 3 s dark (visible by any other light), destroyed when the lights come back.
- **Ends**: ~33 s; stop(): lights_restore + figure destroyed.
- **Test**: "countdown chimes (2 s gaps, figure)" num 70.
- **Bot**: `{ "chimes", "Countdown chimes: a light goes out with each chime" }`, cost 5.
- **Note**: differs from 51 lights_toward (rooms, breaker sound); never touches the game clock.

---------------------------------------------------------------------------------------------------------------------
## Testing (every batch, before saying it's ready)
1. Read-through of each new function against this spec and the dump lines named.
2. Offline Lua check: in the cloud container install Lua 5.4 (`apt-get install lua5.4` or build from source) and
   run fnaf.lua + main.lua against a fake engine (stubs for FindAllOf, StaticFindObject, LoopInGameThreadWithDelay,
   UObject methods; CRASH-AUDIT 1.9.1 did the same). For each new scare: run, every end path, PANIC mid-run, mod off,
   level change (`forget`), error inside a callback; assert: no Lua error, `SND.list` empty after stop, locks
   (`lights_busy`, `flash_busy`, `big`) released, no timer left for that scare after stop, no UE4SS timer created.
3. `luac -p` (syntax) on every changed .lua; C# builds clean (`scripts\build-bot.ps1`).
4. Deploy (`scripts\deploy.ps1`), log the sha256; post ONE test message (r2modman "Start modded", F7 > Debug >
   Tests > ... exact rows; what to look/listen for). Never launch the game.
