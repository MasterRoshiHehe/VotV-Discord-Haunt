-- batch 6: lying guide scenarios 7-12, 79 static_follow, 80 static_short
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
local function arr(t) local a = obj({}); for i, v in ipairs(t) do rawset(a, i, v) end; a.GetArrayNum = function() return #t end; return a end
local function klass(n) return obj({ GetFName = function() return obj({ ToString = function() return n end }) end }) end
local function actor(cls, x, y, z, t) t = t or {}; t.at = V(x, y, z or 0); t.K2_GetActorLocation = function(s) return s.at end
    t.GetClass = function() return klass(cls) end; return obj(t) end
local function emails_since(t0) local l = {} for _, e in ipairs(W.emails) do if e.t > t0 then l[#l + 1] = e end end return l end
local ROOTS, SWITCHES, DOORS, WINS = {}, {}, {}, {}
W.classes.trigger_lightRoot_C, W.classes.lightswitch_C, W.classes.door_C, W.classes.baseWindow_C = ROOTS, SWITCHES, DOORS, WINS
local function room(x, y, lit, nl)
    local ls = {}
    for i = 1, nl or 1 do local l = actor("ceilingLamp_C", x + i * 50, y, 250, { on = lit }); l.setActive = function(s, v) s.on = v end; ls[#ls + 1] = l end
    local r = actor("trigger_lightRoot_C", x, y, 0, { isActive = lit, hasPower = true, active = true })
    r.lights = arr(ls); r.ambs = arr({}); r.ls = ls
    r.updLig = function(s) for i = 1, s.lights:GetArrayNum() do s.lights[i].on = s.isActive end end
    local sw = actor("lightswitch_C", x, y - 200, 120, { objects = arr({ r }) })
    sw.use = function(s) r.isActive = not r.isActive; r:updLig() end
    ROOTS[#ROOTS + 1] = r; SWITCHES[#SWITCHES + 1] = sw
    return r, sw
end
local function lit(r) local n = 0 for _, l in ipairs(r.ls) do if l.on then n = n + 1 end end return n end
-- rooms in a line along +X: 30 m, 22 m, 14 m, 6 m and the player's (0)
local R30 = room(3000, 0, false); local R22 = room(2200, 0, true); local R14 = room(1400, 0, false); local R06 = room(600, 0, false)
local R00 = room(100, 0, false)
local RK = room(-1000, 0, true, 3)   -- a lit room with 3 lamps (chimes)
local GEN = actor("generator_C", 0, -1500, 0, { IsBroken = false })
local SRV = actor("serverBox_C", 0, 1500, 0)
local CLOCK = actor("prop_gclock_C", -1200, 200, 0)
local WIN = actor("baseWindow_C", 1500, 1500, 120); WINS[1] = WIN
local function locker(x, y)
    local lk = actor("locker_C", x, y, 0, { closed = false, blockedBy = 0, head = false, opened = false, VolumeMultiplier = 1 })
    lk.triggerKey = obj({ ToString = function() return "None" end })
    lk.a = obj({ IsPlaying = function() return false end })
    lk.audio = obj({ VolumeMultiplier = 1, SetVolumeMultiplier = function(s, v) s.VolumeMultiplier = v end })
    lk.open = function(s, v) s.opened = v; s.opens = (s.opens or 0) + 1 end
    return lk
end
local L1, L2 = locker(-1500, -1500), locker(-1500, -1200)
W.gm.usesp_light = true; W.gm.usesp_calc = true; W.gm.usesp_downl = true; W.gm.usesp_coords = true; W.gm.usesp_play = true
W.gm.setPower = function(s, a, b, c, d, e) s.usesp_light = e; s.powercalls = (s.powercalls or 0) + 1 end
local HOUR = 12
W.gm.daynightCycle = obj({ timeZ = V(12, 0, 0) })
local function world(on)
    W.classes.generator_C = on.gen and { GEN } or nil
    W.classes.serverBox_C = on.srv and { SRV } or nil
    W.classes.prop_gclock_C = on.clock and { CLOCK } or nil
    W.classes.locker_C = on.lock and { L1, L2 } or nil
end
local function reset()
    W.cam = V(0, 0, 170); W.yaw = 0; W.paused = false
    for _, r in ipairs({ R30, R14, R06, R00 }) do r.isActive = false; r:updLig() end
    R22.isActive = true; R22:updLig(); RK.isActive = true; RK:updLig()
    L1.opened, L2.opened, L1.opens, L2.opens = false, false, 0, 0
    W.gm.usesp_light = true; GEN.IsBroken = false
    world({ gen = true, srv = true, clock = true, lock = true })
    W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end return false end
end
local function idle(name) check(name .. ": not busy", not F.busy() and not F.RUNS().guide and not F.RUNS().static) end
local function start(id) W.inbox("test " .. id); W.step(3.6) end
local function calm() W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5) end

W.settings({ enabled = 1, budget_max = 40, big_gap = 0 }); W.step(2.5)

-- 7 generator: power cut, then the stalker
reset(); local lp, t0 = logpos(), W.sim
start("fn_guide_7"); W.step(1.5)
check("G7 email", emails_since(t0)[1] and emails_since(t0)[1].topic == "generator" and emails_since(t0)[1].from == 7)
W.cam = V(0, -1200, 170); W.step(4); W.step(2.5)
check("G7 power cut + stalker", since(lp):find("power cut: base lights power cut") and since(lp):find("stalker: stalker"), since(lp))
check("G7 power off", W.gm.usesp_light == false)
idle("G7"); calm()
-- 7 refused when the generator is broken
reset(); GEN.IsBroken = true; lp = logpos()
start("fn_guide_7")
check("G7b broken refused", since(lp):find("scenario generator_check does not fit here"), since(lp))

-- 8 racks: a figure at the edge of view, a whisper after
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_8"); W.step(1.5); W.cam = V(0, 1100, 170); W.step(4); W.step(25)
check("G8 figure + whisper", since(lp):find("a figure %d+ m off at the edge of view %(20 s%), then a whisper") and #snds(t0, "whispersGeneric") >= 1, since(lp))
local gone = true; for _, a in ipairs(W.actors) do if not a._dead then gone = false end end
check("G8 figure gone", gone); idle("G8")

-- 9 clock: ticks elsewhere, then the chimes start free at the clock
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_9"); W.step(6)
local ticks = snds(t0, "gclock_tick")
check("G9 ticks away from the clock", #ticks == 6 and hd(ticks[1].at, CLOCK.at) >= 800, #ticks)
W.cam = V(-1100, 100, 170); W.step(4)
check("G9 chimes started free", since(lp):find("countdown chimes started free"), since(lp))
W.step(31); check("G9 chimes ran", #snds(t0, "gclock_bell") == 6 and lit(RK) == 3, #snds(t0, "gclock_bell")); idle("G9")

-- 10 lockers: both open and slam, a knock
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_10"); W.step(1.5); W.cam = V(-1500, -1300, 170); W.step(4); W.step(6)
check("G10 opened + slammed", L1.opens >= 2 and L2.opens >= 2 and since(lp):find("2 lockers opened and slammed, a knock"), L1.opens .. " " .. L2.opens)
check("G10 knock", #snds(t0, "metalDoorKnock") == 1); idle("G10")

-- 11 smoke test: fits since 1.9.48 (vent_fail exists); full run in t_fnaf7.lua
reset(); lp = logpos()
start("fn_guide_11")
check("G11 fits", not since(lp):find("does not fit") and F.RUNS().guide ~= nil, since(lp)); calm()

-- 12 windows: day = knock + breath; night = knock + watcher
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_12"); W.step(1.5); W.cam = V(1400, 1400, 170); W.step(4); W.step(2)
check("G12 day", since(lp):find("a knock on the glass; day: a breath behind") and #snds(t0, "metalDoorKnock") == 1, since(lp)); idle("G12")
reset(); W.gm.daynightCycle.timeZ = V(23, 0, 0); lp = logpos()
start("fn_guide_12"); W.step(1.5); W.cam = V(1400, 1400, 170); W.step(4); W.step(2)
check("G12 night", since(lp):find("a knock on the glass; night: watcher"), since(lp)); idle("G12n")
W.gm.daynightCycle.timeZ = V(12, 0, 0); calm()

---------------------------------------------------------------- 79 static_follow
reset(); lp, t0 = logpos(), W.sim
start("fn_static_follow")
check("S1 started", since(lp):find("static that follows: static starts in a lit room 22 m away, hops every 4 s"), since(lp))
W.step(4.5)
check("S1 hop to 6 m", since(lp):find("static_follow: hop 1 to a room 14 m from them"), since(lp))
W.step(12)
check("S1 reached + breath", since(lp):find("static_follow: reached them: loud 2 s, cut, a breath"), since(lp)); idle("S1")
-- the light kills it
reset(); lp = logpos()
start("fn_static_follow"); W.step(0.5); R22.isActive = false; W.step(0.3); R22.isActive = true; W.step(0.3)
check("S2 stopped by the light", since(lp):find("static_follow: stopped by the light"), since(lp)); idle("S2")
-- hop into a lit room: it blinks
reset(); R14.isActive = true; R14:updLig(); R06.isActive = true; R06:updLig(); W.cam = V(-800, 0, 170); lp = logpos()
start("fn_static_follow")   -- start = 14 m (R06 at 14 m from -800)
W.step(4.6)
check("S3 lit room blinked", since(lp):find("%(lit: blinked%)"), since(lp))
W.step(1); check("S3 lights back", lit(R14) == 1 and lit(R06) == 1)
calm(); idle("S3")
-- PANIC
reset(); lp = logpos()
start("fn_static_follow"); W.inbox("panic"); W.step(0.6)
check("S4 panic", since(lp):find("static_follow: stopped %(panic%)"), since(lp)); idle("S4")
W.settings({ enabled = 1 }); W.step(2.5)
-- 80 short: at most 2 hops, 25 s cap
reset(); W.cam = V(-3000, 0, 170); lp = logpos()
start("fn_static_short"); W.step(26)
check("S5 short", (since(lp):find("static_short: 25 s cap: faded after 25 s, %d hop") or since(lp):find("static_short: reached")) and not since(lp):find("static_short: hop 3"), since(lp)); idle("S5")
-- no room 15-30 m
reset(); W.cam = V(20000, 0, 170); lp = logpos()
start("fn_static_follow")
check("S6 refused", since(lp):find("no room 15%-30 m away"), since(lp))

---------------------------------------------------------------- prices, menus
check("M1 prices", __EFFECTS.static_follow.cost == 6 and __EFFECTS.static_short.cost == 4)
local okb, eb = pcall(__FM.build); check("M2 build", okb, eb); pcall(__FM.fill_tests)
local function on(page, fx) local n = 0 for _, r in ipairs(__FM.pages[page].rows) do if r.test and r.test.fx == fx then n = n + 1 end end return n end
check("M3 test pages", on("tc5", "lying_guide") == 13 and on("tc5", "static_follow") == 1 and on("tc4", "static_short") == 1, on("tc5", "lying_guide"))
local errs = {}
for line in W.hlog():gmatch("[^\n]+") do
    if (line:find("guide") or line:find("static") or line:find("fnaf")) and (line:find("ERROR") or line:find("check failed")) then errs[#errs + 1] = line end end
check("G1 no ERROR", #errs == 0, table.concat(errs, "\n"))
check("G2 no UE4SS timers", W.ue_timers == 0)
P(string.format("RESULT6: %d passed, %d failed", passes, fails))
