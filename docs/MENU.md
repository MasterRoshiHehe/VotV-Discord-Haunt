# F7 menu pages (flat menu)

Built + deployed 2026-12-04 (v2 with the user's answers), awaiting in-game test. Code: `mod/Scripts/main.lua`, section "flat menu (F7)" (`FM` table).

## Keys
- **Up / Down**: pick a row.
- **Right**: open a page (rows ending in `>`), or raise a value. Never fires a test.
- **Left**: lower a value; on any other row, go back one page.
- **Enter**: open a page, press a button (tests, PANIC), or toggle/raise a value.
- **Backspace**: back one page from anywhere. **F7**: close (the menu reopens where you left it).
- Every page starts with `< Back`. Settings still autosave on every change.

## Pages
User's choices 2026-12-04: Spook Points and Audio on the top page; heat/stakes/house/caught switches only under
Debug [SPOILERS]; F7 reopens on the last page; no confirm step.
```
HAUNT
  PANIC: stop and turn everything off
  Haunt settings >
  Spook Points >
  Discord bot >
    Friend bonuses (free scare, streak, missions, pots) >
  Audio >
  Debug [SPOILERS] >
    Tests >  Scares 1-20 / 21-40 / 41-60 / Other (heat, teases, nightfall), Test: random scare
    Scares on/off >  Scares 1-20 / 21-40 / 41-60 / Other (nightfall)
    Heat and consequences >  Heat meter / Consequence roll (stakes) / House remembers / Caught or safe
    Scare tuning >  Lights and power / Scare details / Scare 42 / Reactive scares / Teases / Nightfall / Other
    Stakes: always roll (testing), Stress test x2
```
Surprise mode still hides scare names as "Scare N". Links to empty pages (module not loaded) are hidden.

## Row-to-page table
| Page | Settings (keys) |
|---|---|
| Top | PANIC |
| Haunt settings | enabled, random, random_min, surprise, per_minute, queue_on, queue_max, queue_min, dream_guard, dream_wake_s (1.9.62), react_on, tease_on |
| Spook Points | budget_max, budget_refill, big_gap, sleep_refill, sleep_streak, daily_free, daily_free_max |
| Discord bot | allow_discord, panic_refund, voice_seconds |
| Discord bot > Friend bonuses | streak_on/pts, pair_on/s/pts, mission_on/min/pay, ritual_min/cd, pot_discount, pot_min, pooled_cd |
| Audio | volume, snd_near, snd_far, remote_volume, mute_discord |
| Debug | stakes_always, stress tests |
| Debug > Tests | every test button, split by scare number |
| Debug > Scares on/off | fx_* switches split by scare number; nightfall 15/18/20 on Other |
| Debug > Heat and consequences | heat_* (incl. heat_on), stakes_* (incl. stakes_on), house_*, caught_* + safe_heat |
| Debug > Scare tuning > Lights and power | flicker_*, power_*, lightsout_radius, eyes_power_snd |
| ... > Scare details | figure_*, items_gone_*, spawn_max, email_from, reveal_light, dontmove_*, fakesafe_* |
| ... > Scare 42 | interf_* |
| ... > Reactive scares | react_* (except react_on) |
| ... > Teases | tease_* (except tease_on) |
| ... > Nightfall | nightfall* |
| ... > Other | any key a future module adds that no rule matches |

Rules live in `FM.page_of` / `FM.test_page`: a new setting needs a line there or it lands in Other.

## Terminal idea (not built)
Opening the menu from an in-game computer is possible in principle but not trivial: the typing terminals lock the
camera and send the real keyboard to the game's own widget, so the arrows would drive both. It needs reading the
terminal Blueprints in the dumps (command parser / input widget) before choosing a hook. Rough cost: a day.
