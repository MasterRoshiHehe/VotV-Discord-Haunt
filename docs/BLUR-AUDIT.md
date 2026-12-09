# Blur audit (1.9.76): blurry dark screen edges stuck after a spook

User report 2026-12-09: after some spooks the game's blurry, dark screen-edge effect stays on after the spook. Only a
save + reload clears it.

## How the game draws it (dumps, `blueprints/objects/tickers/ticker_lightsanity.txt`)

- `ticker_lightsanity_C` (one per game, `mainGamemode.obj_tickerInsanity`) has a PostProcessComponent. At BeginPlay it
  makes `dynmat` = a dynamic instance of `pp_sanity_Inst` and adds it as a blendable (0011B-0197).
- Material parameters: `sanity` (every tick from the sanity value, 1256, only while sanity is on and not asleep),
  `rule_pulse` / `rule_blur` (every 0.2 s from the save's rules, 07E1/083C), `nightvision` / `nightvis_mult`
  (ticker_eyeAdaptation), and `scare`.
- `scare(Sub)`: sanity -= Sub, `scare2_Cue` 2D, `TL_scareAnim.PlayFromStart()` (16BE-1689).
- `scare` is written in **one place only**: the timeline's Update (`TL_scareAnim__UpdateFunc` -> 2628 -> 1724,
  `dynmat.SetScalarParameterValue(scare, TL_scareAnim_a)`). `TL_scareAnim__FinishedFunc` (262D) does nothing.
  `resetSanity` / `resetEyeAdap` / settings never touch `scare`.
- So when the timeline stops before its last Update (cut short, its tick stopped), `scare` keeps the value it had and
  nothing in the game ever lowers it. A load spawns a new ticker with a new `dynmat` (scare 0): that is why only a
  reload cleared it. A low `sanity` would come back by itself in light; a stuck `scare` never does.

## Haunt spooks that pulse it (all now through `HAUNT_BLUR.pulse`, main.lua)

| Spook | Where | Before 1.9.76 |
|---|---|---|
| Jump sting (`sting`, and every scare that calls `fx_sting`: big scares' endings, chase, watcher, shut_in, trip...) | main.lua `fx_sting` | `sanity():scare(0)` |
| Figure seen and dissolved (scares 5-6, figure spooks) | main.lua figure follow | `sanity():scare(0)` |
| Sikke hallucination pulse (seen, SHOCK, creep, field, hide, charge, flicker reveal) | sikke.lua `hallu` | `FindFirstOf(...):scare(0)` (any instance, not the game's own) |
| Sikke vanish (shadow poof when seen) | sikke.lua `vanish` | same |

Checked and not a cause:
- `lib.setEvent` (paused.lua hunts' event flag, figures' BeginPlay/Destroyed): changes only `activeEvents`,
  `activeEvents_senders`, `disableEventTrack`, a hint and the MetaP log. No post process.
- Interference screen static (`ppmat_tvNoise_Inst`): its PostProcessComponent sits on the figure; `finish()` sets
  `bEnabled = false` and destroys the figure on every exit.
- Game figures Haunt spawns: `figure_setup` sets `scarePlayerOnDissolve = false`, so the game's own dissolve
  `obj_tickerInsanity.scare()` does not fire for them (Haunt pulses itself).
- "Don't move" (scare 52) lowers the game's sanity on purpose: the game's own sanity blur, left alone.

Not proven: what stopped the timeline early in the user's game. haunt.log never recorded the parameter, so the
watchdog now logs the value, how long after the pulse, and whether the timeline was still playing.

## Fix (1.9.76)

- `HAUNT_BLUR.pulse(why)`: uses the game's own ticker (`gamemode.obj_tickerInsanity`), reads `scare` before Haunt's
  first pulse of a run (only while no pulse is playing) as the value to go back to, then `scare(0)`.
- `HAUNT_BLUR.tick()` (main loop, 0.5 s): `blur_reset_s` (default 8) after Haunt's last pulse, not while the game is
  paused: if the timeline is done and `scare` is not back at that value, set it back and log one line. A timeline that
  still says "playing" gets 3x the time, then it is stopped and reset. `sanity` and the other parameters are never
  touched (the game's real low-sanity blur stays).
- Setting: F7 > Haunt settings > "Clear stuck screen blur after (s), 0=off" (autosave).
- Log line: `blur watchdog: screen pulse still at 0.92 8 s after Haunt's last pulse (jump sting), timeline stopped,
  limit 8 s: put back to 0.00 (its value before the pulse)`.

## Offline test (`test/t_blur.lua`, harness.lua, python lupa runner)

Fake ticker as in the dumps (only Update writes `scare`). New code: 18 passed, 0 failed. Old code: 7 failed (pulse
stopped early / frozen / paused then unpaused / two quick pulses: `scare` stuck at 0.92 for good).
