# Nightfall scares (15 / 18 / 20 points): feasibility study

2026-12-04. Research only, nothing built. Game build CL-18319896. Dumps that were read:
`objects/misc/daynightCycle`, `main/saveSlot` (settime), `main/mainGamemode` (save, load, sleep),
`umg/interfaces/ui_cheatMenu`, `objects/generator`, `objects/powerControl`, `objects/triggers/trigger_lightRoot`,
`objects/misc/lightningStrike`, `objects/triggers/trigger_fuckUpTransformer`, and the night spawners
(`killerWispSpawner`, `misc/grayBoarSpawner`, `eyer`, `antibreatherSPawner`).

## Short answer

All three can be built safely. Don't fake the darkness. Speed up the game's own clock for a few seconds
until it reaches night, which is the same knob as the cheat menu's time-speed buttons.
The sun then really goes down and the clock really reads night. The sun comes back up at the normal dawn
on its own, so nothing needs restoring and nothing fake can end up in a save.

| Scare | Verdict | Effort |
|---|---|---|
| 15 Nightfall: day turns to night in about 8-12 s | Feasible, low risk | Small |
| 18 Lights out, then nightfall | Feasible, low risk (reuses scare 18's switch flipping) | Small, on top of 15 |
| 20 Blackout: base power breaks, night falls fast (2-4 s) | Feasible, medium risk (it is the game's real breakdown) | Small to medium |

Recommended order: 15, then 18, then 20 (each one builds on the one before).

## How the game keeps time (from the dumps)

- One actor, `daynightCycle_C`, owns the time. Every frame it adds
  `deltaSeconds x timescale x diff_mult x settingMultiplayer x sleepingTimeDilation` to `day` (and `totalTime`).
- One in-game day is `maxTime` = 4500 s, which is 75 real minutes, so one game hour is about 3 real minutes.
- The clock is `day / maxTime x 24 h` and goes into `timeZ` (hour, minute, day number). `saveSlot.settime` fires
  `newMinute`, `newHour` and `newDay` when they change. Past midnight, `day` wraps, the day counter goes +1, and
  the new day's task, the delivery reset, the weekly results email and `sleeplessDays` all happen.
- Sky, sun, moon and fog all come from `phase`, which is worked out again every frame from `day`, so the sky
  always follows the clock.
- The save stores only `day` and `totalTime` (`mainGamemode` save, `loadtime` on load). `timescale` is not saved.
- The game already changes time itself: the cheat menu adds 2 h (`day += maxTime/12`) and changes `timescale` by
  ±1 or ±10, and sleeping speeds the whole world up 20x (`SetGlobalTimeDilation(20)`).
- Night as the game sees it: the night spawners (killer wisps, gray boar) run from 18:00 to 06:00. The sun is below
  the horizon from about 19:10 to about 07:10.
- If the "real time" setting is on (`daynightCycle.realtime`), the clock follows the PC's clock and can't be moved.

## The method: fast-forward, don't fake

1. Only when it is day (07:00-19:00), not asleep, not dreaming, not in real-time mode, and not in a special game
   mode. Otherwise it answers "not usable now" and charges nothing.
2. Save the current `timescale`. Ramp it up, hold it, then ramp it down, so the sun sweeps down smoothly and slows
   as it reaches the target, about 21:00 (a menu setting). The speed is worked out from the hours left and the
   chosen length: noon to 21:00 in 10 s is about 400x. The stop is based on the clock reaching 21:00, not on a
   timer, with a 20 s safety cap.
3. Put the saved `timescale` back. That's all: night lasts until the normal dawn, about 9-10 game hours,
   which is roughly 30 real minutes.

Why it's safe:
- No fake state. The clock and sky are always the game's own values, so a save (autosave or quitsave)
  made during or after the scare stores a real time. Nothing needs putting back on load.
- It never crosses midnight, because it only runs before 19:00 and stops at about 21:00. So no new day,
  no skipped daily task, no extra day on the counter.
- Every hour still passes in order, so hourly events work as usual. The 06:00 delivery doesn't fire, because it
  is evening. The 18:00 jellyfish roll and the night spawners behave like a normal evening.
- PANIC, mod off or quit: put `timescale` back at once. The clock stays wherever it got to (a real time), and the
  sun rises at dawn as usual. A level load creates a new `daynightCycle` with `timescale` 1 anyway.

Rejected alternative, faking the dark sky only: you would have to override the sun, sky light, sky colour and
fog after every frame, because the game redraws them from `day` each frame. The clock would say 14:00 under a night
sky, the night creatures and the Haunt night scares (47 watcher) wouldn't count it as night, and it would need a
restore on every exit path. That is more code and more ways to break.

## What it costs the player (the honest part)

- They lose the hours that were skipped, up to about 13 game hours (about 40 real minutes) when it hits in the
  morning: less daylight for tasks, but no day change, so no failed day.
- It is real night, so the game's own night dangers can show up (killer wisps, gray boar from day 41, the eyer
  and so on). That's scarier, but it can also hurt them. Question 1 below.
- Hunger, sleep and other needs seem to run on real seconds, not game time, so a jump shouldn't starve them
  (not fully checked).

## Scare 18 extra: lights off around the player first

Reuse scare 18 `lights_out` (the game's own `lightswitch.use()`: click, the switch flips, it stays off until they
switch it back), but with a small reach of about 10 m (menu setting), so it hits the room they are in and the
ones next to it. 1-2 s of dark indoors, then the nightfall starts, so the windows go dark too.
Needs at least one lit room in reach, otherwise only the night part runs (or "not usable", your choice).

## Scare 20 extra: base power breaks

- Use the game's own breakdown, `generator_C.break()` on one of `gamemode.generators` (the same call a lightning
  strike and `trigger_fuckUpTransformer` use). It plays `stationTurnoff`, sets `isBroken`, and the power panel's
  `solar()` turns every channel off, switches off every room light group and cuts the base sockets. The player fixes
  it the normal way at the generator (the panel's sine-matching repair), then the power panel and the light switches.
- Then a fast nightfall, 2-4 s.
- Different from scare 11 (a light-only power cut that comes back by itself): this one doesn't heal. `isBroken` is
  saved with the generator, like any real breakdown. That's fine because it is the game's real state, and Haunt
  doesn't have to restore anything. PANIC can't undo it. PANIC could call the game's own repair, but that's
  not recommended.
- To check in game before building: which index in `gamemode.generators` is the one in the basement. Use that one.
  Never when it is already broken (`lib.isGeneratorsFine`), and never while scare 11's power cut is running
  (its restore would put the light channel back on).
- Risk: it turns off computers and downloads too, like a real breakdown. A signal being downloaded may stop or
  be lost. Question 3.

## Prices, bot and other systems

- Fear budget max is 10 by default (up to 40), so anything costing 13+ is a pool-only spook today, bought by
  friends together with `/haunt-pot` with a shared cooldown: storm 13, lockdown 15, lurker finale 16,
  long night 18. Nothing costs 20 yet. The new three fit as pool-only: nightfall 15, lights + nightfall 18,
  blackout 20, each with a long cooldown (suggest 3600 s) and at most once per in-game day.
- If it is already night: 15 and 18 say "not usable now" and nobody pays. 20 could still break the power at
  night (only the dark part is skipped). Question 2.
- Heat meter: no link needed. Optional: a hot meter makes the ramp faster.
- Haunt's own clock rules (sleep refill 18-04 h, the bonus missions' hour) just see a normal evening.
- New code goes in its own file (`nightfall.lua`), because main.lua is near Lua's 200-local limit. Each scare gets
  its own VR menu entry (Haunt > Scare types) with: on/off, length of the transition (2-15 s), target hour, the
  lights reach for 18, and a test button.
