-- batch 4: 71 door_breath, 72 hello, 73 door_breath_short, 74 hello_once
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra)
    if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local F = HAUNT_FNAF
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local function hd(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2) end
local function snds(t0, sub) local l = {} for _, s in ipairs(W.sounds) do if s.t > t0 and (not sub or s.cue:find(sub)) then l[#l + 1] = s end end return l end
local function s2d(t0, sub) local n = 0 for _, s in ipairs(W.sounds2d) do if s.t > t0 and s.cue:find(sub) then n = n + 1 end end return n end
local function arr(t) local a = obj({}); for i, v in ipairs(t) do rawset(a, i, v) end; a.GetArrayNum = function() return #t end; return a end
local function actor(x, y, t) t = t or {}; t.at = V(x, y, 0); t.K2_GetActorLocation = function(s) return s.at end; return obj(t) end
-- a plain door: forward = X axis (the doorway normal), right = Y
local function door(x, y, open)
    local d = actor(x, y, { isOpened = open, active = true, isMoving = false, jammed = false, superClosed = false, passlocks = arr({}) })
    d.GetActorForwardVector = function() return V(1, 0, 0) end
    d.GetActorRightVector = function() return V(0, 1, 0) end
    return d
end
-- lamps
local LAMPS = {}
local function lamp() local l = obj({ on = true }); l.setActive = function(s, v) s.on = v end; LAMPS[#LAMPS + 1] = l; return l end
local function root(x, y)
    local r = actor(x, y, { isActive = true, hasPower = true })
    r.lights = arr({ lamp(), lamp() }); r.ambs = arr({ lamp() })
    r.updLig = function(s) for i = 1, s.lights:GetArrayNum() do s.lights[i].on = s.isActive end; for i = 1, s.ambs:GetArrayNum() do s.ambs[i].on = s.isActive end end
    return r
end
local function lamps_on() local n = 0 for _, l in ipairs(LAMPS) do if l.on then n = n + 1 end end return n end
-- flashlight
local LR = obj({ vis = true })
LR.SetVisibility = function(s, v) s.vis = v end
LR.IsVisible = function(s) return s.vis end
W.player.light_R = LR; W.player.flashlight = true

local DOORS, ROOTS = {}, {}
W.classes.door_C, W.classes.trigger_lightRoot_C = DOORS, ROOTS
local D1 = door(400, 0, false); DOORS[1] = D1          -- 4 m ahead, camera on its -X side: far side = +X
local D2 = door(9000, 9000, false); DOORS[2] = D2       -- far away
local R1 = root(100, 100); ROOTS[1] = R1
ROOTS[2] = root(-9000, 0)

local function reset()
    W.cam = V(0, 0, 170); W.yaw = 0; W.paused = false
    D1.isOpened = false; D1._dead = nil; D1.at = V(400, 0, 0)
    R1.isActive = true; R1:updLig()
    LR.vis = true; W.player.flashlight = true
    W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end return false end
end
local function idle(name) check(name .. ": not busy", not F.busy()) end
local function start(id) W.inbox("test " .. id); W.step(3.6) end
local function comps_playing(sub) local n = 0 for _, c in ipairs(W.comps) do if c.playing and not c._dead and c.cue:find(sub) then n = n + 1 end end return n end

W.settings({ enabled = 1, budget_max = 40, big_gap = 0 }); W.step(2.5)

---------------------------------------------------------------- 71 door_breath
-- D1 they open it: loop stops, lights out 3 s, sting at the door, lights back
reset(); local lp, t0 = logpos(), W.sim
start("fn_door_breath")
check("D1 started", since(lp):find("breathing behind the door: breathing loop behind a closed door 4%.%d m away, up to 20 s"), since(lp))
check("D1 loop playing", comps_playing("antibreather_loop") == 1)
local lc = nil
for _, c in ipairs(W.comps) do if c.cue:find("antibreather_loop") then lc = c end end
if lc then check("D1 loop on the far side", lc.at.X == 460 and lc.at.Y == 0 and lc.at.Z == 150, lc.at.X .. " " .. lc.at.Z) end
W.step(2); D1.isOpened = true; W.step(0.3)
check("D1 loop stopped at once", comps_playing("antibreather_loop") == 0)
check("D1 lights out", lamps_on() < #LAMPS, lamps_on())
check("D1 logged", since(lp):find("door_breath: door opened, 1 light group%(s%) off 3 s, sting"), since(lp))
local st = snds(t0); local last = st[#st]
check("D1 sting at the door", last and hd(last.at, V(460, 0, 0)) < 1, last and last.cue)
check("D1 busy while dark", F.busy())
W.step(3.2)
check("D1 lights back", lamps_on() == #LAMPS, lamps_on()); idle("D1")

-- D2 kept shut 10 s with them near: loop stops, 3 steps walk away
reset(); lp, t0 = logpos(), W.sim
start("fn_door_breath"); W.step(10.5)
check("D2 walked away", since(lp):find("door_breath: door kept shut 10 s: steps walked away"), since(lp))
W.step(1); check("D2 loop stopped", comps_playing("antibreather_loop") == 0)
W.step(2)
local fs = snds(t0, "insanityFootstepsMedium")
check("D2 3 steps", #fs == 3, #fs)
if #fs == 3 then check("D2 steps recede", fs[1].at.X > 460 and fs[3].at.X > fs[1].at.X, fs[1].at.X .. " " .. fs[3].at.X) end
idle("D2")

-- D3 they walk off > 12 m: silent fade
reset(); lp = logpos()
start("fn_door_breath"); W.cam = V(-900, 0, 170); W.step(1)
check("D3 faded", since(lp):find("they walked off, faded") and comps_playing("antibreather_loop") == 0, since(lp)); idle("D3")

-- D4 no lit room: the flashlight goes 2 s instead
reset(); R1.isActive = false; R1:updLig(); lp = logpos()
start("fn_door_breath"); D1.isOpened = true; W.step(0.3)
check("D4 flashlight off", LR.vis == false and since(lp):find("flashlight off 2 s"), since(lp))
W.step(2.2)
check("D4 flashlight back", LR.vis == true, LR.vis); idle("D4")

-- D5 whisper fallback setting
reset(); W.settings({ fn_breath_snd = 1 }); W.step(0.6); lp, t0 = logpos(), W.sim
start("fn_door_breath")
check("D5 whispers", since(lp):find("whispers behind a closed door") and comps_playing("antibreather") == 0, since(lp))
W.step(6)
check("D5 2+ whispers", #snds(t0, "whispersGeneric") >= 2, #snds(t0, "whispersGeneric"))
W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1, fn_breath_snd = 0 }); W.step(2.5); idle("D5")

-- D6 PANIC while the lights are out: lights back, nothing left
reset(); lp = logpos()
start("fn_door_breath"); D1.isOpened = true; W.step(0.3)
check("D6 dark", lamps_on() < #LAMPS)
W.inbox("panic"); W.step(0.6)
check("D6 lights back after panic", lamps_on() == #LAMPS, lamps_on()); idle("D6")
W.settings({ enabled = 1 }); W.step(2.5)

-- D7 PANIC while breathing: loop cut
reset(); lp = logpos()
start("fn_door_breath"); W.inbox("panic"); W.step(0.6)
check("D7 stopped", since(lp):find("door_breath: stopped %(panic%)") and comps_playing("antibreather_loop") == 0, since(lp)); idle("D7")
W.settings({ enabled = 1 }); W.step(2.5)

-- D8 level change: state forgotten
reset(); lp = logpos()
start("fn_door_breath")
W.gm._dead = true; local g2 = obj({ dreaming = false }); g2.isSleep = false; W.gm = g2; W.step(0.6)
check("D8 forgot", since(lp):find("door_breath: stopped %(another level loaded%)"), since(lp)); idle("D8")

-- D9 no closed door: refused, not charged
reset(); D1.isOpened = true; lp = logpos()
W.inbox("fx door_breath from=discord:amy#1"); W.step(3.2)
check("D9 refused", since(lp):find("no closed door 1%.5%-6 m away"), since(lp))
check("D9 not charged", not since(lp):find("discord:amy#1: breathing"), since(lp))

-- D11 lights busy elsewhere when opened: flashlight instead, their lights untouched
reset(); lp = logpos()
start("fn_door_breath")
W.inbox("test flicker"); W.step(3.3)   -- main's flicker test takes the lights lock (if the row exists)
D1.isOpened = true; W.step(0.3)
check("D11 handled", since(lp):find("door_breath: door opened"), since(lp))
W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5)
check("D11 all lit after", lamps_on() == #LAMPS and LR.vis == true); idle("D11")

---------------------------------------------------------------- 73 door_breath_short
reset(); lp, t0 = logpos(), W.sim
start("fn_door_breath_short")
check("S1 started 8 s", since(lp):find("short breath behind a door: breathing loop .- up to 8 s"), since(lp))
W.step(8.5)
check("S1 time, 2 steps", since(lp):find("door_breath_short: time: steps walked away"), since(lp))
W.step(2.5); check("S1 2 steps", #snds(t0, "insanityFootstepsMedium") == 2); idle("S1")
reset(); lp, t0 = logpos(), W.sim
start("fn_door_breath_short"); D1.isOpened = true; W.step(0.3)
check("S2 opened: stops dead", since(lp):find("door_breath_short: door opened: the breathing stopped dead") and lamps_on() == #LAMPS and #snds(t0) == 0, since(lp)); idle("S2")

---------------------------------------------------------------- 72 hello
reset(); lp, t0 = logpos(), W.sim
start("fn_hello")
check("H1 started", since(lp):find("hello%?: a voice %d m away %(a dark spot%), then the flashlight dies 15 s"), since(lp))
W.step(1.4)
check("H1 whisper then laugh", #snds(t0, "whispersGeneric") == 1 and #snds(t0, "g_laugh") == 1)
local w, l = snds(t0, "whispersGeneric")[1], snds(t0, "g_laugh")[1]
if w and l then
    check("H1 same spot", w.at.X == l.at.X and w.at.Y == l.at.Y)
    check("H1 4-8 m", hd(W.cam, w.at) >= 399 and hd(W.cam, w.at) <= 801, hd(W.cam, w.at))
    check("H1 not within 6 m of the lit room", hd(w.at, R1.at) >= 600, hd(w.at, R1.at))
    check("H1 laugh 1.2 s later", math.abs(l.t - w.t - 1.2) < 0.15, l.t - w.t)
end
check("H1 flashlight dead", LR.vis == false and s2d(t0, "flashlight") == 1)
W.step(2); LR.vis = true; W.step(0.4)
check("H1 key does nothing", LR.vis == false)
W.step(13)
check("H1 back on after 15 s", LR.vis == true and since(lp):find("hello: time, flashlight back on"), since(lp))
check("H1 click at the end", s2d(t0, "flashlight") == 2); idle("H1")

-- H2 flashlight off before: stays off at the end, no clicks
reset(); W.player.flashlight = false; LR.vis = false; lp, t0 = logpos(), W.sim
start("fn_hello"); W.step(17)
check("H2 off stays off", LR.vis == false and since(lp):find("flashlight back off") and s2d(t0, "flashlight") == 0, since(lp)); idle("H2")

-- H3 PANIC while dark
reset(); lp = logpos()
start("fn_hello"); W.step(2); check("H3 dark", LR.vis == false)
W.inbox("panic"); W.step(0.6)
check("H3 back after panic", LR.vis == true, since(lp)); idle("H3")
W.settings({ enabled = 1 }); W.step(2.5)

-- H4 mod off while dark
reset(); lp = logpos()
start("fn_hello"); W.step(2); W.settings({ enabled = 0 }); W.step(2.5)
check("H4 back after mod off", LR.vis == true, since(lp)); idle("H4")
W.settings({ enabled = 1 }); W.step(2.5)

-- H5 the flashlight lock is taken (flicker scare): refused
reset(); lp = logpos()
start("fn_hello"); W.step(2)
W.inbox("test fn_hello"); W.step(3.6)
check("H5 second refused", since(lp):find("a voice is already there"), since(lp))
W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5)

-- H6 every spot is near a lit room: behind them
reset(); local saved = {}
for i = 1, 30 do local r = root((i % 6 - 3) * 300, (math.floor(i / 6) - 2) * 300); ROOTS[#ROOTS + 1] = r; saved[#saved + 1] = r end
lp, t0 = logpos(), W.sim
start("fn_hello_once"); W.step(1.4)
check("H6 behind them", since(lp):find("behind them, no dark spot"), since(lp))
w = snds(t0, "whispersGeneric")[1]
check("H6 5 m behind", w and math.abs(hd(W.cam, w.at) - 500) < 2 and w.at.X < -490, w and w.at.X)
for _, r in ipairs(saved) do r._dead = true end

---------------------------------------------------------------- 74 hello_once
reset(); lp, t0 = logpos(), W.sim
start("fn_hello_once"); W.step(1.5)
check("O1 laughed, light untouched", since(lp):find("hello_once: laughed") and LR.vis == true and #snds(t0, "g_laugh") == 1, since(lp)); idle("O1")

---------------------------------------------------------------- prices, menus, sound list
check("M1 prices", __EFFECTS.door_breath.cost == 6 and __EFFECTS.hello.cost == 5 and __EFFECTS.door_breath_short.cost == 4 and __EFFECTS.hello_once.cost == 3)
st = W.status()
check("M2 status prices", st:find("cost_door_breath=6\n") and st:find("cost_hello=5\n") and st:find("cost_door_breath_short=4\n") and st:find("cost_hello_once=3\n"))
local okb, eb = pcall(__FM.build); check("M3 build", okb, eb); pcall(__FM.fill_tests)
local function on(page, fx) for _, r in ipairs(__FM.pages[page].rows) do if r.test and r.test.fx == fx then return true end end end
check("M4 test pages", on("tc5", "door_breath") and on("tc4", "hello") and on("tc4", "door_breath_short") and on("tc3", "hello_once"))
local rows = {}
for _, r in ipairs(__FM.pages.sc_e.rows) do if r.def then rows[#rows + 1] = __FM.row_text(r) end end
check("M5 surprise hides 71-74", rows[14] == "Scare 74:  ON", table.concat(rows, " | "))
check("M6 bot names", __FM.BOT_NAME.door_breath and __FM.BOT_NAME.hello and __FM.BOT_NAME.door_breath_short and __FM.BOT_NAME.hello_once)
local left = 0
for _, e in ipairs(__SND.list) do if e[1].playing and not e[1]._dead and tostring(e[4]):find("antibreather") then left = left + 1 end end
check("M7 no tracked breath left", left == 0, left)
local errs = {}
for line in W.hlog():gmatch("[^\n]+") do
    if (line:find("door_breath") or line:find("hello") or line:find("fnaf")) and line:find("ERROR") then errs[#errs + 1] = line end end
check("G1 no ERROR", #errs == 0, table.concat(errs, "\n"))
check("G2 no UE4SS timers", W.ue_timers == 0)
P(string.format("RESULT4: %d passed, %d failed", passes, fails))
