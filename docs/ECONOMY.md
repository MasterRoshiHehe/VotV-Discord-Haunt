# Haunt fear point economy (review 2026-12-04, Haunt 1.9.34, commit 79c5a20)

Read from the code: `mod/Scripts/main.lua` (DEFS, pools, `refill`, `BON`, `run_effect`, sleep refill, ritual),
`more.lua` (pool-only spooks), `tease.lua`, `nightfall.lua`, `bot/HauntBot.cs` (pots, votes, ritual).
Nothing was changed. All settings below live in `%LOCALAPPDATA%\VotV\haunt_settings.txt`; the F7 menu, the VR
menu (Haunt > Limits > Budget rules) and the HauntBot app all edit that same file.

## 1. How it works today (defaults)

Every friend has their own wallet ("pool"), keyed by Discord user id; the player's own F7/random scares use "host".

| Rule | Default | Setting |
|---|---|---|
| Wallet size (cap) | 10 points | `budget_max` (2-40) |
| Regen | 1 point every 260 s = **13.8 points/hour**, only while the game runs and only below the cap | `budget_refill` |
| Start balance | **full (10)** for a new friend, and again for everyone after every game restart (wallets live in memory only) | none |
| Regen while paused | x2 (27.7/h) | `pause_refill` |
| Quiet debt | no scare from anyone for 60 min: cap rises to 14 | `quiet_min`, `quiet_extra` |
| Daily free scare | first scare of each real day per friend costs 0, **any price** (HUNT 8, Chase 9, Interference 9 too; not pool-only) | `daily_free` |
| Streak | +3 on the 3rd, 6th, 9th... real day in a row | `streak_on`, `streak_pts` |
| Pair (teamwork) bonus | two different friends' paid scares within 30 s: **+1 each** | `pair_on`, `pair_s`, `pair_pts` |
| Missions | one at a time, 20 min after the last ends; window 15-30 min; pays +1 to +3 to the first friend whose scare lands in the situation | `mission_on`, `mission_min`, `mission_pay` |
| Sleep refill | player sleeps night to day: every wallet gets 50 % / 65 % / 80 % (nights in a row) of its missing points | `sleep_refill`, `sleep_streak` |
| PANIC refund | points paid in the last 60 s come back (mod turns off anyway) | `panic_refund` |
| Ritual | 2+ friends press Join: one free big scare (4+ = HUNT), nobody pays | `ritual_min`, `ritual_cd` (30 min) |
| Pots / votes | friends chip in; price minus discount | `pot_discount` (0 %), `pot_min` (3 min) |
| Waiting scares (asleep/paused) | paid when they run; nothing lost | `queue_*` |
| Missed / failed scare | not charged (charge only after the scare ran) | - |

Limits on the player side: `per_minute` 6 scares/min (all friends together), `big_gap` 10 min between scares of
price 6+, each scare type has its own cooldown (shared by everyone), pool-only spooks share `pooled_cd` 20 min.

### Prices (sinks)

| Tier | Price | Scares (cooldown) |
|---|---|---|
| Tiny | 1 | sound (2 min), breath, knock, bang (5 min), email (10), soundboard (**30 s**), asmongold, atv_light/engine/moved (15-30), lurker_now/end (0) |
| Tease | 1 (`tease_cost`) | 7 teases, **15 s** cooldown each; 25 % chance of a **free** payoff (`tease_payoff_pct`) |
| Small | 2 | flicker, door, spawn, sting, switch, throw, flashlight_flicker, tip, moved, cupboard, water, light_on, voice, rearrange, quiet, mimic_steps, infrasound |
| Medium | 3-5 | figure, ghost, stalker, power, watcher, vent_doll, fake_safe, red_light (3); lights_out, doorside, dont_move, shadow_corner, lurker, fake_out (4); cupboards, false_hunt, presence, lights_toward, jerky (5) |
| Payoff | payoff's price, 30 % off while the theme is armed (5 min) | payoff_<theme>; spook_<theme> = 1 + payoff |
| Big | 6-9 | dont_look, ceiling (6), mannequin (7), hunt, trip, eyes, fog_hunt (8), chase, interference (9) |
| Event (pot only) | 13-20 | storm 13, lockdown 15, nightfall 15, lurker_finale 16, long_night 18, nightfall_lights 18, blackout 20 |

## 2. Points per hour (estimates, default settings)

