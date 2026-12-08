# Haunt: glitched "Paused" text and real consequences (study, 2026-12-07)

**Status 2026-12-08:** user answers: build pause A + B; consequences/damage OFF by default; a haunt can NEVER kill the player (that is the only limit); no server breaking for now. Part 1 built in **Haunt 1.9.63** (`mod/Scripts/paused.lua`, tests `test/t_paused.lua`), see "Built" below. Part 2 (damage only) built in **Haunt 1.9.75** (`mod/Scripts/pain.lua`, `HAUNT_HURT()`, tests `test/t_pain.lua` 20/20): off by default; floor 40 (10-90), most 20 per hit, one hit per 60 s, none 60 s after loading; blood always false, punch() never used. Hurts: caught in HUNT 15 / Lockdown 20 / Chase 15 / Shut in 15 (small 8), runner 5, trip 6, Sikke knock-downs 12; x heat (0.75-1.25) x setting. Sanity/tired/power/server parts not built (user: damage only, no server breaking). The "Paused?" spook (part 1, last line) not built.

Research (2026-12-07): Game build CL-18319896, checked in the decompiled files under `F:\Moddings\VOTV\Claude\dumps\blueprints` (files named below).

---

## Part 1: the flickering "Paused" text

### How the game does it

- The pause menu is `ui_menu` (`gamemode.pause_mainMenu`). Its big title `text_name` normally says **"Paused"** (`ui_menu.setMainText`).
- The flicker comes from `ticker_paused` (`objects/tickers/ticker_paused.txt`). The game spawns it at start and it runs even while the game is paused. Every frame, **if the pause menu is open and an event is active**, it:
  - shakes, stretches, slants and tilts the title at random,
  - flashes its colour between white, red and black,
  - swaps random letters of "Paused" for garbage characters (`replace()`).
- "An event is active" = `lib.getEvent()` (`main/lib.txt`): the game's event counter `gamemode.activeEvents` is above 0, **or** the player is more than 900 m from the map centre. Events raise and lower that counter with `lib.setEvent(true/false, ...)`. About 100 game things call it (UFOs, Krampus, Ariral, the corpse, cookie man, goat, etc.).

### What else an active event does (important)

Found in `ui_menu.enterPause`, `mainGamemode`, `area_transition`, `dreamBase`:

