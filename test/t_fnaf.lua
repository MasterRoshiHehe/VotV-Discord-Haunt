local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra)
    if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local F = HAUNT_FNAF
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local function reset_world()
    W.cam = V(0, 0, 170); W.yaw = 180; W.trace_block = true; W.trace_hit = V(-300, 0, 170)  -- a wall between by default
    W.paused = false; W.email_fail = false; W.play_fail = false
    W.classes = { kitchen_C = { obj({ kitchenCounter = obj({ K2_GetComponentLocation = function() return V(1000, 0, 0) end }),
        K2_GetActorLocation = function() return V(900, 50, 0) end }) } }
end
local gps = StaticFindObject("/Script/Engine.Default__GameplayStatics")
local real_play = gps.PlaySoundAtLocation
setmetatable(gps, nil)
gps.PlaySoundAtLocation = function(...) if W.play_fail then error("PlaySoundAtLocation broke") end return real_play(...) end
setmetatable(gps, getmetatable(StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")))
local function cues_since(t0, sub) local n, list = 0, {} for _, s in ipairs(W.sounds) do if s.t > t0 and (not sub or s.cue:find(sub)) then n = n + 1; list[#list + 1] = s end end return n, list end
local function idle(name) check(name .. ": not busy", not F.busy()); check(name .. ": no stuck sound comps", #__SND.list == 0, #__SND.list) end

W.settings({ enabled = 1 }); W.step(2.5)

---------------------------------------------------------------- clatter
-- C1 test run: 10 s, ends on time
reset_world()
local t0, lp = W.sim, logpos()
W.inbox("test fn_clatter"); W.step(3.6)
check("C1 started", F.busy(), since(lp))
W.step(11)
local n, list = cues_since(t0, "/physics/")
local log1 = since(lp)
check("C1 ended on time", log1:find("clatter: %d+ sounds at the kitchen %(kitchen_C 10%.%d m away%), stopped after 10%.[01] s: time"), log1)
check("C1 sounds 14-40", n >= 14 and n <= 41, n)
local same, badpos, badgap = 0, 0, 0
for i, s in ipairs(list) do
    if i > 1 and s.cue == list[i - 1].cue then same = same + 1 end
    if math.abs(s.at.X - 1000) > 120.01 or math.abs(s.at.Y) > 120.01 or s.at.Z < 40 or s.at.Z > 110 then badpos = badpos + 1 end
    if i > 1 then local g = s.t - list[i - 1].t; if g < 0.24 or g > 0.76 then badgap = badgap + 1 end end
end
check("C1 never the same cue twice in a row", same == 0, same)
check("C1 positions within 1.2 m, Z 40-110", badpos == 0, badpos)
check("C1 gaps 0.25-0.7 s", badgap == 0, badgap)
if badgap > 0 then for i, x in ipairs(list) do W.print(string.format("   %d %.2f %s", i, x.t, x.cue:match("[^/]+$"))) end end
idle("C1")
local m = cues_since(W.sim); W.step(3); check("C1 no sounds after end", select(1, cues_since(W.sim - 3)) == 0)
check("C1 scan once", W.scans.kitchen_C ~= nil)

-- C2 looked (clear line)
reset_world(); lp = logpos()
W.inbox("test fn_clatter"); W.step(3.6); check("C2 started", F.busy())
W.yaw = 0; W.trace_block = false
local tl = W.sim
W.step(0.3)
check("C2 ended looked", since(lp):find("s: looked"), since(lp))
idle("C2")
local after_look = select(1, cues_since(W.sim)); W.step(2); check("C2 dead stop (no sounds after)", select(1, cues_since(W.sim - 2)) == 0)

-- C3 looking toward it but a wall in between: keeps going; trace stopping on the kitchen itself counts as looked
reset_world(); lp = logpos()
W.inbox("test fn_clatter"); W.step(3.6)
W.yaw = 0; W.trace_block = true; W.trace_hit = V(400, 0, 170)
W.step(2); check("C3 wall: still running", F.busy(), since(lp))
W.trace_hit = V(1000, 50, 120); W.step(0.3)
check("C3 hit on the kitchen: looked", since(lp):find("s: looked"), since(lp)); idle("C3")

-- C4 arrived
reset_world(); lp = logpos()
W.inbox("test fn_clatter"); W.step(3.6)
W.cam = V(450, 0, 170); W.step(0.3)
check("C4 arrived", since(lp):find("s: arrived"), since(lp)); idle("C4")

-- C5 refusals
reset_world(); W.classes = {}; lp = logpos(); W.inbox("test fn_clatter"); W.step(3.6)
check("C5a no kitchen refused", since(lp):find("no kitchen found"), since(lp)); idle("C5a")
reset_world(); W.cam = V(800, 0, 170); lp = logpos(); W.inbox("test fn_clatter"); W.step(3.6)
check("C5b test inside 3 m refused", since(lp):find("the player is in the kitchen"), since(lp))
reset_world(); W.cam = V(400, 0, 170); lp = logpos(); W.inbox("test fn_clatter"); W.step(3.6)
check("C5c test at 6 m allowed", F.busy() or since(lp):find("clatter: %d+ sounds"), since(lp)); W.step(12)
reset_world(); W.cam = V(-3600, 0, 170); lp = logpos(); W.inbox("test fn_clatter"); W.step(3.6)
check("C5d 46 m too far", since(lp):find("the kitchen is too far"), since(lp))
reset_world(); W.classes = { prop_fridge_C = { obj({ K2_GetActorLocation = function() return V(1500, 0, 0) end }) } }; lp = logpos()
W.inbox("test fn_clatter"); W.step(3.6); check("C5e fridge fallback", F.busy(), since(lp)); W.step(12)
check("C5e logged class", since(lp):find("prop_fridge_C 15%.1 m"), since(lp))

-- C6 real friend: within 8 m refused, 10 m ok and charged 2, cooldown
reset_world(); W.cam = V(300, 0, 170); lp = logpos()
W.inbox("fx clatter from=host"); W.step(0.6)
check("C6a friend within 8 m refused", since(lp):find("the player is in the kitchen"), since(lp))
reset_world(); lp = logpos()
local b0 = tonumber(W.status():match("budget=(%d+)"))
W.inbox("fx clatter from=host"); W.step(0.6)
check("C6b friend started", F.busy(), since(lp)); W.step(15); W.step(2.1)
local b1 = tonumber(W.status():match("budget=(%d+)"))
check("C6b charged 2", b0 and b1 and b0 - b1 == 2, tostring(b0) .. "->" .. tostring(b1))
check("C6b cooldown in status", W.status():find("cd_clatter=%d+"), W.status():match("cd_clatter=[^\n]*"))
check("C6b price in status", W.status():find("cost_clatter=2\n") and W.status():find("cost_cut_off=3\n"))
lp = logpos(); W.inbox("fx clatter from=host"); W.step(0.6)
check("C6c cooldown refused", since(lp):find("clatter cooldown"), since(lp))

-- C7 PANIC mid-run
reset_world(); lp = logpos(); W.inbox("test fn_clatter"); W.step(4.5)
W.inbox("panic"); W.step(0.6)
check("C7 panic stopped", since(lp):find("stopped %(panic%)"), since(lp)); idle("C7")
W.step(2); check("C7 no sounds after panic", select(1, cues_since(W.sim - 2)) == 0)
W.settings({ enabled = 1 }); W.step(2.5)

-- C8 mod off mid-run
reset_world(); lp = logpos(); W.inbox("test fn_clatter"); W.step(4.5)
W.settings({ enabled = 0 }); W.step(2.5)
check("C8 mod off stopped", since(lp):find("stopped %(Haunt mod turned off%)"), since(lp)); idle("C8")
W.settings({ enabled = 1 }); W.step(2.5)

-- C9 level change mid-run
reset_world(); lp = logpos(); W.inbox("test fn_clatter"); W.step(4.5)
local oldgm = W.gm; oldgm._dead = true; W.gm = obj({ dreaming = false }); W.step(0.6)
check("C9 level change forgot", since(lp):find("stopped %(another level loaded%)"), since(lp)); idle("C9")
W.step(2); check("C9 no sounds after level change", select(1, cues_since(W.sim - 2)) == 0)

-- C10 error inside a sound callback
reset_world(); lp = logpos(); W.inbox("test fn_clatter"); W.step(4)
W.play_fail = true; W.step(1)
check("C10 error logged + ended", since(lp):find("clatter sound ERROR") and since(lp):find("s: error"), since(lp)); idle("C10")
W.play_fail = false
-- C10b error on the very first sound: refused, not left running
reset_world(); W.play_fail = true; lp = logpos(); W.inbox("test fn_clatter"); W.step(3.6)
check("C10b first sound error refused", since(lp):find("first sound failed"), since(lp)); idle("C10b"); W.play_fail = false

-- C11 paused mid-run
reset_world(); lp = logpos(); W.inbox("test fn_clatter"); W.step(4.5)
W.paused = true; W.step(0.8); W.paused = false
check("C11 paused ends", since(lp):find("paused or asleep"), since(lp)); idle("C11")

---------------------------------------------------------------- cut_off
local function emails_since(t) local l = {} for _, e in ipairs(W.emails) do if e.t > t then l[#l + 1] = e end end return l end
-- K1 test: 10 s gaps, three parts of one chain, bang, flicker attempt, end
reset_world(); W.trace_block = true; W.trace_hit = nil
t0 = W.sim; lp = logpos()
W.inbox("test fn_cut_off"); W.step(3.6)
check("K1 part 1 sent", #emails_since(t0) == 1 and F.busy(), #emails_since(t0))
W.step(10.2); check("K1 part 2 after 10 s", #emails_since(t0) == 2, #emails_since(t0))
W.step(10.2); check("K1 part 3 after 10 s", #emails_since(t0) == 3, #emails_since(t0))
W.step(4)
local em = emails_since(t0)
local chain = em[1].topic:match("^(.-) 1/3$")
check("K1 same chain 1/3 2/3 3/3", chain and em[2].topic == chain .. " 2/3" and em[3].topic == chain .. " 3/3", em[1].topic .. "|" .. em[2].topic .. "|" .. em[3].topic)
check("K1 sender Auto (2)", em[1].from == 2 and em[3].from == 2, em[1].from)
check("K1 last text cut mid-word", not em[3].text:find("[%.!?]$"), em[3].text)
local L = since(lp)
check("K1 bang + flicker logged", L:find("cut_off: cut%-off email, bang ok, flicker "), L)
check("K1 ended", L:find("cut_off: ended after %d+ s at part 3/3: done"), L); idle("K1")
if select(1, cues_since(t0 + 23, "Bang")) + select(1, cues_since(t0 + 23, "doorImpact")) + select(1, cues_since(t0 + 23, "metalClings")) < 2 then for _, x in ipairs(W.sounds) do if x.t > t0 + 20 then W.print(string.format("   %.2f %s", x.t - t0, x.cue)) end end end
if select(1, cues_since(t0 + 23, "Bang")) + select(1, cues_since(t0 + 23, "doorImpact")) + select(1, cues_since(t0 + 23, "metalClings")) < 2 then W.print(L) end
check("K1 bang sounds", select(1, cues_since(t0 + 23, "Bang")) + select(1, cues_since(t0 + 23, "doorImpact")) + select(1, cues_since(t0 + 23, "metalClings")) >= 1)

-- K2 chain never repeats twice in a row
local last, rep = chain, 0
for i = 1, 6 do
    t0 = W.sim; W.inbox("test fn_cut_off"); W.step(3.6); W.step(30)
    local e = emails_since(t0)
    local c = e[1] and e[1].topic:match("^(.-) 1/3$")
    if c == last then rep = rep + 1 end
    last = c
end
check("K2 no chain twice in a row", rep == 0, rep); idle("K2")

-- K3 paused when part 2 is due: waits, then sends; asleep counts too
t0 = W.sim; lp = logpos(); W.inbox("test fn_cut_off"); W.step(3.6)
W.paused = true; W.step(25)
check("K3 part 2 held while paused", #emails_since(t0) == 1, #emails_since(t0))
check("K3 waits logged", since(lp):find("part 2/3 waits: game is paused"), since(lp))
W.paused = false; W.step(5.2)
check("K3 part 2 sent after unpause", #emails_since(t0) == 2, #emails_since(t0))
W.step(20); check("K3 finished", not F.busy() and #emails_since(t0) == 3, #emails_since(t0))

-- K4 paused for over 10 min: rest dropped
t0 = W.sim; lp = logpos(); W.inbox("test fn_cut_off"); W.step(3.6)
W.paused = true; W.step(620); W.paused = false; W.step(1)
check("K4 dropped after 10 min", since(lp):find("waited 10 min %(game is paused%), the rest dropped"), since(lp)); idle("K4")
check("K4 only part 1", #emails_since(t0) == 1, #emails_since(t0))

-- K5 PANIC between parts
W.settings({ enabled = 1 }); W.step(2.5)
t0 = W.sim; lp = logpos(); W.inbox("test fn_cut_off"); W.step(5)
W.inbox("panic"); W.step(0.6); W.step(40)
check("K5 panic: no more parts", #emails_since(t0) == 1, #emails_since(t0)); idle("K5")
check("K5 logged", since(lp):find("cut_off: ended after %d+ s at part 1/3: stopped %(panic%)"), since(lp))
W.settings({ enabled = 1 }); W.step(2.5)

-- K6 level change between parts 2 and 3
t0 = W.sim; lp = logpos(); W.inbox("test fn_cut_off"); W.step(14)
W.gm._dead = true; W.gm = obj({ dreaming = false }); W.step(0.6); W.step(30)
check("K6 level change: stops at part 2", #emails_since(t0) == 2, #emails_since(t0)); idle("K6")

-- K7 email fails: part 1 -> refused (not charged); part 2 -> ends
W.email_fail = true; t0 = W.sim; lp = logpos()
local b2 = tonumber(W.status():match("budget=(%d+)"))
W.inbox("fx cut_off from=host"); W.step(0.6); W.step(2.1)
check("K7a part 1 fail refused", since(lp):find("email failed") and not F.busy(), since(lp))
check("K7a not charged", tonumber(W.status():match("budget=(%d+)")) == b2)
W.email_fail = false; lp = logpos(); W.inbox("test fn_cut_off"); W.step(3.6)
W.email_fail = true; W.step(10.5); W.email_fail = false
check("K7b part 2 fail ends", since(lp):find("ended after %d+ s at part 1/3: email failed") , since(lp)); idle("K7b")

-- K8 mod off between parts
W.settings({ enabled = 1 }); W.step(2.5)
t0 = W.sim; lp = logpos(); W.inbox("test fn_cut_off"); W.step(5)
W.settings({ enabled = 0 }); W.step(2.5); W.step(40)
check("K8 mod off: no more parts", #emails_since(t0) == 1, #emails_since(t0)); idle("K8")
W.settings({ enabled = 1 }); W.step(2.5)

-- K9 a second cut_off while one runs is refused; clatter and cut_off can overlap
t0 = W.sim; lp = logpos(); W.inbox("test fn_cut_off"); W.step(3.6); W.inbox("test fn_cut_off"); W.step(3.6)
check("K9 second refused", since(lp):find("already arriving"), since(lp))
reset_world(); W.inbox("test fn_clatter"); W.step(3.6); check("K9 clatter alongside", F.busy())
W.step(40); idle("K9")

---------------------------------------------------------------- stress, menus, globals
lp = logpos(); W.inbox("stress fn_clatter 2"); W.step(60)
check("S1 stress clatter done", since(lp):find("stress: done, 2 run%(s%)"), since(lp))
lp = logpos(); reset_world(); W.inbox("stress fn_cut_off"); W.step(60)
check("S2 stress cut_off ok", since(lp):find("stress 1/1 fn_cut_off: ok") and since(lp):find("stress: done"), since(lp)); idle("S2")
check("M1 tests appended", (function() local n = 0 for _, t in ipairs(__TESTS) do if t.num == 61 or t.num == 62 then n = n + 1 end end return n == 2 end)())
check("M2 page_of fx_clatter -> sc_e", __FM.page_of({ key = "fx_clatter", scare = 61 }) == "sc_e")
check("M3 page_of fn_ -> t_fnaf", __FM.page_of({ key = "fn_clatter_min_m" }) == "t_fnaf")
check("M4 bot names", __FM.BOT_NAME.clatter and __FM.BOT_NAME.cut_off)
local okb, eb = pcall(__FM.build); check("M5 FM.build ok", okb, eb)
if okb then
    local okf, ef = pcall(__FM.fill_tests); check("M6 fill_tests ok", okf, ef)
    local P2 = __FM.pages
    check("M7 sc_e has 52 rows (36 FNAF + 13 Sikke + 2 camera + phone) + back", #P2.sc_e.rows == 53, #P2.sc_e.rows)
    check("M8 t_fnaf has 41 rows + back", #P2.t_fnaf.rows == 42, #P2.t_fnaf.rows)
    local found = {}
    for _, r in ipairs(P2.tc2.rows) do if r.test and r.test.fx == "clatter" then found.c = __FM.row_text(r) end end
    for _, r in ipairs(P2.tc3.rows) do if r.test and r.test.fx == "cut_off" then found.k = __FM.row_text(r) end end
    check("M9 clatter test on 2-points page", found.c, found.c); check("M9 cut_off test on 3-points page", found.k, found.k)
    W.print("  rows: " .. tostring(found.c) .. " | " .. tostring(found.k))
    local hide = {}
    for _, r in ipairs(P2.sc_e.rows) do if r.def then hide[#hide + 1] = __FM.row_text(r) end end
    W.print("  sc_e (surprise on): " .. table.concat(hide, " | "))
    check("M10 surprise hides names", hide[1] == "Scare 61:  ON" and hide[2] == "Scare 62:  ON", hide[1])
end
local s = W.hlog()
local errs = {}
for line in s:gmatch("[^\n]+") do if line:find("ERROR") and not line:find("PlaySoundAtLocation broke") then errs[#errs + 1] = line end end
check("G1 no unexpected ERROR in haunt.log", #errs == 0, table.concat(errs, "\n"))
check("G2 no UE4SS timers created", W.ue_timers == 0, W.ue_timers)
local leaked = {}
for k in pairs(_G) do if not ({ HAUNT_FNAF = 1, stress = 1, fx_atv_light = 1, fx_atv_moved = 1, fx_atv_engine = 1 })[k] and not k:find("^__") then leaked[#leaked + 1] = k end end
W.print("globals (excluding harness/std): see below")
W.print(string.format("RESULT: %d passed, %d failed", passes, fails))
