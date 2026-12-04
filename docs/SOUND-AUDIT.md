# Haunt sound audit (1.9.40, 2026-12-04)

Trigger: a friend's report: after scare 34 (mannequin) its concrete scrape kept playing where it stood.
Rule (HAUNT RULES): every sound a scare starts is stopped on every exit path.

## Cause of the stuck scrape (proved)

- Scare 34 played `physics/scrape/concrete_scrape` with `play_at` = `PlaySoundAtLocation` (fire-and-forget, nothing to stop).
- That SoundWave is a **looping** sound: its cooked asset carries `bLooping` (dumps `_pak/.../concrete_scrape.uasset`;
  `heartbeat1`, `doorbell1` don't). The game itself only plays it through an AudioComponent it controls (`dreamBoulder`).
- So every jump of the mannequin left one endless scrape at that spot. PANIC, mod off, end of the scare: none could stop it.
- Offline repro (old code): 3-14 scrapes still audible after the scare ended by being seen, PANIC, mod off, time, tick error.

## Static scan: every looping game sound Haunt uses

All 213 looping audio assets in the game (bLooping or SoundNodeLooping) matched against every path in the scripts:

| Sound | Used by | How it's played | Before 1.9.40 |
|---|---|---|---|
| concrete_scrape | 34 mannequin | play_at (untracked) | **stuck (the bug)** |
| zombie_idle_Cue | 29 chase | SND.spawn, tag big | OK since 1.9.1 |
| ATV car_drive_loop (from the ATV) | 41 ATV engine, tease atv | tracked component | OK (no deadline if its follow timer died) |
| noise_loop / radionoise | 42 interference static | own list, verified stop, own watchdog | OK |
| ambience_threat | 54 red light | more.lua sound2d, stopped by red_stop | OK |
| server_loop / server_Cue | tease servers | game's own components, volume dipped and put back | OK |

Every other sound Haunt plays is a one-shot (ends by itself).

## Per scare: sound-starting scares and their exit paths

Exit paths: normal end, PANIC, mod off, level change / leaving, timer error (tick dies), queue/pause (scares wait before
they start, so no sound is running while queued).

| Scare | Sound kind | End | PANIC | Mod off | Level change | Tick error |
|---|---|---|---|---|---|---|
| all other scares | one-shots (play_at / play_2d) | ends itself | n/a | n/a | n/a | n/a |
| 34 mannequin | looping scrape per jump | **fixed**: cut after 1.2 s | big_end + SND | same | world gone | **fixed**: big watchdog |
| 29 chase | looping moan | big_end | SND.stop | SND.stop | world gone | **fixed**: big watchdog + sweep |
| 41 ATV engine | engine loop | follow() stops by 25 s | SND.stop | SND.stop | world gone | **fixed**: 30 s deadline |
| 42 interference | static loop | finish() | M.stop | M.stop | M.stop | own watchdog (unseen + 90 s) |
| 45 dead quiet | sound mix (other thread's fix) | quiet_off | yes | yes | yes | timer |
| 24-25 cupboards | door volume x1.4 | 4 s timer | cup_restore | cup_restore | dropped | n/a |
| 53 infrasound | 2D rumble | infra_stop | e.stop + SND | same | forget | **fixed**: sweep deadline |
| 54 red light | 2D threat loop | red_stop | e.stop + SND | same | forget | timer is single (no chain) + sweep |
| reactive 1, 8, 9, 13, 49 | tracked comps | own cut | e.stop + SND | same | forget | **fixed**: sweep deadline |
| teases (servers, terminal, clock, kitchen, door, atv, insanity) | one-shots; hum dip; atv loop | own timers | M.stop + SND | same | forget | **fixed**: atv deadline len+3 s |
| 61-62 (fnaf.lua) | one-shots via play_at | n/a | n/a | n/a | n/a | covered by the loop guard |
| stakes, caught, heat, nightfall | one-shots / none | n/a | | | | |

## Safety net added (main.lua 1.9.40)

1. **Loop guard**: `play_at` / `play_2d` check each sound once (SoundWave `bLooping`, or `Duration` >= 9999 =
   UE's INDEFINITELY_LOOPING_DURATION for cues). A looping one is played as a tracked component and cut after
   `snd_loop_s` (1.2 s), logged once: "sounds: <asset> loops: played as a one-shot it is cut after 1.2 s".
2. **Central registry** `SND.list`: main's own components plus more.lua, reactive.lua and tease.lua components
   (global `HAUNT_TRACK`). PANIC and mod off stop all; a big scare's end stops its own.
3. **Sound watchdog** `SND.sweep()` every 0.5 s: anything still playing past its deadline (`snd_max_s`, 300 s, or
   the caller's) is stopped and logged: "sounds: watchdog stopped a <tag> sound still playing after N s".
4. **Big-scare watchdog**: a big scare still "running" after `snd_max_s` (its tick died) is ended with big_end.

Settings: F7 > Audio > "Looping sound cut after (s)" and "Any scare sound stops after (s)" (autosave).

## Offline tests (fake engine, `test/t_sound.lua` with `test/harness.lua`)

- New code: 37 passed, 0 failed. Old code: 14 failed (stuck scrapes on every path, big scare never ended after a tick error).
- FNAF suite (t_fnaf.lua) on the new code: 114 passed, 0 failed.
- Covered: mannequin seen / PANIC / mod off / time / tick error / level change; loop guard on play_at; orphan watchdog;
  every one of the 87 test buttons with **every** audio asset treated as looping, then PANIC (A1) and with no PANIC
  after 400-800 s (A2): nothing left audible.
- Run: `lua5.4 harness.lua <mod/Scripts dir> t_sound.lua` (no lua5.4 binary here: python `lupa` runner).
