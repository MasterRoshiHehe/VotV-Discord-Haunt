# Haunt crash audit (1.9.1, 2026-12-03)

Spoilers: names every scare. Scope: `mod/Scripts/main.lua` + `interference.lua`, every scare's code read and the game
classes it drives checked in the decompiled blueprints (`Claude/dumps/blueprints`).

## Crashes and their causes

| Crash | Evidence | Cause | Fix |
|---|---|---|---|
| Friend: `calling close on bad self (FILE*)` (main.lua:132), then `PANIC ... Ref was not function` | friend's log | Lua run on two threads at once: timers via `ExecuteWithDelay` (UE4SS thread) **and** `RegisterKeyBind` callbacks (also UE4SS's own thread: F7, arrows and **Enter**, pressed a lot when typing on the base computers) | 1.9.1: timers on the game thread (02af9f9); **keys now polled on the game thread** (`PlayerController.IsInputKeyDown`, 50 ms), no `RegisterKeyBind` left |
| User 2026-12-03 00:52, scare 36 (heap corruption 0xC0000374) | dump `crashlogs/20261203-005249`: UE4SS threw a C++ exception on the game thread inside its own tick hook; the engine crash reporter then hit the corrupted heap | `ExecuteInGameThreadWithDelay` re-armed from inside its own callback 10x/s (02af9f9), plus scare 36's eyes deleting themselves and being respawned every 1.5 s (below) | own timer list (02af9f9) + eyes fix |

Only 4 UE4SS loops exist, all made once at load (timers 50 ms, keys 50 ms, pose 100 ms, main 500 ms). No hooks,
no `NotifyOnNewObject`, no async Lua.

## Per scare

| # | Name | Risks found | Fix |
|---|---|---|---|
| 1 | sounds | none (PlaySoundAtLocation, null world context is a no-op) | - |
| 2 | flicker lights | lamps checked `valid()` each step | - |
| 3 | doors | none | - |
| 4 | items appear | items survive a level change in the vanish list | list cleared on level change |
| 5 | shadow figure | 0.5 s watcher; figure timers set in BeginPlay (synchronous, checked) | - |
| 6 | ghost | `timer_disappear` set in BeginPlay synchronously, so the clear works (checked) | - |
| 7 | jump sting | none | - |
| 8 | breath | none | - |
| 9 | stalker | `stalker_busy` could stay set across a level change | reset on level change |
| 10 | light switch | none | - |
| 11 | power cut | restore could hit the next level's gamemode | state dropped on level change (no restore into the new level) |
| 12 | thrown item | none | - |
| 13 | knocking | none | - |
| 14 | email | none | - |
| 15 | HUNT | `hunt_busy` across level change | reset on level change |
| 16-17 | Discord soundboard / voice | pose file written by the game-thread loop only | - |
| 18 | lights out | none | - |
| 19 | trip | `trip_busy` across level change | reset on level change |
| 20 | flashlight flicker | none | - |
| 21-23 | falling item / moved item / bang | none | - |
| 24-25 | cupboard(s) | slam-volume list compared a possibly destroyed component; re-push used the mesh unchecked | `valid()` checks added |
| 26-27 | water / light on | list across level change | cleared on level change |
| 28 | door side | as 4 | as 4 |
| 29 | the chase | tick stopped with no camera and left the big-scare slot taken until PANIC; corpse attack timers are synchronous (clear works, checked) | ends the scare instead |
| 30 | false hunt | as 15 | - |
| 31 | lockdown | doors unjammed by the game's own `jamCancel`, PANIC clears `jammed` | - |
| 32 | storm reveal | none | - |
| 33 | don't look | as 29 | ends the scare instead |
| 34 | mannequin | as 29; an error after it claimed the slot kept every big scare refused | ends the scare; errors free the slot |
| 35 | in the ceiling | none | - |
| 36 | eyes in the dark | **game's eyer_C deletes itself**: BeginPlay -> `Delay(1)` -> `del` every 0.5 s -> `K2_DestroyActor` when closer than `distance/1.5` (33 m). Haunt cleared `del` at spawn, before it existed, so each eye pair vanished after 1.5 s and Haunt spawned a new Character + AI controller, over and over. `addAnger` (anger -> `goAngry` -> `tryJump` at the player) was not cleared. Tick stopped with no camera | `distance = 0` before BeginPlay, `del` cleared again at 1.3 s, `addAnger` cleared, at most 1 respawn then the scare ends, ends with no camera |
| 37 | presence | camera read after claiming the slot (error = slot stuck) | camera checked first |
| 38 | fog hunt | none | - |
| 39-41 | ATV 1-3 | none (all `valid()` checked, engine sound auto-destroys) | - |
| 42 | interference | static components never destroyed after a clean stop (1 small leak per appearance), colour maps re-imported from disk each appearance (hitch, no crash) | not changed (no crash) |
| 43 | Asmongold | none (game's own addRoach) | - |

## Every scare, all of them

- **Level change** (main menu, another save): pending timers, busy flags, spawned-actor lists and the big-scare slot are
  dropped without touching the new level. Logged as `level changed (...)`.
- Every Lua callback is wrapped (`safe` / `pcall`); errors go to haunt.log, never to UE4SS.
- Every spawn calls `FinishSpawningActor` even if setup fails (setup is in `pcall`).

## Stress test

Flat menu (F7) bottom rows, or inbox line `stress all|big|<test id> [times]`:
"Stress test: every scare once, one by one" and "Stress test: scares 29-38 twice". Each waits for the one before to
finish (max 120 s). haunt.log: `stress k/n <id>: ok|refused: ...`, then `stress: done`. PANIC stops it.

Checked offline (Lua 5.4 with a fake engine): load, eyes (look / never look), level change mid-scare, key polling,
stress of all 44 tests. Old code reproduced the eyes self-delete loop; new code: 0.

## Sounds left playing (1.9.1)

Cause (chase, scare 29): its moan was played with `PlaySoundAtLocation` every 3-5 s. `zombie_idle_Cue` contains a
`SoundNodeLooping` (UE4SS object dump + pak), so every moan looped forever with no handle to stop it.
Fix: looping or long sounds go through `SND.spawn` (SpawnSoundAtLocation, kept in `SND.list`). Chase makes one moan
that moves with the figure. `big_end` stops + destroys the "big" sounds, `restore_all` (PANIC / mod off) stops all,
level change drops the list. haunt.log: `sounds: N stopped (<scare> <why>)`.
Audit of every sound Haunt plays: all cue/wave assets checked for looping nodes, only `zombie_idle_Cue` loops.
Other sounds: one-shot `play_at`/`play_2d` (end by themselves); ATV second engine (stops itself, now also in
`SND.list`); interference static (own list, stop + verify); cupboard slam volume (restored); actors' own sounds go
with the actor (dissolve / destroy in `big_end`).

## Dead quiet sound mix (1.9.6)
Scare 45 pushes its own SoundMix (made once in /Engine/Transient, rooted so GC never frees it) with volume overrides
on the ambience classes. Every exit pops it: its own timer, PANIC, mod off and level change (EFFECTS.quiet.stop).
If the mix cannot be made the scare refuses ("could not make Haunt's sound mix") and nothing is pushed.

## Scare 42 screen static (1.9.10)
An unbound PostProcessComponent with a dynamic instance of the game's ppmat_tvNoise_Inst lives on the figure actor.
finish() (every end: looked long enough, walked up, unseen, watchdog, error, PANIC, mod off, level change) turns it
off and then destroys the figure with it, so the static can never stay on screen. If it cannot be made, haunt.log
says "screen static: could not be made" and the scare runs with sound only.