- Multivoid co-op: untested. The clock is probably run by the host, so the scare should run only on the host
  (see COOP-MULTIVOID.md).

## Questions for you

1. Real night brings the game's real night creatures (some can hurt you). Fine, or should 15/18/20 be blocked
   when it would let dangerous ones spawn? Recommend: fine, it's the point.
2. At night, should 20 still break the power (only the dark part is skipped), or be "not usable"? Recommend: still
   break the power.
3. Scare 20 is a real breakdown: it also stops computers and downloads, and PANIC can't undo it. OK?
4. Transition lengths: 15 about 10 s, 18 about 10 s after the lights, 20 about 3 s. Target hour 21:00. OK?
5. Names: Nightfall (15), Lights Out Nightfall (18), Blackout (20)?

## Second check: what a fast clock can skip or double (2026-12-04, after the user asked)

Searched every Blueprint for code keyed to the clock:
- Hour events (`newHour`: noon eye / red sky rolls, 18:00 jellyfish, black fog, 06:00 delivery): `settime` flags a
  new hour whenever the hour number changes. At about 400x one game hour still lasts about 0.3 s, which is many frames,
  so each hour fires once, in order. Proven from the code (`saveSlot.settime`, `daynightCycle` ubergraph 0A3E-0FDE).
- Minute events (`newMinute`, used by the sandbox timer trigger, spookpath and NewBlueprint15): many minutes
  pass within one frame, so most minutes never fire, only the last one. The listeners found only compare
  the hour, not the minute, so nothing is lost. Exception: a player-built timer trigger set to an hour inside the
  skipped window switches on and off within about 0.3 s.
