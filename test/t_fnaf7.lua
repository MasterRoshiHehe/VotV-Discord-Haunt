-- batch 7: 81 vent_fail, 82 ready_beep, 83 vent_short, 84 ready_short (+ lying guide 11 smoke test)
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
local function lit(r) local n = 0 for _, l in ipairs(r.ls) do if l.on then n = n + 1 end end return n end
local function s2d(t0, sub) local n = 0 for _, s in ipairs(W.sounds2d) do if s.t > t0 and s.cue:find(sub) then n = n + 1 end end return n end
local function comps(sub) local l = {} for _, c in ipairs(W.comps) do if c.cue:find(sub) then l[#l + 1] = c end end return l end
local LR = obj({ vis = true }); LR.SetVisibility = function(s, v) s.vis = v end; LR.IsVisible = function(s) return s.vis end
W.player.light_R = LR; W.player.flashlight = true
local RH, SWH = room(300, 0, true)          -- the player's room, lit, switch 2 m away
local RF = room(9000, 0, false)            -- far
local DET = actor("prop_smokeDetec_C", 200, 200, 260)
local DESK = actor("analogDScreenTest_C", 1000, 0, 80)
local LAP = actor("laptop_C", 5000, 0, 80)
local function reset()
    W.cam = V(0, 0, 170); W.yaw = 0; W.paused = false
    RH.isActive = true; RH:updLig(); RF.isActive = false; RF:updLig()
    LR.vis = true; W.player.flashlight = true
    W.classes.prop_smokeDetec_C = { DET }
    W.classes.analogDScreenTest_C = { DESK }; W.classes.laptop_C = { LAP }
    W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end return false end
end
local function idle(name) check(name .. ": not busy", not F.busy() and not F.RUNS().vent and not F.RUNS().ready and not F.RUNS().guide) end
local function start(id) W.inbox("test " .. id); W.step(3.6) end
local function calm() W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5) end
local function alive_actors() local n = 0 for _, a in ipairs(W.actors) do if not a._dead then n = n + 1 end end return n end

W.settings({ enabled = 1, budget_max = 40, big_gap = 0 }); W.step(2.5)

