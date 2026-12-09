-- Haunt FNAF scares (1.9.38+, SPOILERS: docs/FNAF-FEASIBILITY.md, docs/FNAF-SPECS-1.md, docs/FNAF-SPECS-2.md).
-- Loaded by main.lua right after more.lua (before SCARE_ORDER) into the global HAUNT_FNAF: main.lua's main chunk is at
-- Lua's 200-local limit, so this module adds no locals there. main.lua appends M.ORDER / M.LABEL to its scare lists,
-- M.DEFS to its settings, M.NOT_RANDOM to random mode's exclusions and, once its helpers exist, calls M.init(H, EFFECTS)
-- (then FXF.fnaf = this module), appends M.TESTS, calls M.tick() from its 0.5 s loop and M.status(f) in write_status.
-- Scare numbers continue after 60 in build order:
--  61 clatter  kitchen clatter: things fall and clatter in the kitchen while the player is elsewhere; stops dead the
--              moment they look toward it or walk in. One-shot sounds only, nothing in the world changes.
--  62 cut_off  cut-off message: three calm work emails a minute apart; the third breaks off mid-word, then a bang
--              behind a wall (scare 23) and a flicker (scare 2). Emails stay in the game's inbox (as scare 14).
--  63 wake_visitor  (1.9.43) right after the player wakes, a figure stands 1.6-2.3 m in front of them for about a
--              second, then dissolves and a breath follows. Bought while they sleep: Haunt's queue holds it until they
--              wake and plays it first.
--  64 back_screen   (1.9.43) armed while they use a screen; when they leave it (after 8 s+ on it) a figure stands
--              2.2-3.5 m behind them: looked at -> it dissolves with a quiet sting, unseen 2.5 s -> it is just gone.
--  65 wake_steps    (1.9.43, light version of 63) right after waking: footsteps walk away behind them, a door bump.
--  66 screen_breath (1.9.43, light version of 64) armed the same way; when they leave the screen: a breath behind
--              them and one footstep. No figure.
--  67 echo          (1.9.44) for 90 s it listens: up to 3 sounds the player makes (a door, a light switch, an item
--              dropped or thrown) are each played back 10-20 s later from behind a wall 6-12 m away.
--  68 runner        (1.9.44) fast footsteps sprint at the player from 14-20 m behind. A closed door on the way stops
--              them: 3 hard bangs on it, then silence. No door: a sting right at their head.
--  69 echo_once     (1.9.44, light version of 67) one sound copied back, 60 s of listening.
--  70 runner_past   (1.9.44, light version of 68) fast footsteps run past them 6-9 m to the side and away.
--  71 door_breath   (1.9.45) breathing behind a closed door near them. They open it: the lights die 3 s and a sting
--              at the door. Kept shut 10 s: steps walk away from it.
--  72 hello         (1.9.45) a whisper from a dark spot, a laugh, then their flashlight won't work for 15-20 s.
--  73 door_breath_short (1.9.45, light version of 71) 8 s of breathing behind a door; opened = it stops dead.
--  74 hello_once    (1.9.45, light version of 72) the whisper and the laugh only, the flashlight keeps working.
--  75 lying_guide   (1.9.46) a calm work email (one of 6 scenarios) sends them somewhere; the email is made true
--              first (a switch flipped, a tap on, a fridge door open...); when they get there, the trap.
--  76 chimes        (1.9.46) 6 clock chimes, one lamp near them goes out with each; then dark 3 s (30 %: a figure).
--  77 guide_small   (1.9.46, light version of 75) the same emails; at the spot only a breath behind them.
--  78 chimes_short  (1.9.46, light version of 76) 3 chimes, 3 lamps out, then the lights come back.
--  75 lying_guide part 2 (1.9.47): scenarios 7-12 (generator, racks, clock, lockers, smoke test, windows).
--  79 static_follow (1.9.47) radio static creeps room to room toward them; switching its room's light on kills it.
--  80 static_short  (1.9.47, light version of 79) 25 s, at most 2 hops.
--  81 vent_fail     (1.9.48) a smoke alarm, a hiss, then 30 s of hallucinations; two light switch flips reboot it.
--  82 ready_beep    (1.9.48) a computer beeps; it slows and detunes while they are away from it; at zero the lights
--              go, a figure stands behind them. Stay with it 60-90 s: one clean beep.
--  83 vent_short    (1.9.48, light version of 81) 10 s, no stings.
--  84 ready_short   (1.9.48, light version of 82) 30 s; failing = lights out 3 s and a breath.
--  85 toy           (1.9.49) a toy on the floor in the dark creeps closer while the flashlight is off it; light on it
--              3 s knocks it over; it reaches them: a sting.
--  86 showtime      (1.9.49) power out, two eyes in a doorway blink to a 12-note bell tune, quiet, a sting.
--  87 toy_small     (1.9.49, light version of 85) 30 s, starts closer, 1.5 s of light; reaching them = a breath.
--  88 showtime_short (1.9.49, light version of 86) 7 notes, eyes gone, power back, no sting.
--  89 night_shift   (1.9.51, pool only) a clock chime; for 3 min every scare costs 1 less; the 6 AM chime ends every
--              Haunt dark, then 20-40 s later a breath.
--  90 friend_turns  (1.9.51) their own Kerfur: lights out, it turns its head to them with a changed face, one step.
--  91 night_hour    (1.9.51, pool only, light version of 89) 90 s.
--  92 friend_glance (1.9.51, light version of 90) 4 s head turn, red light, lights and face untouched.
--  93 noise         (1.9.54) 5 min noise meter: running, landing, doors, switches, drops and throws fill it, quiet drains
--              it. Never strikes by itself: haunters tap (1 pt), UNLEASH from 50 % (2 pt: bangs + flicker; 75 %+ = the
--              HUNT) or end it (0 pt).
--  94 shut_in       (1.9.54, big) knocks at a door 15-25 m away, then it walks toward them 30-40 s: hidden behind a closed
--              door = it rattles it once and leaves; found in the open = lights out and a sting.
--  95 noise_short   (1.9.54, light version of 93) 2 min, 3 taps, no HUNT.
--  96 shut_short    (1.9.54, light version of 94) 15-18 s search, caught = a breath.
-- Prices (user 2026-12-05: judge cost by how scary, fill the thin price tiers): 63 = 6, 64 = 7 (6-7 had 3 scares),
-- light versions 3 (1-2 points already had 21 each). Batch 3 (user: "some of them in the more empty categories"):
-- 67 = 8, 68 = 9 (after the 2026-12-05 price map 7 had 4 scares, 8 had 3, 9 one), light 69 = 4, 70 = 5.
-- Batch 4: 71 = 6, 72 = 5 (5-6 points had 5 and 4 scares), light 73 = 4, 74 = 3.
-- Batch 5: 75 = 8, 76 = 7 (7-8 points had 4 each, below 5-6), light 77 = 5, 78 = 4.
-- Batch 6: 79 = 6, light 80 = 4 (3 points had 16 scares).
-- Batch 7: 81 = 7, 82 = 9 (9 points had 2), light 83 = 4, 84 = 5.
-- Batch 8: 85 = 7, 86 = 10 (10-12 points had 1 scare), light 87 = 4, 88 = 6.
-- Batch 9: 89 = 14 pool (14 was empty), 90 = 5, light 91 = 11 pool (11-12 were empty), 92 = 2.
-- Batch 10: 93 = 6 (plus 1-2 per tap/unleash), 94 = 9 (9 had 3), light 95 = 4, 96 = 5.
-- Rules (FNAF-FEASIBILITY.md "Shared rules"): timers only through main's own list (H.after), every repeating check is
-- an H.after chain that first checks its generation number; one-shot sounds only (nothing looping in batch 1);
-- FindAllOf only once at a scare's start; every callback runs under pcall and ends its scare on an error; stop(why,
-- forget) is idempotent (main calls it once per EFFECTS entry) and runs on PANIC, mod off and (forget) a level change.

local M = {}

M.ORDER = { "clatter", "cut_off", "wake_visitor", "back_screen", "wake_steps", "screen_breath", "echo", "runner", "echo_once", "runner_past",
    "door_breath", "hello", "door_breath_short", "hello_once",
    "lying_guide", "chimes", "guide_small", "chimes_short",
    "static_follow", "static_short",
    "vent_fail", "ready_beep", "vent_short", "ready_short",
    "toy", "showtime", "toy_small", "showtime_short",
    "night_shift", "friend_turns", "night_hour", "friend_glance",
    "noise", "shut_in", "noise_short", "shut_short" }
M.LABEL = { clatter = "kitchen clatter", cut_off = "cut-off message", wake_visitor = "wake-up visitor",
    back_screen = "back from the screen", wake_steps = "wake-up steps", screen_breath = "screen breath",
    echo = "echo of you", runner = "runner", echo_once = "one echo", runner_past = "runner going past",
    door_breath = "breathing behind the door", hello = "hello?", door_breath_short = "short breath behind a door", hello_once = "hello? (voice only)",
    lying_guide = "lying guide", chimes = "countdown chimes", guide_small = "lying guide (small)", chimes_short = "short chimes",
    static_follow = "static that follows", static_short = "short static",
    vent_fail = "vent failure", ready_beep = "keep it ready", vent_short = "short vent failure", ready_short = "keep it ready (short)",
    toy = "toy in the dark", showtime = "showtime", toy_small = "toy in the dark (small)", showtime_short = "short showtime",
    night_shift = "night shift", friend_turns = "the friend turns", night_hour = "short night shift", friend_glance = "the friend glances",
    noise = "noise meter", shut_in = "shut yourself in", noise_short = "noise meter (small)", shut_short = "shut yourself in (short)",
    noise_tap = "noise meter: tap", noise_unleash = "noise meter: UNLEASH", noise_end = "noise meter: end" }
-- F7 Debug > Tests rows and HauntBot's Discord names (bot/HauntBot.cs Scares[] must say the same)
M.BOT_NAME = {
    clatter = "Kitchen clatter (stops when they look)",
    cut_off = "Cut-off message (3 emails, the last one stops)",
    wake_visitor = "Wake-up visitor (buy while they sleep)",
    back_screen = "Back from the screen (while they use a computer)",
    wake_steps = "Wake-up footsteps (buy while they sleep)",
    screen_breath = "Breath when they leave the screen (while they use a computer)",
    echo = "Echo: copies up to 3 sounds they make, from another room",
    runner = "Runner: fast steps sprint at them (close a door!)",
    echo_once = "Echo (small): copies one sound they make",
    runner_past = "Runner going past: fast steps run by and away",
    door_breath = "Breathing behind a closed door near them (they open it: lights die)",
    hello = "Hello? A laugh, then their flashlight won't work",
    door_breath_short = "Breathing behind a door (small, 8 s)",
    hello_once = "Hello? A whisper and a laugh (small, no flashlight)",
    lying_guide = "Lying guide: a calm email leads them into a trap",
    chimes = "Countdown chimes: a light goes out with each chime",
    guide_small = "Lying guide (small): an email sends them somewhere, a breath",
    chimes_short = "Chimes (small): 3 chimes, 3 lights out",
    static_follow = "Static creeps room to room toward them (lights stop it)",
    static_short = "Static (small): creeps closer for a bit",
    vent_fail = "Vent failure: alarm, then hallucinations (flip a switch twice to reboot)",
    ready_beep = "Keep it ready: a computer beeps, it fails if they walk away",
    vent_short = "Vent failure (small): alarm, 10 s of hallucinations",
    ready_short = "Keep it ready (small): 30 s, the lights go if they leave it",
    toy = "Toy in the dark: it comes closer while the flashlight is off it",
    showtime = "Showtime: power out, a tune and eyes in the doorway",
    toy_small = "Toy in the dark (small): 30 s, no sting",
    showtime_short = "Showtime (small): power out, a short tune, no sting",
    night_shift = "POOL: Night shift (3 min, every scare costs 1 less)",
    friend_turns = "The friend turns: their Kerfur stares in the dark (needs a Kerfur)",
    night_hour = "POOL: Short night shift (90 s, every scare costs 1 less)",
    friend_glance = "The friend glances: their Kerfur turns its head to them (needs a Kerfur)",
    noise = "Noise meter: their noise fills it, YOU decide when it strikes (5 min)",
    shut_in = "BIG: Shut yourself in (knocks, then it searches the base)",
    noise_short = "Noise meter (small): 2 min, no HUNT",
    shut_short = "Shut yourself in (short): 15-18 s search, a breath if caught",
    noise_tap = "Noise meter: tap toward their last noise (noise running)",
    noise_unleash = "Noise meter: UNLEASH (from 50 %, HUNT from 75 %)",
    noise_end = "Noise meter: end it quietly",
}
-- 61-62 are small: random mode may pick them. 63-66 only make sense at their moment (waking, a screen).
M.NOT_RANDOM = { wake_visitor = true, back_screen = true, wake_steps = true, screen_breath = true, runner = true, ready_beep = true,
    night_shift = true, night_hour = true,
    noise = true, shut_in = true }   -- 93 is haunter-operated (user pick #3), 94 needs a door to hide behind   -- pool only (bought with /haunt-pot)
-- held while asleep: main.lua's queue plays these first once the player wakes
M.WAKE = { wake_visitor = true, wake_steps = true }

-- Settings (F7 > Debug [SPOILERS] > Scare tuning > FNAF scares). Keys start with fn_ (FM.page_of -> t_fnaf).
M.DEFS = {
    { key = "fn_clatter_min_m",  label = "Scare 61 player at least (m) away", kind = "num", def = 8,  min = 3,  max = 30,  step = 1 },
    { key = "fn_clatter_max_m",  label = "Scare 61 player at most (m) away",  kind = "num", def = 40, min = 10, max = 80,  step = 5 },
    { key = "fn_clatter_min_s",  label = "Scare 61 shortest (s)",             kind = "num", def = 8,  min = 3,  max = 30,  step = 1 },
    { key = "fn_clatter_max_s",  label = "Scare 61 longest (s)",              kind = "num", def = 14, min = 3,  max = 40,  step = 1 },
    { key = "fn_clatter_vol",    label = "Scare 61 volume",                   kind = "num", def = 1,  min = 0.2, max = 2,  step = 0.1 },
    { key = "fn_cutoff_from",    label = "Scare 62 email sender (0-9)",       kind = "num", def = 2,  min = 0,  max = 9,   step = 1 },
    { key = "fn_cutoff_gap_min", label = "Scare 62 gap shortest (s)",         kind = "num", def = 40, min = 5,  max = 300, step = 5 },
    { key = "fn_cutoff_gap_max", label = "Scare 62 gap longest (s)",          kind = "num", def = 60, min = 5,  max = 300, step = 5 },
    { key = "fn_wake_window",    label = "Scares 63/65 up to (s) after waking", kind = "num", def = 20, min = 5, max = 120, step = 5 },
    { key = "fn_screen_arm_min", label = "Scares 64/66 stay armed (min)",     kind = "num", def = 10, min = 1,  max = 30,  step = 1 },
    { key = "fn_screen_min_s",   label = "Scares 64/66 screen used at least (s)", kind = "num", def = 8, min = 0, max = 60, step = 1 },
    { key = "fn_echo_s",         label = "Scare 67 listens for (s)",          kind = "num", def = 90, min = 20, max = 300, step = 10 },
    { key = "fn_echo_delay_min", label = "Scares 67/69 echo after, from (s)", kind = "num", def = 10, min = 2,  max = 60,  step = 1 },
    { key = "fn_echo_delay_max", label = "Scares 67/69 echo after, to (s)",   kind = "num", def = 20, min = 2,  max = 90,  step = 1 },
    { key = "fn_breath_s",       label = "Scare 71 breathes up to (s)",       kind = "num", def = 20, min = 8,  max = 60,  step = 2 },
    { key = "fn_breath_vol",     label = "Scares 71/73 breath volume",        kind = "num", def = 0.9, min = 0.2, max = 2, step = 0.1 },
    { key = "fn_breath_snd",     label = "Scares 71/73 breath: 0 creature, 1 whispers", kind = "num", def = 0, min = 0, max = 1, step = 1 },
    { key = "fn_hello_dark_min", label = "Scare 72 flashlight dead from (s)", kind = "num", def = 15, min = 5,  max = 60,  step = 1 },
    { key = "fn_hello_dark_max", label = "Scare 72 flashlight dead to (s)",   kind = "num", def = 20, min = 5,  max = 60,  step = 1 },
    { key = "fn_guide_wait",     label = "Scares 75/77 wait for them (min)",  kind = "num", def = 6,  min = 1,  max = 30,  step = 1 },
    { key = "fn_chime_gap",      label = "Scare 76 chimes apart (s)",         kind = "num", def = 5,  min = 2,  max = 15,  step = 1 },
    { key = "fn_chime_fig",      label = "Scare 76 figure chance (%)",        kind = "num", def = 30, min = 0,  max = 100, step = 10 },
    { key = "fn_static_hop",     label = "Scares 79/80 static moves every (s)", kind = "num", def = 7, min = 3, max = 20,  step = 1 },
    { key = "fn_vent_s",         label = "Scare 81 hallucinations for (s)",   kind = "num", def = 30, min = 10, max = 90,  step = 5 },
    { key = "fn_ready_m",        label = "Scares 82/84 stay within (m)",      kind = "num", def = 2.5, min = 1, max = 6,   step = 0.5 },
    { key = "fn_ready_s_min",    label = "Scare 82 lasts from (s)",           kind = "num", def = 60, min = 20, max = 180, step = 10 },
    { key = "fn_ready_s_max",    label = "Scare 82 lasts to (s)",             kind = "num", def = 90, min = 20, max = 180, step = 10 },
    { key = "fn_toy_beam",       label = "Scares 85/87 flashlight beam width (deg)", kind = "num", def = 12, min = 5, max = 30, step = 1 },
    { key = "fn_toy_hold",       label = "Scare 85 flashlight on it to knock over (s)", kind = "num", def = 3, min = 1, max = 10, step = 0.5 },
    { key = "fn_toy_cap",        label = "Scare 85 gives up after (s)",       kind = "num", def = 60, min = 20, max = 180, step = 10 },
    { key = "fn_show_vol",       label = "Scares 86/88 tune volume",          kind = "num", def = 0.8, min = 0.2, max = 2, step = 0.1 },
    { key = "fn_ns_min",         label = "Scare 89 night shift lasts (min)",  kind = "num", def = 3,  min = 1,  max = 10,  step = 1 },
    { key = "fn_ns_off",         label = "Scares 89/91 discount per scare",   kind = "num", def = 1,  min = 1,  max = 3,   step = 1 },
    { key = "fn_kerf_min",       label = "Scare 90 stares from (s)",          kind = "num", def = 8,  min = 3,  max = 30,  step = 1 },
    { key = "fn_kerf_max",       label = "Scare 90 stares to (s)",            kind = "num", def = 12, min = 3,  max = 30,  step = 1 },
    { key = "fn_kerf_face",      label = "Scare 90 face: 0 spooky, 1 red, 2 stare", kind = "num", def = 0, min = 0, max = 2, step = 1 },
    { key = "fn_noise_min",      label = "Scare 93 noise meter lasts (min)",  kind = "num", def = 5,  min = 2,  max = 15,  step = 1 },
    { key = "fn_noise_pct",      label = "Scares 93/95 unleash from (%)",     kind = "num", def = 50, min = 20, max = 90,  step = 5 },
    { key = "fn_shut_min",       label = "Scare 94 search from (s)",          kind = "num", def = 30, min = 10, max = 90,  step = 5 },
    { key = "fn_shut_max",       label = "Scare 94 search to (s)",            kind = "num", def = 40, min = 10, max = 90,  step = 5 },
    { key = "fn_ready_snd",      label = "Scares 82/84 sound: 0 desk done, 1 ping, 2 microwave", kind = "num", def = 0, min = 0, max = 2, step = 1 },
}

-- Test buttons (F7 > Debug [SPOILERS] > Tests, sorted by price): fire 3 s after the press, run(args, true).
M.TESTS = {
    { id = "fn_clatter", label = "kitchen clatter (10 s, 3 m minimum)", fx = "clatter", num = 61 },
    { id = "fn_cut_off", label = "cut-off message (10 s gaps)",        fx = "cut_off", num = 62 },
    { id = "fn_wake_visitor", label = "wake-up visitor (now, as if just woken)", fx = "wake_visitor", num = 63 },
    { id = "fn_back_screen", label = "back from the screen (armed 2 min, any screen)", fx = "back_screen", num = 64 },
    { id = "fn_wake_steps", label = "wake-up steps (now, as if just woken)", fx = "wake_steps", num = 65 },
    { id = "fn_screen_breath", label = "screen breath (armed 2 min, any screen)", fx = "screen_breath", num = 66 },
    { id = "fn_echo", label = "echo of you (60 s, copies up to 3 things, 5 s later)", fx = "echo", num = 67 },
    { id = "fn_runner", label = "runner (from behind)", fx = "runner", num = 68 },
    { id = "fn_echo_once", label = "one echo (60 s, 5 s later)", fx = "echo_once", num = 69 },
    { id = "fn_runner_past", label = "runner going past", fx = "runner_past", num = 70 },
    { id = "fn_door_breath", label = "breathing behind a door (nearest closed door 1-10 m, 20 s)", fx = "door_breath", num = 71 },
    { id = "fn_hello", label = "hello? (flashlight 15 s)", fx = "hello", num = 72 },
    { id = "fn_door_breath_short", label = "short breath behind a door (nearest 1-10 m)", fx = "door_breath_short", num = 73 },
    { id = "fn_hello_once", label = "hello? voice only", fx = "hello_once", num = 74 },
    { id = "fn_lying_guide", label = "lying guide: random scenario (spot any distance, 3 min wait)", fx = "lying_guide", num = 75 },
    { id = "fn_guide_1", label = "lying guide 1 kitchen breaker", fx = "lying_guide", args = { "kitchen_breaker" }, num = 75 },
    { id = "fn_guide_2", label = "lying guide 2 fridge alarm", fx = "lying_guide", args = { "fridge_alarm" }, num = 75 },
    { id = "fn_guide_3", label = "lying guide 3 bathroom leak", fx = "lying_guide", args = { "bathroom_leak" }, num = 75 },
    { id = "fn_guide_4", label = "lying guide 4 desk frozen", fx = "lying_guide", args = { "desk_frozen" }, num = 75 },
    { id = "fn_guide_5", label = "lying guide 5 bedroom light", fx = "lying_guide", args = { "bedroom_light" }, num = 75 },
    { id = "fn_guide_6", label = "lying guide 6 delivery door", fx = "lying_guide", args = { "delivery_door" }, num = 75 },
    { id = "fn_chimes", label = "countdown chimes (2 s gaps, figure)", fx = "chimes", num = 76 },
    { id = "fn_guide_small", label = "lying guide small (random scenario)", fx = "guide_small", num = 77 },
    { id = "fn_chimes_short", label = "short chimes (2 s gaps)", fx = "chimes_short", num = 78 },
    { id = "fn_guide_7", label = "lying guide 7 generator", fx = "lying_guide", args = { "generator_check" }, num = 75 },
    { id = "fn_guide_8", label = "lying guide 8 rack fan", fx = "lying_guide", args = { "racks_fault" }, num = 75 },
    { id = "fn_guide_9", label = "lying guide 9 clock", fx = "lying_guide", args = { "clock_late" }, num = 75 },
    { id = "fn_guide_10", label = "lying guide 10 lockers", fx = "lying_guide", args = { "lockers" }, num = 75 },
    { id = "fn_guide_11", label = "lying guide 11 smoke test", fx = "lying_guide", args = { "smoke_test" }, num = 75 },
    { id = "fn_guide_12", label = "lying guide 12 windows", fx = "lying_guide", args = { "window_report" }, num = 75 },
    { id = "fn_static_follow", label = "static that follows (start 15 m, 4 s hops)", fx = "static_follow", num = 79 },
    { id = "fn_static_short", label = "short static (start 15 m)", fx = "static_short", num = 80 },
    { id = "fn_vent_fail", label = "vent failure (20 s)", fx = "vent_fail", num = 81 },
    { id = "fn_ready_beep", label = "keep it ready (40 s)", fx = "ready_beep", num = 82 },
    { id = "fn_vent_short", label = "short vent failure (10 s)", fx = "vent_short", num = 83 },
    { id = "fn_ready_short", label = "keep it ready short (30 s)", fx = "ready_short", num = 84 },
    { id = "fn_toy", label = "toy in the dark (ignores the light check)", fx = "toy", num = 85 },
    { id = "fn_showtime", label = "showtime", fx = "showtime", num = 86 },
    { id = "fn_toy_small", label = "toy in the dark small (ignores the light check)", fx = "toy_small", num = 87 },
    { id = "fn_showtime_short", label = "short showtime", fx = "showtime_short", num = 88 },
    { id = "fn_night_shift", label = "night shift (60 s)", fx = "night_shift", num = 89 },
    { id = "fn_friend_turns", label = "the friend turns (needs a Kerfur within 15 m)", fx = "friend_turns", num = 90 },
    { id = "fn_night_hour", label = "short night shift (30 s)", fx = "night_hour", num = 91 },
    { id = "fn_friend_glance", label = "the friend glances (needs a Kerfur within 15 m)", fx = "friend_glance", num = 92 },
    { id = "fn_noise", label = "noise meter (90 s)", fx = "noise", num = 93 },
    { id = "fn_noise_80", label = "noise meter: set 80 % (noise running)", fx = "noise", args = { "set80" }, num = 93 },
    { id = "fn_noise_tap", label = "noise meter: tap (noise running)", fx = "noise_tap", num = 93 },
    { id = "fn_noise_unleash", label = "noise meter: UNLEASH (noise running)", fx = "noise_unleash", num = 93 },
    { id = "fn_shut_in", label = "shut yourself in (20 s search)", fx = "shut_in", num = 94 },
    { id = "fn_noise_short", label = "noise meter small (90 s)", fx = "noise_short", num = 95 },
    { id = "fn_shut_short", label = "shut yourself in short (15 s search)", fx = "shut_short", num = 96 },
}

local H, S = nil, nil
local EFF = nil   -- main.lua's scare table (1.9.47: lying guide payoffs call other scares' own run())
local function log(s) H.log(s) end
local function rnd(a, b) if b < a then a, b = b, a end return a + math.random() * (b - a) end
local function off_view(c, yaw, l) return math.abs(((math.deg(math.atan(l.Y - c.Y, l.X - c.X)) - yaw + 540) % 360) - 180) end

