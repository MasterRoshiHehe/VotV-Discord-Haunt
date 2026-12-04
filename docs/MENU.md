# F7 menu pages (flat menu)

Built 2026-12-04 (not yet deployed or tested in game). Code: `mod/Scripts/main.lua`, section "flat menu (F7)" (`FM` table).

## Keys
- **Up / Down**: pick a row.
- **Right**: open a page (rows ending in `>`), or raise a value. Never fires a test.
- **Left**: lower a value; on any other row, go back one page.
- **Enter**: open a page, press a button (tests, PANIC), or toggle/raise a value.
- **Backspace**: back one page from anywhere. **F7**: close (the menu reopens where you left it).
- Every page starts with `< Back`. Settings still autosave on every change.

## Pages
```
HAUNT
  PANIC: stop and turn everything off
  Haunt settings >
    Fear points (budget, refill, sleep) >
  Discord bot >
    Friend bonuses (free scare, streak, missions, pots) >
  Debug >                       (spoilers)
    Tests >
      Scares 1-20 > / Scares 21-40 > / Scares 41-60 > / Other (heat, teases, nightfall) >
      Test: random scare
    Scares on/off >
    Scare tuning >
      Lights and power / Scare details / Scare 42 / Reactive scares / Heat and consequences / Teases / Nightfall / Other
    Stakes: always roll (testing)
    Stress test x2
```
Surprise mode still hides scare names as "Scare N" on Debug pages.

## Row-to-page table
| Page | Settings (keys) |
|---|---|
| Top | PANIC |
| Haunt settings | enabled, random, random_min, surprise, volume, snd_near, snd_far, per_minute, queue_on, queue_max, queue_min; master switches react_on, tease_on, heat_on, stakes_on, house_on, caught_on |
| Haunt settings > Fear points | budget_max, budget_refill, big_gap, pause_refill, sleep_refill, sleep_streak, quiet_min, quiet_extra |
| Discord bot | allow_discord, panic_refund, remote_volume, mute_discord, voice_seconds |
| Discord bot > Friend bonuses | daily_free, streak_on/pts, pair_on/s/pts, mission_on/min/pay, ritual_min/cd, pot_discount, pot_min, pooled_cd |
| Debug | stakes_always, stress tests |
| Debug > Tests | every test button, split by scare number; heat/tease/nightfall tests on "Other" |
| Debug > Scares on/off | every fx_* switch (scares 1-60, nightfall 15/18/20) |
| Debug > Scare tuning > Lights and power | flicker_*, power_*, lightsout_radius, eyes_power_snd |
| ... > Scare details | figure_*, items_gone_*, spawn_max, email_from, reveal_light, dontmove_*, fakesafe_* |
| ... > Scare 42 | interf_* |
| ... > Reactive scares | react_* (except react_on) |
| ... > Heat and consequences | heat_*, stakes_*, house_*, caught_*, safe_heat |
| ... > Teases | tease_* (except tease_on) |
| ... > Nightfall | nightfall* |
| ... > Other | any key a future module adds that no rule matches (page hidden while empty) |

Rules live in `FM.page_of` / `FM.test_page`: a new setting needs a line there or it lands in Other.

## Terminal idea (not built)
Opening the menu from an in-game computer is possible in principle but not trivial: the typing terminals lock the
camera and send the real keyboard to the game's own widget, so the arrows would drive both. It needs reading the
terminal Blueprints in the dumps (command parser / input widget) before choosing a hook. Rough cost: a day.