---------------------------------------------------------------- 81 vent_fail
-- V1: alarm at the detector, cut at 3 s, a hiss, effects, ends after 20 s
reset(); local lp, t0 = logpos(), W.sim
local nc = #W.comps
start("fn_vent_fail")
check("V1 started", since(lp):find("vent failure: alarm at a smoke detector 3 m away, then 20 s of hallucinations"), since(lp))
local al = comps("smokealarm"); al = al[#al]
check("V1 alarm tracked at the detector", #W.comps > nc and al and al.at and hd(al.at, DET.at) < 1, al and al.at and al.at.X)
W.step(3.5)
check("V1 alarm cut at 3 s", al and not al.playing, al and al.playing)
check("V1 hiss", #snds(t0, "steamburst") == 1, #snds(t0, "steamburst"))
W.step(24)
check("V1 ended, no reboot", since(lp):find("vent_fail: 20 s over, no reboot %(%d+ effect%(s%), %d sting%(s%)%)"), since(lp))
local ne = tonumber(since(lp):match("no reboot %((%d+) effect")) or 0
local ns = tonumber(since(lp):match("effect%(s%), (%d+) sting")) or 9
check("V1 effects 4-8", ne >= 4 and ne <= 8, ne)
check("V1 stings <= 2", ns <= 2, ns)
idle("V1")
-- V2: two switch flips reboot it; the done sound plays
reset(); lp, t0 = logpos(), W.sim
start("fn_vent_fail"); W.step(4)
SWH:use(); W.step(0.6); check("V2 one flip: still running", F.RUNS().vent ~= nil)
SWH:use(); W.step(0.6)
check("V2 rebooted", since(lp):find("vent_fail: rebooted after %d+ s %(two switch flips%)"), since(lp))
check("V2 done sound", s2d(t0, "computerWorking_end") == 1); idle("V2")
-- V3: a far room's switch does not count
reset(); lp = logpos()
start("fn_vent_fail"); W.step(1); RF.isActive = true; W.step(0.5); RF.isActive = false; W.step(0.5)
check("V3 far flips ignored", F.RUNS().vent ~= nil and not since(lp):find("rebooted")); calm(); idle("V3")
-- V4: no detector -> overhead; PANIC cuts the alarm
reset(); W.classes.prop_smokeDetec_C = {}; lp = logpos()
start("fn_vent_fail")
check("V4 overhead", since(lp):find("%(no detector near: overhead%)"), since(lp))
al = comps("smokealarm"); al = al[#al]
W.inbox("panic"); W.step(0.6)
check("V4 panic stops + cuts", since(lp):find("vent_fail: stopped %(panic%)") and al and not al.playing, since(lp)); idle("V4")
W.settings({ enabled = 1 }); W.step(2.5)
-- V5: running twice refused
reset(); lp = logpos()
start("fn_vent_fail"); start("fn_vent_fail")
check("V5 second refused", since(lp):find("a vent failure is already running") or since(lp):find("busy"), since(lp)); calm(); idle("V5")
-- V6: 83 short: 10 s, no stings
reset(); lp = logpos()
start("fn_vent_short"); W.step(20)
check("V6 short over", since(lp):find("vent_short: 10 s over, no reboot %(%d+ effect%(s%), 0 sting%(s%)%)"), since(lp)); idle("V6")

---------------------------------------------------------------- 82 ready_beep
-- R1: stay at the desk 40 s: beeps at full pitch, one clean beep, nothing goes dark
reset(); W.cam = V(1000, 100, 170); lp, t0 = logpos(), W.sim
start("fn_ready_beep")
check("R1 started", since(lp):find("keep it ready: a computer %d m away beeps for 40 s"), since(lp))
W.step(42)
check("R1 survived", since(lp):find("ready_beep: kept it ready for 40 s %(lowest 10.0%): one clean beep"), since(lp))
local bs = snds(t0, "computerWorking_end")
local allfull = true; for _, s in ipairs(bs) do if math.abs((s.pitch or 0) - 1) > 0.01 or hd(s.at, DESK.at) > 1 then allfull = false end end
check("R1 beeps at the desk, full pitch", #bs >= 10 and allfull, #bs)
check("R1 lights untouched", lit(RH) == 1 and LR.vis); idle("R1")
-- R2: walk away: pitch drops, then silence, lights out, a figure, lights back
reset(); W.cam = V(1000, 100, 170); lp, t0 = logpos(), W.sim
start("fn_ready_beep"); W.cam = V(-500, 0, 170); W.step(6)
local lowp = 1; for _, s in ipairs(snds(t0, "computerWorking_end")) do lowp = math.min(lowp, s.pitch or 1) end
check("R2 pitch drops", lowp < 0.85, lowp)
W.step(8)
check("R2 silence logged", since(lp):find("ready_beep: stability 0 after %d+ s, %d+ beeps: silence"), since(lp))
local nb = #snds(t0, "computerWorking_end"); W.step(1.5)
check("R2 silent 2 s", #snds(t0, "computerWorking_end") == nb)
W.step(1.5)
check("R2 failed: lights + figure", since(lp):find("ready_beep: it failed %(%d+ s in%): 1 light group%(s%) off for 6 s, figure behind them"), since(lp))
check("R2 dark", lit(RH) == 0)
W.step(7)
check("R2 lights back", lit(RH) == 1 and since(lp):find("ready_beep: failed, lights back after 6 s"), since(lp))
check("R2 figure gone", alive_actors() == 0, alive_actors()); idle("R2")
-- R3: coming back refills: away 5 s then back, survives
reset(); W.cam = V(1000, 100, 170); lp = logpos()
start("fn_ready_beep"); W.cam = V(-500, 0, 170); W.step(4); W.cam = V(1000, 100, 170); W.step(40)
check("R3 came back, survived", since(lp):find("ready_beep: kept it ready for 40 s %(lowest [4-8]%.%d%)"), since(lp)); idle("R3")
-- R4: nothing lit -> flashlight
reset(); RH.isActive = false; RH:updLig(); W.cam = V(1000, 100, 170); lp = logpos()
start("fn_ready_beep"); W.cam = V(-500, 0, 170); W.step(15)
check("R4 flashlight off", LR.vis == false and since(lp):find("flashlight off for 4 s"), since(lp))
W.step(5); check("R4 flashlight back", LR.vis == true); idle("R4")
-- R5: another floor counts as away
reset(); W.cam = V(1000, 100, 570); lp = logpos()
start("fn_ready_beep"); W.step(15)
check("R5 other floor = away", since(lp):find("ready_beep: stability 0"), since(lp)); calm(); idle("R5")
-- R6: laptop picked when the desk is gone; no computer -> refused
reset(); W.classes.analogDScreenTest_C = {}; W.cam = V(4000, 0, 170); lp = logpos()
start("fn_ready_beep")
check("R6 laptop", since(lp):find("a computer 10 m away beeps"), since(lp)); calm()
reset(); W.classes.analogDScreenTest_C = {}; W.classes.laptop_C = {}; lp = logpos()
start("fn_ready_beep")
check("R6b no computer refused", since(lp):find("no computer within 25 m"), since(lp)); idle("R6")
-- R7: PANIC mid-dark gives the lights back
reset(); W.cam = V(1000, 100, 170); lp = logpos()
start("fn_ready_beep"); W.cam = V(-500, 0, 170); W.step(16)
check("R7 dark before panic", lit(RH) == 0)
W.inbox("panic"); W.step(0.6)
check("R7 panic: lights back, figure gone", lit(RH) == 1 and alive_actors() == 0 and since(lp):find("ready_beep: stopped %(panic%)"), since(lp)); idle("R7")
W.settings({ enabled = 1 }); W.step(2.5)
-- R8: 84 short: fail = 3 s dark + a breath, no figure
reset(); W.cam = V(1000, 100, 170); lp = logpos()
start("fn_ready_short"); W.cam = V(-500, 0, 170); W.step(16)
check("R8 short failed", since(lp):find("ready_short: it failed %(%d+ s in%): 1 light group%(s%) off for 3 s, a breath"), since(lp))
check("R8 no figure", alive_actors() == 0)
W.step(4); check("R8 lights back", lit(RH) == 1); idle("R8")
-- R9: 84 survives 30 s
reset(); W.cam = V(1000, 100, 170); lp = logpos()
start("fn_ready_short"); W.step(32)
check("R9 short survived", since(lp):find("ready_short: kept it ready for 30 s"), since(lp)); idle("R9")
-- R10: pitch setting 2 = microwave ding
reset(); W.settings({ fn_ready_snd = 2 }); W.cam = V(1000, 100, 170); lp, t0 = logpos(), W.sim
start("fn_ready_short"); W.step(4)
check("R10 ding", #snds(t0, "microwave_ding") >= 1, #snds(t0, "microwave_ding")); calm(); W.settings({ fn_ready_snd = 0 }); idle("R10")

---------------------------------------------------------------- lying guide 11 now fits
reset(); lp, t0 = logpos(), W.sim
start("fn_guide_11"); W.step(1.5)
check("G11 email", emails_since(t0)[1] and emails_since(t0)[1].topic == "Fire safety test", emails_since(t0)[1] and emails_since(t0)[1].topic)
W.step(10)
check("G11 vent started free", since(lp):find("vent failure started free: vent failure: alarm"), since(lp))
check("G11 vent running", F.RUNS().vent ~= nil)
W.step(48); idle("G11")
-- G11 refused when vent_fail is switched off
reset(); W.settings({ fx_vent_fail = 0 }); lp = logpos()
start("fn_guide_11")
check("G11b off refused", since(lp):find("scenario smoke_test does not fit here"), since(lp))
W.settings({ fx_vent_fail = 1 })

---------------------------------------------------------------- prices, menus, random
check("M1 prices", __EFFECTS.vent_fail.cost == 7 and __EFFECTS.ready_beep.cost == 9 and __EFFECTS.vent_short.cost == 4 and __EFFECTS.ready_short.cost == 5)
check("M2 not random", F.NOT_RANDOM.ready_beep == true and not F.NOT_RANDOM.vent_fail)
local okb, eb = pcall(__FM.build); check("M3 build", okb, eb); pcall(__FM.fill_tests)
local function on(page, fx) local n = 0 for _, r in ipairs(__FM.pages[page].rows) do if r.test and r.test.fx == fx then n = n + 1 end end return n end
local function anyp(fx) local n = 0 for p, pg in pairs(__FM.pages) do if p:match("^tc") then n = n + on(p, fx) end end return n end
check("M4 test rows", anyp("vent_fail") == 1 and anyp("ready_beep") == 1 and anyp("vent_short") == 1 and anyp("ready_short") == 1,
    anyp("vent_fail") .. anyp("ready_beep") .. anyp("vent_short") .. anyp("ready_short"))
local errs = {}
for line in W.hlog():gmatch("[^\n]+") do
    if (line:find("vent") or line:find("ready") or line:find("guide") or line:find("fnaf")) and (line:find("ERROR") or line:find("check failed")) then errs[#errs + 1] = line end end
check("E1 no ERROR", #errs == 0, table.concat(errs, "\n"))
check("E2 no UE4SS timers", W.ue_timers == 0)
check("E3 nothing left playing", (function() for _, c in ipairs(W.comps) do if c.playing and (c.cue:find("smokealarm")) then return false end end return true end)())
P(string.format("RESULT7: %d passed, %d failed", passes, fails))