- Exact-time checks (`timeZ == ...`): all are at 0, 3, 6 or 12 o'clock, plus 3:33. Only 12 falls inside a day skip, and it
  goes through `newHour` (fires) or is a clock display. 3:33 and 03:00 can never be hit, because the skip stops at about 21:00.
- Story events (`list_events` in `settime`): they fire when the clock is past their time (">", not "="),
  and `passEvents` stops repeats. Events due in the skipped hours can't be lost or doubled, but they all fire
  within those few seconds instead of spread over the afternoon.
- Day rollover, new task, weekly email, `sleeplessDays`, day counter: only at midnight, which the skip never crosses.
- Things counted in real seconds (timers, in-flight deliveries, and probably needs) don't speed up. They get less
  done per skipped game hour. Nothing breaks, they just lag behind the clock.
- Still unproven: code that checks the clock every few real seconds against a narrow window (not found, but not
  every one of the 169 `timeZ` reads was read line by line), and Multivoid. Nothing has been tested in the game yet.

Why this is different from the earlier "don't touch time" advice: the risky kinds are jumping the clock (skips
hour events), rewinding (repeats), crossing midnight (new day logic) and faking the sky (clock and sky disagree).
Running the clock fast within the same afternoon avoids all four. It is what the game does while you sleep (20x)
and with the cheat menu's time-speed setting.

Safe first test: build only 15, test button only (not buyable), on a copy of the save (`save-backups`).
Log every hour and story event that fires during the skip. Check the clock, sky and spawns,
and save and reload. Only then make it buyable and build 18 and 20.

## Third check: making it dark during the day without touching the clock (2026-12-04, user asked)

Yes, this can be done, and the game already has a dial for it.
- **The game's own darkness dial** (`daynightCycle.LC_int_amb`, `LC_int_amb_a`, `LC_int_amb_b`). Every frame, the
  sky light is set to `Lerp(normal, LC_int_amb, LC_int_amb_a)` (`setSkyIntensity`) and the sun to
  `Lerp(normal, LC_int_amb, LC_int_amb_b)` (`newsky.setSunIntensity`). The game's `ambientLightCurve_C` actor uses
  it to darken an area smoothly (`pluginLightCurve` / `plugoutLightCurve(reset)` puts it back to 0).
  For Haunt: target 0, ramp a and b from 0 to 1 over 2-15 s. Sunlight and daylight fade out, including the light
  that comes through the windows indoors. Lamps aren't affected.
- **The sky dome itself** stays blue, because `newsky.upd` writes `skyColor_top`, `skyColor_bottom`,
  `skyColor_clouds`, `sun_height`, `sun_phase` and `sun_vector` every frame from the real sun. Fix: right after the
  game's own update, Haunt writes night values into the same material parameters (taken from the game's own sky
  curves at night), blended over the same 2-15 s. The fog colour (`setSkyColor`) gets the same treatment.
  This part is new work and needs looking at in the game.
- Nothing here is saved (the save holds only `day` and `totalTime`). PANIC, mod off, quit or a level change: put
  a and b back to 0 and stop writing to the sky. The next frame is the normal day again.

What stays as in the daytime (on purpose):
- The clock, all events, spawns, deliveries and plants keep running as day. Plants and the night spawners use
  the sun's angle and the clock, not these brightness values, so nothing in the game changes. Nothing can
  break, but night creatures don't come, and the clocks and watches show day while it's dark.
- Haunt's own night rules (scare 47 watcher, sleep refill) can be told that it counts as night.

Weak spots:
- Looks: getting the sky dome, fog and sun disc to look like real night needs a few rounds of looking in the game.
  The light dial part is easy, the sky part is fiddly.
