# Spook Points overhaul (missions + whole economy)

Study 2026-12-08, read from the live code (Haunt `main.lua` DEFS, `BON`, `run_effect`, `FXF.wal_*`; `heat.lua`; `tease.lua`; `HauntBot.cs` MissionLoop, BonusText). Default settings assumed (your own `haunt_settings.txt` was not read). Proposal only: nothing changed, no version bump. Replaces the numbers in `ECONOMY.md` (that one was written for 1.9.34, before the 1.9.36 changes).

## 1. Short answer

- **Your mission idea makes sense.** Today a mission is almost worthless: it pays 1-3 points, but your scare still costs its full price, so with the cheapest scare (1 point) most missions give you **nothing** back, and with a normal scare you **lose** points.
- **Friends are right too.** Since 1.9.36 a friend gets 1 point every 10 minutes (6 an hour). The average scare costs about 3.7. After the first few minutes of an evening that is **one small scare every 30 minutes**.
- Recommendation: **Option B** below. Points come 3x faster, wallet holds 20, the mission scare is free (up to 4 points) and still pays, and prices go up when the player is already very scared, so lots of friends can't bury the player.

## 2. How it works today (defaults)

| Income | Today |
|---|---|
| Regen | 1 point / 10 min = **6 per hour**, also while nobody plays |
| Wallet | max **10** (full after 100 min away) |
| New friend | starts full (10) |
| Daily free scare | first scare each day free, only scares costing 4 or less |
| Missions | one at a time, new one 20 min after the last ends, pays 1-3 to the first friend whose scare lands |
| Streak | +3 on the 3rd, 6th, 9th day in a row |
| Teamwork (pair) | two friends scare within 30 s: +1 each |
| Sleep refill | player sleeps night to day: half of the missing points (only friends who paid this session) |

Prices: 61 normal scares, **average 3.7, middle 3**. Counts: 1 point: 9, 2: 13, 3: 15, 4: 7, 5: 4, 6: 4, 7: 4, 8: 3, 9: 1, 10: 1. Events 13-20 only via pots.

### A friend's 2-hour evening today

10 (start) + 12 (regen) + about 3 (free scare) + about 1 (missions) = **about 26 points = 7 scares in 2 hours**. Most of it is spent in the first 10 minutes, then it's one 3-point scare every 30 min. A big scare (8) is 80 minutes of saving. That is the "we never have points" feeling.

## 3. Missions, the math

Any scare counts, so the smart move is the cheapest one (1 point). The DM and board don't say that.

| Pays | Missions | With a 1-point scare | With a normal 3-4 point scare |
|---|---|---|---|
| +1 | computer, stand still, hold object, flashlight on, sit, running, walking slowly, no scare for 10 min, indoors at night, email (10 missions) | **net 0** | net -2 to -3 |
| +2 | asleep, outside at night, outside in the day, look at sky, just woke up, crouching (6) | net +1 | net -1 to -2 |
| +3 | drive the ATV (1) | net +2 | net -1 to 0 |

Average over all missions with the cheapest scare: **+0.5 point**. About 2-3 missions an hour for the whole group, first friend only. So missions add about 1 point an hour. Not worth chasing.

### Problems found in the code (from reading, not tested)
1. **Mission pay is lost when the wallet is full** (the bonus is cut at the cap, no message).
2. **"Asleep" mission pays when the scare is queued**, not when it plays. The scare is charged later on wake-up; if it expires or the friend has no points then, the mission was free. (Scares never play while asleep, so this mission can only be done this way.)
3. **Teamwork +1 also fires on the free scare of the day** (costs 0).
4. **Email mission is always net 0** (email costs 1, pays 1).
5. DM text: "Any scare counts (/spook1 to /spook10, the panel)" reads like you should use a big one. Board line: "Mission: ... (+N, M left)" shows the reward but not that your scare still costs its price.

### Your idea: mission scare free, then +1

Makes sense, but needs one limit. Ways to abuse it, and the fix:

| Abuse | Fix |
|---|---|
| Use the 10-point Chase during a mission: free big scare + points | Free **up to 4 points** (same as the daily free scare). A bigger scare gets 4 off. |
| Free scare of the day used for the mission: double free | The mission then only pays its reward |
| Two friends taking turns farming | Not possible: one mission at a time, 20 min apart, first friend wins. Max for the whole group: about 2.5 missions an hour x (4 free + 2-3 pay) = **about 17 points of value an hour**. Fine. |
| Mission scare + a friend's scare within 30 s = teamwork +1 each | Teamwork only for scares that actually cost 2+ (see options) |
| Asleep-queue trick (problem 2) becomes bigger | Check and pay the mission when the queued scare **plays** (on wake-up) |
| Same friend wins every mission | Optional: max 3 missions per friend per day |

