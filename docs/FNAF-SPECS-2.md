# Haunt FNAF scares: specs, batches 6-11 (SPOILERS)

Read `docs/FNAF-FEASIBILITY.md` (shared rules) and `docs/FNAF-SPECS-1.md` (conventions, the noise sensor of batch 3,
the lying guide engine, testing steps) first. Same conventions here.

---------------------------------------------------------------------------------------------------------------------
## Batch 6

### 9 `lying_guide` part 2: scenarios 7-12 (same id 69, same engine)
7. `generator_check` Dr_Ler, "generator": "The generator graph looks odd since this afternoon. Could you take a look
   at it when you have a minute?" Need: `generator_C` 10-60 m, not `isBroken`, power not cut, scare 11 on. Arrive 4 m.
   Payoff: Haunt power cut (`H.power()`, restores itself and the room switches) + 2 s later `FXF.stalker(false)` from
   behind (or reactive stalker if on).
8. `racks_fault` Auto, "Rack fan fault": "Fan fault on an outdoor rack. Visual inspection required." Need: a
   `serverBox_C` with its hum playing (tease servers' check). Prep: tease `servers` hum dip once. Arrive 5 m.
   Payoff: one lurker-style appearance: FIGURE (figure_setup true) at the edge of view 25-35 m away (more.lua
   `lk_place(3)` logic: copy), dissolves when looked at 1.5 s or after 20 s; a whisper behind them 3 s after it fades.
9. `clock_late` Prof_Lea, "the clock": "The hall clock is running late again. Could you set it right?" Need:
   `prop_gclock_C` exists; scare `chimes` (70) available. Prep: tease `clock` ticks somewhere else (its own check:
   no gclock within 8 m of the ticks). Arrive 2.5 m. Payoff: item 21 Countdown chimes, started free (direct call).
10. `lockers` Dr_Ena, "left something": "I think I left my notes in one of the lockers. Could you look for them?"
    Need: >= 2 usable lockers (`locker_C` with scare 24's filters) within 6 m of each other. Arrive 2.5 m of a
    locker. Payoff: those lockers open one after another and slam (scare 25's `fx_cupboards(true)` code limited to
    lockers near the anchor), then one knock from inside the nearest (KNOCK one-shot at it).
11. `smoke_test` Auto, "Fire safety test": "Smoke detector self-test tonight. A short alarm may sound. No action
    needed." Need: item 22 available. No arrival: 30-60 s after the email, Vent failure (22) starts free (direct
    call). Different from the others on purpose: the email itself is the lie.
12. `window_report` Dr_Noa, "outside": "Someone reported a light near the base. Probably nothing. Could you check
    the windows?" Need: a `baseWindow_C` 6-40 m away. Arrive 2 m of any baseWindow_C. Payoff: a knock on that window's
    glass (KNOCK one-shot at the window, vol 1.2), and at night (BON.night) the watcher (more.lua scare 47 code) stands
    outside a DIFFERENT window in view; by day only the knock + breath.
- Test rows: one per scenario 7-12 (num 69).
- Cross-links to keep in mind: 4 -> back_screen (1), 9 -> chimes (21), 11 -> vent_fail (22): these direct calls skip
  run_effect, so the called scare's cooldown is not set (on purpose; the lying guide's own cooldown limits it).