- Clash: if the player stands inside one of the game's own `ambientLightCurve` areas, that area controls the
  same dial (only one can plug in). The scare then waits or skips, which is easy to check.
- The camera's auto exposure brightens dark scenes a bit, the same as at real night.
- How long: "until the sun rises again" can't use the real dawn, because from 10:00 that's about an hour of
  real play in fake dark. Choices: (a) hold for a set time (for example 5-10 min), then a slow fake sunrise;
  (b) hold until the real evening comes, then let go: it's already dark, so the switch can't be seen, and the real
  night and dawn follow; (c) both: whichever comes first.

### Comparison

| | Fast clock (earlier plan) | Darkness only (this) |
|---|---|---|
| Changes game time | Yes, hours are lost | No |
| Night creatures, clocks | Real night | Day (clock says day) |
| Save risk | None | None |
| Risk to events | Low, not zero | None |
| Looks right | Yes, the game draws it | Needs tuning (sky dome, fog) |
| Must be undone on exit | No | Yes, simple (a and b back to 0) |
| Effort | Small | Medium |

### Recommendation (revised)

Use darkness only for all three, because it is what you asked for and it can't touch game time or events:
- 15: daylight dial plus night sky over about 10 s. Hold (a/b/c above, suggest c with 10 min), then a slow sunrise.
- 18: lights in the room off (scare 18's switch flip), then the same darkness.
- 20: the generator breakdown, then the same darkness over about 3 s.
The fast clock stays a possible "real night" option later. Build order unchanged: 15 first as a test button, and
judge the sky in the game before 18 and 20.

## Built (1.9.34, 2026-12-04): what the code does

Code: `mod/Scripts/nightfall.lua`, loaded by main.lua. Dumps checked: daynightCycle (tick 37FA-3952, setSunAndMoonRotation,
initializeSunRotation 5CC9-5D98, setSkyIntensity), newsky.upd, ambientLightCurve, generator.break, mainGamemode
(daynightCycle, Generators, isSleep, dreaming), trigger_lightRoot/lightswitch (scare 18). FogMaxOpacity is written by
no blueprint.

The sky (not only the light dial, which left the sky dome blue):
1. `initializeSunRotation(100000)`: the game's own sun-update setting; the tick stops turning the sun (it turns it only
   while timeRotationDelay <= 0, and the timer would fire after 27 h). The old value is put back at the end, or the
   value the game set meanwhile (settings applied).
2. Each frame: light_sun / light_moon turned with setSunAndMoonRotation's own formula for a "fake" phase easing from
   now to deep night (phase 0.25). newsky reads light_sun, so the game draws its own night sky, stars and sun.
3. Arrow2 is set to the REAL sun each frame, so sun_height (wisps, fireflies, antibreather, birds, plants) stays day:
   no night creature is invited. The clock (day, totalTime, timescale) is never written.
4. Sky light: LC_int_amb = setSkyIntensity's own formula at the fake sun height, LC_int_amb_a = 1. The formula is
   checked against the sky light's real intensity at the start (within 10 %), else 10 % of now is used (logged).
   While the player stands in one of the game's ambientLightCurve areas the dial is left to it.
5. Fog: FogMaxOpacity eased to 40 % (setting), back at the end.

Start checks (fail closed, nothing changed): a normal sky, not Halloween, not in a light area, by day
(sin(phase) <= -0.1), the sun formula matches the game's light_sun within 0.5 % (5 % with a slow sun update), the
game's sun_height matches, and the night sun is below the horizon.

End: after the hold, or when the real evening comes (phase 0.08-0.45: a 5 s hand-over to the real night), a sunrise
(forward through dawn when the real time is day, the shortest way otherwise). PANIC, mod off, sleep, dreams,
Halloween sky: everything back at once (no sunrise). Level change / save loaded: the actors are gone, nothing touched.
Paused: the fade and the hold wait.

Known limits: the game's own sun-update call (settings applied, realtime mode) makes the sun jump to the real one for
one frame before it is held again. Plants' growth reads light_sun's angle directly (not sun_height), so a plant may
grow slightly less for the few minutes. PANIC can't undo 20's breakdown or 18's switch flips (they are the game's
own, like real ones). Halloween: refused.

Defaults chosen: fade 10 s (15, 18), 3 s (20); hold 10 min; sunrise 20 s; night brightness 100 % (the game's own);
fog 40 %; 18 reach 10 m; 20 = nearest generator.