| Viewer | How they play | Spendable points | What that buys |
|---|---|---|---|
| Idle | checks in about once an hour, spends it all | 10 at the start + daily free, then **~10/h** (wallet is full after 43 min, the rest is wasted) | one big scare an hour, or 3 medium, or 5 small |
| Active (solo) | spends as soon as they can | first hour **~33** (10 start + free scare worth up to 9 + 13.8 regen + ~1 mission), then **~15/h** | then about 1 big + 2 small an hour, or 4-5 medium |
| Max-engaged (with a partner) | coordinates with a friend, chases missions | regen 13.8 + missions 1-3 + pair +1 on every scare. Two friends alternating 1-point scares pay **nothing net** | unlimited tiny scares and teases (only `per_minute` 6 stops them), ~2 bigs/h each, an event every ~45 min per pair |

Whole group, per hour of play: N friends give the player about N x 14 points/h plus N x 10 at every game start,
plus N free scares a day. 2 friends = 28/h, 5 friends = 70/h + 50 at launch.

Events (13-20): one friend can never afford one (max 14 even with quiet debt); two full friends can (20). With 2
friends about one every 45-90 min, with 4 friends one every 20 min (only `pooled_cd` stops it).

## 3. Problems found

1. **Pair bonus is a farm.** Two friends alternating 1-point scares get +1 each back: tiny scares and teases are
   free. Soundboard (30 s) and 7 teases (15 s each) can run 6 a minute forever. A tease also rolls a 25 % free
   payoff (power 3, doorside 4, stalker 3), so the farm also prints free medium scares.
2. **Pressure grows with every friend.** No group limit except 6/min and per-scare cooldowns. Five friends give 5x
   the scares; the start of each session is the worst (everyone full + daily free).
3. **Restart refills everyone.** Wallets are not saved, so each launch gives every friend 10 again; a late joiner
   gets 10 + a free big scare at once.
4. **Daily free scare has no price limit**: every friend's first scare each day can be a free HUNT/Chase/Interference.
5. **Idle viewers waste most regen** (cap reached after 43 min), so the cap feels low for big scares: a 9-point
   scare empties the wallet for 40 min.
6. **Events vs income:** fine for 2 friends, too frequent for 4+ (pooled_cd 20 min is the only brake).
7. **Ritual** is a free big scare every 30 min for any 2 friends, on top of their wallets.
8. Small bugs: PANIC refund ignores the cap; pair/mission/streak bonuses always allow 14 (the quiet-debt cap)
   even when quiet debt is not active.

## 4. Recommendation

Goal: with 2-3 friends the player feels one small/medium scare every 4-6 min, one big every 15-20 min, at most one
event an hour, and that stays the same with 6 friends.

| Change | Now | Suggested | New setting? |
|---|---|---|---|
| Regen | 260 s (13.8/h) | **300 s (12/h)** | existing |
| Wallet cap | 10 | **12** (a 9-point scare leaves 3) | existing |
| Group limit: regen split when many friends are active (scared in last 15 min) | none | each friend's regen = base x min(1, 3 / active friends): **max ~36 points/h for the whole group** | `group_friends` (3) |
| Start balance | full | **half (6)**; wallets saved to `haunt_pools.txt`, so a restart doesn't refill (regen still only while playing) | `start_pct` (50), `pools_save` (on) |
| Daily free scare | any price | **price 3 or less** | `daily_free_max` (3) |
| Pair bonus | +1 each, any scare | **only scares of price 2+, not teases; once per friend per 5 min** | `pair_min_cost` (2), `pair_cd_min` (5) |
| Teases | 15 s cooldown per theme | **60 s per theme, at most 2 teases a minute in total**; no bonuses from teases | `tease_cd` (60), `tease_per_min` (2) |
| Soundboard | 30 s | **60 s** | existing per-scare cd (make cooldowns editable: `cd_<scare>`) |
| Scares per minute | 6 | **4** | existing |
| Event cooldown | 20 min | **30 min** | existing `pooled_cd` |
| Ritual cooldown | 30 min | **45 min** | existing |
| Missions | as is | as is (good, small) | - |
| Sleep refill, streak, quiet debt, pause x2 | as is | as is | - |
| Bugs | | PANIC refund and bonuses respect the real cap | - |

Result (estimates): idle ~12/h, active solo ~13-15/h, max-engaged ~16-18/h (missions + honest pair bonus),
whole group capped near 36/h. One friend: a big scare every ~40 min. Three friends: an event every ~45-60 min.

Should be configurable (F7 + VR menu + HauntBot app): everything in the table, plus per-scare price and cooldown
overrides (`cost_<scare>`, `cd_<scare>`) for streamers who want to tune single scares.

## 5. Open questions for the user

1. Is the group limit (about 36 points/h whatever the number of friends) what you want, or should more friends
   really mean more scares?
2. Wallets saved across restarts, starting half full: OK?
3. Daily free scare only for small ones (price 3 or less): OK, or remove it?
4. Pair bonus only for scares of price 2+, max once per 5 min: OK?
