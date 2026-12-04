# Haunt: FNAF picks, feasibility study (2026-12-04, SPOILERS)

Study only, nothing built. Source list: `docs/SCARE-BRAINSTORM-FNAF.md` (numbers below are that doc's numbers).
User's picks (2026-12-04 18:44): **1-11, 13, 14, 15, 18-23, 25** (not 12, 16, 17, 24). User notes: #3 must be
**operated by the haunters** during the scare (not run on its own); #9 gets **about a dozen scenarios** that use
existing spooks; #10 uses **one of the game's computer "finished / ready" sounds** instead of a music box.
Checked against: game build CL-18319896 dumps (`F:\Moddings\VOTV\Claude\dumps\blueprints`, `assets\asset_index.tsv`,
`derived\game_tables.json`) and Haunt 1.9.37 (`mod\Scripts\*.lua`, `bot\HauntBot.cs`).
Per-item specs: **`docs/FNAF-SPECS-1.md`** (batches 1-5) and **`docs/FNAF-SPECS-2.md`** (batches 6-11).

## Verdicts

Cost = Spook Points (ECONOMY.md tiers: 6+ = big, `big_gap` applies). Work: S / M / L.

| # | Haunt id | Short name | Verdict | Work | Cost | Cooldown | Main risk |
|---|---|---|---|---|---|---|---|
| 1 | `back_screen` | Back from the screen | BUILD | M | 4 | 900 s | none special (figure dissolve as scare 5) |
| 2 | `door_breath` | Breathing behind the door | BUILD WITH CHANGES | M | 4 | 900 s | looping breath must be tracked; sound choice needs a listen test |
| 3 | `noise` (+ `noise_tap`, `noise_unleash`, `noise_end`) | Noise meter | BUILD WITH CHANGES | L | 6 (+1/2/0) | 1800 s | polling cost; bot buttons; never fires by itself |
| 4 | `runner` | Runner | BUILD | M | 5 | 900 s | none special |
| 5 | `showtime` | Showtime | BUILD WITH CHANGES | M-L | 6 | 1800 s | tune built from the game's bell (no music box in the game) |
| 6 | `wake_visitor` | Wake-up visitor | BUILD | S-M | 4 | 1200 s | must run right after waking (queue order) |
| 7 | `toy` | Toy in the dark | BUILD WITH CHANGES | M | 5 | 1200 s | spawned doll is a real prop (pick-up, save) |
| 8 | `clatter` | Kitchen clatter | BUILD | S | 2 | 600 s | none |
| 9 | `lying_guide` | Lying guide | BUILD WITH CHANGES | L | 5 | 1200 s | 12 scenarios, many dependencies; built in 2 parts |
| 10 | `ready_beep` | Keep it ready (computer) | BUILD WITH CHANGES | M | 6 | 1800 s | pitch control on one-shots |
| 11 | `shut_in` | Shut yourself in | BUILD WITH CHANGES | L | 8 | 1800 s | overlaps HUNT caught/safe; uses caught.lua |
| 13 | `hello` | Hello? | BUILD WITH CHANGES | S-M | 4 | 900 s | no child voice in the game; flashlight lock shared with stakes |
| 14 | `static_follow` | Static that follows | BUILD | M | 3 | 900 s | moving looping sound must be tracked |
| 15 | `cut_off` | Cut-off message | BUILD | S | 3 | 1200 s | emails stay in the game's inbox (as scare 14) |
| 18 | `friend_turns` | The friend turns | BUILD WITH CHANGES | M | 5 | 1800 s | only if the player owns a Kerfur; never touch its AI |
| 19 | `echo` | Echo of you | BUILD | M | 3 | 900 s | none special |
| 20 | `drone_sight` | Drone sighting | BUILD WITH CHANGES | M | 4 | 1200 s | needs the RC drone item; rarely usable |
| 21 | `chimes` | Countdown chimes | BUILD | M | 5 | 1200 s | lights lock |
| 22 | `vent_fail` | Vent failure | BUILD WITH CHANGES | M | 5 | 1200 s | alarm sound must be tracked |
| 23 | `feed_eyes` | Eyes on the feed | BUILD WITH CHANGES | M | 3 | 1200 s | needs security cameras; rarely usable |
| 25 | `night_shift` | Night shift | BUILD WITH CHANGES | M | 14 pool only | pool cd | touches run_effect pricing |

**DROP: none.** Nothing picked is unrealistic. What changed from the brainstorm and why:
- 2: no "heavy breathing" cue exists under that name; the game's `antibreather_loop_Cue` (looping) is the candidate,
  the existing whisper is the fallback.
- 3: the meter never attacks by itself (user): haunters see it and press Unleash; it fades if nobody does.
- 5: the game has no music box. The tune is an original 8-note melody made from the game's `gclock_bell` strike at
  different pitches (no FNAF music). If no power cut is running, Showtime makes its own (scare 11's code + restore).
- 7: the toy is the game's `keldoll` prop (list_props row `keldoll`, `prop_keldoll_C`), frozen; ends if picked up.
- 9: rooms have no names in the game (`trigger_lightRoot_C` has none); a room is found by an anchor object
  (kitchen_C, bed_C, sink_C ...). Part 1 = engine + 6 scenarios, part 2 = 6 more.
- 10: the music box becomes the signal desk's own "processing finished" sound (`computerWorking_end`,
  analogDScreenTest's comp_stop/finish) or the coordinate desk's `newdesk_panelCoord_pingSuccess`, repeating.
- 11: built on caught.lua's hunter (one point in the world, line of sight); the rule is "a closed door between".
- 13: no child voice in the game; uses `g_laugh_Cue` + whisper. Flashlight dies the way stakes.lua does it.
- 18: the game's own spooky-Kerfur path (`isSpooky`, `spookymove`) ends with `gamemode.wakeup()` and
  `mainPlayer.punch()`: never touched. Only its head look-at, face material and `lifeLight` colour, all restored.
  No following.
- 20 / 23: the feeds live in the laptop's camera tab (`ui_laptop_C.switcher` index 5, `.drone` = prop_rdrone_C,
  `.cam` = prop_camera_bad_C) and security TVs (`prop_tv2_C.bindedCamera`). Both **arm** and wait up to 10 min for the
  player to look at a feed. Shared code, two Discord entries.
- 22: no ventilation system exists; the "system" is pure sound + the sting's screen pulse; it stops when the player
  flips a light switch twice ("reboot").
- 25: mod-side discount in run_effect; the bot does NOT change `cost_` lines (that would re-register commands).

## Build order (batches of 2, easiest and safest first)

Each batch = one build, one user test, then the next (PROOF RULE: one change group per build). Numbers in surprise
mode continue after 60 in this order.

| Batch | Items | Scare no. | Why this order |
|---|---|---|---|
| 1 | 8 clatter, 15 cut_off | 61, 62 | one-shot sounds and emails only; also builds the module (`fnaf.lua`), main.lua wiring, F7 page, bot entries |
| 2 | 6 wake_visitor, 1 back_screen | 63, 64 | state transitions (sleep, screen) + figure, no world changes |
| 3 | 19 echo, 4 runner | 65, 66 | sounds + door checks, no world changes |
| 4 | 2 door_breath, 13 hello | 67, 68 | first tracked loop + flashlight lock |
| 5 | 9 lying_guide part 1, 21 chimes | 69, 70 | lying guide engine + 6 scenarios; lights lock |
| 6 | 9 lying_guide part 2, 14 static_follow | (69), 71 | 6 more scenarios; moving tracked loop |
| 7 | 22 vent_fail, 10 ready_beep | 72, 73 | alarm loop + pitch tricks |
| 8 | 7 toy, 5 showtime | 74, 75 | spawned prop; own power cut + eyer |
| 9 | 25 night_shift, 18 friend_turns | 76, 77 | pricing change; Kerfur visuals |
| 10 | 3 noise, 11 shut_in | 78, 79 | biggest bot work (live buttons) + caught.lua hunter |
| 11 | 20 drone_sight, 23 feed_eyes | 80, 81 | armed feed scares, need items the player may not own |

## Shared rules for every item (read before coding)

1. **One new module** `mod/Scripts/fnaf.lua`, loaded like tease.lua (`FXF.fnaf`, no new main-chunk locals: Lua's
   200-local limit). It returns `M.DEFS`, `M.EFFECTS` (each `{ cost, cd, stop, run }`), `M.TESTS`, `M.ORDER`,
   `M.LABEL`, `M.NOT_RANDOM`, `M.busy()`, `M.status(f)`, `M.tick()` (from main's 0.5 s loop), `M.init(H)`.
2. **main.lua wiring** (batch 1). main.lua's main chunk is AT the 200-local limit (counted 2026-12-04: ~201
   declarations incl. block-scoped ones): add **no** new `local` at top level. The per-scare `fx_<id>` switches are
   made at line ~151 from `SCARE_ORDER`, so fnaf.lua must be loaded **before** that, beside more.lua (line ~111), into a
   global `HAUNT_FNAF` (UE4SS gives each mod its own Lua state; main.lua already defines globals such as `stress`,
   `fx_atv_light`). Then: append `HAUNT_FNAF.ORDER` to `SCARE_ORDER` and `HAUNT_FNAF.LABEL` to `SCARE_LABEL` right after
   their literals; `HAUNT_FNAF.DEFS` to `DEFS`; extend `hidden_no` to 61-81; `NOT_RANDOM` from `HAUNT_FNAF.NOT_RANDOM`;
   after line ~347 `FXF.fnaf = HAUNT_FNAF`; merge `M.EFFECTS` into `EFFECTS` after MORE; `M.init(...)` after the
   stakes block; append `M.TESTS` to `TESTS` (like tease); call `M.tick()` in the 0.5 s loop and `M.status(f)` in
   `write_status`; add `FXF.fnaf.busy()` to the stress test's busy check. `restore_all` and `forget_world` already call
   every `EFFECTS[x].stop(why, forget)`.
3. **Helpers to pass in `M.init`**: everything MORE.init gets, plus `ksl`, `feet_z`, `find_spot`, `SND` (spawn/stop
   with a tag), `fx_sting`, `fx_breath`, `fx_email`, `jump` (MORE.jump), `power`/`power_restore`/`power_busy`,
   `run_lights`, `plain_doors`, `eyes_spawn` (export it from the big-scare block), `big_start`/`big_after`/`big_end`,
   `hunt_busy`, `hunt_run`, `last_fx` getter/setter, `woke()` (BON.woke), `hk` (FXF.hk), `caught` (FXF.caught),
   `tease` (FXF.tease), `stakes` (FXF.stakes), and the existing scare functions the lying guide reuses (list in
   FNAF-SPECS-1.md, item 9).
4. **Timers**: only `H.after` (main's own list). A repeating check is a chain `H.after(0.2, tick)` that first checks
   its generation number (`X.gen`). Never a UE4SS timer, never `ExecuteInGameThreadWithDelay`, never a timer made
   from a UE4SS callback (the 1.9.1 crash).
5. **Sounds**: one-shots (`play_at` / `play_2d` / `PlaySoundAtLocation` with pitch) end by themselves; anything
   looping or longer than 3 s goes through `SND.spawn(cue, at, vol, "fnaf")` and is stopped in that scare's
   `stop()`, its normal end, its error path, PANIC, mod off; level change only forgets. Log `sounds: N stopped`.
6. **Locks**: room lights through `lights_busy` (take / restore), flashlight through `flash_busy` (and refuse if
   stakes' `A.flash` runs), big scares through `big_start`. Refuse ("not usable now: ...") instead of waiting.
7. **Scans**: `FindAllOf` is wrapped; only door_C, trigger_lightRoot_C, lightswitch_C, baseWindow_C, d_window_C,
   alarmLamp_C are cached. Any other class: scan once at scare start, never in a 0.2 s tick (each scan 8-12 ms).
8. **Haunt rules**: no damage, no camera moves, nothing saved changed except what an existing scare already does
   (switch flips, taps, emails), PANIC undoes everything, every scare ends within its stated time, jumpscare sounds
   via `jump()` (never the same twice).
9. **Charging**: run_effect charges only when `run` returns true. Armed scares (1, 20, 23, 6 when awake) return true
   when armed and say so ("armed: it happens when ..."). Control commands (`noise_*`) cost as listed, `cd = 0`, are
   in the bot's `NoPot`.
10. **Logs**: every decision as a sentence with numbers (PROOF RULE), e.g. `clatter: 9 sounds at the kitchen
    (fridge 14.2 m away), stopped after 6.5 s: the player looked toward it`.
11. **Per batch**: bump `VERSION` (main.lua + HauntBot), SCARES.md rows, CHANGELOG, F7 test rows, deploy with
    `scripts\deploy.ps1`, build HauntBot with `scripts\build-bot.ps1` (writes `HauntBot.new.exe` if the bot runs),
    update the Haunt row in `F:\Moddings\VOTV\Claude\docs\STATE.md`. VR menu: none (VR paused by the user 2026-12-03).

## Bot (HauntBot.cs) per batch
- `Scares[]` entry `{ id, "Discord name" }` and `DefaultCost` entry; `/scare` uses autocomplete, the panel builds
  buttons from `Scares[]`, nothing else needed for plain scares.
- `Pooled` gets `night_shift`; `NoPot` gets `noise_tap`, `noise_unleash`, `noise_end`.
- New status keys (`noise`, `armed_fnaf`, `nightshift`) must be added to the multiplayer bus whitelist (the long
  `kv.Key == "lurker" || ...` line) and shown in `/haunt-status` (next to the Lurker line).
- Noise meter: on a successful `noise` result, the reply also carries one button row: `fx:noise_tap`,
  `fx:noise_unleash`, `fx:noise_end` (the normal `fx:` button handler already runs them).

## F7 menu
- New page "Scares 61-81 on/off" (`FM.page_of`: `d.scare > 60` -> `sc_e`), linked from Scares on/off.
- Tests need nothing new: `FM.fill_tests` sorts every test by price.
- New tuning keys go to a new tuning page "FNAF scares" (`FM.page_of`: keys starting `fn_` -> `t_fnaf`).
