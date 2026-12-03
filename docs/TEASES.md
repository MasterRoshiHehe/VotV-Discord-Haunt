# Teases (Haunt 1.9.29+, mod/Scripts/tease.lua) — spoilers

Pattern (docs/STAKES.md "Revision 3"): **tease** (harmless sound from a real place) -> random pause (20-90 s) ->
**payoff** (an existing Haunt scare of the same theme) for about 1 in 4 teases. If the player stands within 4 m of
the tease spot when the payoff is due, it waits (5 s steps, up to 60 s) until they leave. Asleep/paused: it waits
(dropped after `queue_min`).

User-approved list (2026-12-03): server hum dip, terminal clicks, clock ticking, fridge slam, door knock + jam wiggle,
second ATV engine, the game's hallucination sounds. **Not approved:** outside creature call, anything else in STAKES.md.

## Batches
| Batch | Themes | Version | State |
|---|---|---|---|
| 1 | servers, terminal, clock, kitchen | 1.9.29 | built, awaiting user test |
| 2 | door (knock, then Lockdown's jam wiggle), atv (second engine far behind), insanity (game's hallucination sounds) | - | after batch 1 result |

## Batch 1: what each uses (checked in dumps, CL-18319896)
| Theme | Tease | Game things | Payoff |
|---|---|---|---|
| servers | hum of racks within `tease_server_m` (30 m) dips to 5 % for 2.5-3.5 s | `serverBox_C.server_loop` / `server_snd` AudioComponents, `AdjustVolume` fader; **never** `breakServer` | 11 power cut |
| terminal | 6-14 key clicks, typing rhythm | `/Game/audio/ui/terminalClick_Cue` at `laptop_C`, `analogDScreenTest_C`, `panel_SATconsole_C` 2.5-25 m away | 11 power cut |
| clock | 6-12 ticks, 1 per second, 4-9 m away, behind/side | `gclock_tick_Cue` (prop_gclock re-triggers it per swing); no `prop_gclock_C` within 8 m | 23 bang |
| kitchen | one slam, 3-30 m | `impact_fridgeDoor_Cue` at `prop_fridgeDoor_C` / `prop_fridgeDoor2_C` / `prop_fridge_C` (sound only) | 26 water |

All cues are one-shots (no SoundNodeLooping). Racks stand outside: the server tease refuses indoors far from them.

## Scares (main.lua EFFECTS, through run_effect: budget, cooldown, queue, caps)
- `tease_<theme>`: price `tease_cost` (1), cooldown 15 s. Random payoff (`tease_payoff_pct`).
- `payoff_<theme>`: price = payoff scare's price, `tease_discount` (30 %) off while armed (`tease_armed_min`, 5 min
  after a tease), cooldown 60 s; refused while the payoff scare is on its own cooldown or switched off.
- `spook_<theme>`: tease + sure payoff; price tease + payoff (no discount), cooldown 60 s.
- Status lines: `tease_themes`, `cost_tease_/payoff_/spook_<theme>`, `armed_<theme>=<teases> <s left>`, `cd_...`.
- HauntBot: `/spook-tease`, `/spook-payoff`, `/spook-bundle` (choices static; PriceKey ignores tease prices so armed
  discounts never re-register commands); Player board list; `/haunt-status` "Armed:" (hidden from the player).

## Settings (VR: Haunt > Reactive scares > Teases; flat F7 "Tease" rows)
`tease_on`, `tease_on_<theme>`, `tease_payoff_pct` 25, `tease_wait_min/max` 20/90 s, `tease_armed_min` 5,
`tease_discount` 30, `tease_cost` 1, `tease_volume` 1, `tease_server_m` 30. Tests: Test teases page (4 teases, 4 with
payoff 20 s later), VR test ids 65-72.

## Cleanup
stop() on PANIC / mod off / level change: hum back to full (level change: old components forgotten), clicks and ticks
still to come cancelled (generation check), pending payoffs and armed themes dropped. Timers: Haunt's own list only.