### 14 `static_follow` (71) Static that follows. Cost 3, cd 900. M.
- **Game things**: `/Game/audio/effects/noise_loop` (SoundWave; prop_towerreceiver's static) **tracked**;
  rooms = cached `trigger_lightRoot_C` (their actor location = room centre; `isActive`, `hasPower`).
- **Flow**: start room = a lightRoot 15-30 m from the camera (prefer dark ones). Every `fn_static_hop` (6-8 s) the
  static glides (component `K2_SetWorldLocation` 10x/s, as scare 41 moves its engine) to the next room: the lightRoot
  nearest the player that is at least 3 m closer than the current one. Volume 0.5 -> 1.2 as it closes in
  (`SetVolumeMultiplier`). If `noise_loop` stops by itself (`IsPlaying()` false: the wave is not looping), spawn it
  again at the same spot (log once "noise_loop is not looping: re-spawned").
  Stop rules (0.2 s chain): the room the static is in turns **on** (`isActive` false -> true): static cuts dead, end
  "stopped by the light". Static reaches the player's room (within 4 m of the camera): 2 s at 1.4, cut, `fx_breath`.
  60 s cap. A room it enters that is already lit: that room blinks off 0.4 s (lights lock, skip if busy) and it moves on.
- **Ends**: every path `Stop` + destroy the tracked component (SND tag "fnaf").
- **Test**: "static that follows (start 15 m)" num 71.
- **Bot**: `{ "static_follow", "Static creeps room to room toward them (lights stop it)" }`, cost 3.

---------------------------------------------------------------------------------------------------------------------
## Batch 7

### 22 `vent_fail` (72) Vent failure. Cost 5, cd 1200. M.
- **Game things**: beep = `/Game/audio/effects/smokealarm` (prop_smokeDetec's alarm) **tracked**, at the nearest
  `prop_smokeDetec_C` within 25 m (one scan at start), else 2D at 0.6; hiss = `/Game/audio/effects/steamburst1` /
  `steamburst2` one-shots (trigger_valvePipe's bursts) 3-6 m away; "hallucinations" = `fx_sting()` (scare2_Cue +
  the game's screen pulse via `ticker_lightsanity.scare(0)`, no sanity lost) at most 2x, whispers (SOUNDS.whisper),
  `insanitySfx_*` cues, `fx_breath`, heartbeat (`/Game/audio/effects/heartbeat1`). Reboot = the sensor's `switch`
  events (batch 3).
- **Flow**: alarm 3 s (then stop it), hiss, then 30 s (`fn_vent_s`) of one effect every 4-7 s (never the same twice
  in a row; stings max 2, not in the first 6 s). Two light-switch flips within 10 m (any room, any direction) during
  it = "reboot": everything stops, `/Game/audio/effects/computerWorking_end` 2D at 0.5 (the desk's "done" sound),
  log "rebooted after N s". No reboot: it just ends after 30 s.
- **Ends**: alarm component always stopped (3 s timer, reboot, stop()). No world change.
- **Test**: "vent failure (20 s)" num 72.
- **Bot**: `{ "vent_fail", "Vent failure: alarm, then hallucinations (flip a switch twice to reboot)" }`, cost 5.

### 10 `ready_beep` (73) Keep it ready (was "wind the box"). Cost 6, cd 1800. M.
- **Game things**: the computer = `analogDScreenTest_C` (signal desk; its `computerWorking_Cue` plays
  `/Game/audio/effects/computerWorking_end` when processing finishes, `comp_stop`) or `laptop_C`, within 25 m.
  Sound setting `fn_ready_snd`: 0 = `computerWorking_end` (default), 1 = `/Game/audio/newsounds/effects/newdesk_panelCoord_pingSuccess`
  (coordinate ping success, also the server mini game's success), 2 = `/Game/audio/effects/microwave_ding`.
  Played as one-shots with a **pitch**: `gps():PlaySoundAtLocation(p, cue, at, ROT0, vol, pitch, 0, att, nil, nil)`.
  Never touches the desk's own AudioComponent.
- **Flow**: "stability" 10. Player within `fn_ready_m` (2.5 m) of the computer: +2/s (max 10); else -1/s. Beat
  interval = 1.6 s at 10 -> 3.5 s at 1; pitch 1.0 -> 0.6 (detuned, slowing). At 0: beeps stop, 2 s silence, lights
  within 15 m out 6 s (lights lock; if none lit: flashlight 4 s via the flash lock), FIGURE 1.5 m behind the camera
  (dissolves when seen or after 6 s), `jump()`. Survive `fn_ready_s` (60-90 s): one clean beep at pitch 1.0 and end.
  Starts with stability 10 even if the player is far: first beep tells them where it is.
- **Ends**: one-shots only; stop(): lights/flash restored, figure destroyed.
- **Test**: "keep it ready (40 s)" num 73.
- **Bot**: `{ "ready_beep", "Keep it ready: a computer beeps, it fails if they walk away" }`, cost 6 (big).

---------------------------------------------------------------------------------------------------------------------
## Batch 8

### 7 `toy` (74) Toy in the dark. Cost 5, cd 1200. M.
- **Game things**: the doll = list_props row `keldoll` (`prop_keldoll_C : prop_C`), spawned with
  `gamemode():spawnPropThroughGamemode(FName("keldoll"), transform, 1, out)` like scares 4/34, then
  `StaticMesh:SetSimulatePhysics(false)`. Flashlight: `player.flashlight`, `light_R` (SpotLight) `IsVisible()`,
  `light_R:GetForwardVector()`, `light_R:K2_GetComponentLocation()` (works flat and in VR, it is the beam).
- **Flow**: needs no lit light group within 10 m (`lit_groups(10)` empty) else refuse "not usable now: too bright"
  (tests skip this). Doll on the floor 8-10 m away within +-60 deg of the view (`find_spot`), facing the player.
  0.2 s chain: lit = flashlight on AND angle(beam forward, doll - beam origin) < `fn_toy_beam` (12 deg) AND < 15 m AND
  clear `trace`. Lit 3 s in total (`fn_toy_hold`): it falls: physics on + `AddImpulse` 120 cm/s sideways,
  `softImpact_wood_Cue` one-shot, destroyed 2 s later (player wins, log). Not lit: every 1.5 s it moves 1.2-1.8 m
  closer (teleport with `K2_SetActorLocationAndRotation`, facing the player, only if `trace` is clear); while
  in view (view_off < 35) it moves only every 3 s, with a soft scrape (`physics/scrape/concrete_scrape`). Within 1 m:
  `jump()` at it, destroyed (player loses). Picked up (`player().grabbing_actor` == doll): `dropGrabObject()`, destroy,
  quiet `jump()`. 60 s cap: destroyed unseen.
- **Ends**: always `K2_DestroyActor` (also stop()/PANIC; `forget` = leave it, the level is gone).
- **Risk**: a save made while it exists keeps a keldoll item in that save (same as scare 4's items, accepted there);
  log the address and class. Never give it physics while near the player except the fall.
- **Test**: "toy in the dark (ignores light check)" num 74.
- **Bot**: `{ "toy", "Toy in the dark: it comes closer while the flashlight is off" }`, cost 5.

### 5 `showtime` (75) Showtime. Cost 6, cd 1800. M-L.
- **Game things**: tune = `/Game/audio/effects/gclock_bell` one-shots with pitch (an original melody, no FNAF music):
  semitone steps `{0, 4, 7, 12, 11, 7, 4, 5, 2, 7, 4, 0}`, pitch = `0.9 * 2^(n/12)`, gap 0.42 s, the last 3 gaps
  0.5/0.6/0.8 s; at the doorway, vol 0.8. Eyes = the game's `eyer_C` (`/Game/objects/eyer.eyer_C`) made harmless
  exactly as scare 36's `eyes_spawn` does (killsphere no collision, tick off, timers del/dashTimer/despawn/blink/
  addAnger cleared, `del` cleared again at 1.3 s, movement off): export it from main.lua as `H.eyer_at(at)`.
  Blink = `eye1`/`eye2` `SetVisibility` toggled on every 2nd note. Dark: if no Haunt/real power cut runs and
  `usesp_light` is on, Showtime makes its own: `H.power()` with length = tune + 8 s (the same restore). A real dark
  base (`generator_C.isBroken`) also counts (no cut made).
- **Flow**: `big_start("showtime")`. Doorway = nearest `door_C` 4-12 m away with view_off < 70 (its centre, Z +90 on
  the near side), else a spot 6-9 m in front. Cut -> 1.5 s -> eyes + tune (~5.5 s) -> tune stops, eyes hidden ->
  3 s silence -> `jump()` at 1.5 m in front, eyer destroyed -> 1 s -> power back (own cut only).
- **Ends**: big_end destroys the eyer (big_actors), stop() also `power_restore` if this scare made the cut.
- **Test**: "showtime" num 75.
- **Bot**: `{ "showtime", "Showtime: power out, a tune from the doorway" }`, cost 6 (big).

---------------------------------------------------------------------------------------------------------------------
## Batch 9

### 25 `night_shift` (76) Night shift. Pool only, cost 14, cd = pool cooldown. M.
- **Pool**: add `night_shift = true` to `MORE.POOL` (from fnaf init) and make more.lua's `M.pool_running(n)` return
  `HAUNT_FNAF.ns_on()` for it. Bot: add to `Pooled`.
- **Discount** (main.lua run_effect, the only pricing change): at the top `local cost = e.cost` and, if
  `FXF.fnaf`, `cost = FXF.fnaf.price(name, e.cost, source)`; use `cost` in the wallet check, the payment, the pot's
  `need`, and `BON.paid(...)`; keep `e.cost` for the big-scare rules (`>= 6`) and `heat.on_scare`. `price()` = cost -
  `fn_ns_off` (1), minimum 1, only while the shift runs, not for: pool-only scares, `tease_`/`payoff_`/`spook_`,
  `noise_*`, tests, night_shift itself. `cost_<id>` status lines stay the base prices (changing them re-registers
  Discord commands).
- **Flow**: `fn_ns_min` (3 min). Start: `/Game/audio/effects/gclock_chime` 2D at 0.4. End: the chime again (calm
  "6 AM"), every Haunt-held dark ended (`lights_restore("night shift over")`, `power_restore`), then 20-40 s later
  one `fx_breath` (the fake-safe beat). PANIC/mod off: no chime, no breath, discount gone at once.
- **Status**: `nightshift=<till>`; bot `/haunt-status`: "Night shift: every scare costs 1 less, M:SS left"; add the
  key to the bus whitelist.
- **Test**: "night shift (60 s)" num 76.
- **Bot**: `{ "night_shift", "POOL: Night shift (3 min, every scare costs 1 less)" }`, cost 14.

### 18 `friend_turns` (77) The friend turns. Cost 5, cd 1800. M.
- **Game things**: `kerfurOmega_C` (and its subclasses; one scan at start) within 15 m with a clear line, not `kill`,
  not `remoteControl`, not `isSpooky`, not held. The game's own spooky path (`isSpooky = true`, `spookymove`)
  ends with `gamemode.wakeup()` and `mainPlayer.punch(...)`: **never set isSpooky, state, halts, never call move /
  spookymove**. Used only: `k.anim.lookAt` (Vector) + `k.anim.customLookAt = true` (the head look-at its spooky path
  sets), the face: `k.Mesh:SetMaterial(k.faceMaterialIndex, Inst_kerfusFace_)` + `k.anim.isFace = true` (setFace()'s
  spooky branch; asset `/Game/meshes/kerfus/Inst_kerfusFace_.Inst_kerfusFace_`; `Inst_kerfusFace_red` /
  `_stare` exist too: setting `fn_kerf_face`), `k.lifeLight` colour/intensity (save, set red, restore).
- **Flow**: refuse "not usable now: no Kerfur near" (most players won't own one). Lights within 15 m out
  `fn_kerf_s` (8-12 s) (lights lock; if none lit it runs in the existing dark). Every 0.2 s: `anim.lookAt` = camera.
  At 60 % of the time one `STEP_MED` one-shot at the Kerfur (no movement). Lights back -> restore at once.
- **Restore** (every exit, also stop()): `anim.customLookAt = false`, `k:setFace()` (the game's own, picks the
  normal face because isSpooky is false), lifeLight back, lights_restore. `forget`: nothing.
- **Test**: "the friend turns" num 77 (needs a Kerfur within 15 m; says so if none).
- **Bot**: `{ "friend_turns", "The friend turns: their Kerfur stares in the dark (needs a Kerfur)" }`, cost 5.

---------------------------------------------------------------------------------------------------------------------
## Batch 10

### 3 `noise` (78) Noise meter, operated by the haunters. Cost 6, cd 1800. L.
- **Rule (user)**: it never attacks by itself. Haunters watch the meter and decide.
- **Meter** (0-100, uses the batch 3 sensor): run +4/s (0 while crouched), land +8, door +7, switch +4, drop +4,
  throw +12; quiet 3 s -> -2/s. Session `fn_noise_min` (5 min). Status `noise=<till>|<pct>|<taps_left>` (every 2 s via
  write_status).
- **Controls** (own EFFECTS entries, `cd = 0`, not in SCARE_ORDER, in the bot's `NoPot`; refuse "no noise session is
  running" otherwise):
  - `noise_tap` (1 pt, max 6 per session, 8 s apart): 2-3 taps (`metalDoorKnock_Cue` or `insanitySfx_metalClings_Cue`
    one-shots) 6-10 m from the player toward their LAST noise event (else behind), each tap 2 m closer than the last
    tap. Meter +5.
  - `noise_unleash` (2 pts): below `fn_noise_pct` (50 %) refused "the meter is only X %". 50-74 %: 3 hard bangs at the
    nearest closed door (else 23-style behind a wall), lights within 12 m flicker 2 s, steps run off. >= 75 %: the
    HUNT through `hunt_run` (obeys `hunt_busy`, `big`, and sets `last_fx.hunt` so the HUNT cooldown applies); if it
    can't start, the 50 % payoff + `jump()`. The session ends.
  - `noise_end` (0 pts): ends the session quietly.
- **Ends**: unleash, end, time (log "faded at X %"), stop(). Nothing tracked (one-shots), locks released.
- **Bot**: Scares entries `noise` "Noise meter: they must stay quiet (you decide when it strikes)" (6),
  `noise_tap` "Noise meter: tap toward their last sound" (1), `noise_unleash` "Noise meter: UNLEASH (from 50 %)" (2),
  `noise_end` "Noise meter: end it" (0). On a successful `noise` reply add one button row (`fx:noise_tap`,
  `fx:noise_unleash`, `fx:noise_end`). `/haunt-status`: "Noise meter: 63 % (unleash from 50 %, HUNT from 75 %), 3:10
  left, 4 taps left". Add `noise` to the bus whitelist.
- **Test rows**: "noise meter (session 90 s)", "noise: tap", "noise: set meter 80 %", "noise: unleash" (num 78).
- **NOT_RANDOM**: yes.

### 11 `shut_in` (79) Shut yourself in. Cost 8, cd 1800. L.
- **Game things**: knocks `metalDoorKnock_Cue` at a plain door 15-25 m away (else `crematorDoorBang_cue` behind a
  wall); hunter = a point in the world walking toward the player, copied from caught.lua's `hunt_start` walk (eye at
  160 cm, a wall in the way stops it, steps `insanityFootstepsMedium_Cue` from where it is every 0.6 s); hidden rule =
  a **closed `door_C`** within 1.1 m of the line hunter-eye -> camera (reactive.lua `door_between`), not any wall.
  Rattle = the jam wiggle (`jammed = true`, `doorOpen(false)`, `jammed = false` after 2.2 s; tease door's method,
  never `jam()`); add the door to main.lua's `jammed_doors` (via a helper) so big_end always unjams it
  (`door_C.jammed` is saved by the game).
- **Flow**: `big_start("shut_in")`. 3 knocks, 4 s, the hunter starts there at 1.4 m/s and searches `fn_shut_s`
  (30-40 s); when blocked it side-steps 1-2 m. Caught early (clear line, within 2 m) or not hidden at the end: lights
  within 12 m out 3 s + `jump()` behind the head (no cost). Hidden (door between for the last 4 s): steps stop at
  that door, the rattle once, 3 steps walk away. `fn_shut_cost` (off) = also call `FXF.caught.verdict` for its cost.
- **Ends**: big_end (unjam, lights); one-shots only.
- **Test**: "shut yourself in (20 s)" num 79.
- **Bot**: `{ "shut_in", "BIG: Shut yourself in (it searches the base)" }`, cost 8. NOT_RANDOM.

---------------------------------------------------------------------------------------------------------------------
## Batch 11 (shared code: "feed watcher")

**Watching a feed** (0.5 s chain while a feed scare runs; status `feed=drone|cam|tv|none` every 2 s so friends can time
it): `w = player().activeInterface`, class `ui_laptop_C`, `w.switcher:GetActiveWidgetIndex() == 5` (the cameras tab:
`button_tab_cams` -> `switcherSwitched(5)`); drone feed = `valid(w.drone) and w.drone.active` (prop_rdrone_C, its
`cam` SceneCaptureComponent2D; `capture(lap)` is called by the laptop); camera feed = `valid(w.cam) and w.cam.active`
(prop_camera_bad_C and subclasses, `cam` component, `capture()` from the laptop). Security TVs: a `prop_tv2_C` within
6 m in view with a valid `bindedCamera` (ticker_surveilanceMaster captures it at its updRate). Both scares are
**usable only while a matching feed is watched** ("not usable now: they are not watching a drone/camera feed").

### 20 `drone_sight` (80) Drone sighting. Cost 4, cd 1200. M.
- FIGURE (figure_setup true) on the floor 10-25 m in front of `drone.cam` (its forward vector, within +-20 deg),
  clear trace from the drone camera to its chest, and NOT seen by the player's own eyes (trace from the player camera
  blocked, or > 40 m). It turns to face the drone. Removed 0.5 s after the feed stops (tab change, laptop closed,
  drone off) or after 60 s: the player "comes back" and nothing is there.
- Test "drone sighting (needs the RC drone feed open)" num 80.
- Bot `{ "drone_sight", "Drone sighting: a figure in their RC drone feed" }`, cost 4. NOT_RANDOM.

### 23 `feed_eyes` (81) Eyes on the feed. Cost 3, cd 1200. M.
- The harmless eyer (`H.eyer_at`, batch 8) 3-6 m in front of the watched camera (`cam` component forward; TV: its
  `bindedCamera`), prefer a spot with no lit light group within 5 m, not seen by the player's eyes. Blinks once at
  4 s. Removed when the feed changes or closes, or after 8-12 s.
- Test "eyes on the feed (needs a camera feed open)" num 81.
- Bot `{ "feed_eyes", "Eyes in their security camera feed" }`, cost 3. NOT_RANDOM.
- Risk: the laptop sets `cam`/`drone` with `setCam`; the tab index 5 is from this build (re-check after a game
  update); TVs only update at the game's security-cam rate (settings `securityCamUpdateRate`).