Other mission ideas (for any option):
- **Refund instead of free**: get back 100 % of the price up to 4. Same result as "free", easier to explain: "free".
- **Reward scales with price**: pay = 1 + half the price (1-point scare: +1, 4: +3, 8: +5). Rewards bold scares, but big scares are capped at one per 10 min anyway.
- **Mission must cost at least 2**: stops 1-point spam, but makes missions feel worse. Not recommended.
- Missions **more often** (new one after 10 min instead of 20) once they are worth something.

## 4. Target (please confirm)

For **one active friend** in a stream evening: a small scare (1-2) about every 5 min, or a medium (3-5) every 15 min, plus **one big scare an hour**. That needs about **20 points an hour**. Today: 6.

For **the player**: with 4 friends at 20/hour that is about 80 points = 22 scares an hour (one every 2-3 min). Busy, so the group needs a brake that doesn't make each friend poorer. Brakes that already exist: 6 scares a minute max, big scares 10 min apart, each scare's own cooldown, the heat meter.

## 5. Options

### Option A: retune (mostly settings, small code)
| Change | Now | New |
|---|---|---|
| Regen | 600 s (6/h) | **180 s (20/h)** |
| Wallet | 10 | **20** |
| New friend starts with | 10 | 10 (half) |
| Daily free scare | up to 4 | up to 5 |
| Mission | scare costs full price, pays 1/2/3 | **scare free up to 4**, pays **2/3/5** (`mission_pay` 1 -> 1.5) |
| Teamwork +1 | any scare | only scares costing 2+ |
| Max scares a minute | 6 | 4 |
| Bugs | | fixes 1-5 above |

Friend's 2-hour evening: 10 + 40 + 5 + about 8 (missions) = **about 63 points = 17 scares** (one every 7 min, a big one each hour). 4 friends: about 4x that, only the per-minute and per-scare limits stop it.

### Option B (recommended): A + prices follow the heat meter
Everything in A, plus: the price depends on how scared the player already is (the heat meter friends already see on the board).
| Heat | Price |
|---|---|
| Quiet (under 30) | **x0.75** (rounded up, min 1) |
| Uneasy (30-59) | normal |
| Hot (60+) | **x1.5** (rounded up) |

Why: one or two friends keep the player mostly quiet, so their scares are cheap. Five friends push the heat to hot within minutes (heat falls 3 a minute; 2 scares a minute add about 12) and every scare costs 1.5x, so the group slows down on its own, without cutting anyone's income. It also rewards waiting for the right moment. The board shows the price **with heat** (it already sends this game's prices).
Missions stay "free up to 4" at the base price.

### Option C: A + group cap (old proposal)
Everything in A, plus: when more than 3 friends scared in the last 15 min, everyone's regen is split (`20 x 3 / active friends`). Whole group max about 60 points an hour. Simple and strict, but with 6 friends each gets 10/hour again: the "never have points" complaint comes back for big groups. Not recommended.

### Comparison
| | Today | A | B | C |
|---|---|---|---|---|
| Active friend, points per hour | 6 | 20 | 20 (worth ~27 when quiet, ~13 when hot) | 20, less in big groups |
| Mission worth | ~0 | +2-5 and a free scare | same | same |
| Brake for big groups | per-minute only | per-minute 4 | **heat prices** + per-minute | regen split |
| Code work | - | small | medium | small-medium |

## 6. Game running vs Discord only

- **Needs the player's game running** (all in the mod's `main.lua`): wallets and regen, prices, free scares, missions (posted and checked by the mod), teamwork, heat prices. Regen is counted in real time, so offline friends still fill up; it shows up when the game next loads.
- **Discord/HauntBot only** (display): mission DM and board text, help text (it reads the regen from the game already), price list on the board. HauntBot cannot add points by itself today.
- Friends with an **old HauntBot** see the game's live prices anyway (sent by the mod), except heat prices in Option B (needs a HauntBot update for the board to show them).

## 7. Moving existing wallets

- Balances stay as they are (`haunt_wallets.txt`). Raising the wallet to 20 doesn't change anyone's points.
- One-time **welcome top-up**: on the first start of the new version, every wallet below 10 goes up to 10, so friends notice the change.
- Settings: the usual migration (next `balance` step) only changes values still at the old defaults; your own changes stay.
- Two-PC wallet sync works the same (newest wins). Both players should update together, or the old game keeps the old rules.

## 8. Better display (any option)

- Mission line: "Mission: scare them while they sit on a chair. **Your scare is free (up to 4) and you get +3.** 12 min left."
- Show "next point in 2:40" next to the wallet on the board.
- When a mission's reward would be lost because the wallet is full, say so.

## 9. Open questions

1. Is the target right: about 20 points an hour for an active friend (a small scare every ~5 min, one big an hour)?
2. Option B (prices go up when the player is very scared), A (just more points) or C (group cap)?
3. Mission scare free **up to 4 points**, bigger scares get 4 off: OK?
4. Mission rewards 2/3/5 instead of 1/2/3: OK?
5. Welcome top-up to 10 for everyone on update: yes?
6. Should a friend be limited to 3 missions a day?
7. Max 4 scares a minute for the player (now 6): OK?
