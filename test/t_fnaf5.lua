-- batch 5: 75 lying_guide, 76 chimes, 77 guide_small, 78 chimes_short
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
local function klass(n) return obj({ GetFName = function() return obj({ ToString = function() return n end }) end }) end
local function actor(cls, x, y, z, t) t = t or {}; t.at = V(x, y, z or 0); t.K2_GetActorLocation = function(s) return s.at end
    t.GetClass = function() return klass(cls) end; return obj(t) end
local function emails_since(t0) local l = {} for _, e in ipairs(W.emails) do if e.t > t0 then l[#l + 1] = e end end return l end
-- rooms: a light group with lamps + its wall switch (use() toggles it like runTrigger + updLig)
local ROOTS, SWITCHES, DOORS = {}, {}, {}
W.classes.trigger_lightRoot_C, W.classes.lightswitch_C, W.classes.door_C = ROOTS, SWITCHES, DOORS
local LAMPS = {}
local function room(x, y, lit, nl)
    local ls = {}
    for i = 1, nl or 1 do local l = actor("ceilingLamp_C", x + i * 50, y, 250, { on = lit }); l.setActive = function(s, v) s.on = v end; ls[#ls + 1] = l; LAMPS[#LAMPS + 1] = l end
    local r = actor("trigger_lightRoot_C", x, y, 0, { isActive = lit, hasPower = true, active = true })
    r.lights = arr(ls); r.ambs = arr({})
    r.updLig = function(s) for i = 1, s.lights:GetArrayNum() do s.lights[i].on = s.isActive end end
    local sw = actor("lightswitch_C", x, y - 200, 120, { objects = arr({ r }) })
    sw.use = function(s) r.isActive = not r.isActive; r:updLig(); s.uses = (s.uses or 0) + 1 end
    ROOTS[#ROOTS + 1] = r; SWITCHES[#SWITCHES + 1] = sw
    return r, sw, ls
end
local RK, SK = room(1000, 0, true, 3)      -- kitchen
local RB, SB = room(0, 1000, false, 1)     -- bedroom (dark)
local RT, ST = room(-1000, 0, true, 1)     -- bathroom
local function lamps_lit(ls) local n = 0 for _, l in ipairs(ls) do if l.on then n = n + 1 end end return n end
local KITCHEN = actor("kitchen_C", 1000, 0, 0)
local SINK = actor("sink_C", -1000, 0, 0, { isOn = false }); SINK.updIsOn = function() end
local LAPTOP = actor("laptop_C", 0, -1000, 0)
local BED = actor("bed_C", 0, 1000, 0)
local CLOCK = actor("prop_gclock_C", 1200, 300, 0)
local function door(x, y)
    local d = actor("door_C", x, y, 0, { isOpened = false, active = true, isMoving = false, jammed = false, superClosed = false, passlocks = arr({}) })
    d.GetActorForwardVector = function() return V(1, 0, 0) end
    d.GetActorRightVector = function() return V(0, 1, 0) end
    d.doorOpen = function(s) s.wiggles = (s.wiggles or 0) + 1 end
    return d
end
local DOOR = door(-500, -800); DOORS[1] = DOOR
local function world(on)
    W.classes.kitchen_C = on.kitchen and { KITCHEN } or nil
    W.classes.sink_C = on.sink and { SINK } or nil
    W.classes.laptop_C = on.laptop and { LAPTOP } or nil
    W.classes.bed_C = on.bed and { BED } or nil
    W.classes.prop_gclock_C = on.clock and { CLOCK } or nil
end
local function reset()
    W.cam = V(0, 0, 170); W.yaw = 0; W.paused = false
    RK.isActive = true; RK:updLig(); RB.isActive = false; RB:updLig(); RT.isActive = true; RT:updLig()
    SINK.isOn = false; DOOR.isOpened = false; DOOR.jammed = false; DOOR.wiggles = 0
    world({ kitchen = true, sink = true, laptop = true, bed = true, clock = true })
    W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end return false end
end
local function idle(name) check(name .. ": not busy", not F.busy() and not F.RUNS().guide and not F.RUNS().chimes) end
local function start(id) W.inbox("test " .. id); W.step(3.6) end
local function alive() local n = 0 for _, a in ipairs(W.actors) do if not a._dead then n = n + 1 end end return n end

W.settings({ enabled = 1, budget_max = 40, big_gap = 0 }); W.step(2.5)
W.settings({ fx_vent_fail = 0 })   -- 1.9.48: scenario 11 (smoke test) fits anywhere once 81 exists; this world predates it

---------------------------------------------------------------- scenario 1 kitchen breaker
reset(); local lp, t0 = logpos(), W.sim
start("fn_guide_1")
check("G1 started", since(lp):find("lying guide: scenario 1 kitchen_breaker, the spot 10 m away"), since(lp))
check("G1 prep: kitchen switched off", RK.isActive == false and lamps_lit(RK.lights and { RK.lights[1], RK.lights[2], RK.lights[3] }) == 0)
W.step(1.5)
local em = emails_since(t0)
check("G1 email", #em == 1 and em[1].topic == "Breaker report" and em[1].from == 2 and em[1].text:find("Kitchen lighting circuit tripped at %d%d:%d%d"), em[1] and em[1].topic)
check("G1 status armed", W.status():find("armed_fnaf=lying_guide:kitchen_breaker %d+"), W.status():match("armed_fnaf=[^\n]*"))
W.cam = V(800, 0, 170); W.step(4)
check("G1 arrived", since(lp):find("lying_guide: they arrived %d%.%d m from the spot"), since(lp))
local n0 = #W.actors
SK:use(); W.step(1.5)
check("G1 blinks + figure", since(lp):find("they flipped the switch: 3 blinks, a figure 2%.5 m in"), since(lp))
check("G1 figure gone", alive() == 0)
check("G1 lights on after", RK.isActive and lamps_lit({ RK.lights[1], RK.lights[2], RK.lights[3] }) == 3); idle("G1")

-- G1b never flips: breath after 40 s
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_1"); W.step(1.5); W.cam = V(800, 0, 170); W.step(4); W.step(41)
check("G1b breath", since(lp):find("never flipped the switch in 40 s: a breath behind") and #snds(t0, "whispersGeneric") >= 1, since(lp)); idle("G1b")
RK.isActive = true; RK:updLig()

---------------------------------------------------------------- scenario 3 bathroom leak
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_3")
check("G3 prep: tap on", SINK.isOn == true, since(lp))
W.step(1.5); em = emails_since(t0)
check("G3 email", em[1] and em[1].topic == "Water usage")
W.cam = V(-800, 0, 170); W.step(4)
check("G3 light off + breath", since(lp):find("the bathroom light went off, a breath behind") and RT.isActive == false, since(lp)); idle("G3")

---------------------------------------------------------------- scenario 4 desk frozen (free back_screen, knock if never used)
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_4"); W.step(1.5)
check("G4 clicks at the desk", #snds(t0, "terminalClick") == 8, #snds(t0, "terminalClick"))
W.cam = V(0, -850, 170); W.step(4)
check("G4 armed free", since(lp):find("back from the screen armed free for 5 min") and W.status():find("armed_fnaf=back_screen 29%d"), since(lp))
W.step(301)
check("G4 knock when never used", since(lp):find("never left a screen: a knock instead") and since(lp):find("lying_guide desk: %d knocks at a door"), since(lp)); idle("G4")

---------------------------------------------------------------- scenario 5 bedroom light
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_5")
check("G5 prep: bedroom on", RB.isActive == true, since(lp))
W.step(1.5); W.cam = V(0, 800, 170); W.yaw = 90; W.step(4); W.step(2)
check("G5 off by itself + figure", since(lp):find("the light went off by itself, figure by the bed") and RB.isActive == false, since(lp))
W.step(3.5); check("G5 figure gone", alive() == 0); idle("G5")

---------------------------------------------------------------- scenario 6 delivery door
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_6"); W.step(1.5)
check("G6 email", emails_since(t0)[1] and emails_since(t0)[1].topic == "delivery")
W.cam = V(-500, -650, 170); W.step(4); W.step(3)
check("G6 two knocks", #snds(t0, "metalDoorKnock") >= 2, #snds(t0, "metalDoorKnock"))
check("G6 rattled", DOOR.wiggles == 1 and since(lp):find("two knocks, the door rattled"), since(lp))
W.step(3); check("G6 unjammed", DOOR.jammed == false); idle("G6")

---------------------------------------------------------------- scenario 2 fridge (no movable fridge door here: refused)
reset(); lp = logpos()
start("fn_guide_2")
check("G2 refused", since(lp):find("scenario fridge_alarm does not fit here"), since(lp)); idle("G2")

---------------------------------------------------------------- never comes, PANIC, level change, real path
reset(); W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5)
lp, t0 = logpos(), W.sim
start("fn_guide_3"); W.step(1.5 + 181)
em = emails_since(t0)
check("N1 never mind email", since(lp):find("never came in 180 s") and em[2] and em[2].topic == "Re: Water usage", since(lp)); idle("N1")
reset(); lp = logpos()
start("fn_guide_5"); W.step(1.5); W.inbox("panic"); W.step(0.6)
check("N2 panic", since(lp):find("lying_guide %(bedroom_light%): stopped %(panic%)") and not W.status():find("armed_fnaf"), since(lp)); idle("N2")
W.settings({ enabled = 1 }); W.step(2.5)
reset(); lp = logpos()
start("fn_guide_1"); W.step(1.5)
W.gm._dead = true; local g2 = obj({ dreaming = false }); g2.isSleep = false; W.gm = g2; W.step(0.6)
check("N3 level change", since(lp):find("stopped %(another level loaded%)"), since(lp)); idle("N3")
reset(); world({}); lp = logpos()
start("fn_lying_guide")
check("N4 nothing fits", since(lp):find("delivery_door") or since(lp):find("smoke_test") or since(lp):find("no scenario fits here"), since(lp))   -- 1.9.48: smoke_test fits anywhere
W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5)
-- real path: anchors must be 10-60 m away
reset(); W.cam = V(0, 0, 170); lp = logpos()
W.inbox("fx lying_guide from=discord:amy#1"); W.step(1.2)
check("N5 real path picks a far scenario", since(lp):find("discord:amy#1: lying guide: scenario %d") and since(lp):find("Spook Points of u1 32/40"), since(lp))
W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5)

---------------------------------------------------------------- 77 guide_small
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_small"); W.step(1.5)
local sc = since(lp):match("lying guide %(small%): scenario %d (%a+_%a+)")
check("S1 started", sc, since(lp))
local spots = { kitchen_breaker = V(800, 0, 170), bathroom_leak = V(-800, 0, 170), desk_frozen = V(0, -850, 170), bedroom_light = V(0, 800, 170), delivery_door = V(-500, -650, 170), clock_late = V(1150, 300, 170) }   -- 1.9.47 scenario 9 fits here too (the chimes clock)
if spots[sc] then W.cam = spots[sc] end
W.step(4)
check("S1 only a breath", since(lp):find("guide_small %(" .. tostring(sc) .. "%): arrived: a breath behind them"), since(lp)); idle("S1")

---------------------------------------------------------------- 76 chimes
reset(); W.cam = V(800, 0, 170); lp, t0 = logpos(), W.sim
local KL = { RK.lights[1], RK.lights[2], RK.lights[3] }
start("fn_chimes")
check("C1 started", since(lp):find("countdown chimes: 6 chimes 2 s apart %(at the clock %d m away%), 3 lit lamp%(s%) within 15 m, a figure at the end"), since(lp))
W.step(4.5)
check("C1 lamps go one by one", lamps_lit(KL) == 0 or lamps_lit(KL) == 1, lamps_lit(KL))
check("C1 farthest first", KL[3].on == false)
W.step(7.5)
check("C1 6 chimes at the clock", #snds(t0, "gclock_bell") == 6 and hd(snds(t0, "gclock_bell")[1].at, CLOCK.at) < 1, #snds(t0, "gclock_bell"))
check("C1 dark + figure", alive() == 1 and lamps_lit(KL) == 0, alive())
W.step(3.5)
check("C1 lights back, figure gone", lamps_lit(KL) == 3 and alive() == 0 and since(lp):find("6 chimes, dark 3 s, a figure under the last lamp, lights back"), since(lp)); idle("C1")
-- no clock: 2D
reset(); world({}); W.cam = V(800, 0, 170); t0 = W.sim
start("fn_chimes_short"); W.step(6)
check("C2 short 2D", s2d(t0, "gclock_bell") == 3 and lamps_lit(KL) == 3, s2d(t0, "gclock_bell")); idle("C2")
-- too few lamps
reset(); W.cam = V(0, 1600, 170); lp = logpos()
start("fn_chimes")
check("C3 refused", since(lp):find("lit lamp%(s%) within 15 m %(needs 3%)"), since(lp))
-- PANIC mid-run: lights back, figure gone
reset(); W.cam = V(800, 0, 170); lp = logpos()
start("fn_chimes"); W.step(11.2)
W.inbox("panic"); W.step(0.6)
check("C4 panic restores", lamps_lit(KL) == 3 and alive() == 0, lamps_lit(KL)); idle("C4")
W.settings({ enabled = 1 }); W.step(2.5)

---------------------------------------------------------------- prices, menus
check("M1 prices", __EFFECTS.lying_guide.cost == 8 and __EFFECTS.chimes.cost == 7 and __EFFECTS.guide_small.cost == 5 and __EFFECTS.chimes_short.cost == 4)
local st = W.status()
check("M2 status prices", st:find("cost_lying_guide=8\n") and st:find("cost_chimes=7\n") and st:find("cost_guide_small=5\n") and st:find("cost_chimes_short=4\n"))
local okb, eb = pcall(__FM.build); check("M3 build", okb, eb); pcall(__FM.fill_tests)
local function on(page, fx) local n = 0 for _, r in ipairs(__FM.pages[page].rows) do if r.test and r.test.fx == fx then n = n + 1 end end return n end
check("M4 test pages", on("tc5", "lying_guide") == 13 and on("tc5", "chimes") == 1 and on("tc4", "guide_small") == 1 and on("tc4", "chimes_short") == 1,
    on("tc5", "lying_guide") .. " " .. on("tc5", "chimes"))
local rows = {}
for _, r in ipairs(__FM.pages.sc_e.rows) do if r.def then rows[#rows + 1] = __FM.row_text(r) end end
check("M5 surprise hides 75-78", rows[18] == "Scare 78:  ON", table.concat(rows, " | "))
local errs = {}
for line in W.hlog():gmatch("[^\n]+") do
    if (line:find("guide") or line:find("chime") or line:find("fnaf")) and (line:find("ERROR") or line:find("check failed")) then errs[#errs + 1] = line end end
check("G1 no ERROR", #errs == 0, table.concat(errs, "\n"))
check("G2 no UE4SS timers", W.ue_timers == 0)
P(string.format("RESULT5: %d passed, %d failed", passes, fails))