-- Every timer callback goes through this: errors are logged and end that scare (no stuck "already running").
local function guard(what, fn, on_error)
    return function()
        local ok, e = pcall(fn)
        if not ok then
            log(what .. " ERROR: " .. tostring(e))
            if on_error then pcall(on_error, "error") end
        end
    end
end

-------------------------------------------------------------------------------- 61 clatter (kitchen clatter)
-- Game facts (dumps CL-18319896): kitchen_C (/Game/objects/misc/kitchen, actor_save_C) is the placed kitchen block;
-- its kitchenCounter mesh is the counter itself (the actor root can sit elsewhere). Fallbacks: prop_fridge_C,
-- prop_microwave_C (prop_corded_C). Sounds: one-shot SoundCues the game's physics impacts use
-- (/Game/audio/effects/physics/impact/*, softImpact/softImpact_woodFurniture_Cue = a cupboard knock).
local IMP = "/Game/audio/effects/physics/impact/"
local CLATTER_CUES = {
    IMP .. "impact_cup_Cue.impact_cup_Cue",
    IMP .. "impact_smallMetal_Cue.impact_smallMetal_Cue",
    IMP .. "impact_metalHollow_Cue.impact_metalHollow_Cue",
    IMP .. "impact_can_Cue.impact_can_Cue",
    IMP .. "impact_bottle_Cue.impact_bottle_Cue",
    IMP .. "glass_impact_Cue.glass_impact_Cue",
    "/Game/audio/effects/physics/softImpact/softImpact_woodFurniture_Cue.softImpact_woodFurniture_Cue",
}
local ANCHORS = { "kitchen_C", "prop_fridge_C", "prop_microwave_C" }
local CL = { gen = 0, run = nil }   -- run = { t0, n, at, cls, d, dur, last }

local function anchor_loc(a, cls)
    if cls == "kitchen_C" then
        local ok, l = pcall(function()
            local c = a.kitchenCounter
            if H.valid(c) then local v = c:K2_GetComponentLocation(); return { X = v.X, Y = v.Y, Z = v.Z } end
        end)
        if ok and l then return l end
    end
    return H.loc(a)
end

-- nearest instance of the first anchor class that has any (one scan per class, at start only)
local function find_anchor(cam)
    for _, cls in ipairs(ANCHORS) do
        local best = nil
        for _, a in ipairs(FindAllOf(cls) or {}) do
            if H.valid(a) then
                local ok, l = pcall(anchor_loc, a, cls)
                if ok and l then
                    local d = H.dist(cam, l)
                    if not best or d < best.d then best = { a = a, l = l, d = d, cls = cls } end
                end
            end
        end
        if best then return best end
    end
    return nil
end

local function clatter_end(why)
    local r = CL.run
    if not r then return end
    CL.gen = CL.gen + 1
    CL.run = nil
    log(string.format("clatter: %d sounds at the kitchen (%s %.1f m away), stopped after %.1f s: %s",
        r.n, r.cls, r.d / 100, os.clock() - r.t0, why))
end

local function clatter(fixed)
    if CL.run then return false, "not usable now: the kitchen clatter is already running" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local x = find_anchor(cam)
    if not x then return false, "not usable now: no kitchen found" end
    local min_m = fixed and 3 or S.fn_clatter_min_m
    if x.d < min_m * 100 then return false, string.format("not usable now: the player is in the kitchen (%.1f m from it, needs %d m+)", x.d / 100, min_m) end
    if x.d > S.fn_clatter_max_m * 100 then return false, string.format("not usable now: the kitchen is too far (%.0f m, max %d m)", x.d / 100, S.fn_clatter_max_m) end
    for _, c in ipairs(CLATTER_CUES) do
        if not H.asset(c) then return false, "sound asset not found: " .. c end
    end
    CL.gen = CL.gen + 1
    local g = CL.gen
    local dur = fixed and 10 or rnd(S.fn_clatter_min_s, S.fn_clatter_max_s)
    CL.run = { t0 = os.clock(), n = 0, at = x.l, cls = x.cls, d = x.d, dur = dur, last = 0 }
    local r = CL.run
    local function next_sound()
        if CL.gen ~= g then return end
        if os.clock() - r.t0 >= r.dur then clatter_end("time"); return end
        if H.blocked() then clatter_end("paused or asleep"); return end
        local i
        repeat i = math.random(#CLATTER_CUES) until i ~= r.last
        r.last = i
        local at = { X = r.at.X + rnd(-120, 120), Y = r.at.Y + rnd(-120, 120), Z = r.at.Z + rnd(40, 110) }
        local ok = H.play_at(CLATTER_CUES[i], at, rnd(0.8, 1.3) * S.fn_clatter_vol, false)
        if ok then r.n = r.n + 1 end
        local gap, left = rnd(0.25, 0.7), r.dur - (os.clock() - r.t0)
        if gap >= left then   -- the time is up before the next one: end right on time
            H.after(math.max(0, left), guard("clatter end", function() if CL.gen == g then clatter_end("time") end end, clatter_end))
        else H.after(gap, guard("clatter sound", next_sound, clatter_end)) end
    end
    local function watch()
        if CL.gen ~= g then return end
        local c, yaw = H.camera()
        if c then
            if H.dist(c, r.at) < 600 then clatter_end("arrived"); return end
            local tgt = { X = r.at.X, Y = r.at.Y, Z = r.at.Z + 100 }
            if yaw and off_view(c, yaw, tgt) < 30 then
                local blk, hit = H.trace(c, tgt)
                -- clear line, or the trace stopped on the kitchen itself (within 1.5 m of the spot)
                if not blk or (hit and H.dist(hit, tgt) < 150) then clatter_end("looked"); return end
            end
        end
        H.after(0.2, guard("clatter watch", watch, clatter_end))
    end
    guard("clatter sound", next_sound, clatter_end)()
    if CL.gen ~= g then return false, "the first sound failed (see haunt.log)" end
    H.after(0.2, guard("clatter watch", watch, clatter_end))
    return true, string.format("kitchen clatter: %.0f s at the kitchen (%s %.0f m away), stops when they look or walk in", dur, x.cls, x.d / 100)
end

-------------------------------------------------------------------------------- 62 cut_off (cut-off message)
-- Game facts: emails go through main.lua's fx_email(topic, text, from) = lib_C.addEmail(pfp, enum_emailChars, topic,
-- text, player) (the game's own email path, as scare 14). Sender default 2 = Auto (system messages). Bang = scare 23
-- (FXF.bang), flicker = scare 2 (FXF.flicker, takes the lights lock itself and refuses when busy).
local CHAINS = {
    { { "Night maintenance 1/3", "Routine check of base doors tonight. Please keep the inner doors closed after 22:00." },
      { "Night maintenance 2/3", "If you hear knocking from the storage side, do not answer it. It is the pipes. Usually." },
      { "Night maintenance 3/3", "One more thing. If the lights go out, stay where you are and do not op" } },
    { { "Generator log 1/3", "Fuel use on the backup generator is higher than expected tonight. Please check the fuel level when you can." },
      { "Generator log 2/3", "The generator shed door was logged as opened at 02:14. Nobody was scheduled there. Please confirm it was you." },
      { "Generator log 3/3", "Correction: the door was opened from the inside. Do not go out to the shed alone tonight, and lock the inner do" } },
    { { "Signal desk notice 1/3", "The desk recorded a short signal from very close to the base. Most likely interference from your own equipment." },
      { "Signal desk notice 2/3", "We compared it with your position log. The source moves when you move, at about the same distance behind you." },
      { "Signal desk notice 3/3", "Please do not turn around until the next update. We are sending someone to check. Until then, keep your back to the wa" } },
}
local CO = { gen = 0, run = nil, last = 0 }   -- run = { chain, part, t0, waited }
local CO_MAX_WAIT = 600                      -- s a due part may wait for the player (paused / asleep), then the rest is dropped

local function cut_end(why)
    local r = CO.run
    if not r then return end
    CO.gen = CO.gen + 1
    CO.run = nil
    log(string.format("cut_off: ended after %.0f s at part %d/3: %s", os.time() - r.t0, r.part, why))
end

local function send_part(r, k)
    local m = CHAINS[r.chain][k]
    local okc, ok, msg = pcall(H.email, m[1], m[2], S.fn_cutoff_from)
    if not okc then ok, msg = false, "error: " .. tostring(ok) end
    if ok then r.part = k; log(string.format("cut_off: part %d/3 sent ('%s')", k, m[1]))
    else log(string.format("cut_off: part %d/3 not sent: %s", k, tostring(msg))) end
    return ok, msg
end

local function cut_off(fixed)
    if CO.run then return false, "not usable now: a cut-off message is already arriving" end
    local i
    repeat i = math.random(#CHAINS) until i ~= CO.last or #CHAINS == 1
    CO.gen = CO.gen + 1
    local g = CO.gen
    CO.run = { chain = i, part = 0, t0 = os.time(), waited = 0 }
    local r = CO.run
    local ok, msg = send_part(r, 1)
    if not ok then CO.run = nil; CO.gen = CO.gen + 1; return false, "email failed: " .. tostring(msg) end
    CO.last = i
    local function gap() return fixed and 10 or rnd(S.fn_cutoff_gap_min, S.fn_cutoff_gap_max) end
    local function effects()
        if CO.gen ~= g then return end
        local why = H.blocked()
        local bok, bmsg, fok, fmsg = false, "skipped: " .. tostring(why), false, "skipped: " .. tostring(why)
        if not why then bok, bmsg = H.bang(false) end
        local function flick()
            if CO.gen ~= g then return end
            local w2 = H.blocked()
            if w2 then fok, fmsg = false, "skipped: " .. w2 else fok, fmsg = H.flicker() end
            log(string.format("cut_off: cut-off email, bang %s, flicker %s", bok and "ok" or tostring(bmsg), fok and "ok" or tostring(fmsg)))
            cut_end("done")
        end
        H.after(0.8, guard("cut_off flicker", flick, cut_end))
    end
    local function due(k)
        local function try()
            if CO.gen ~= g then return end
            local why = H.blocked()
            if why then
                if r.waited >= CO_MAX_WAIT then cut_end(string.format("part %d waited %d min (%s), the rest dropped", k, CO_MAX_WAIT / 60, why)); return end
                if r.waited == 0 then log(string.format("cut_off: part %d/3 waits: %s", k, why)) end
                r.waited = r.waited + 5
                H.after(5, guard("cut_off wait", try, cut_end))
                return
            end
            r.waited = 0
            local sent = send_part(r, k)
            if not sent then cut_end("email failed"); return end
            if k < 3 then H.after(gap(), guard("cut_off part", due(k + 1), cut_end))
            else H.after(fixed and 2 or rnd(1.5, 3), guard("cut_off bang", effects, cut_end)) end
        end
        return try
    end
    H.after(gap(), guard("cut_off part", due(2), cut_end))
    return true, "cut-off message: 3 emails about a minute apart, the last one breaks off"
end


-------------------------------------------------------------------------------- 63-66 wake-up and screen scares
-- Game facts (dumps CL-18319896): mainGamemode_C.isSleep / dreaming (wake: SetViewTargetWithBlend(mainPlayer, 0), then
-- isSleep = false: instant, no fade). mainPlayer_C.activeInterface (Widget) is set while the player uses a screen
-- (computer, terminal, keypad...; main.lua mission 1 uses it). Figure = npc_insanity_genericFigure_C spawned the way
-- main.lua's big scares do (spawn_facing + figure_setup(a, true): stays when seen, no sanity loss, no camera focus,
-- randomMove off), floor point + 95 cm, then a:dissolve() (the game's own fade) or K2_DestroyActor when unseen.
-- Respects the save's "entities" rule (ticker_lightsanity_C.rule_entities), like scare 5.
local INS = "/Game/audio/effects/insanityAudioEvents/"
local FIGURE = "/Game/objects/npc/npc_insanity_genericFigure.npc_insanity_genericFigure_C"
local STEP = INS .. "insanityFootstepsMedium_Cue.insanityFootstepsMedium_Cue"
local STEP_SLOW = INS .. "insanityFootstepsSlow_Cue.insanityFootstepsSlow_Cue"
local DOORHIT = "/Game/audio/effects/physics/impact/doorImpact_Cue.doorImpact_Cue"
local SL = { asleep = false, woke = -1e9 }          -- sleep watch (M.tick)
local WV = { gen = 0, run = nil }                  -- 63 / 65 (one at a time)
local BS = { gen = 0, run = nil }                  -- 64 / 66 armed (one at a time)

local function entities_off()
    local ok, off = pcall(function() local ls = H.sanity(); return ls ~= nil and H.valid(ls) and ls.rule_entities == false end)
    return ok and off
end
local function at_screen()
    local ok, v = pcall(function() local p = H.player(); return p ~= nil and H.valid(p.activeInterface) end)
    return ok and v == true
end
local function kill_actor(a, dissolve)
    if not H.valid(a) then return end
    pcall(function() if dissolve then a:dissolve() else a:K2_DestroyActor() end end)
end
local function spawn_figure(at)
    local a, e = H.spawn_facing(FIGURE, { X = at.X, Y = at.Y, Z = at.Z + 95 }, function(x) H.figure_setup(x, true) end)
    if not H.valid(a) then return nil, e or "spawn failed" end
    return a
end
-- seconds the player has been looking at a point (within deg, clear line), polled every dt
local function looking(c, yaw, l, deg)
    if not (c and yaw) or off_view(c, yaw, l) >= deg then return false end
    local blk = H.trace(c, l)
    return not blk
end

local function wake_end(why)
    local r = WV.run
    if not r then return end
    WV.gen = WV.gen + 1
    WV.run = nil
    if r.a then kill_actor(r.a, false) end   -- still standing (error path, stop): gone at once
    log(string.format("%s: %s", r.id, why))
end

-- 63 the figure / 65 the steps, delay s after now
local function wake_go(id, delay, fixed)
    WV.gen = WV.gen + 1
    local g = WV.gen
    WV.run = { id = id, t0 = os.clock() }
    local r = WV.run
    local function visitor()
        if WV.gen ~= g then return end
        local at = H.find_spot(1.6, 2.3, -20, 20)
        if not at then H.breath(false); wake_end("no room in front of them: a breath only"); return end
        local a, e = spawn_figure(at)
        if not a then H.breath(false); wake_end("figure not spawned (" .. tostring(e) .. "): a breath only"); return end
        r.a = a
        local stay, t, seen = rnd(1.0, 1.5), 0, 0
        local function watch()
            if WV.gen ~= g then return end
            t = t + 0.1
            local c, yaw = H.camera()
            if H.valid(a) and looking(c, yaw, { X = at.X, Y = at.Y, Z = at.Z + 130 }, 25) then seen = seen + 0.1 end
            if not H.valid(a) or seen >= 0.3 or t >= stay then
                kill_actor(a, true)
                r.a = nil
                H.after(0.3, guard("wake_visitor breath", function() if WV.gen == g then H.breath(false); wake_end(string.format("figure %.1f m in front, gone after %.1f s (%s)", H.dist(c or at, at) / 100, t, seen >= 0.3 and "looked at" or "time")) end end, wake_end))
                return
            end
            H.after(0.1, guard("wake_visitor watch", watch, wake_end))
        end
        H.after(0.1, guard("wake_visitor watch", watch, wake_end))
    end
    local function steps()
        if WV.gen ~= g then return end
        local c, yaw = H.camera()
        if not c then wake_end("no camera"); return end
        local ang = yaw + rnd(150, 210)
        for i = 0, 3 do
            H.after(i * 0.6, guard("wake_steps step", function()
                if WV.gen ~= g then return end
                H.play_at(STEP_SLOW, H.around(c, ang, 200 + i * 130, -120), 0.9 - i * 0.1, fixed)
            end, wake_end))
        end
        H.after(2.9, guard("wake_steps door", function()
            if WV.gen ~= g then return end
            H.play_at(DOORHIT, H.around(c, ang, 750, -60), 0.8, fixed)
            wake_end("4 footsteps walked away behind them, then a door bump 7.5 m away")
        end, wake_end))
    end
    H.after(delay, guard(id, id == "wake_visitor" and visitor or steps, wake_end))
end

local function wake(id, fixed)
    if WV.run then return false, "not usable now: a wake-up scare is already running" end
    local since = os.clock() - SL.woke
    if not fixed and since > S.fn_wake_window then
        return false, string.format("not usable now: only right after they wake up (buy it while they sleep: it waits and comes when they wake)")
    end
    if id == "wake_visitor" and entities_off() then return false, "not usable now: the game's 'entities' rule is off in this save" end
    if id == "wake_visitor" and not H.asset(FIGURE) then return false, "class not found: " .. FIGURE end
    local delay = fixed and 0.5 or math.max(0.1, rnd(0.8, 1.4) - since)
    wake_go(id, delay, fixed)
    return true, string.format("%s: %s", M.LABEL[id], fixed and "test, now" or string.format("%.0f s after they woke", since))
end

local function screen_end(why)
    local r = BS.run
    if not r then return end
    BS.gen = BS.gen + 1
    BS.run = nil
    kill_actor(r.a, false)
    log(string.format("%s: %s", r.id, why))
end

-- the moment they left the screen
local function screen_fire(r, g)
    if BS.gen ~= g then return end
    if H.blocked() then screen_end("they left the screen but the game is paused or they sleep: nothing"); return end
    local at, m = H.find_spot(2.2, 3.5, 150, 210)
    if not at then at, m = H.find_spot(1.8, 3.5, 140, 220) end
    if not at then screen_end("they left the screen, no room behind them: nothing"); return end
    if r.id == "screen_breath" then
        H.breath(false)
        local c, yaw = H.camera()
        if c then H.after(0.7, guard("screen_breath step", function() if BS.gen == g then H.play_at(STEP, at, 0.6, false) end end, screen_end)) end
        H.after(0.8, guard("screen_breath end", function() if BS.gen == g then screen_end(string.format("they left the screen: a breath, one step %.1f m behind", m or 0)) end end, screen_end))
        return
    end
    local a, e = spawn_figure(at)
    if not a then screen_end("they left the screen, figure not spawned: " .. tostring(e)); return end
    r.a = a
    local t, seen = 0, 0
    local head = { X = at.X, Y = at.Y, Z = at.Z + 130 }
    local function watch()
        if BS.gen ~= g then return end
        t = t + 0.05
        local c, yaw = H.camera()
        if H.valid(a) and looking(c, yaw, head, 25) then seen = seen + 0.05 end
        if not H.valid(a) then screen_end("the figure was gone (destroyed by the game)"); return end
        if seen >= 0.25 then
            kill_actor(a, true); r.a = nil
            local snd = H.jump and H.jump(head, 0.6) or nil
            screen_end(string.format("figure %.1f m behind, seen after %.1f s: dissolved, sting %s", m or 0, t, tostring(snd)))
            return
        end
        if t >= 2.5 then screen_end(string.format("figure %.1f m behind, never seen in 2.5 s: gone", m or 0)); return end
        H.after(0.05, guard("back_screen watch", watch, screen_end))
    end
    H.after(0.05, guard("back_screen watch", watch, screen_end))
end

local function screen_arm(id, fixed, arm)   -- arm (s): lying guide 4 arms it free for that long, anywhere
    if BS.run then return false, "not usable now: " .. M.LABEL[BS.run.id] .. " is already armed" end
    local now_at = at_screen()
    if not fixed and not arm and not now_at then return false, "not usable now: they are not at a screen" end
    if id == "back_screen" and entities_off() then return false, "not usable now: the game's 'entities' rule is off in this save" end
    if id == "back_screen" and not H.asset(FIGURE) then return false, "class not found: " .. FIGURE end
    BS.gen = BS.gen + 1
    local g = BS.gen
    local arm_s = arm or (fixed and 120 or S.fn_screen_arm_min * 60)
    local min_s = fixed and 2 or S.fn_screen_min_s
    BS.run = { id = id, t0 = os.clock(), till = os.clock() + arm_s, since = now_at and os.clock() or nil }
    local r = BS.run
    local function watch()
        if BS.gen ~= g then return end
        local now = os.clock()
        if now >= r.till then
            local miss = r.on_miss
            screen_end(string.format("armed %d min, they never left a screen: %s", math.floor(arm_s / 60), miss and "a knock instead" or "nothing"))
            if miss then pcall(miss) end
            return
        end
        local on = at_screen()
        if on and not r.since then r.since = now
        elseif not on and r.since then
            if now - r.since >= min_s then
                log(string.format("%s: they left the screen after %.0f s", id, now - r.since))
                H.after(0.15, guard(id .. " fire", function() screen_fire(r, g) end, screen_end))
                return
            end
            r.since = nil   -- a quick peek does not count
        end
        H.after(0.2, guard(id .. " watch", watch, screen_end))
    end
    H.after(0.2, guard(id .. " watch", watch, screen_end))
    return true, string.format("%s: armed for %d min, it happens when they leave the screen%s", M.LABEL[id], math.floor(arm_s / 60), now_at and "" or " (test: not at a screen yet)")
end


-------------------------------------------------------------------------------- 67-70 echo and runner
-- Game facts (dumps CL-18319896): door_C.isOpened (doorOpen/doorClose; its AudioComponents audio_doorSlide /
-- audio_doorClosed play doorSlide1 / doorClosed), trigger_lightRoot_C.isActive (the room switch: lightswitch_C plays
-- the lightswitch wave and runTrigger flips isActive), mainPlayer_C.grabbing_actor (the held item). door_C and
-- trigger_lightRoot_C lists come from main.lua's per-level FindAllOf cache (no engine scan in the 0.25 s tick).
local SND_DOOR_OPEN = "/Game/audio/effects/doorSlide1.doorSlide1"
local SND_DOOR_CLOSE = "/Game/audio/effects/doorClosed.doorClosed"
local SND_SWITCH = "/Game/audio/effects/lightswitch.lightswitch"
local SND_DROP = { "/Game/audio/effects/physics/impact/impact_metal_Cue.impact_metal_Cue", "/Game/audio/effects/physics/impact/impact_wood_Cue.impact_wood_Cue" }
local STEP_FAST = INS .. "insanityFootstepsFast_Cue.insanityFootstepsFast_Cue"
local BANG = "/Game/audio/effects/crematorDoorBang_cue.crematorDoorBang_cue"
local EC = { gen = 0, run = nil }   -- 67 / 69
local RN = { gen = 0, run = nil }   -- 68 / 70

-- noise sensor: what the player did since the last call. st = { doors = {addr = {d, open}}, sw = {addr = {lr, on}}, held }
local function sense_near(st, cam)
    st.doors, st.sw = {}, {}
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        if H.valid(d) then
            local ok, l, o = pcall(function() return H.loc(d), d.isOpened end)
            if ok and H.dist(cam, l) <= 800 then st.doors[d:GetAddress()] = { d = d, open = o, l = l } end
        end
    end
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) then
            local ok, l, on = pcall(function() return H.loc(lr), lr.isActive end)
            if ok and H.dist(cam, l) <= 1000 then st.sw[lr:GetAddress()] = { d = lr, on = on, l = l } end
        end
    end
end
local function held_item()
    local ok, a = pcall(function() local p = H.player(); return p and p.grabbing_actor end)
    if ok and H.valid(a) then return a end
end
local function sense(st, cam)
    local ev = {}
    for _, e in pairs(st.doors) do
        if H.valid(e.d) then
            local ok, o = pcall(function() return e.d.isOpened end)
            if ok and o ~= e.open then e.open = o; ev[#ev + 1] = { kind = o and "door opened" or "door closed", cue = o and SND_DOOR_OPEN or SND_DOOR_CLOSE, vol = 1.0 } end
        end
    end
    for _, e in pairs(st.sw) do
        if H.valid(e.d) then
            local ok, on = pcall(function() return e.d.isActive end)
            if ok and on ~= e.on then e.on = on; ev[#ev + 1] = { kind = on and "light on" or "light off", cue = SND_SWITCH, vol = 1.0 } end
        end
    end
    local h = held_item()
    if st.held and not h then ev[#ev + 1] = { kind = "item dropped", cue = SND_DROP[math.random(#SND_DROP)], vol = 1.1 } end
    st.held = h
    return ev
end

-- a spot 6-12 m away with a wall between it and the camera (scare 23's rule: the line is blocked 2 m+ out)
local function behind_wall(cam, lo, hi)
    for _ = 1, 12 do
        local at = H.around(cam, math.random(0, 359), rnd(lo, hi) * 100, rnd(-40, 20))
        local blk, hit = H.trace(cam, at)
        if blk and hit and H.dist(cam, hit) >= 200 then return at end
    end
end

local function echo_end(why)
    local r = EC.run
    if not r then return end
    EC.gen = EC.gen + 1
    EC.run = nil
    log(string.format("%s: %s (heard %d, played back %d)", r.id, why, r.heard, r.played))
end

local function echo(id, fixed)
    if EC.run then return false, "not usable now: an echo is already listening" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local max_n = id == "echo" and 3 or 1
    local listen = fixed and 60 or (id == "echo" and S.fn_echo_s or 60)
    EC.gen = EC.gen + 1
    local g = EC.gen
    EC.run = { id = id, t0 = os.clock(), heard = 0, played = 0, pending = 0, st = {}, tick = 0 }
    local r = EC.run
    sense_near(r.st, cam)
    r.st.held = held_item()
    local function replay(e)
        if EC.gen ~= g then return end
        r.pending = r.pending - 1
        local c = H.camera()
        local at = c and behind_wall(c, 6, 12)
        if at then
            H.play_at(e.cue, at, 0.9 * e.vol, false)
            r.played = r.played + 1
            log(string.format("%s: played back '%s' %.0f m away behind a wall", id, e.kind, H.dist(c, at) / 100))
        else log(string.format("%s: no spot behind a wall for '%s', skipped", id, e.kind)) end
        if r.pending == 0 and (r.heard >= max_n or r.closed) then echo_end("done") end
    end
    local function listen_tick()
        if EC.gen ~= g then return end
        local c = H.camera()
        if not c then echo_end("no camera"); return end
        r.tick = r.tick + 1
        if r.tick % 8 == 0 then local held = r.st.held; sense_near(r.st, c); r.st.held = held end   -- the near doors move with the player
        if r.heard < max_n then
            for _, e in ipairs(sense(r.st, c)) do
                if r.heard < max_n then
                    r.heard = r.heard + 1; r.pending = r.pending + 1
                    local wait = fixed and 5 or rnd(S.fn_echo_delay_min, S.fn_echo_delay_max)
                    log(string.format("%s: heard '%s', plays it back in %.0f s", id, e.kind, wait))
                    H.after(wait, guard(id .. " replay", function() replay(e) end, echo_end))
                end
            end
        end
        if r.heard >= max_n then return end   -- nothing more to listen for; the last replay ends it
        if os.clock() - r.t0 >= listen then
            if r.heard == 0 then
                local cc, yaw = H.camera()
                if cc then H.play_at(STEP, H.around(cc, yaw + 180, 300, -120), 0.5, false) end
                echo_end("nothing to copy: one quiet footstep behind")
            elseif r.pending == 0 then echo_end("time")
            else r.closed = true end   -- the replays still to come end it
            return
        end
        H.after(0.25, guard(id .. " listen", listen_tick, echo_end))
    end
    H.after(0.25, guard(id .. " listen", listen_tick, echo_end))
    local nd, ns = 0, 0
    for _ in pairs(r.st.doors) do nd = nd + 1 end
    for _ in pairs(r.st.sw) do ns = ns + 1 end
    return true, string.format("%s: listening %d s for %d sound(s) (%d door(s), %d light switch(es) near them)", M.LABEL[id], listen, max_n, nd, ns)
end

local function door_between(a, b)
    local sx, sy = b.X - a.X, b.Y - a.Y
    local L2 = sx * sx + sy * sy
    if L2 < 1 then return nil end
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        if H.valid(d) then
            local ok, opened, l = pcall(function() return d.isOpened, H.loc(d) end)
            if ok and opened == false and math.abs(l.Z - b.Z) < 250 then
                local t = ((l.X - a.X) * sx + (l.Y - a.Y) * sy) / L2
                if t > 0.03 and t < 0.97 then
                    local px, py = a.X + sx * t - l.X, a.Y + sy * t - l.Y
                    if px * px + py * py < 110 * 110 then return d, l end
                end
            end
        end
    end
end

local function run_end(why)
    local r = RN.run
    if not r then return end
    RN.gen = RN.gen + 1
    RN.run = nil
    log(string.format("%s: %d steps, %s", r.id, r.n, why))
end

local function runner(id, fixed)
    if RN.run then return false, "not usable now: a runner is already running" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    for _, c in ipairs({ STEP_FAST, BANG, DOORHIT }) do if not H.asset(c) then return false, "sound asset not found: " .. c end end
    RN.gen = RN.gen + 1
    local g = RN.gen
    if id == "runner_past" then
        -- a line past their side, 6-9 m out, 14 m long, running away from where they look
        local side = (math.random() < 0.5) and 90 or -90
        local off = rnd(600, 900)
        local mid = H.around(cam, yaw + side, off, -120)
        local dir = yaw + 180 + rnd(-25, 25)
        local a0 = H.around(mid, dir + 180, 600, 0)
        RN.run = { id = id, n = 0 }
        local r = RN.run
        for i = 0, 6 do
            H.after(i * 0.28, guard(id .. " step", function()
                if RN.gen ~= g then return end
                H.play_at(STEP_FAST, H.around(a0, dir, i * 220, 0), 1.0 - i * 0.08, false); r.n = r.n + 1
            end, run_end))
        end
        H.after(7 * 0.28 + 0.6, guard(id .. " end", function()
            if RN.gen ~= g then return end
            H.play_at(DOORHIT, H.around(a0, dir, 7 * 220 + 300, 0), 0.6, false)
            run_end(string.format("ran past %.0f m to the %s, a door bump far away", off / 100, side > 0 and "right" or "left"))
        end, run_end))
        return true, string.format("%s: fast steps run past %.0f m to the side", M.LABEL[id], off / 100)
    end
    local start = H.around(cam, yaw + rnd(120, 240), rnd(1400, 2000), -120)
    local door, dl = door_between(start, cam)
    RN.run = { id = id, n = 0, door = door }
    local r = RN.run
    local pos = { X = start.X, Y = start.Y, Z = start.Z }
    local function step()
        if RN.gen ~= g then return end
        local c = H.camera()
        if not c then run_end("no camera"); return end
        local tgt = { X = c.X, Y = c.Y, Z = c.Z - 120 }
        -- the door still shut and the next step would reach it: bang on it from the far side, stop
        if r.door and H.valid(r.door) then
            local ok, open = pcall(function() return r.door.isOpened end)
            if ok and open then r.door = nil; log(id .. ": they opened the door, it keeps coming")
            elseif H.dist(pos, { X = dl.X, Y = dl.Y, Z = pos.Z }) <= 260 then
                local dx, dy = dl.X - c.X, dl.Y - c.Y
                local n = math.max(1, math.sqrt(dx * dx + dy * dy))
                local far = { X = dl.X + dx / n * 60, Y = dl.Y + dy / n * 60, Z = dl.Z + 110 }
                for i = 0, 2 do H.after(i * 0.45, guard(id .. " bang", function() if RN.gen == g then H.play_at(i == 1 and DOORHIT or BANG, far, 1.5, true) end end, run_end)) end
                H.after(1.0, guard(id .. " end", function() if RN.gen == g then run_end(string.format("stopped at a closed door %.1f m from them: 3 bangs", H.dist(c, dl) / 100)) end end, run_end))
                return
            end
        end
        local dx, dy = tgt.X - pos.X, tgt.Y - pos.Y
        local d = math.sqrt(dx * dx + dy * dy)
        if d <= 120 + 220 then
            local head = H.around(c, math.deg(math.atan(pos.Y - c.Y, pos.X - c.X)), 40, 0)
            local snd = H.jump and H.jump(head, 1.6) or nil
            if not snd then H.play_at(BANG, head, 1.2, true) end
            run_end(string.format("reached them (no closed door): sting %s", tostring(snd)))
            if id == "runner" and HAUNT_HURT then HAUNT_HURT("runner", "runner", pos) end   -- 1.9.75 pain (off by default)
            return
        end
        pos = { X = pos.X + dx / d * 220, Y = pos.Y + dy / d * 220, Z = tgt.Z }
        H.play_at(STEP_FAST, pos, math.min(1.4, 0.7 + r.n * 0.08), false)
        r.n = r.n + 1
        if r.n > 30 then run_end("too many steps (safety stop)"); return end
        H.after(0.28, guard(id .. " step", step, run_end))
    end
    H.after(0.05, guard(id .. " step", step, run_end))
    return true, string.format("runner: from %.0f m behind them%s", H.dist(cam, start) / 100, door and string.format(", a closed door %.0f m away is in the way", H.dist(cam, dl) / 100) or ", no closed door in the way")
end

-------------------------------------------------------------------------------- 71-74 door breath and hello?
-- Game facts (dumps CL-18319896): door_C.isOpened; main.lua's plain_doors (no story trigger, keypad, jam,
-- superClosed) and doorside's (28) axis math for the far side. /Game/audio/effects/antibreather_loop_Cue (a looping
-- creature breath) is played TRACKED (SND.spawn: cut on every exit and by its own life); fn_breath_snd = 1 uses
-- whisper one-shots instead. Lights: main's lights lock (lit_groups + lamps_set(false), lights_restore = each group's
-- updLig). Flashlight: mainPlayer.light_R (SpotLight) hidden, mainPlayer.flashlight = the game's state; main's flash
-- lock (flash_busy) so the flicker scare and stakes keep off it; the end = light_R:SetVisibility(player.flashlight)
-- (main's flash_restore, the proven method). Sounds: g_laugh_Cue (SOUNDS.laugh), the whisper cue, the game's
-- flashlight click /Game/audio/effects/flashlight.
local BREATH_LOOP = "/Game/audio/effects/antibreather_loop_Cue.antibreather_loop_Cue"
local WHISPER = INS .. "insanityVoice_whispersGeneric_Cue.insanityVoice_whispersGeneric_Cue"
local LAUGH = "/Game/audio/effects/g_laugh_Cue.g_laugh_Cue"
local CLICK = "/Game/audio/effects/flashlight.flashlight"
local DB = { gen = 0, run = nil }   -- 71 / 73
local HE = { gen = 0, run = nil }   -- 72 / 74

-- the closed door's far side: the door axis the camera is furthest along = the doorway normal (doorside, scare 28)
local function far_side(d, cam)
    local c = H.loc(d)
    local best, side = nil, 0
    for _, ax in ipairs({ d:GetActorForwardVector(), d:GetActorRightVector() }) do
        local s2 = (cam.X - c.X) * ax.X + (cam.Y - c.Y) * ax.Y
        if math.abs(s2) > math.abs(side) then best, side = { X = ax.X, Y = ax.Y }, s2 end
    end
    if not best or math.abs(side) < 60 then return nil end
    local k = side > 0 and -1 or 1
    return { X = c.X + best.X * k * 60, Y = c.Y + best.Y * k * 60, Z = cam.Z - 20 }, { X = best.X * k, Y = best.Y * k }, c
end

local function db_lights_back(r, why)
    if r.lights and H.lights_busy() == r.lights then H.lights_restore(why) end
    r.lights = nil
    if r.flash and H.flash_busy() == r.flash then H.flash_restore(why) end
    r.flash = nil
end
local function db_end(why, forget)
    local r = DB.run
    if not r then return end
    DB.gen = DB.gen + 1
    DB.run = nil
    if not forget then
        if r.comp then H.snd_cut(r.comp, 0.3) end
        db_lights_back(r, r.id .. " " .. why)
    end
    log(string.format("%s: %s after %.1f s", r.id, why, os.clock() - r.t0))
end
-- steps walk away from the far side of the door
local function steps_away(r, g, n)
    for i = 1, n do
        H.after(0.6 + i * 0.7, guard(r.id .. " steps", function()
            H.play_at(STEP, { X = r.spot.X + r.out.X * 120 * i, Y = r.spot.Y + r.out.Y * 120 * i, Z = r.spot.Z - 120 }, 0.9 - i * 0.15, false)
        end))
    end
end

local function door_breath(id, fixed)
    if DB.run then return false, "not usable now: a door already breathes" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local lo, hi = fixed and 100 or 150, fixed and 1000 or 600
    local doors = {}
    for _, e in ipairs(H.plain_doors(cam, lo, hi)) do if e[1].isOpened == false then doors[#doors + 1] = e end end
    if #doors == 0 then return false, string.format("not usable now: no closed door %.1f-%.0f m away", lo / 100, hi / 100) end
    if fixed then table.sort(doors, function(a, b) return a[2] < b[2] end)
    else for i = #doors, 2, -1 do local j = math.random(i); doors[i], doors[j] = doors[j], doors[i] end end
    local d, spot, out, dl
    for _, e in ipairs(doors) do
        spot, out, dl = far_side(e[1], cam)
        if spot then d = e[1]; break end
    end
    if not d then return false, string.format("not usable now: %d closed door(s) near, they stand side-on to the player", #doors) end
    local small = id == "door_breath_short"
    local dur = small and 8 or (fixed and 20 or S.fn_breath_s)
    DB.gen = DB.gen + 1
    local g = DB.gen
    DB.run = { id = id, t0 = os.clock(), d = d, spot = spot, out = out, shut = 0 }
    local r = DB.run
    local kind = "whispers"
    if S.fn_breath_snd == 0 and H.asset(BREATH_LOOP) then
        r.comp = H.spawn(BREATH_LOOP, spot, S.fn_breath_vol, "fnaf", dur + 2)
        if r.comp then kind = "breathing loop" end
    end
    local next_whisper = 0
    local function tick()
        if DB.gen ~= g then return end
        local c = H.camera()
        if not c then db_end("no camera"); return end
        if not H.valid(d) then db_end("the door is gone"); return end
        local el = os.clock() - r.t0
        if not r.comp and el >= next_whisper then
            H.play_at(WHISPER, spot, S.fn_breath_vol * 0.8, false)
            next_whisper = el + rnd(2.5, 4)
        end
        if d.isOpened then
            if r.comp then H.snd_cut(r.comp); r.comp = nil end
            if small then
                db_end("door opened: the breathing stopped dead")
                return
            end
            -- lights out 3 s (no lit room near: the flashlight 2 s), then the sting at the door
            local how = "nothing to switch off"
            if not H.lights_busy() then
                local groups = H.lit_groups(12)
                if #groups > 0 then
                    r.lights = groups; H.lights_take(groups); pcall(H.lamps_set, groups, false)
                    how = string.format("%d light group(s) off 3 s", #groups)
                end
            end
            if not r.lights and not H.flash_busy() then
                local p = H.player()
                if p and H.valid(p.light_R) then
                    r.flash = {}; H.flash_take(r.flash)
                    pcall(function() p.light_R:SetVisibility(false, false) end)
                    how = "flashlight off 2 s"
                end
            end
            local snd = H.jump and H.jump(spot, 1.5) or nil
            if not snd then H.play_at(LAUGH, spot, 1.4, true) end
            log(string.format("%s: door opened, %s, sting %s", id, how, tostring(snd or "laugh")))
            local lights, flash = r.lights, r.flash
            r.lights, r.flash = nil, nil   -- from here the timer below gives them back (stop() too, through LB)
            DB.lb = { lights = lights, flash = flash }
            H.after(lights and 3 or 2, guard(id .. " lights back", function()
                local lb = DB.lb
                if lb and lb.lights == lights and lb.flash == flash then DB.lb = nil; db_lights_back(lb, id .. " done") end
            end, function() local lb = DB.lb; DB.lb = nil; if lb then db_lights_back(lb, id .. " error") end end))
            db_end("door opened")
            return
        end
        local dd = H.dist(c, dl)
        if dd > 1200 then db_end("they walked off, faded"); return end
        if dd <= 800 then r.shut = r.shut + 0.2 else r.shut = 0 end
        if (not small and r.shut >= 10) or el >= dur then
            if r.comp then H.snd_cut(r.comp, 0.5); r.comp = nil end
            steps_away(r, g, small and 2 or 3)
            db_end(el >= dur and "time: steps walked away" or "door kept shut 10 s: steps walked away")
            return
        end
        H.after(0.2, guard(id .. " watch", tick, db_end))
    end
    H.after(0.2, guard(id .. " watch", tick, db_end))
    return true, string.format("%s: %s behind a closed door %.1f m away, up to %.0f s", M.LABEL[id], kind, H.dist(cam, dl) / 100, dur)
end

-- a spot 4-8 m away with no lit room (lightRoot on + powered) within 6 m; else 5 m behind
local function dark_spot(cam, yaw)
    local lit = {}
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) then
            local ok, on, l = pcall(function() return lr.isActive and lr.hasPower, H.loc(lr) end)
            if ok and on then lit[#lit + 1] = l end
        end
    end
    for _ = 1, 12 do
        local at = H.around(cam, math.random(0, 359), rnd(400, 800), -40)
        local ok = true
        for _, l in ipairs(lit) do if H.dist(at, l) < 600 then ok = false; break end end
        if ok then return at, true end
    end
    return H.around(cam, yaw + 180, 500, -40), false
end

local function hello_end(why, forget)
    local r = HE.run
    if not r then return end
    HE.gen = HE.gen + 1
    HE.run = nil
    local state = ""
    if r.flash and not forget and H.flash_busy() == r.flash then
        H.flash_restore(r.id .. " " .. why)
        local p = H.player()
        local on = p and p.flashlight
        if on then pcall(H.play_2d, CLICK, 0.6) end
        state = ", flashlight back " .. (on and "on" or "off")
    end
    log(string.format("%s: %s%s", r.id, why, state))
end

local function hello(id, fixed)
    if HE.run then return false, "not usable now: a voice is already there" end
    local full = id == "hello"
    local p = H.player()
    if full then
        if H.flash_busy() then return false, "not usable now: the flashlight is busy" end
        if not (p and H.valid(p.light_R)) then return false, "no flashlight light on the player" end
    end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    for _, c in ipairs({ WHISPER, LAUGH }) do if not H.asset(c) then return false, "sound asset not found: " .. c end end
    local at, dark = dark_spot(cam, yaw)
    HE.gen = HE.gen + 1
    local g = HE.gen
    HE.run = { id = id, t0 = os.clock() }
    local r = HE.run
    H.play_at(WHISPER, at, 0.9, true)
    local T = fixed and 15 or rnd(S.fn_hello_dark_min, S.fn_hello_dark_max)
    H.after(1.2, guard(id .. " laugh", function()
        if HE.gen ~= g then return end
        H.play_at(LAUGH, at, 1.0, true)
        if not full then hello_end("laughed"); return end
        if H.flash_busy() then hello_end("laughed (the flashlight was busy by then)"); return end
        local pl = H.player()
        if not (pl and H.valid(pl.light_R)) then hello_end("laughed (no flashlight)"); return end
        r.flash = {}; H.flash_take(r.flash)
        local was = pl.flashlight and pl.light_R:IsVisible()
        pcall(function() pl.light_R:SetVisibility(false, false) end)
        if was then pcall(H.play_2d, CLICK, 0.6) end
        log(string.format("%s: flashlight dead for %.0f s (it was %s)", id, T, was and "on" or "off"))
        r.till = os.clock() + T
        local function tick()
            if HE.gen ~= g then return end
            if H.flash_busy() ~= r.flash then r.flash = nil; hello_end("flashlight given back elsewhere"); return end
            if os.clock() >= r.till then hello_end("time"); return end
            local q = H.player()
            if q and H.valid(q.light_R) and q.light_R:IsVisible() then pcall(function() q.light_R:SetVisibility(false, false) end) end
            H.after(0.3, guard(id .. " dark", tick, hello_end))
        end
        H.after(0.3, guard(id .. " dark", tick, hello_end))
    end, hello_end))
    return true, string.format("%s: a voice %.0f m away (%s)%s", M.LABEL[id], H.dist(cam, at) / 100, dark and "a dark spot" or "behind them, no dark spot",
        full and string.format(", then the flashlight dies %.0f s", T) or "")
end

-------------------------------------------------------------------------------- 75-78 lying guide and countdown chimes
-- Game facts (dumps CL-18319896): lightswitch_C.use() (the click + switch flip + objects[0].runTrigger toggles the
-- room's trigger_lightRoot_C: isActive, hasPower, active; its lights = ceilingLamp_C array, setActive / updLig);
-- sink_C.isOn + updIsOn(), prop_shower_C.running_cold + updWater() (useType 0; main's WATER rows, scare 26);
-- prop_fridgeDoor_C / prop_fridgeDoor2_C / prop_microwaveDoor_C swingers (main's cup_act, scare 24); door_C jammed +
-- doorOpen(false) = the game's openJammed wiggle (tease door's method, never jam()); terminalClick_Cue = laptop_C's key
-- click; bed_C, kitchen_C, laptop_C, analogDScreenTest_C, prop_gclock_C (its gclock_bell on the hour:
-- PlaySoundAtLocation vol 0.6). Emails: lib.addEmail through main's fx_email (sender 0-9). Payoffs call scare code
-- directly (no second charge, no cooldown set); one whose fx_<id> switch is off falls back to a sting + figure.
local CLICK_KEY = "/Game/audio/ui/terminalClick_Cue.terminalClick_Cue"
local KNOCK = "/Game/audio/effects/metalDoorKnock_Cue.metalDoorKnock_Cue"
local BELL = "/Game/audio/effects/gclock_bell.gclock_bell"
local GD = { gen = 0, run = nil }   -- 75 / 77
local CH = { gen = 0, run = nil }   -- 76 / 78

local function cls_of(a) local n = "?"; pcall(function() n = a:GetClass():GetFName():ToString() end) return n end
local function near_list(classes, c, lo, hi, ok_fn)
    local out = {}
    for _, cl in ipairs(classes) do
        for _, a in ipairs(FindAllOf(cl) or {}) do
            if H.valid(a) then
                local ok, l = pcall(H.loc, a)
                if ok and l then
                    local d = H.dist(c, l)
                    if d >= lo and d <= hi and (not ok_fn or ok_fn(a)) then out[#out + 1] = { a = a, l = l, d = d } end
                end
            end
        end
    end
    return out
end
-- the room of a point: the light group with a lamp nearest it (6 m max) and that group's wall switch
local function room_of(l)
    local best, bd = nil, 600
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) then
            pcall(function()
                for i = 1, lr.lights:GetArrayNum() do
                    local lamp = lr.lights[i]
                    if H.valid(lamp) then local d = H.dist(H.loc(lamp), l); if d < bd then best, bd = lr, d end end
                end
            end)
        end
    end
    if not best then return nil end
    local key = best:GetAddress()
    for _, sw in ipairs(FindAllOf("lightswitch_C") or {}) do
        if H.valid(sw) then
            local ok, same = pcall(function() local o = sw.objects[1]; return H.valid(o) and o:GetAddress() == key end)
            if ok and same then return best, sw end
        end
    end
    return best, nil
end
local function room_lit(root) local ok, v = pcall(function() return root.isActive and root.hasPower and root.active end) return ok and v == true end
local function room_dark(root) local ok, v = pcall(function() return not root.isActive and root.hasPower and root.active end) return ok and v == true end
local function floor_at(p)
    local blk, hit = H.trace({ X = p.X, Y = p.Y, Z = p.Z + 50 }, { X = p.X, Y = p.Y, Z = p.Z - 400 })
    if blk and hit then return { X = p.X, Y = p.Y, Z = hit.Z } end
    return { X = p.X, Y = p.Y, Z = p.Z - 170 }
end
-- a figure that dissolves once looked at (0.3 s) or after life s; respects the entities rule
local function brief_figure(r, g, gen_of, at, life, tag)
    if entities_off() or not H.asset(FIGURE) then return "no figure (entities rule off)" end
    local a = spawn_figure(at)
    if not a then return "no figure (spawn failed)" end
    r.figs = r.figs or {}
    r.figs[#r.figs + 1] = a
    local head = { X = at.X, Y = at.Y, Z = at.Z + 130 }
    local t, seen = 0, 0
    local function watch()
        if gen_of() ~= g or not H.valid(a) then return end
        t = t + 0.1
        local c, yaw = H.camera()
        if looking(c, yaw, head, 25) then seen = seen + 0.1 end
        if seen >= 0.3 or t >= life then kill_actor(a, seen >= 0.3); log(string.format("%s: figure gone (%s after %.1f s)", tag, seen >= 0.3 and "seen" or "time", t)); return end
        H.after(0.1, guard(tag .. " figure", watch))
    end
    H.after(0.1, guard(tag .. " figure", watch))
    return "figure"
end
local function fallback(r, g, at)
    local c, yaw = H.camera()
    local snd = H.jump and H.jump(at, 1.2) or nil
    local fig = "no camera"
    if c then fig = brief_figure(r, g, function() return GD.gen end, floor_at(H.around(c, yaw, 200, 0)), 1, r.id) end
    return string.format("fallback: sting %s, %s", tostring(snd), fig)
end
local function fx_on(id) return S["fx_" .. id] ~= 0 end

local SCN = {}
local chimes   -- defined below (76); scenario 9 starts it
SCN[#SCN + 1] = { id = "kitchen_breaker", from = 2, topic = "Breaker report", arrive = 300,
    text = function() return string.format("Kitchen lighting circuit tripped at %s. Please reset it at the kitchen switch.", os.date("%H:%M")) end,
    need = function(x)
        for _, e in ipairs(near_list({ "kitchen_C", "prop_fridge_C" }, x.cam, x.lo, x.hi)) do
            local root, sw = room_of(e.l)
            if root and sw and room_lit(root) then x.l, x.root, x.sw = e.l, root, sw; return true end
        end
    end,
    prep = function(x) x.sw:use() end,
    payoff = function(r, g, x)
        local t0 = os.clock()
        local function wait_flip()
            if GD.gen ~= g then return end
            if room_lit(x.root) then
                if H.lights_busy() then return GD.done(string.format("they switched it back on; lights busy elsewhere: %s", fallback(r, g, x.l))) end
                local grp = { x.root }
                r.lights = grp; H.lights_take(grp)
                local c = H.camera()
                local dx, dy = x.l.X - c.X, x.l.Y - c.Y
                local n = math.max(1, math.sqrt(dx * dx + dy * dy))
                local fig = { X = c.X + dx / n * 250, Y = c.Y + dy / n * 250, Z = c.Z }
                local a = (not entities_off()) and H.asset(FIGURE) and spawn_figure(floor_at(fig)) or nil
                if a then r.figs = { a } end
                local seq = { false, true, false, true, false, true }
                for i, on in ipairs(seq) do
                    H.after(i * 0.15, guard(r.id .. " blink", function()
                        if GD.gen ~= g then return end
                        if i == 5 and a then kill_actor(a, false) end
                        pcall(H.lamps_set, grp, on)
                        if i == #seq then GD.done(string.format("they flipped the switch: 3 blinks, %s 2.5 m in", a and "a figure" or "no figure")) end
                    end, GD.done))
                end
                return
            end
            if os.clock() - t0 >= 40 then H.breath(false); GD.done("they never flipped the switch in 40 s: a breath behind"); return end
            H.after(0.2, guard(r.id .. " wait", wait_flip, GD.done))
        end
        wait_flip()
    end }
SCN[#SCN + 1] = { id = "fridge_alarm", from = 3, topic = "fridge", arrive = 300,
    text = function() return "the fridge door alarm keeps going off on my log, can you close it properly?" end,
    need = function(x)
        local FRIDGE = { prop_fridgeDoor_C = true, prop_fridgeDoor2_C = true, prop_microwaveDoor_C = true }
        local l = {}
        for _, it in ipairs(H.cup_near(x.cam, x.hi)) do   -- main's movable-cupboard filter (scare 24)
            if it.kind == "swing" and it.d >= x.lo and FRIDGE[cls_of(it.a)] and not it.a.opened then l[#l + 1] = it end
        end
        if #l > 0 then local it = l[math.random(#l)]; x.l, x.it = H.loc(it.a), it; return true end
    end,
    prep = function(x) H.cup_act(x.it) end,
    payoff = function(r, g, x)
        if fx_on("cupboards") then
            local ok, m = H.cupboards(true, false)
            if ok then return GD.done("cupboards: " .. tostring(m)) end
            return GD.done("cupboards refused (" .. tostring(m) .. "), " .. fallback(r, g, x.l))
        end
        GD.done("scare 25 is off: " .. fallback(r, g, x.l))
    end }
SCN[#SCN + 1] = { id = "bathroom_leak", from = 2, topic = "Water usage", arrive = 250,
    text = function() return "Unusual water usage detected in the bathroom. Please check the taps." end,
    need = function(x)
        for _, w in ipairs(H.water_rows) do
            for _, e in ipairs(near_list({ w.cls }, x.cam, x.lo, x.hi)) do
                local ok, good = pcall(function() return cls_of(e.a) == w.cls and (not w.ok or w.ok(e.a)) and not w.is_on(e.a) end)
                if ok and good then x.l, x.tap, x.w = e.l, e.a, w; x.root, x.sw = room_of(e.l); return true end
            end
        end
    end,
    prep = function(x) x.w.set(x.tap, true) end,
    payoff = function(r, g, x)
        local off = x.sw and x.root and room_lit(x.root)
        if off then x.sw:use() end
        H.after(0.6, guard(r.id .. " breath", function() if GD.gen == g then H.breath(false); GD.done(off and "the bathroom light went off, a breath behind" or "a breath behind (no lit switch)") end end, GD.done))
    end }
SCN[#SCN + 1] = { id = "desk_frozen", from = 0, topic = "signal desk", arrive = 200,
    text = function() return "Desk software hung again. Restart it and check today's queue." end,
    need = function(x)
        local l = near_list({ "laptop_C", "analogDScreenTest_C" }, x.cam, x.lo, x.hi)
        if #l > 0 then x.l = l[math.random(#l)].l; return true end
    end,
    prep = function(x)
        local at = { X = x.l.X, Y = x.l.Y, Z = x.l.Z + 50 }
        local t = 0
        for _ = 1, 8 do H.after(t, function() H.play_at(CLICK_KEY, at, 0.8, false) end); t = t + rnd(0.07, 0.22) end
    end,
    payoff = function(r, g, x)
        local ok, m = screen_arm("back_screen", false, 300)
        if ok then
            if BS.run then BS.run.on_miss = function() local okk, mk = H.knock(true); log("lying_guide desk: " .. tostring(mk)) end end
            return GD.done("back from the screen armed free for 5 min (a knock if they never use a screen)")
        end
        local okk, mk = H.knock(true)
        GD.done("back_screen refused (" .. tostring(m) .. "): " .. tostring(mk))
    end }
SCN[#SCN + 1] = { id = "bedroom_light", from = 2, topic = "Power saving", arrive = 300,
    text = function() return "Bedroom lights were left on. Please switch them off to save power." end,
    need = function(x)
        for _, e in ipairs(near_list({ "bed_C" }, x.cam, x.lo, x.hi)) do
            local root, sw = room_of(e.l)
            if root and sw and room_dark(root) then x.l, x.root, x.sw = e.l, root, sw; return true end
        end
    end,
    prep = function(x) x.sw:use() end,
    payoff = function(r, g, x)
        local went = room_lit(x.root)
        if went then x.sw:use() end
        H.after(1, guard(r.id .. " bed", function()
            if GD.gen ~= g then return end
            local rl = H.loc(x.root)
            local dx, dy = rl.X - x.l.X, rl.Y - x.l.Y
            local n = math.max(1, math.sqrt(dx * dx + dy * dy))
            local fig = brief_figure(r, g, function() return GD.gen end, floor_at({ X = x.l.X + dx / n * 100, Y = x.l.Y + dy / n * 100, Z = x.l.Z + 50 }), 3, r.id)
            local snd = H.jump and H.jump(x.l, 0.6) or nil
            GD.done(string.format("%s, %s by the bed, quiet sting %s", went and "the light went off by itself" or "the light was already off", fig, tostring(snd)))
        end, GD.done))
    end }
SCN[#SCN + 1] = { id = "delivery_door", from = 4, topic = "delivery", arrive = 250,
    text = function() return "Left a parcel by the inner door for you. Knock twice if you got it :)" end,
    need = function(x)
        local l = {}
        for _, e in ipairs(H.plain_doors(x.cam, math.max(300, x.lo), math.min(2500, x.hi))) do if e[1].isOpened == false then l[#l + 1] = e end end
        if #l == 0 then return end
        local e = l[math.random(#l)]
        x.door, x.l = e[1], H.loc(e[1])
        return true
    end,
    prep = function() end,
    payoff = function(r, g, x)
        local c = H.camera()
        local far = c and far_side(x.door, c) or x.l
        far = { X = far.X, Y = far.Y, Z = x.l.Z + 110 }
        for i = 0, 1 do H.after(i * 0.45, guard(r.id .. " knock", function() if GD.gen == g then H.play_at(KNOCK, far, 1.0, true) end end, GD.done)) end
        H.after(1.95, guard(r.id .. " wiggle", function()
            if GD.gen ~= g then return end
            local d = x.door
            if H.valid(d) and not d.isOpened and not d.isMoving and not d.jammed then
                d.jammed = true; r.jam = d
                d:doorOpen(false)
                H.after(2.5, function() if r.jam == d then r.jam = nil; if H.valid(d) then pcall(function() d.jammed = false end) end end end)
            end
            local extra = "scare 28 off"
            if fx_on("doorside") then local ok, m = H.doorside(); extra = ok and ("door side: " .. tostring(m)) or ("door side refused: " .. tostring(m)) end
            GD.done("two knocks, the door rattled, " .. extra)
        end, GD.done))
    end }
-- part 2 (1.9.47): scenarios 7-12. Payoffs run other scares' own run() straight from the scare table (EFF): no charge,
-- no cooldown set (on purpose; the guide's own cooldown limits it); one whose fx_<id> switch is off -> fallback.
local TICK = "/Game/audio/effects/gclock_tick_Cue.gclock_tick_Cue"
local function eff(id, ...)
    if not (EFF and EFF[id]) then return false, id .. " not in this build" end
    if not fx_on(id) then return false, "scare " .. id .. " is switched off" end
    local ok, a, b = pcall(EFF[id].run, nil, ...)
    if not ok then return false, id .. " error: " .. tostring(a) end
    return a, b
end
local function night_now()
    local h = 12
    pcall(function() h = H.gamemode().daynightCycle.timeZ.X end)
    return h >= 20 or h < 5
end
SCN[#SCN + 1] = { id = "generator_check", from = 7, topic = "generator", arrive = 400,
    text = function() return "The generator graph looks odd since this afternoon. Could you take a look at it when you have a minute?" end,
    need = function(x)
        if not fx_on("power") then return end
        local ok, lit = pcall(function() return H.gamemode().usesp_light end)
        if not (ok and lit) then return end
        for _, e in ipairs(near_list({ "generator_C" }, x.cam, x.lo, x.hi)) do
            local okb, broken = pcall(function() return e.a.IsBroken end)
            if okb and not broken then x.l = e.l; return true end
        end
    end,
    prep = function() end,
    payoff = function(r, g, x)
        local ok, m = eff("power")
        if not ok then return GD.done("power cut refused (" .. tostring(m) .. "), " .. fallback(r, g, x.l)) end
        H.after(2, guard(r.id .. " stalker", function()
            if GD.gen ~= g then return end
            local ok2, m2 = eff("stalker", false)
            GD.done("power cut: " .. tostring(m) .. "; stalker: " .. tostring(m2))
        end, GD.done))
    end }
SCN[#SCN + 1] = { id = "racks_fault", from = 2, topic = "Rack fan fault", arrive = 500,
    text = function() return "Fan fault on an outdoor rack. Visual inspection required." end,
    need = function(x)
        local l = near_list({ "serverBox_C" }, x.cam, x.lo, x.hi)
        if #l > 0 then x.l = l[math.random(#l)].l; return true end
    end,
    prep = function() end,
    payoff = function(r, g, x)
        if entities_off() or not H.asset(FIGURE) then H.breath(false); return GD.done("entities rule off: a breath behind") end
        local c, yaw = H.camera()
        local at
        for _ = 1, 16 do
            local p = H.around(c, yaw + (math.random() < 0.5 and -1 or 1) * rnd(35, 50), rnd(2500, 3500), 0)
            local f = floor_at(p)
            if not H.trace(c, { X = f.X, Y = f.Y, Z = f.Z + 130 }) then at = f; break end
        end
        if not at then H.breath(false); return GD.done("no clear spot at the edge of view: a breath behind") end
        local a = spawn_figure(at)
        if not a then return GD.done("figure not spawned: " .. fallback(r, g, x.l)) end
        r.figs = { a }
        local head = { X = at.X, Y = at.Y, Z = at.Z + 130 }
        local t0, last, seen = os.clock(), os.clock(), 0
        local function watch()
            if GD.gen ~= g then return end
            local now = os.clock()
            local cc, yy = H.camera()
            if looking(cc, yy, head, 20) then seen = seen + (now - last) end
            last = now
            if not H.valid(a) or seen >= 1.5 or now - t0 >= 20 then
                local why = (not H.valid(a)) and "gone by itself" or (seen >= 1.5 and "looked at 1.5 s" or "20 s")
                kill_actor(a, true)
                H.after(3, guard(r.id .. " whisper", function() if GD.gen == g then H.breath(false); GD.done(string.format("a figure %.0f m off at the edge of view (%s), then a whisper", H.dist(c, at) / 100, why)) end end, GD.done))
                return
            end
            H.after(0.1, guard(r.id .. " fig", watch, GD.done))
        end
        H.after(0.1, guard(r.id .. " fig", watch, GD.done))
    end }
SCN[#SCN + 1] = { id = "clock_late", from = 1, topic = "the clock", arrive = 250,
    text = function() return "The hall clock is running late again. Could you set it right?" end,
    need = function(x)
        if not fx_on("chimes") then return end
        local l = near_list({ "prop_gclock_C" }, x.cam, x.lo, x.hi)
        if #l > 0 then x.l = l[1].l; return true end
    end,
    prep = function(x)
        local at
        for _ = 1, 8 do
            local p = H.around(x.cam, math.random(0, 359), rnd(800, 1500), -60)
            if H.dist(p, x.l) >= 800 then at = p; break end
        end
        if not at then return end
        for i = 0, 5 do H.after(i * 1.0, function() H.play_at(TICK, at, 0.8, false) end) end
    end,
    payoff = function(r, g, x)
        local ok, m = chimes("chimes", false)
        if ok then return GD.done("countdown chimes started free: " .. tostring(m)) end
        GD.done("chimes refused (" .. tostring(m) .. "), " .. fallback(r, g, x.l))
    end }
SCN[#SCN + 1] = { id = "lockers", from = 5, topic = "left something", arrive = 250,
    text = function() return "I think I left my notes in one of the lockers. Could you look for them?" end,
    need = function(x)
        local lk = {}
        for _, it in ipairs(H.cup_near(x.cam, x.hi)) do if it.kind == "locker" and it.d >= x.lo and not it.a.opened then lk[#lk + 1] = it end end
        for _, a in ipairs(lk) do
            local grp, la = { a }, H.loc(a.a)
            for _, b in ipairs(lk) do if b ~= a and H.dist(la, H.loc(b.a)) <= 600 then grp[#grp + 1] = b end end
            if #grp >= 2 then x.l, x.lockers = la, grp; return true end
        end
    end,
    prep = function() end,
    payoff = function(r, g, x)
        local t = 0
        for _, it in ipairs(x.lockers) do
            H.after(t, guard(r.id .. " locker", function() if GD.gen == g and H.valid(it.a) then H.cup_act(it, rnd(1.2, 2.5)) end end, GD.done))
            t = t + rnd(0.5, 1.0)
        end
        H.after(t + 3, guard(r.id .. " knock", function()
            if GD.gen ~= g then return end
            local c = H.camera()
            local best, bd = nil, 1e9
            for _, it in ipairs(x.lockers) do if H.valid(it.a) then local d = H.dist(c, H.loc(it.a)); if d < bd then best, bd = it, d end end end
            if best then H.play_at(KNOCK, H.loc(best.a), 0.9, true) end
            GD.done(string.format("%d lockers opened and slammed, a knock from inside the nearest", #x.lockers))
        end, GD.done))
    end }
SCN[#SCN + 1] = { id = "smoke_test", from = 2, topic = "Fire safety test", noarrive = true,
    text = function() return "Smoke detector self-test tonight. A short alarm may sound. No action needed." end,
    need = function(x)
        if not (EFF and EFF.vent_fail) or not fx_on("vent_fail") then return end
        x.l = x.cam
        return true
    end,
    prep = function() end,
    payoff = function(r, g, x)
        local ok, m = eff("vent_fail", false)
        GD.done(ok and ("vent failure started free: " .. tostring(m)) or ("vent failure refused: " .. tostring(m)))
    end }
SCN[#SCN + 1] = { id = "window_report", from = 9, topic = "outside", arrive = 200,
    text = function() return "Someone reported a light near the base. Probably nothing. Could you check the windows?" end,
    need = function(x)
        local l = near_list({ "baseWindow_C" }, x.cam, math.max(600, x.lo), math.min(4000, x.hi))
        if #l > 0 then local e = l[math.random(#l)]; x.l, x.win = e.l, e.a; return true end
    end,
    prep = function() end,
    payoff = function(r, g, x)
        H.play_at(KNOCK, x.l, 1.2, true)
        if night_now() then
            H.after(1.5, guard(r.id .. " watcher", function()
                if GD.gen ~= g then return end
                local ok, m = eff("watcher", false)
                if not ok then H.breath(false) end
                GD.done("a knock on the glass; night: " .. (ok and ("watcher: " .. tostring(m)) or ("watcher refused (" .. tostring(m) .. "), a breath")))
            end, GD.done))
            return
        end
        H.after(1.5, guard(r.id .. " breath", function() if GD.gen == g then H.breath(false); GD.done("a knock on the glass; day: a breath behind") end end, GD.done))
    end }
local SCN_BY = {}
for i, sc in ipairs(SCN) do SCN_BY[sc.id] = sc; sc.n = i end

local function guide_end(why, forget)
    local r = GD.run
    if not r then return end
    GD.gen = GD.gen + 1
    GD.run = nil
    if not forget then
        for _, a in ipairs(r.figs or {}) do kill_actor(a, false) end
        if r.lights and H.lights_busy() == r.lights then H.lights_restore(r.id .. " " .. why) end
        if r.jam and H.valid(r.jam) then pcall(function() r.jam.jammed = false end) end
    end
    r.jam = nil
    log(string.format("%s (%s): %s", r.id, r.sc.id, why))
end
GD.done = function(why) guide_end(why or "done") end

local function guide(id, args, fixed)
    if GD.run then return false, "not usable now: a guide email is already waiting (" .. GD.run.sc.id .. ")" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local want = type(args) == "table" and args[1] or nil
    local list = {}
    if want then
        if not SCN_BY[want] then return false, "unknown scenario " .. tostring(want) end
        list = { SCN_BY[want] }
    else
        for _, sc in ipairs(SCN) do list[#list + 1] = sc end
        for i = #list, 2, -1 do local j = math.random(i); list[i], list[j] = list[j], list[i] end
    end
    local x, pick = nil, nil
    for _, sc in ipairs(list) do
        local cx = { cam = cam, lo = fixed and 0 or 1000, hi = fixed and 1e9 or 6000 }
        local ok, good = pcall(sc.need, cx)
        if ok and good then x, pick = cx, sc; break end
        if not ok then log(id .. ": scenario " .. sc.id .. " check failed: " .. tostring(good)) end
    end
    if not pick then return false, want and ("not usable now: scenario " .. want .. " does not fit here") or "not usable now: no scenario fits here" end
    local okp, ep = pcall(pick.prep, x)
    if not okp then return false, "scenario " .. pick.id .. " could not be set up: " .. tostring(ep) end
    GD.gen = GD.gen + 1
    local g = GD.gen
    GD.run = { id = id, sc = pick, x = x, t0 = os.clock(), sent = false }
    local r = GD.run
    local wait = fixed and 180 or S.fn_guide_wait * 60
    H.after(fixed and 1 or rnd(3, 6), guard(id .. " email", function()
        if GD.gen ~= g then return end
        local ok, e = pcall(H.email, pick.topic, pick.text(), pick.from)
        if not ok then guide_end("email failed: " .. tostring(e)); return end
        r.sent = os.clock()
        if pick.noarrive then   -- 11 smoke_test: the email itself is the lie; it starts 30-60 s later wherever they are
            local d = fixed and 10 or rnd(30, 60)
            r.arrived = true
            log(string.format("%s: email '%s' sent, payoff in %.0f s wherever they are", id, pick.topic, d))
            H.after(d, guard(id .. " payoff", function()
                if GD.gen ~= g then return end
                if id == "guide_small" then H.breath(false); guide_end("a breath behind them"); return end
                pick.payoff(r, g, x)
            end, guide_end))
            return
        end
        log(string.format("%s: email '%s' sent, waiting up to %.0f s for them at the spot", id, pick.topic, wait))
        local function watch()
            if GD.gen ~= g then return end
            local c = H.camera()
            if os.clock() - r.sent >= wait then
                pcall(H.email, "Re: " .. pick.topic, "Never mind, sorted it from here.", pick.from)
                guide_end(string.format("never came in %.0f s: 'never mind' email", wait))
                return
            end
            -- arrived: within arrive cm on the floor plan, on the same floor (camera 0.5-2.5 m above the spot's base)
            local flat = c and math.sqrt((c.X - x.l.X) ^ 2 + (c.Y - x.l.Y) ^ 2) or 1e9
            if c and flat <= pick.arrive and c.Z - x.l.Z > -100 and c.Z - x.l.Z < 300 then
                local tgt = { X = x.l.X, Y = x.l.Y, Z = x.l.Z + 100 }
                local blk, hit = H.trace(c, tgt)
                if not blk or (hit and H.dist(hit, tgt) <= 80) then
                    local d = rnd(1, 2.5)
                    log(string.format("%s: they arrived %.1f m from the spot, payoff in %.1f s", id, flat / 100, d))
                    r.arrived = true
                    H.after(d, guard(id .. " payoff", function()
                        if GD.gen ~= g then return end
                        if id == "guide_small" then H.breath(false); guide_end("arrived: a breath behind them"); return end
                        pick.payoff(r, g, x)
                    end, guide_end))
                    return
                end
            end
            H.after(0.5, guard(id .. " watch", watch, guide_end))
        end
        H.after(0.5, guard(id .. " watch", watch, guide_end))
    end, guide_end))
    return true, string.format("%s: scenario %d %s, the spot %.0f m away; email in a few s", M.LABEL[id], pick.n, pick.id, H.dist(cam, x.l) / 100)
end

local function chimes_end(why, forget)
    local r = CH.run
    if not r then return end
    CH.gen = CH.gen + 1
    CH.run = nil
    if not forget then
        if r.fig then kill_actor(r.fig, false) end
        if H.lights_busy() == r.groups then H.lights_restore(r.id .. " " .. why) end
    end
    log(string.format("%s: %s", r.id, why))
end

chimes = function(id, fixed)
    if CH.run then return false, "not usable now: chimes are already ringing" end
    if H.lights_busy() then return false, "not usable now: the lights are busy" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    if not H.asset(BELL) then return false, "sound asset not found: " .. BELL end
    local groups = H.lit_groups(15)
    local lamps = {}
    for _, lr in ipairs(groups) do
        pcall(function()
            for i = 1, lr.lights:GetArrayNum() do
                local l = lr.lights[i]
                if H.valid(l) then lamps[#lamps + 1] = { a = l, d = H.dist(cam, H.loc(l)) } end
            end
        end)
    end
    if #lamps < 3 then return false, string.format("not usable now: %d lit lamp(s) within 15 m (needs 3)", #lamps) end
    table.sort(lamps, function(a, b) return a.d > b.d end)
    local small = id == "chimes_short"
    local n = small and 3 or 6
    local gap = small and (fixed and 2 or 4) or (fixed and 2 or S.fn_chime_gap)
    local fig = not small and (fixed or math.random(100) <= S.fn_chime_fig)
    local clock
    for _, e in ipairs(near_list({ "prop_gclock_C" }, cam, 0, 4000)) do if not clock or e.d < clock.d then clock = e end end
    CH.gen = CH.gen + 1
    local g = CH.gen
    CH.run = { id = id, groups = groups, t0 = os.clock() }
    local r = CH.run
    H.lights_take(groups)
    for k = 1, n do
        H.after((k - 1) * gap + 0.05, guard(id .. " chime", function()
            if CH.gen ~= g then return end
            if clock then H.play_at(BELL, clock.l, 0.8, true) else H.play_2d(BELL, 0.7) end
            local lamp = lamps[k]
            if lamp and H.valid(lamp.a) then pcall(function() lamp.a:setActive(false) end) end
            if k < n then return end
            if small then
                H.after(1.5, guard(id .. " end", function() if CH.gen == g then chimes_end(string.format("%d chimes, %d lamps out, lights back", n, math.min(n, #lamps))) end end, chimes_end))
                return
            end
            H.after(0.8, guard(id .. " dark", function()
                if CH.gen ~= g then return end
                pcall(H.lamps_set, groups, false)
                local last = lamps[math.min(n, #lamps)]
                local what = "no figure"
                if fig and last and H.valid(last.a) and not entities_off() and H.asset(FIGURE) then
                    r.fig = spawn_figure(floor_at(H.loc(last.a)))
                    what = r.fig and "a figure under the last lamp" or "figure not spawned"
                end
                H.after(3, guard(id .. " end", function() if CH.gen == g then chimes_end(string.format("%d chimes, dark 3 s, %s, lights back", n, what)) end end, chimes_end))
            end, chimes_end))
        end, chimes_end))
    end
    return true, string.format("%s: %d chimes %.0f s apart (%s), %d lit lamp(s) within 15 m%s", M.LABEL[id], n, gap,
        clock and string.format("at the clock %.0f m away", clock.d / 100) or "no clock near: 2D", #lamps, fig and ", a figure at the end" or "")
end

-------------------------------------------------------------------------------- 79-80 static that follows
-- Game facts (dumps CL-18319896): /Game/audio/effects/noise_loop (SoundWave; prop_towerreceiver's static) played as a
-- TRACKED component (SND.spawn) and moved with K2_SetWorldLocation 10x/s (as scare 41 moves its engine); volume via
-- SetVolumeMultiplier. Rooms = main's cached trigger_lightRoot_C list (actor location = room centre; isActive,
-- hasPower). If the wave stops by itself (IsPlaying false) it is spawned again at the same spot.
local NOISE = "/Game/audio/effects/noise_loop.noise_loop"
local SF = { gen = 0, run = nil }   -- 79 / 80

local function static_end(why, forget)
    local r = SF.run
    if not r then return end
    SF.gen = SF.gen + 1
    SF.run = nil
    if not forget then
        if r.comp then H.snd_cut(r.comp) end
        if r.lights and H.lights_busy() == r.lights then H.lights_restore(r.id .. " " .. why) end
    end
    log(string.format("%s: %s after %.0f s, %d hop(s)", r.id, why, os.clock() - r.t0, r.hops))
end

local function static_follow(id, fixed)
    if SF.run then return false, "not usable now: the static is already moving" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    if not H.asset(NOISE) then return false, "sound asset not found: " .. NOISE end
    local rooms = {}
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) then
            local ok, l, on = pcall(function() return H.loc(lr), lr.isActive end)
            if ok then rooms[#rooms + 1] = { a = lr, l = l, on = on } end
        end
    end
    local start
    local cands = {}
    for _, rm in ipairs(rooms) do local d = H.dist(cam, rm.l); if d >= 1500 and d <= 3000 then cands[#cands + 1] = { rm = rm, d = d } end end
    if #cands == 0 then return false, "not usable now: no room 15-30 m away" end
    if fixed then table.sort(cands, function(a, b) return a.d < b.d end); start = cands[1].rm
    else
        local dark = {}
        for _, c in ipairs(cands) do if not c.rm.on then dark[#dark + 1] = c end end
        local pool = #dark > 0 and dark or cands
        start = pool[math.random(#pool)].rm
    end
    local small = id == "static_short"
    local cap = small and 25 or 60
    local hop = fixed and 4 or S.fn_static_hop
    SF.gen = SF.gen + 1
    local g = SF.gen
    SF.run = { id = id, t0 = os.clock(), room = start, pos = { X = start.l.X, Y = start.l.Y, Z = start.l.Z + 150 }, hops = 0, was_on = start.on }
    local r = SF.run
    local function vol()
        local c = H.camera()
        local d = c and H.dist(c, r.pos) or 3000
        return 0.5 + 0.7 * math.max(0, math.min(1, (3000 - d) / 2600))
    end
    local function spawn() r.comp = H.spawn(NOISE, r.pos, vol(), "fnaf", cap + 5) end
    spawn()
    if not r.comp then SF.run = nil; return false, "static sound could not be spawned" end
    local next_hop = os.clock() + hop
    local respawned = false
    local function tick()
        if SF.gen ~= g then return end
        local c = H.camera()
        if not c then static_end("no camera"); return end
        local now = os.clock()
        if now - r.t0 >= cap then static_end(string.format("%d s cap: faded", cap)); return end
        -- the room it is in switched on: the light kills it
        local ok, on = pcall(function() return r.room.a.isActive end)
        if ok and on and not r.was_on then static_end("stopped by the light"); return end
        r.was_on = ok and on or false
        -- glide toward the target spot
        if r.to then
            r.k = r.k + 1
            local f = r.k / 15
            r.pos = { X = r.from.X + (r.to.X - r.from.X) * f, Y = r.from.Y + (r.to.Y - r.from.Y) * f, Z = r.from.Z + (r.to.Z - r.from.Z) * f }
            if r.k >= 15 then r.to = nil end
        end
        if H.valid(r.comp) then
            pcall(function() r.comp:K2_SetWorldLocation(r.pos, false, {}, true) end)
            pcall(function() r.comp:SetVolumeMultiplier(S.volume * vol()) end)
            local okp, playing = pcall(function() return r.comp:IsPlaying() end)
            if okp and playing == false then
                if not respawned then log(id .. ": noise_loop is not looping: re-spawned"); respawned = true end
                H.snd_cut(r.comp); spawn()
            end
        else spawn() end
        -- reached their room
        if H.dist(c, r.pos) <= 400 then
            pcall(function() r.comp:SetVolumeMultiplier(S.volume * 1.4) end)
            r.reached = true
            H.after(2, guard(id .. " end", function()
                if SF.gen ~= g then return end
                if r.comp then H.snd_cut(r.comp); r.comp = nil end
                H.breath(false)
                static_end("reached them: loud 2 s, cut, a breath")
            end, static_end))
            return
        end
        if now >= next_hop and not r.to and (not small or r.hops < 2) then
            next_hop = now + hop
            local cur = H.dist(c, r.room.l)
            -- creeps: of the rooms at least 3 m closer to them, the one nearest to where it is now
            local best, bd, step = nil, 1e9, 1e9
            for _, rm in ipairs(rooms) do
                if H.valid(rm.a) then
                    local d = H.dist(c, rm.l)
                    local hopd = H.dist(r.room.l, rm.l)
                    if d <= cur - 300 and hopd < step then best, bd, step = rm, d, hopd end
                end
            end
            if best then
                r.room, r.hops = best, r.hops + 1
                r.from, r.to, r.k = r.pos, { X = best.l.X, Y = best.l.Y, Z = best.l.Z + 150 }, 0
                local okl, lit = pcall(function() return best.a.isActive and best.a.hasPower end)
                r.was_on = okl and lit or false
                if r.was_on and not H.lights_busy() then
                    local grp = { best.a }
                    r.lights = grp; H.lights_take(grp); pcall(H.lamps_set, grp, false)
                    H.after(0.4, guard(id .. " blink", function()
                        if r.lights == grp and H.lights_busy() == grp then H.lights_restore(id .. " blink") end
                        if r.lights == grp then r.lights = nil end
                    end))
                end
                log(string.format("%s: hop %d to a room %.0f m from them%s", id, r.hops, bd / 100, r.was_on and " (lit: blinked)" or ""))
            end
        end
        H.after(0.1, guard(id .. " tick", tick, static_end))
    end
    H.after(0.1, guard(id .. " tick", tick, static_end))
    return true, string.format("%s: static starts in a %s room %.0f m away, hops every %.0f s", M.LABEL[id], start.on and "lit" or "dark", H.dist(cam, start.l) / 100, hop)
end

-------------------------------------------------------------------------------- 81-84 vent failure and keep it ready
-- Game facts (dumps CL-18319896): /Game/audio/effects/smokealarm (SoundWave; prop_smokeDetec's alarm, RCM camera
-- manager plays it 2D) TRACKED (SND.spawn, cut after 3 s); steamburst1/2 (trigger_valvePipe's bursts) one-shots;
-- fx_sting = the game's sanity scare(0) (no sanity lost); insanitySfx_* cues, whisper, heartbeat1. Reboot = two light
-- switch flips within 10 m (the echo's sensor on trigger_lightRoot_C.isActive). Keep it ready: analogDScreenTest_C
-- (signal desk; computerWorking_end when processing finishes) or laptop_C; sounds played as one-shots with a pitch
-- (gps():PlaySoundAtLocation, main's play_pitch), never the desk's own AudioComponent.
local SMOKE = "/Game/audio/effects/smokealarm.smokealarm"
local STEAM = { "/Game/audio/effects/steamburst1.steamburst1", "/Game/audio/effects/steamburst2.steamburst2" }
local HEARTBEAT = "/Game/audio/effects/heartbeat1.heartbeat1"
local DONE_SND = "/Game/audio/effects/computerWorking_end.computerWorking_end"
local READY_SND = { [0] = DONE_SND, [1] = "/Game/audio/newsounds/effects/newdesk_panelCoord_pingSuccess.newdesk_panelCoord_pingSuccess",
    [2] = "/Game/audio/effects/microwave_ding.microwave_ding" }
local SFX = { INS .. "insanitySfx_metalClings_Cue.insanitySfx_metalClings_Cue", INS .. "insanitySfx_snapping_Cue.insanitySfx_snapping_Cue",
    INS .. "insanitySfx_audioShuffle_medium_Cue.insanitySfx_audioShuffle_medium_Cue", INS .. "insanitySfx_crackling_Cue.insanitySfx_crackling_Cue" }
local VF = { gen = 0, run = nil }   -- 81 / 83
local RB = { gen = 0, run = nil }   -- 82 / 84

local function vent_end(why, forget)
    local r = VF.run
    if not r then return end
    VF.gen = VF.gen + 1
    VF.run = nil
    if not forget and r.alarm then H.snd_cut(r.alarm) end
    log(string.format("%s: %s (%d effect(s), %d sting(s))", r.id, why, r.n, r.stings))
end

local function vent_fail(id, fixed)
    if VF.run then return false, "not usable now: a vent failure is already running" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    if not H.asset(SMOKE) then return false, "sound asset not found: " .. SMOKE end
    local small = id == "vent_short"
    local dur = small and 10 or (fixed and 20 or S.fn_vent_s)
    local det
    for _, e in ipairs(near_list({ "prop_smokeDetec_C" }, cam, 0, 2500)) do if not det or e.d < det.d then det = e end end
    VF.gen = VF.gen + 1
    local g = VF.gen
    VF.run = { id = id, t0 = os.clock(), n = 0, stings = 0, flips = 0, st = {} }
    local r = VF.run
    r.alarm = H.spawn(SMOKE, det and det.l or { X = cam.X, Y = cam.Y, Z = cam.Z + 80 }, det and 0.9 or 0.6, "fnaf", 3.2)
    sense_near(r.st, cam)
    for k in pairs(r.st.doors) do r.st.doors[k] = nil end   -- only light switches count
    local function reboot_watch()
        if VF.gen ~= g then return end
        local c = H.camera()
        if not c then vent_end("no camera"); return end
        for _, e in ipairs(sense(r.st, c)) do
            if e.kind == "light on" or e.kind == "light off" then
                r.flips = r.flips + 1
                if r.flips >= 2 then
                    H.play_2d(DONE_SND, 0.5)
                    vent_end(string.format("rebooted after %.0f s (two switch flips)", os.clock() - r.t0))
                    return
                end
            end
        end
        H.after(0.25, guard(id .. " reboot", reboot_watch, vent_end))
    end
    H.after(0.25, guard(id .. " reboot", reboot_watch, vent_end))
    H.after(3, guard(id .. " hiss", function()
        if VF.gen ~= g then return end
        if r.alarm then H.snd_cut(r.alarm); r.alarm = nil end
        local c, y = H.camera()
        if c then H.play_at(STEAM[math.random(#STEAM)], H.around(c, math.random(0, 359), rnd(300, 600), 0), 1.0, false) end
        local t_end = os.clock() + dur
        local last
        local function effect()
            if VF.gen ~= g then return end
            if os.clock() >= t_end then vent_end(string.format("%.0f s over, no reboot", dur)); return end
            local cc, yy = H.camera()
            if not cc then vent_end("no camera"); return end
            local pool = { "whisper", "sfx", "breath", "heart" }
            if not small and r.stings < 2 and os.clock() - r.t0 >= 9 then pool[#pool + 1] = "sting" end
            local k
            repeat k = pool[math.random(#pool)] until k ~= last or #pool == 1
            last = k
            if k == "whisper" then H.play_at(WHISPER, H.around(cc, yy + rnd(100, 260), rnd(150, 400), 0), 0.9, false)
            elseif k == "sfx" then H.play_at(SFX[math.random(#SFX)], H.around(cc, math.random(0, 359), rnd(200, 600), 0), 1.0, false)
            elseif k == "breath" then H.breath(false)
            elseif k == "heart" then H.play_2d(HEARTBEAT, 0.8)
            else H.sting(); r.stings = r.stings + 1 end
            r.n = r.n + 1
            H.after(fixed and rnd(3, 4) or rnd(4, 7), guard(id .. " effect", effect, vent_end))
        end
        H.after(fixed and 2 or rnd(2, 4), guard(id .. " effect", effect, vent_end))
    end, vent_end))
    return true, string.format("%s: alarm %s, then %.0f s of hallucinations (two light switch flips within 10 m reboot it)",
        M.LABEL[id], det and string.format("at a smoke detector %.0f m away", det.d / 100) or "(no detector near: overhead)", dur)
end

local function ready_end(why, forget)
    local r = RB.run
    if not r then return end
    RB.gen = RB.gen + 1
    RB.run = nil
    if not forget then
        if r.fig then kill_actor(r.fig, false) end
        if r.lights and H.lights_busy() == r.lights then H.lights_restore(r.id .. " " .. why) end
        if r.flash and H.flash_busy() == r.flash then H.flash_restore(r.id .. " " .. why) end
    end
    log(string.format("%s: %s", r.id, why))
end

local function ready_beep(id, fixed)
    if RB.run then return false, "not usable now: a computer is already beeping" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    local snd = READY_SND[math.floor(S.fn_ready_snd)] or DONE_SND
    if not H.asset(snd) then return false, "sound asset not found: " .. snd end
    local pc
    for _, e in ipairs(near_list({ "analogDScreenTest_C", "laptop_C" }, cam, 0, 2500)) do if not pc or e.d < pc.d then pc = e end end
    if not pc then return false, "not usable now: no computer within 25 m" end
    local small = id == "ready_short"
    local dur = small and 30 or (fixed and 40 or rnd(S.fn_ready_s_min, S.fn_ready_s_max))
    RB.gen = RB.gen + 1
    local g = RB.gen
    RB.run = { id = id, t0 = os.clock(), st = 10, beeps = 0, low = 10 }
    local r = RB.run
    local at = { X = pc.l.X, Y = pc.l.Y, Z = pc.l.Z + 60 }
    local last, next_beep = os.clock(), os.clock()
    local function fail()
        if RB.gen ~= g then return end
        local how = "nothing lit near"
        if not H.lights_busy() then
            local groups = H.lit_groups(15)
            if #groups > 0 then r.lights = groups; H.lights_take(groups); pcall(H.lamps_set, groups, false); how = string.format("%d light group(s) off", #groups) end
        end
        if not r.lights and not H.flash_busy() then
            local p = H.player()
            if p and H.valid(p.light_R) then
                r.flash = {}; H.flash_take(r.flash)
                pcall(function() p.light_R:SetVisibility(false, false) end)
                how = "flashlight off"
            end
        end
        local c, y = H.camera()
        local extra
        if small then H.breath(false); extra = "a breath"
        else
            local fig = c and brief_figure(r, g, function() return RB.gen end, floor_at(H.around(c, y + 180, 150, 0)), 6, id) or "no camera"
            if r.figs then r.fig = r.figs[1] end
            local s2 = H.jump and H.jump(c and H.around(c, y + 180, 120, 0) or at, 1.5) or nil
            extra = string.format("%s behind them, sting %s", fig, tostring(s2))
        end
        local dark = small and 3 or (r.lights and 6 or 4)
        log(string.format("%s: it failed (%.0f s in): %s for %d s, %s", id, os.clock() - r.t0, how, dark, extra))
        H.after(dark, guard(id .. " end", function() if RB.gen == g then ready_end(string.format("failed, lights back after %d s", dark)) end end, ready_end))
    end
    local function tick()
        if RB.gen ~= g then return end
        local now = os.clock()
        local dt = now - last
        last = now
        local c = H.camera()
        if not c then ready_end("no camera"); return end
        local flat = math.sqrt((c.X - pc.l.X) ^ 2 + (c.Y - pc.l.Y) ^ 2)
        local near = flat <= S.fn_ready_m * 100 and math.abs(c.Z - pc.l.Z) < 300
        r.st = math.max(0, math.min(10, r.st + (near and 2 or -1) * dt))
        r.low = math.min(r.low, r.st)
        if now - r.t0 >= dur then
            H.play_pitch(snd, at, 0.9, 1.0)
            ready_end(string.format("kept it ready for %.0f s (lowest %.1f): one clean beep", dur, r.low))
            return
        end
        if r.st <= 0 then
            log(string.format("%s: stability 0 after %.0f s, %d beeps: silence", id, now - r.t0, r.beeps))
            H.after(2, guard(id .. " fail", fail, ready_end))
            return
        end
        if now >= next_beep then
            local f = (r.st - 1) / 9
            H.play_pitch(snd, at, 0.8, 0.6 + 0.4 * math.max(0, f))
            r.beeps = r.beeps + 1
            next_beep = now + 3.5 - 1.9 * math.max(0, f)
        end
        H.after(0.1, guard(id .. " tick", tick, ready_end))
    end
    tick()
    return true, string.format("%s: a computer %.0f m away beeps for %.0f s; it fails if they stay away (%.1f m)", M.LABEL[id], pc.d / 100, dur, S.fn_ready_m)
end

-------------------------------------------------------------------------------- 85-88 toy in the dark, showtime
-- Game facts (dumps CL-18319896): list_props row "keldoll" (mesh keldoll, Props, can_hold) spawned through
-- mainGamemode.spawnPropThroughGamemode like scares 4/28 (main's spawn_item: the game's sleeping prop, setIgnoreSave =
-- never saved). Flashlight beam = mainPlayer.light_R (SpotLight): IsVisible, K2_GetComponentLocation, GetForwardVector
-- (flat and VR). Fall sound softImpact_wood_Cue (the game's wood impact), creep = concrete_scrape (looping wave: main's
-- play_at cuts it after snd_loop_s). Showtime: gclock_bell one-shots at a pitch (an original melody), eyes = the game's
-- eyer_C made harmless exactly like scare 36 (main's eyer_at); dark = Haunt's own power cut with a set length (main's
-- power_cut, the same restore as scare 11), or the base already dark (panel off / generator_C.IsBroken).
local TOY_ITEM = "keldoll"
local TOY_FALL = "/Game/audio/effects/physics/softImpact/softImpact_wood_Cue.softImpact_wood_Cue"
local TOY_SCRAPE = "/Game/audio/effects/physics/scrape/concrete_scrape.concrete_scrape"
local BELL = "/Game/audio/effects/gclock_bell.gclock_bell"
local SHOW_NOTES = { 0, 4, 7, 12, 11, 7, 4, 5, 2, 7, 4, 0 }
local TY = { gen = 0, run = nil }   -- 85 / 87
local ST = { gen = 0, run = nil }   -- 86 / 88

local function toy_end(why, forget, poof)
    local r = TY.run
    if not r then return end
    TY.gen = TY.gen + 1
    TY.run = nil
    -- 1.9.78: the toy that times out unseen leaves in the shadow figure's smoke (main's FXF.poof), like placed items
    if not forget and r.a then if poof and H.poof then H.poof(r.a, r.id .. ": toy's time is up") else kill_actor(r.a, false) end end
    log(string.format("%s: %s (%d move(s), lit %.1f s)", r.id, why, r.moves, r.lit))
end
-- is the flashlight beam on this point (within fn_toy_beam deg, 15 m, nothing in between but the toy itself)?
local function beam_on(at)
    local p = H.player()
    if not p then return false end
    local ok, on, o, f = pcall(function()
        local l = p.light_R
        return p.flashlight == true and l:IsVisible() == true, l:K2_GetComponentLocation(), l:GetForwardVector()
    end)
    if not (ok and on and o and f) then return false end
    local dx, dy, dz = at.X - o.X, at.Y - o.Y, at.Z - o.Z
    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
    local fl = math.sqrt(f.X * f.X + f.Y * f.Y + f.Z * f.Z)
    if d < 1 or d > 1500 or fl < 1e-6 then return false end
    if (dx * f.X + dy * f.Y + dz * f.Z) / (d * fl) < math.cos(math.rad(S.fn_toy_beam)) then return false end
    local blk, hit = H.trace(o, at)
    return not blk or (hit ~= nil and H.dist(hit, at) < 50)
end
local function toy(id, fixed)
    if TY.run then return false, "not usable now: a toy is already out" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    local small = id == "toy_small"
    if not fixed and #H.lit_groups(10) > 0 then return false, "not usable now: too bright (a lit room within 10 m)" end
    local lo, hi = small and 6 or 8, small and 8 or 10
    local at = H.find_spot(lo, hi, -60, 60)
    if not at then return false, string.format("not usable now: no open floor %d-%d m in front of them", lo, hi) end
    local a = H.spawn_item(TOY_ITEM, at, math.deg(math.atan(cam.Y - at.Y, cam.X - at.X)))
    if not H.valid(a) then return false, "the toy could not be spawned" end
    TY.gen = TY.gen + 1
    local g = TY.gen
    TY.run = { id = id, a = a, at = { X = at.X, Y = at.Y, Z = at.Z }, moves = 0, lit = 0, t0 = os.clock() }
    local r = TY.run
    pcall(function() log(string.format("%s: toy %s (%s)", id, a:GetFullName(), a:GetAddress())) end)
    local hold = small and 1.5 or S.fn_toy_hold
    local cap = small and 30 or S.fn_toy_cap
    local gap_out, gap_in = small and 2 or 1.5, 3
    local last, last_move = os.clock(), os.clock()
    local function tick()
        if TY.gen ~= g then return end
        if not H.valid(a) then r.a = nil; toy_end("the toy was removed by the game"); return end
        local c, y = H.camera()
        if not c then toy_end("no camera"); return end
        local now = os.clock()
        local dt = now - last
        last = now
        if H.prop_held(a) then
            pcall(function() H.player():dropGrabObject() end)
            if small then H.breath(false) else local _ = H.jump and H.jump(r.at, 0.5) end
            toy_end("picked up: dropped, gone, " .. (small and "a breath" or "a quiet sting"))
            return
        end
        if now - r.t0 >= cap then toy_end(string.format("%.0f s cap: gone unseen", cap), nil, true); return end
        local hd = math.sqrt((c.X - r.at.X) ^ 2 + (c.Y - r.at.Y) ^ 2)
        if hd <= 100 then
            local s
            if small then H.breath(false); s = "a breath" else s = "sting " .. tostring(H.jump and H.jump({ X = r.at.X, Y = r.at.Y, Z = r.at.Z + 30 }, 1.6) or nil) end
            toy_end("reached them: " .. s)
            return
        end
        if beam_on({ X = r.at.X, Y = r.at.Y, Z = r.at.Z + 15 }) then
            r.lit = r.lit + dt
            if r.lit >= hold then
                r.fallen = true
                local side = H.around({ X = 0, Y = 0, Z = 0 }, y + (math.random() < 0.5 and 90 or -90), 120, 0)
                pcall(function() a.StaticMesh:SetSimulatePhysics(true); a.StaticMesh:AddImpulse({ X = side.X, Y = side.Y, Z = 0 }, "None", true) end)
                H.play_at(TOY_FALL, r.at, 1.0, false)
                log(string.format("%s: the flashlight held it %.1f s: it falls over", id, r.lit))
                H.after(2, guard(id .. " gone", function() if TY.gen == g then toy_end("knocked over by the flashlight (they win)") end end, toy_end))
                return
            end
        elseif now - last_move >= (off_view(c, y, r.at) < 35 and gap_in or gap_out) then
            last_move = now
            local dx, dy = c.X - r.at.X, c.Y - r.at.Y
            local step = math.min(rnd(120, 180), hd - 80)
            local from = { X = r.at.X + dx / hd * 25, Y = r.at.Y + dy / hd * 25, Z = r.at.Z + 30 }
            local to = floor_at({ X = r.at.X + dx / hd * step, Y = r.at.Y + dy / hd * step, Z = r.at.Z + 60 })
            if not H.trace(from, { X = to.X, Y = to.Y, Z = to.Z + 30 }) then
                local okm = pcall(function()
                    a:K2_SetActorLocationAndRotation(to, { Pitch = 0, Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }, false, {}, true)
                end)
                if okm then
                    r.at = to
                    r.moves = r.moves + 1
                    if off_view(c, y, to) < 35 then H.play_at(TOY_SCRAPE, to, 0.6, false) end
                end
            end
        end
        H.after(0.2, guard(id .. " tick", tick, toy_end))
    end
    H.after(0.2, guard(id .. " tick", tick, toy_end))
    return true, string.format("%s: a toy on the floor %.0f m away; it creeps closer while no light is on it (flashlight on it %.1f s knocks it over)",
        M.LABEL[id], H.dist(cam, at) / 100, hold)
end

local function show_end(why, forget)
    local r = ST.run
    if not r then return end
    ST.gen = ST.gen + 1
    ST.run = nil
    if not forget then
        if r.eyes then kill_actor(r.eyes, false) end
        if r.cut and H.power_mine(r.cut) then H.power_restore(r.id .. " " .. why) end
    end
    log(string.format("%s: %s", r.id, why))
end
local function showtime(id, fixed)
    if ST.run then return false, "not usable now: showtime is already running" end
    local big = H.big_running()
    if big then return false, "not usable now: " .. tostring(big) .. " is running" end
    if H.lights_busy() then return false, "not usable now: lights are busy" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    if not H.asset(BELL) then return false, "sound asset not found: " .. BELL end
    local small = id == "showtime_short"
    -- the doorway: nearest door 4-12 m away in front (its near side), else open floor 6-9 m in front
    local spot, where
    for _, e in ipairs(near_list({ "door_C" }, cam, 400, 1200)) do
        if off_view(cam, yaw, e.l) < 70 and (not spot or e.d < spot.d) then spot = e end
    end
    if spot then
        local l, d = spot.l, math.sqrt((cam.X - spot.l.X) ^ 2 + (cam.Y - spot.l.Y) ^ 2)
        local f = floor_at({ X = l.X + (cam.X - l.X) / d * 60, Y = l.Y + (cam.Y - l.Y) / d * 60, Z = cam.Z })
        spot, where = { X = f.X, Y = f.Y, Z = f.Z + 90 }, string.format("a doorway %.0f m away", spot.d / 100)
    else
        local f = H.find_spot(6, 9, -30, 30)
        if not f then return false, "not usable now: no doorway 4-12 m and no open floor 6-9 m in front of them" end
        spot, where = { X = f.X, Y = f.Y, Z = f.Z + 90 }, string.format("open floor %.0f m in front", H.dist(cam, f) / 100)
    end
    local n = small and 7 or #SHOW_NOTES
    local times, t = {}, 1.5
    for i = 1, n do
        times[i] = t
        local left = n - i
        t = t + (left == 3 and 0.5 or left == 2 and 0.6 or left == 1 and 0.8 or left == 0 and 0 or 0.42)   -- the last 3 gaps slow down
    end
    local tune_end = t
    -- dark: Haunt's own cut unless the base is dark already
    local gm = H.gamemode()
    local cut, dark
    local okl, lit = pcall(function() return gm.usesp_light end)
    local broken = false
    for _, e in ipairs(near_list({ "generator_C" }, cam, 0, 1e9)) do
        local okb, b = pcall(function() return e.a.IsBroken end)
        if okb and b then broken = true end
    end
    if broken then dark = "the generator is down"
    elseif okl and lit == false then dark = "the base lights are off on the panel"
    elseif H.power_busy() then dark = "a power cut is already running"
    else
        local okc, m, tok = H.power_cut(tune_end + (small and 2 or 6) + 8)
        if not okc then return false, "not usable now: " .. tostring(m) end
        cut, dark = tok, "power cut"
    end
    ST.gen = ST.gen + 1
    local g = ST.gen
    ST.run = { id = id, cut = cut, notes = 0, t0 = os.clock() }
    local r = ST.run
    local function eyes_vis(v) if r.eyes and H.valid(r.eyes) then pcall(function() r.eyes.eye1:SetVisibility(v, false); r.eyes.eye2:SetVisibility(v, false) end) end end
    H.after(1.5, guard(id .. " eyes", function()
        if ST.gen ~= g then return end
        if not entities_off() then r.eyes = H.eyer_at(spot) end
        log(string.format("%s: %s at %s, the tune starts (%d notes)", id, r.eyes and "eyes" or "no eyes (entities rule off or spawn failed)", where, n))
    end, show_end))
    for i = 1, n do
        H.after(times[i], guard(id .. " note", function()
            if ST.gen ~= g then return end
            H.play_pitch(BELL, spot, S.fn_show_vol, 0.9 * 2 ^ (SHOW_NOTES[i] / 12))
            r.notes = r.notes + 1
            if i % 2 == 0 then eyes_vis(false) else eyes_vis(true) end
        end, show_end))
    end
    H.after(tune_end + 0.8, guard(id .. " quiet", function()
        if ST.gen ~= g then return end
        eyes_vis(false)
        if small then
            if r.eyes then kill_actor(r.eyes, false); r.eyes = nil end
            H.after(2, guard(id .. " end", function() if ST.gen == g then show_end(string.format("tune over (%d notes), eyes gone, %s", r.notes, cut and "power back" or "dark stays as it was")) end end, show_end))
            return
        end
        H.after(3, guard(id .. " jump", function()
            if ST.gen ~= g then return end
            local c, y = H.camera()
            local s = H.jump and c and H.jump(H.around(c, y, 150, 0), 1.6) or nil
            if r.eyes then kill_actor(r.eyes, false); r.eyes = nil end
            log(string.format("%s: 3 s quiet, then sting %s 1.5 m in front", id, tostring(s)))
            H.after(1, guard(id .. " end", function() if ST.gen == g then show_end(string.format("over (%d notes), %s", r.notes, cut and "power back" or "dark stays as it was")) end end, show_end))
        end, show_end))
    end, show_end))
    return true, string.format("%s: %s, a %d-note tune from %s, %s", M.LABEL[id], dark, n, where, small and "no sting" or "then a sting")
end

-------------------------------------------------------------------------------- 89-92 night shift, the friend turns
-- Game facts (dumps CL-18319896): /Game/audio/effects/gclock_chime (SoundWave, the grandfather clock's chime) 2D for
-- the shift's start and its calm end. Night shift changes only prices: main's run_effect asks M.price() (wallet, pot,
-- payment); cost_<id> status lines and the big-scare rules keep the base price. Kerfur = kerfurOmega_C (+ _0/_1/_2):
-- its spooky path (isSpooky, spookymove) ends in gamemode.wakeup() + mainPlayer.punch, so Haunt never touches isSpooky,
-- state, halts, move or spookymove. Used only: anim.lookAt + anim.customLookAt (the head look-at the spooky path sets),
-- the face material (setFace()'s spooky branch: Mesh:SetMaterial(faceMaterialIndex, Inst_kerfusFace_) + anim.isFace) and
-- lifeLight (PointLight, default 100, R255 G156 B255). Restore = customLookAt false, the game's own setFace() (normal
-- face because isSpooky is false), lifeLight back.
local CHIME = "/Game/audio/effects/gclock_chime.gclock_chime"
local KERF_CLASSES = { "kerfurOmega_C", "kerfurOmega_0_C", "kerfurOmega_1_C", "kerfurOmega_2_C" }
local KERF_FACE = { [0] = "/Game/meshes/kerfus/Inst_kerfusFace_.Inst_kerfusFace_", [1] = "/Game/meshes/kerfus/Inst_kerfusFace_red.Inst_kerfusFace_red",
    [2] = "/Game/meshes/kerfus/Inst_kerfusFace_stare.Inst_kerfusFace_stare" }
local NS = { gen = 0, run = nil }   -- 89 / 91
local FT = { gen = 0, run = nil }   -- 90 / 92

local function ns_end(why, calm)
    local r = NS.run
    if not r then return end
    NS.run = nil
    local g = NS.gen
    if calm then
        H.play_2d(CHIME, 0.4)
        local n = 0
        if H.lights_busy() then H.lights_restore("night shift over"); n = n + 1 end
        if H.power_busy() then H.power_restore("night shift over"); n = n + 1 end
        local wait = r.small and rnd(10, 20) or rnd(20, 40)
        H.after(wait, guard(r.id .. " breath", function()
            if NS.gen ~= g or NS.run then return end
            H.breath(false)
            log(string.format("%s: %.0f s after the shift, a breath behind them", r.id, wait))
        end))
        log(string.format("%s: %s (6 AM chime, %d dark thing(s) ended)", r.id, why, n))
    else
        NS.gen = NS.gen + 1
        log(string.format("%s: %s (no chime, discount gone)", r.id, why))
    end
end
local function night_shift(id, fixed)
    if NS.run then return false, "not usable now: a night shift is already running" end
    if not H.asset(CHIME) then return false, "sound asset not found: " .. CHIME end
    local small = id == "night_hour"
    local dur = small and (fixed and 30 or 90) or (fixed and 60 or S.fn_ns_min * 60)
    NS.gen = NS.gen + 1
    local g = NS.gen
    NS.run = { id = id, small = small, till = os.clock() + dur, till_unix = os.time() + math.floor(dur) }
    H.play_2d(CHIME, 0.4)
    H.after(dur, guard(id .. " end", function() if NS.gen == g then ns_end(string.format("%.0f s shift over", dur), true) end end,
        function() if NS.gen == g then ns_end("error", false) end end))
    return true, string.format("%s: %.0f s, every scare costs %d less (at least 1)", M.LABEL[id], dur, S.fn_ns_off)
end
function M.ns_on() return NS.run ~= nil end
-- main.lua run_effect: the price to charge now (base when no shift runs or the scare is excluded)
local NS_SKIP = { night_shift = true, night_hour = true }
function M.price(name, base, source)
    local r = NS.run
    if not r or os.clock() >= r.till or type(base) ~= "number" or base <= 1 or source == "test" then return base end
    if NS_SKIP[name] or (H.pool_only and H.pool_only(name)) then return base end
    for _, p in ipairs({ "^tease_", "^payoff_", "^spook_", "^noise_" }) do if tostring(name):find(p) then return base end end
    return math.max(1, base - S.fn_ns_off)
end

local function kerf_restore(r)
    local k = r.k
    if not H.valid(k) then return end
    pcall(function() k.anim.customLookAt = false end)
    if r.face then pcall(function() k:setFace() end) end
    if r.light then pcall(function() k.lifeLight:SetLightColor(r.light.c, true); k.lifeLight:SetIntensity(r.light.i) end) end
end
local function friend_end(why, forget)
    local r = FT.run
    if not r then return end
    FT.gen = FT.gen + 1
    FT.run = nil
    if not forget then
        kerf_restore(r)
        if r.lights and H.lights_busy() == r.lights then H.lights_restore(r.id .. " " .. why) end
    end
    log(string.format("%s: %s", r.id, why))
end
local function friend_turns(id, fixed)
    if FT.run then return false, "not usable now: the Kerfur is already staring" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    local small = id == "friend_glance"
    local seen, k, kd = {}, nil, nil
    for _, e in ipairs(near_list(KERF_CLASSES, cam, 0, 1500)) do
        local adr = e.a:GetAddress()
        if not seen[adr] then
            seen[adr] = true
            local ok, bad = pcall(function() return e.a.kill == true or e.a.remoteControl == true or e.a.isSpooky == true end)
            local blk, hit = H.trace(cam, { X = e.l.X, Y = e.l.Y, Z = e.l.Z + 40 })
            local clear = not blk or (hit ~= nil and H.dist(hit, e.l) < 120)
            if ok and not bad and clear and not H.prop_held(e.a) and (not k or e.d < kd) then k, kd = e.a, e.d end
        end
    end
    if not k then return false, "not usable now: no Kerfur near (within 15 m, in sight, idle)" end
    local face = KERF_FACE[math.floor(S.fn_kerf_face)] or KERF_FACE[0]
    if not small and not H.asset(face) then return false, "face asset not found: " .. face end
    FT.gen = FT.gen + 1
    local g = FT.gen
    FT.run = { id = id, k = k, t0 = os.clock() }
    local r = FT.run
    local dur = small and 4 or rnd(S.fn_kerf_min, S.fn_kerf_max)
    local how = "lights left as they are"
    if not small and not H.lights_busy() then
        local groups = H.lit_groups(15)
        if #groups > 0 then r.lights = groups; H.lights_take(groups); pcall(H.lamps_set, groups, false); how = string.format("%d light group(s) off", #groups)
        else how = "already dark" end
    end
    pcall(function()
        local l = k.lifeLight
        r.light = { c = l.LightColor, i = l.Intensity }
        l:SetLightColor({ R = 1, G = 0, B = 0, A = 1 }, true)
        l:SetIntensity(small and 60 or 150)
    end)
    if not small then
        local okf = pcall(function() k.Mesh:SetMaterial(k.faceMaterialIndex, H.asset(face)); k.anim.isFace = true end)
        r.face = true
        if not okf then log(id .. ": face could not be changed") end
    end
    local step_at = dur * 0.6
    local stepped = small
    local function tick()
        if FT.gen ~= g then return end
        if not H.valid(k) then r.k = nil; friend_end("the Kerfur is gone"); return end
        local c = H.camera()
        if not c then friend_end("no camera"); return end
        pcall(function() k.anim.lookAt = { X = c.X, Y = c.Y, Z = c.Z }; k.anim.customLookAt = true end)
        local t = os.clock() - r.t0
        if not stepped and t >= step_at then stepped = true; H.play_at(STEP, H.loc(k), 0.9, false); log(id .. ": one step from the Kerfur (it did not move)") end
        if t >= dur then friend_end(string.format("%.0f s over, %s, Kerfur back to normal", dur, r.lights and "lights back" or "lights untouched")); return end
        if r.lights and H.lights_busy() ~= r.lights then r.lights = nil; friend_end("lights came back: Kerfur back to normal at once"); return end
        H.after(0.2, guard(id .. " tick", tick, friend_end))
    end
    tick()
    return true, string.format("%s: a Kerfur %.0f m away turns its head to them for %.0f s (%s%s)", M.LABEL[id], kd / 100, dur, how,
        small and "" or ", face changed, red light")
end

-------------------------------------------------------------------------------- 93-96 noise meter, shut yourself in
-- Game facts (dumps CL-18319896): mainPlayer_C GetVelocity (walk defSpeed 400, run ~800), bIsCrouched,
-- CharacterMovement:IsFalling (a jump/fall ends = a landing); doors (door_C.isOpened) and light switches
-- (trigger_lightRoot_C.isActive) through the echo's sensor; a held item (grabbing_actor) let go: its GetVelocity tells a
-- throw from a drop. Noise meter NEVER attacks by itself (user rule): haunters watch it (status noise=) and press
-- noise_tap / noise_unleash / noise_end. Shut in: knocks (metalDoorKnock_Cue) at a plain door 15-25 m away, a hunter
-- point walks toward them (caught.lua's walk: eye 160 cm, a wall stops it, steps from where it is); hidden = a closed
-- door_C within 1.1 m of the line hunter-eye -> camera (door_between) once, and not seen since. Rattle = jammed + doorOpen(false) wiggle (never
-- jam()), the door goes on main's jammed_doors so big_end always unjams it (door_C.jammed is saved by the game).
local NZ = { gen = 0, run = nil }   -- 93 / 95
local SI = { gen = 0 }              -- 94 / 96 (main's big scare "shut_in" holds the run)
local NOISE_GAIN = { run = 4, land = 8, door = 7, switch = 4, drop = 4, throw = 12 }
local TAP = { KNOCK, INS .. "insanitySfx_metalClings_Cue.insanitySfx_metalClings_Cue" }

local function noise_end(why)
    local r = NZ.run
    if not r then return end
    NZ.gen = NZ.gen + 1
    NZ.run = nil
    if r.lights and H.lights_busy() == r.lights then H.lights_restore(r.id .. " " .. why) end
    log(string.format("%s: %s (meter %.0f %%, %d tap(s) used)", r.id, why, r.pct, r.taps))
end
local function noise(id, args, fixed)
    if args and args[1] == "set80" then
        if not NZ.run then return false, "no noise session is running" end
        NZ.run.pct = 80
        return true, "noise meter set to 80 % (test)"
    end
    if NZ.run then return false, "not usable now: a noise session is already running" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local small = id == "noise_short"
    local dur = fixed and 90 or (small and 120 or S.fn_noise_min * 60)
    NZ.gen = NZ.gen + 1
    local g = NZ.gen
    NZ.run = { id = id, small = small, pct = 0, taps = 0, max_taps = small and 3 or 6, last_tap = -1e9, quiet = 0,
        t0 = os.clock(), till = os.clock() + dur, till_unix = os.time() + math.floor(dur), st = {}, events = 0 }
    local r = NZ.run
    sense_near(r.st, cam)
    local falling, held = false, nil
    local function add(kind, at)
        local n = NOISE_GAIN[kind] or 0
        r.pct = math.min(100, r.pct + n)
        r.quiet = 0
        r.last_at = at
        r.events = r.events + 1
    end
    local function tick()
        if NZ.gen ~= g then return end
        local c = H.camera()
        if not c then noise_end("no camera"); return end
        if os.clock() >= r.till then noise_end(string.format("faded at %.0f %%", r.pct)); return end
        local p = H.player()
        local loud = false
        local v, crouch, fall = 0, false, false
        pcall(function() local x = p:GetVelocity(); v = math.sqrt(x.X * x.X + x.Y * x.Y) end)
        pcall(function() crouch = p.bIsCrouched == true end)
        pcall(function() fall = p.CharacterMovement:IsFalling() == true end)
        if v > (S.react_run_speed or 550) and not crouch then r.pct = math.min(100, r.pct + NOISE_GAIN.run * 0.25); r.quiet = 0; r.last_at = c; loud = true end
        if falling and not fall then add("land", c); loud = true end
        falling = fall
        for _, e in ipairs(sense(r.st, c)) do
            if e.kind == "door opened" or e.kind == "door closed" then add("door", c); loud = true
            elseif e.kind == "light on" or e.kind == "light off" then add("switch", c); loud = true end
        end
        local h = held_item()
        if held and not h then
            local sp = 0
            pcall(function() local x = held:GetVelocity(); sp = math.sqrt(x.X * x.X + x.Y * x.Y + x.Z * x.Z) end)
            add(sp > 300 and "throw" or "drop", c); loud = true
        end
        held = h
        if not loud then
            r.quiet = r.quiet + 0.25
            if r.quiet >= 3 then r.pct = math.max(0, r.pct - 2 * 0.25) end
        end
        H.after(0.25, guard(id .. " tick", tick, noise_end))
    end
    H.after(0.25, guard(id .. " tick", tick, noise_end))
    return true, string.format("%s: %.0f s; the meter fills when they run, jump, drop or throw things, use doors and switches. It never strikes by itself: tap (1), UNLEASH from %d %% (2), end (0)",
        M.LABEL[id], dur, S.fn_noise_pct)
end
local function noise_tap()
    local r = NZ.run
    if not r then return false, "no noise session is running" end
    if r.taps >= r.max_taps then return false, string.format("no taps left (%d per session)", r.max_taps) end
    if os.clock() - r.last_tap < 8 then return false, string.format("taps are 8 s apart (%.0f s left)", 8 - (os.clock() - r.last_tap)) end
    local c, y = H.camera()
    if not c then return false, "no camera" end
    local dir = y + 180
    local toward = "behind them"
    if r.last_at then
        local dx, dy = r.last_at.X - c.X, r.last_at.Y - c.Y
        if dx * dx + dy * dy > 100 * 100 then dir = math.deg(math.atan(dy, dx)); toward = "toward their last noise" end
    end
    local n = math.random(2, 3)
    local d0 = rnd(6, 10) * 100
    local snd = TAP[math.random(#TAP)]
    for i = 1, n do
        local d = math.max(200, d0 - (i - 1) * 200)
        H.after((i - 1) * rnd(0.6, 0.9), guard(r.id .. " tap", function()
            local cc = H.camera()
            if cc and NZ.run == r then H.play_at(snd, H.around(cc, dir, d, rnd(-20, 40)), 1.1, false) end
        end))
    end
    r.taps = r.taps + 1
    r.last_tap = os.clock()
    r.pct = math.min(100, r.pct + 5)
    log(string.format("%s: tap %d: %d taps %s, %.0f m and closer (meter %.0f %%)", r.id, r.taps, n, toward, d0 / 100, r.pct))
    return true, string.format("%d taps %s (%d tap(s) left), meter %.0f %%", n, toward, r.max_taps - r.taps, r.pct)
end
-- 50-74 %: 3 hard bangs at the nearest closed door (else behind a wall), lights within 12 m flicker 2 s, steps run off
local function noise_mid(r, c, y)
    local how
    local best, bd
    for _, e in ipairs(near_list({ "door_C" }, c, 150, 2500)) do
        local okd, opened = pcall(function() return e.a.isOpened end)
        if okd and opened == false and (not best or e.d < bd) then best, bd = e, e.d end
    end
    local at
    if best then at = best.l; how = string.format("3 bangs at a door %.0f m away", bd / 100)
    else at = H.around(c, y + 180, 600, 0); how = "3 bangs behind them" end
    for i = 0, 2 do H.after(i * 0.45, guard(r.id .. " bang", function() H.play_at(BANG, at, 1.6, true) end)) end
    if not H.lights_busy() then
        local groups = H.lit_groups(12)
        if #groups > 0 then
            r.lights = groups; H.lights_take(groups)
            for i = 0, 7 do H.after(1.4 + i * 0.25, guard(r.id .. " flicker", function()
                if H.lights_busy() == groups then pcall(H.lamps_set, groups, i % 2 == 1) end end)) end
            H.after(3.6, guard(r.id .. " lights", function() if H.lights_busy() == groups then H.lights_restore(r.id .. " flicker over") end end))
            how = how .. string.format(", %d light group(s) flicker", #groups)
        end
    end
    local away = math.random(0, 359)
    for i = 1, 6 do H.after(2 + i * 0.3, guard(r.id .. " steps", function()
        local cc = H.camera(); if cc then H.play_at(STEP_FAST, H.around(cc, away, 300 + i * 150, -150), 1.0 - i * 0.1, false) end end)) end
    return how .. ", steps run off"
end
local function noise_unleash()
    local r = NZ.run
    if not r then return false, "no noise session is running" end
    if r.pct < S.fn_noise_pct then return false, string.format("the meter is only %.0f %% (unleash from %d %%)", r.pct, S.fn_noise_pct) end
    local c, y = H.camera()
    if not c then return false, "no camera" end
    local pct = r.pct
    local what
    if pct >= 75 and not r.small then
        local okh, mh = false, "the HUNT can't start now"
        if H.big_running() then mh = "a big scare is running"
        elseif EFF and EFF.hunt then okh, mh = EFF.hunt.run(nil, false) end
        if okh then
            H.mark_fx("hunt")
            what = "the HUNT: " .. tostring(mh)
        else
            what = noise_mid(r, c, y)
            H.after(2, guard(r.id .. " sting", function() H.sting() end))
            what = what .. string.format(", a sting (HUNT refused: %s)", tostring(mh))
        end
    else
        what = noise_mid(r, c, y)
    end
    -- the session ends; a flicker still running keeps its own lock until it gives the lights back
    local lights = r.lights
    r.lights = nil
    NZ.gen = NZ.gen + 1
    NZ.run = nil
    log(string.format("%s: UNLEASHED at %.0f %%: %s%s", r.id, pct, what, lights and " (its flicker gives the lights back by itself)" or ""))
    return true, string.format("UNLEASHED at %.0f %%: %s", pct, what)
end
local function noise_stop_cmd()
    if not NZ.run then return false, "no noise session is running" end
    noise_end("ended by a haunter")
    return true, "noise meter ended quietly"
end

local function shut_over(why)
    SI.gen = SI.gen + 1
    local r = SI.run
    SI.run = nil
    if H.big_running() == "shut_in" then H.big_end(why) end
    if r then log(string.format("%s: %s", r.id, why)) end
end
local function shut_in(id, fixed)
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    local small = id == "shut_short"
    -- where it knocks: a plain door 15-25 m away, else a bang behind a wall
    local start, how
    local doors = H.plain_doors(cam, 1500, 2500)
    if #doors > 0 then
        local e = doors[math.random(#doors)]
        start, how = H.loc(e[1]), string.format("3 knocks at a door %.0f m away", e[2] / 100)
    else
        for _ = 1, 12 do
            local at = H.around(cam, math.random(0, 359), rnd(15, 25) * 100, 0)
            local blk, hit = H.trace(cam, at)
            if blk and hit and H.dist(cam, hit) >= 200 then start = at; break end
        end
        if not start then return false, "not usable now: no door 15-25 m away and no wall to knock behind" end
        how = string.format("3 bangs behind a wall %.0f m away", H.dist(cam, start) / 100)
    end
    local ok, why = H.big_start("shut_in")
    if not ok then return false, "not usable now: " .. tostring(why) end
    SI.gen = SI.gen + 1
    local g = SI.gen
    SI.run = { id = id, small = small }
    local fz = floor_at(cam).Z
    local h = { at = { X = start.X, Y = start.Y, Z = fz }, hidden = 0, t = 0, door = nil }
    local T = small and (fixed and 15 or 18) or (fixed and 20 or rnd(S.fn_shut_min, S.fn_shut_max))
    local snd = #doors > 0 and KNOCK or BANG
    for i = 0, 2 do H.after(i * 0.5, guard(id .. " knock", function() if SI.gen == g then H.play_at(snd, start, 2.0, true) end end, shut_over)) end
    local EYE = 160
    local function caught_end(reason)
        local c, y = H.camera()
        local lights = "nothing lit"
        if not H.lights_busy() then
            local groups = H.lit_groups(12)
            if #groups > 0 then H.lights_take(groups); pcall(H.lamps_set, groups, false); lights = string.format("%d light group(s) out", #groups) end
        end
        if small then H.breath(false)
        elseif H.jump and c then H.jump(H.around(c, y + 180, 60, 10), 1.6)
        else H.sting() end
        log(string.format("%s: caught (%s): %s for 3 s, %s", id, reason, lights, small and "a breath" or "a sting behind the head"))
        if HAUNT_HURT then HAUNT_HURT(id, small and "shut_in_small" or "shut_in", h.at) end   -- 1.9.75 pain (off by default)
        H.after(3, guard(id .. " end", function() if SI.gen == g then shut_over("caught, lights back") end end, shut_over))
    end
    local step_t = 0
    local function tick()
        if SI.gen ~= g then return end
        if H.big_running() ~= "shut_in" then SI.run = nil; return end
        local c = H.camera()
        if not c then shut_over("no camera"); return end
        h.t = h.t + 0.5
        local dx, dy = c.X - h.at.X, c.Y - h.at.Y
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 150 then
            local s = math.min(d - 150, 140 * 0.5)
            local nx = { X = h.at.X + dx / d * s, Y = h.at.Y + dy / d * s, Z = fz }
            local from = { X = h.at.X, Y = h.at.Y, Z = fz + EYE }
            if not H.trace(from, { X = nx.X, Y = nx.Y, Z = fz + EYE }) then h.at = nx
            else   -- blocked: side-step 1-2 m
                local side = (math.random() < 0.5 and 90 or -90) + math.deg(math.atan(dy, dx))
                local sx = H.around({ X = h.at.X, Y = h.at.Y, Z = fz }, side, rnd(100, 200), 0)
                if not H.trace(from, { X = sx.X, Y = sx.Y, Z = fz + EYE }) then h.at = { X = sx.X, Y = sx.Y, Z = fz } end
            end
        end
        local eye = { X = h.at.X, Y = h.at.Y, Z = fz + EYE }
        d = math.sqrt((c.X - eye.X) ^ 2 + (c.Y - eye.Y) ^ 2)
        local door = door_between(eye, c)
        local seen = not door and not H.trace(eye, c)
        -- hidden = it can't see them and a closed door has stood between them (a side-step off the line keeps it)
        if door then h.door = door end
        if seen then h.hidden = 0 elseif h.door then h.hidden = h.hidden + 0.5 end
        step_t = step_t + 0.5
        if step_t >= 0.6 then step_t = 0; H.play_at(STEP, { X = h.at.X, Y = h.at.Y, Z = fz + 10 }, 0.6 + 0.5 * math.max(0, 1 - d / 2500), false) end
        if h.t >= 2 and seen and d <= 200 and not (HAUNT_PAUSE_GRACE and HAUNT_PAUSE_GRACE()) then caught_end(string.format("found them in the open, %.1f m", d / 100)); return end
        if h.t >= T then
            if h.hidden >= 4 and h.door and H.valid(h.door) then
                local dd = h.door
                local rattled = false
                pcall(function()
                    if not dd.isMoving and not dd.jammed and not dd.superClosed then
                        dd.jammed = true; H.jam_add(dd); dd:doorOpen(false); rattled = true
                    end
                end)
                H.after(2.2, guard(id .. " unjam", function() if H.valid(dd) then pcall(function() dd.jammed = false end) end end))
                local dl = H.loc(dd)
                for i = 1, 3 do H.after(2.4 + 0.6 * i, guard(id .. " away", function()
                    local cc = H.camera(); if cc then H.play_at(STEP, { X = dl.X + (dl.X - cc.X) * 0.25 * i, Y = dl.Y + (dl.Y - cc.Y) * 0.25 * i, Z = fz + 10 }, 0.5 - 0.1 * i, false) end end)) end
                log(string.format("%s: they hid behind a closed door (%.1f s): it %s, three steps walk away", id, h.hidden, rattled and "rattles the door once" or "stops at the door"))
                H.after(4.8, guard(id .. " end", function() if SI.gen == g then shut_over("they hid: it left") end end, shut_over))
            elseif HAUNT_PAUSE_GRACE and HAUNT_PAUSE_GRACE() then   -- 1.9.63: never caught in the pause menu
                log(id .. ": the pause menu was open when the search ended: it leaves (nobody is caught in the menu)")
                shut_over("pause menu open: it left")
            else
                caught_end("not hidden behind a closed door when the search ended")
            end
            return
        end
        H.after(0.5, guard(id .. " tick", tick, shut_over))
    end
    H.after(4, guard(id .. " tick", tick, shut_over))
    return true, string.format("%s: %s; 4 s later it searches %.0f s (hide behind a closed door)", M.LABEL[id], how, T)
end


-------------------------------------------------------------------------------- module API
-- PANIC, mod off (forget = nil) and a level change (forget = true). main calls it once per EFFECTS entry: idempotent.
-- Nothing of batch 1 lives in the world (one-shot sounds, emails): stopping = no more sounds / parts.
local function stop(why, forget)
    if CL.run then clatter_end("stopped (" .. tostring(why) .. ")") end
    if CO.run then cut_end("stopped (" .. tostring(why) .. "), parts still to come dropped") end
    if WV.run then
        if forget then WV.run.a = nil end   -- level change: the old level's actor is not touched
        wake_end("stopped (" .. tostring(why) .. ")")
    end
    if BS.run then
        if forget then BS.run.a = nil end
        screen_end("stopped (" .. tostring(why) .. ")")
    end
    if EC.run then echo_end("stopped (" .. tostring(why) .. ")") end
    if RN.run then run_end("stopped (" .. tostring(why) .. ")") end
    if DB.run then db_end("stopped (" .. tostring(why) .. ")", forget) end
    if DB.lb then local lb = DB.lb; DB.lb = nil; if not forget then db_lights_back(lb, "door_breath stopped (" .. tostring(why) .. ")") end end
    if HE.run then hello_end("stopped (" .. tostring(why) .. ")", forget) end
    if GD.run then guide_end("stopped (" .. tostring(why) .. ")", forget) end
    if CH.run then chimes_end("stopped (" .. tostring(why) .. ")", forget) end
    if SF.run then static_end("stopped (" .. tostring(why) .. ")", forget) end
    if VF.run then vent_end("stopped (" .. tostring(why) .. ")", forget) end
    if RB.run then ready_end("stopped (" .. tostring(why) .. ")", forget) end
    if TY.run then toy_end("stopped (" .. tostring(why) .. ")", forget) end
    if ST.run then show_end("stopped (" .. tostring(why) .. ")", forget) end
    if NS.run then ns_end("stopped (" .. tostring(why) .. ")", false) end
    if FT.run then friend_end("stopped (" .. tostring(why) .. ")", forget) end
    if NZ.run then
        if forget then NZ.run.lights = nil end
        noise_end("stopped (" .. tostring(why) .. ")")
    end
    if SI.run then
        if forget then SI.gen = SI.gen + 1; SI.run = nil   -- level change: main's big_end(why, true) drops the lists
        else shut_over("stopped (" .. tostring(why) .. ")") end
    end
    if forget then SL.asleep, SL.woke = false, -1e9 end
    CL.gen, CO.gen, WV.gen, BS.gen, EC.gen, RN.gen = CL.gen + 1, CO.gen + 1, WV.gen + 1, BS.gen + 1, EC.gen + 1, RN.gen + 1
    DB.gen, HE.gen, GD.gen, CH.gen = DB.gen + 1, HE.gen + 1, GD.gen + 1, CH.gen + 1
    SF.gen, VF.gen, RB.gen, TY.gen, ST.gen = SF.gen + 1, VF.gen + 1, RB.gen + 1, TY.gen + 1, ST.gen + 1
    NS.gen, FT.gen, NZ.gen, SI.gen = NS.gen + 1, FT.gen + 1, NZ.gen + 1, SI.gen + 1
end
M.stop = stop

-- an armed screen scare is waiting, not running: it does not hold the stress test
function M.busy() return CL.run ~= nil or CO.run ~= nil or WV.run ~= nil or (BS.run ~= nil and BS.run.a ~= nil) or EC.run ~= nil or RN.run ~= nil or DB.run ~= nil or DB.lb ~= nil or HE.run ~= nil or (GD.run ~= nil and GD.run.arrived == true) or CH.run ~= nil or SF.run ~= nil or VF.run ~= nil or RB.run ~= nil or TY.run ~= nil or ST.run ~= nil or FT.run ~= nil or NZ.run ~= nil or SI.run ~= nil end
-- main.lua's 0.5 s loop, before it releases held scares: notice the wake the same tick
function M.tick()
    local g, asleep = H.gamemode(), false
    if g then pcall(function() asleep = g.isSleep == true or g.dreaming == true end) end
    if SL.asleep and not asleep then SL.woke = os.clock(); log("fnaf: the player woke up") end
    SL.asleep = asleep
end
-- haunt_status.txt: screen=1 while at a screen (friends time 64/66), armed_fnaf=<id> <s left>
function M.status(f)
    if at_screen() then f:write("screen=1\n") end
    if BS.run then f:write(string.format("armed_fnaf=%s %d\n", BS.run.id, math.max(0, math.floor(BS.run.till - os.clock())))) end
    if GD.run and not GD.run.arrived then f:write(string.format("armed_fnaf=%s:%s %d\n", GD.run.id, GD.run.sc.id,
        math.max(0, math.floor((GD.run.sent or os.clock()) + (S.fn_guide_wait * 60) - os.clock())))) end
    if NS.run then f:write(string.format("nightshift=%d|%d\n", NS.run.till_unix, math.floor(S.fn_ns_off))) end
    -- 93/95: noise=<end unix>|<meter %>|<taps left>|<unleash from %> (HauntBot /haunt-status + its buttons)
    if NZ.run then f:write(string.format("noise=%d|%d|%d|%d\n", NZ.run.till_unix, math.floor(NZ.run.pct), NZ.run.max_taps - NZ.run.taps, math.floor(S.fn_noise_pct))) end
end
M.RUNS = function() return { clatter = CL.run, cut_off = CO.run, wake = WV.run, screen = BS.run, sleep = SL, echo = EC.run, runner = RN.run, door = DB.run, door_lb = DB.lb, hello = HE.run, guide = GD.run, chimes = CH.run, static = SF.run, vent = VF.run, ready = RB.run, toy = TY.run, show = ST.run, night = NS.run, friend = FT.run, noise = NZ.run, shut = SI.run } end   -- offline tests

M.EFFECTS = {
    clatter = { cost = 2, cd = 600,  stop = stop, run = function(_, fixed) return clatter(fixed) end },
    cut_off = { cost = 3, cd = 1200, stop = stop, run = function(_, fixed) return cut_off(fixed) end },
    wake_visitor  = { cost = 6, cd = 1200, stop = stop, run = function(_, fixed) return wake("wake_visitor", fixed) end },
    back_screen   = { cost = 7, cd = 900,  stop = stop, run = function(_, fixed) return screen_arm("back_screen", fixed) end },
    wake_steps    = { cost = 3, cd = 600,  stop = stop, run = function(_, fixed) return wake("wake_steps", fixed) end },
    screen_breath = { cost = 3, cd = 600,  stop = stop, run = function(_, fixed) return screen_arm("screen_breath", fixed) end },
    echo          = { cost = 8, cd = 900,  stop = stop, run = function(_, fixed) return echo("echo", fixed) end },
    runner        = { cost = 9, cd = 900,  stop = stop, run = function(_, fixed) return runner("runner", fixed) end },
    echo_once     = { cost = 4, cd = 600,  stop = stop, run = function(_, fixed) return echo("echo_once", fixed) end },
    runner_past   = { cost = 5, cd = 600,  stop = stop, run = function(_, fixed) return runner("runner_past", fixed) end },
    door_breath   = { cost = 6, cd = 900,  stop = stop, run = function(_, fixed) return door_breath("door_breath", fixed) end },
    hello         = { cost = 5, cd = 900,  stop = stop, run = function(_, fixed) return hello("hello", fixed) end },
    door_breath_short = { cost = 4, cd = 600, stop = stop, run = function(_, fixed) return door_breath("door_breath_short", fixed) end },
    hello_once    = { cost = 3, cd = 600,  stop = stop, run = function(_, fixed) return hello("hello_once", fixed) end },
    lying_guide   = { cost = 8, cd = 1200, stop = stop, run = function(args, fixed) return guide("lying_guide", args, fixed) end },
    chimes        = { cost = 7, cd = 1200, stop = stop, run = function(_, fixed) return chimes("chimes", fixed) end },
    guide_small   = { cost = 5, cd = 900,  stop = stop, run = function(args, fixed) return guide("guide_small", args, fixed) end },
    chimes_short  = { cost = 4, cd = 600,  stop = stop, run = function(_, fixed) return chimes("chimes_short", fixed) end },
    static_follow = { cost = 6, cd = 900,  stop = stop, run = function(_, fixed) return static_follow("static_follow", fixed) end },
    static_short  = { cost = 4, cd = 600,  stop = stop, run = function(_, fixed) return static_follow("static_short", fixed) end },
    vent_fail     = { cost = 7, cd = 1200, stop = stop, run = function(_, fixed) return vent_fail("vent_fail", fixed) end },
    ready_beep    = { cost = 9, cd = 1800, stop = stop, run = function(_, fixed) return ready_beep("ready_beep", fixed) end },
    vent_short    = { cost = 4, cd = 600,  stop = stop, run = function(_, fixed) return vent_fail("vent_short", fixed) end },
    ready_short   = { cost = 5, cd = 900,  stop = stop, run = function(_, fixed) return ready_beep("ready_short", fixed) end },
    toy           = { cost = 7, cd = 1200, stop = stop, run = function(_, fixed) return toy("toy", fixed) end },
    showtime      = { cost = 10, cd = 1800, stop = stop, run = function(_, fixed) return showtime("showtime", fixed) end },
    toy_small     = { cost = 4, cd = 600,  stop = stop, run = function(_, fixed) return toy("toy_small", fixed) end },
    showtime_short = { cost = 6, cd = 900, stop = stop, run = function(_, fixed) return showtime("showtime_short", fixed) end },
    night_shift   = { cost = 14, cd = 0,   stop = stop, run = function(_, fixed) return night_shift("night_shift", fixed) end },
    friend_turns  = { cost = 5, cd = 1800, stop = stop, run = function(_, fixed) return friend_turns("friend_turns", fixed) end },
    night_hour    = { cost = 11, cd = 0,   stop = stop, run = function(_, fixed) return night_shift("night_hour", fixed) end },
    friend_glance = { cost = 2, cd = 600,  stop = stop, run = function(_, fixed) return friend_turns("friend_glance", fixed) end },
    noise         = { cost = 6, cd = 1800, stop = stop, run = function(args, fixed) return noise("noise", args, fixed) end },
    shut_in       = { cost = 9, cd = 1800, stop = stop, run = function(_, fixed) return shut_in("shut_in", fixed) end },
    noise_short   = { cost = 4, cd = 900,  stop = stop, run = function(args, fixed) return noise("noise_short", args, fixed) end },
    shut_short    = { cost = 5, cd = 900,  stop = stop, run = function(_, fixed) return shut_in("shut_short", fixed) end },
    -- 93/95 haunter controls (not scares: not in M.ORDER, no number, never random; HauntBot buttons on the noise reply)
    noise_tap     = { cost = 1, cd = 0,    stop = stop, run = function() return noise_tap() end },
    noise_unleash = { cost = 2, cd = 0,    stop = stop, run = function() return noise_unleash() end },
    noise_end     = { cost = 0, cd = 0,    stop = stop, run = function() return noise_stop_cmd() end },
}

-- H: S, log, after, valid, asset, camera, dist, loc, trace, play_at, blocked, email, bang, flicker, around, player,
-- gamemode, sanity, find_spot, spawn_facing, figure_setup, breath, jump (main.lua; jump may be nil without more.lua);
-- 1.9.45: play_2d, plain_doors, spawn (SND.spawn), snd_cut (SND.cut), lit_groups, lamps_set, lights_busy / _take /
-- _restore, flash_busy / _take / _restore (main's lights and flashlight locks); 1.9.46: knock, doorside, cupboards
-- (fx_cupboards), cup_near (cupboards_near), cup_act, water_rows (main's WATER table).
function M.init(helpers, effects)
    H = helpers
    S = H.S
    for _, k in ipairs({ "log", "after", "valid", "asset", "camera", "dist", "loc", "trace", "play_at", "blocked", "email", "bang", "flicker",
        "around", "player", "gamemode", "sanity", "find_spot", "spawn_facing", "figure_setup", "breath",
        "play_2d", "plain_doors", "spawn", "snd_cut", "lit_groups", "lamps_set", "lights_busy", "lights_take", "lights_restore",
        "flash_busy", "flash_take", "flash_restore", "knock", "doorside", "cupboards", "cup_near", "cup_act", "sting", "play_pitch",
        "spawn_item", "prop_held", "eyer_at", "big_running", "power_busy", "power_cut", "power_mine", "power_restore", "pool_only",
        "mark_fx", "big_start", "big_end", "jam_add" }) do
        assert(type(H[k]) == "function", "fnaf.lua: helper '" .. k .. "' missing")
    end
    assert(type(H.water_rows) == "table", "fnaf.lua: helper 'water_rows' missing")
    for _, d in ipairs(M.DEFS) do if S[d.key] == nil then S[d.key] = d.def end end
    for id, e in pairs(M.EFFECTS) do effects[id] = e end
    EFF = effects
    log(string.format("fnaf: %d scares ready (%s), numbers 61-%d", #M.ORDER, table.concat(M.ORDER, ", "), 60 + #M.ORDER))
end

return M