1. **Esc no longer pauses the game.** The menu opens with a blur, but the world keeps running behind it. (This is the real horror trick: you can't pause your way out.)
2. Save buttons are greyed out and saving is refused.
3. "Quit to menu" does nothing.
4. Sleeping is refused ("I do not want to sleep... i can sense something...").
5. Dreams end early, area transitions (caves etc.) are blocked.
6. The game's threat ambience plays, if the player has that audio setting on.

### Three ways Haunt could use it

| Way | What it does | Lua? | Risk |
|---|---|---|---|
| **A. Real event flag** | During a big spook, Haunt calls the game's own `lib.setEvent(true)`, then `setEvent(false)` when it ends. Exactly like a vanilla event: glitched title, game keeps running behind the menu. | Yes. Same call style Haunt already uses for `lib.addEmail` / `lib.addHint`. | **Medium.** If Haunt ever fails to switch it off, the player can't save, sleep or quit to menu until reload. Needs a hard time cap and cleanup on every exit. |
| **B. Look-only copy** | Haunt does not touch the event counter. While the pause menu is open inside a "glitch window" after a spook, Haunt shakes/recolours/scrambles the title itself, the same way the ticker does. Game pauses normally, nothing is blocked. | Yes (widget calls). The game resets the title every time the menu opens (`enterPause`), so it heals itself. | **Low.** Only open question: Haunt's loop must run while the game is paused (needs a short test). |
| **C. Forced fake pause** | Haunt opens the pause menu itself for 1-3 s with the glitch, then closes it. | Possible (`enterPause` / `resume`). | **High-ish.** Grabs the mouse and input, may misbehave in VR, feels like a bug. Not recommended. |

**Recommendation:** B as an "aftertaste" (60 s after any medium or big spook, if they pause, the title is glitched), and A only during the biggest hunts, capped at 90 s, cleared on end / PANIC / mod off / level change, plus an F7 button "Clear stuck event". Skip C.

Fairness rule for A: while the menu is open, Haunt must not count the player as "caught" (they can't move).

### Spooks it fits

- **A (can't pause out):** 15 HUNT, 29 The Chase, 31 Lockdown, 59 Long Night (only during its hunt act), 60 Lurker Finale, 94 Shut yourself in, 97 Sikke SHOCK, 105 Hide and seek, 106 Field trip.
- **B (glitch window after):** 30 false hunt, 33 don't look, 34 mannequin, 36 eyes, 42 interference, 56 jerky, 58 fake out, 68 runner, 86 showtime, 103/104 Sikke closer, 107 copycat.
- **New cheap spook "Paused?"** (cost 1, 300 s): arms B for 5 minutes. Nothing happens unless they press Esc. Good for teases.

### Built (1.9.63)

- `paused.lua`, one 33 ms game-thread loop. A: flag up while `hunt_busy` (real and fake HUNT build-ups, so pausing never tells them apart) or `big_running()` is lockdown / chase / shut_in / sk_shock / sk_hide / sk_field; never while asleep, dreaming, dead or mod off; sender = the `ticker_paused_C` actor; down when the scare ends, after `pause_event_max` (90 s), on PANIC / mod off; forgotten (not lowered) on level change; never lowered if the game already cleared it (avoids the game's "negative event" warning). Lowered while the menu is open: `enterPause()` is called again so the menu becomes a normal pause.
- B: window = `pause_glitch_s` (60 s) after a spook of `pause_glitch_cost` (4)+ points (+30 s), and all through any big scare / hunt. Copies the ticker's shake/colour/scramble at ~30 Hz (exponents halved for the lower rate). Skipped while a real event is up (the game does it then). Title reset when the window ends with the menu open.
- Fairness: `HAUNT_PAUSE_GRACE()` (menu open or closed < `pause_grace_s` 2 s ago): caught.lua (no caught during the HUNT, menu open at the reveal = safe, the chase corpse waits), fnaf.lua 94/96 shut in (no caught; menu open at the end = it leaves), sikke.lua knock_down refused. `blocked()` treats the open menu as paused (scares queue).
- F7 > Debug [SPOILERS] > Heat and consequences > Glitched pause menu: 7 settings. Tests: F7 > Debug > Tests > No price: "glitched 'Paused' for 5 min", "Esc can't pause for 30 s".
- Not yet checked in game: whether Haunt's loop runs while the game is really paused (B needs it; nightfall.lua and the scare queue suggest it does).

---

## Part 2: real consequences

### What the game offers (checked)

| Tool | Game function | Effect | Comes back? |
|---|---|---|---|
| **Hurt** | `mainPlayer."Add Player Damage"(dmg, fromWhere, ...)` | Health drops, red hit arrow from that side. Game already skips it when dreaming, dead or immortal. **At 0 health it kills**, so Haunt must cap it. | Yes: the game heals 1 health every 6 s (10 per minute), plus food and medkits. |
| **Knock down + hurt** | `mainPlayer.punch(...)` = ragdoll + damage + hit arrow | Same as Haunt's trip, plus damage. | Yes |
| **Sanity hit** | `ticker_lightsanity.sanity` (0-1), as scare 52 already does | Below 50 % the game's own figures start; below 10 % the game's "sanity damage" rule can hurt them every heartbeat. | Yes, recovers in light |
| **Tired** | `mainPlayer.save_sleep` (100 = rested) | Player needs to sleep or drink coffee sooner. | Sleep or coffee |
| **Hungry** | `mainPlayer.save_food` | Needs to eat sooner. | Food |
| **Drop / flashlight dies / room dark / it took something** | Already built in `stakes.lua` and `caught.lua` | | Yes (timers) |
| **Power stays off** | the basement panel's own light lever (Haunt scare 11 already flips it) | Without the auto-restore, the player has to walk to the panel. | When they flip it |
| **Server breaks** | `serverBox.breakServer()` (the game's own random failure) | Normal VotV chore: repair it. | When repaired |

Do not use:
- Blood on damage (`blood = true`): starts the game's bleeding effect, which keeps hurting and drops items. Always `false`.
- `lib.addEffect` effects (nausea, sleepy, LSD...): they are saved objects that outlive Haunt; nausea's visual was not checked.
- `kill()`, `ragdollMode(..., death = true)`.
- **Server break needs your decision:** the older STAKES study says "never" because it removes `$srv` entries. My reading of `breakServer`: a `$srv` entry is the player's server backup floppy; if one is inserted it gets used up instead of the server breaking. Safe version: only break servers with no backup floppy in them.

### Safety rules for every consequence

- One new switch **"Pain"** in F7 (Haunt > Consequences), **off by default**, with levels Off / Light (sanity, tired, drop, dark) / Real (adds damage). Friends see the level in `/haunt-status`.
- Health floor: Haunt never takes health below **40** (setting, min 25). Damage = the smaller of the planned hit and (health - floor). No death, ever.
- Never while driving, on a ladder, climbing, in water, asleep, dreaming, in a menu, or in the first 60 s after loading.
- At most one damage hit per 5 minutes; sanity never below 30 %; sleep and food never below 30.
- Log each hit as a sentence: what, how much, why, health before/after.

### Per spook

Price change = suggested new Spook Points cost when the consequence is on. "-" = keep.

| # | Spook | Consequence | How | Risk | Price |
|---|---|---|---|---|---|
| 11 | power | 25 % chance the power stays off until they flip the lever | skip scare 11's restore timer | Low | 3 → 4 |
| 15 | HUNT | Caught = 15-20 damage from the hunter's side; event flag (A) during it | caught.lua cost + Hurt | Low with floor | 8 → 9 |
| 19 | trip | 5-10 damage on landing, hit arrow | `punch` instead of plain ragdoll | Low | - |
| 29 | Chase | Corpse reaches them = knocked down + 15 damage (instead of only dissolving) | Knock down + hurt | Medium (feels unfair if no escape) | 10 → 11 |
| 31 | Lockdown | Caught = 20 damage; event flag | as HUNT | Low | - |
| 33 | don't look | Looked at it = sanity -15 % | sanity | Low | - |
| 34 | mannequin | Turned when right behind = sanity -10 % and drop held item | sanity + drop | Low | - |
| 36 | eyes | Last grin = sanity -15 % | sanity | Low | - |
| 42 | interference | Close enough to touch = 10 damage + sanity -10 % | Hurt + sanity | Low | - |
| 52 | don't move | Already sanity -10 %; Real level adds 5 damage | Hurt | Low | - |
| 56 | jerky | Last blink = sanity -10 % | sanity | Low | - |
| 60 | Lurker Finale | Blackout end = 15 damage from behind | Hurt | Low | - |
| 68 | runner | Reaches them = knocked down + 5 damage | punch | Low | 9 → 10 |
| 81 | vent failure | Not rebooted in time = tired (sleep -15) | save_sleep | Low | - |
| 82 | keep it ready | Fail = tired -10, or (your pick) one server breaks | save_sleep / breakServer | Low / Medium | - |
| 86 | showtime | 25 % chance power stays off | as 11 | Low | - |
| 93 | noise meter | UNLEASH = sanity -10 % | sanity | Low | - |
| 94 | shut yourself in | Caught = 15 damage; event flag | Hurt | Low | - |
| 97 | Sikke SHOCK | Knockdown = 15 damage from his side; 25 % power stays off; event flag | punch + power | Low with floor | 12 → 13 |
| 98 | Sikke peeks | none (keep it a tease) | | | - |
| 99 | Sikke "no don't do it" | The item gets slapped out of the hand (drop) | stakes drop | Low | 2 → 3 |
| 100 | Sikke window | none | | | - |
| 101 | Sikke behind you | sanity -5 % | sanity | Low | - |
| 102 | Sikke at a screen | sanity -5 % | sanity | Low | - |
| 103 | Sikke closer | SHOCK = knocked down + 10 damage | punch | Low | 7 → 8 |
| 104 | Sikke creep | as 103 | punch | Low | 8 → 9 |
| 105 | Sikke hide and seek | Ambush = 15 damage; not found = "it took something" | punch + took | Low | - |
| 106 | Sikke field trip | Charge = knocked down + 15 damage; event flag | punch | Low | - |
| 107 | Sikke copycat | Lights he turned off stay off (no auto-restore) | skip restore | Low | - |

All other spooks (sounds, teases, emails, items, ATV ones, light versions): leave as they are. They are cheap warnings; costs there would feel random.

---

## Top 10 (build order, two per build)

1. **"Paused" glitch window (B)** after medium and big spooks. Safe, very creepy, no gameplay cost.
2. **Event flag (A)** during HUNT, Lockdown, Chase, Sikke SHOCK: Esc doesn't pause. 90 s cap, cleanup everywhere.
3. **"Pain" switch + health floor 40**, the shared code for all damage below.
4. **Caught in HUNT / Lockdown / Shut in** = 15-20 damage from the hunter's side.
5. **Sikke knockdowns** (97, 103, 104, 105, 106) = 10-15 damage with the hit arrow from his side.
6. **Trip (19) and Runner (68)** = small landing damage.
7. **Sanity hits** for the "you looked" spooks (33, 34, 36, 56, 101, 102), capped at 30 %.
8. **Power stays off** sometimes (11, 86, 97): walk to the panel.
9. **Sikke "no don't do it" (99)** slaps the item out of the hand.
10. **Tired** after failing vent failure / keep it ready (81, 82).

## Questions for you

1. Pain default: off (friends must ask you to turn it on), or Light on by default?
2. Health floor 40 OK? Lower makes it scarier; it can never kill.
3. Server breaking: allowed (only servers without a backup floppy), or never?
