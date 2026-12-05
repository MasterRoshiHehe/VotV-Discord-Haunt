-- batch 2: 63 wake_visitor, 64 back_screen, 65 wake_steps, 66 screen_breath
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra)
    if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local F = HAUNT_FNAF
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
-- line of sight clear, vertical traces hit the floor at Z 0
local function floor_world()
    W.trace_fn = function(a, b)
        if W.los_block and not (a.X == b.X and a.Y == b.Y) then return true, nil end
        if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, { X = a.X, Y = a.Y, Z = 0 } end
        return false
    end
end
local function reset()
    W.cam = V(0, 0, 170); W.yaw = 0; W.los_block = false; W.paused = false; if W.sanity then W.sanity.rule_entities = true end
    W.player.activeInterface = nil; W.gm.isSleep = false; W.gm.dreaming = false
    floor_world()
end
local function new_actors(n0) local l = {} for i = n0 + 1, #W.actors do l[#l + 1] = W.actors[i] end return l end
local function alive() local n = 0 for _, a in ipairs(W.actors) do if not a._dead then n = n + 1 end end return n end
local function cues_since(t0, sub) local n = 0 for _, s in ipairs(W.sounds) do if s.t > t0 and s.cue:find(sub) then n = n + 1 end end return n end
local function hd(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2) end
local function ang(c, l) return math.deg(math.atan(l.Y - c.Y, l.X - c.X)) end
local function idle(name) check(name .. ": not busy", not F.busy()); check(name .. ": no figure left", alive() == 0, alive()) end
-- step until a new actor exists (max 6 s), then turn the head away from it
local function spawn_then_away(n0)
    for _ = 1, 120 do W.step(0.05); if #W.actors > n0 then break end end
    local a = W.actors[#W.actors]
    if a then W.yaw = ang(W.cam, a.at) + 180 end
    return a
end
local function bud(k) return tonumber(W.status():match((k or "budget") .. "=(%d+)")) end

W.settings({ enabled = 1 }); W.step(2.5)

---------------------------------------------------------------- 63 wake_visitor
reset()
local n0, t0, lp = #W.actors, W.sim, logpos()
W.inbox("test fn_wake_visitor")
for _ = 1, 120 do W.step(0.05); if #W.actors > n0 then break end end
local A = new_actors(n0)
check("V1 figure spawned", #A == 1 and A[1].cls:find("genericFigure"), #A)
if A[1] then
    local d = hd(W.cam, A[1].at)
    check("V1 1.6-2.3 m in front", d >= 159 and d <= 231 and math.abs(ang(W.cam, A[1].at)) <= 20.5, string.format("%.0f cm %.0f deg", d, ang(W.cam, A[1].at)))
    check("V1 at floor + 95", A[1].at.Z == 95, A[1].at.Z)
    check("V1 figure stays when seen (setup)", A[1].dissolveInView == false and A[1].randomMove == false and A[1].scarePlayerOnDissolve == false)
end
W.step(2)
check("V1 dissolved (looked at, in front)", A[1] and A[1].dissolved, since(lp))
check("V1 within 0.5 s of spawn (looked 0.3 s)", A[1] and A[1].dissolve_t and A[1].dissolve_t - A[1].t <= 0.5, A[1] and A[1].dissolve_t and (A[1].dissolve_t - A[1].t))
check("V1 breath after", cues_since(t0, "whispersGeneric") >= 1)
check("V1 logged", since(lp):find("wake_visitor: figure [%d%.]+ m in front, gone after [%d%.]+ s %(looked at%)"), since(lp)); idle("V1")

-- V2 looking away: stays 1.0-1.5 s then dissolves (time)
reset(); n0, lp = #W.actors, logpos()
W.inbox("test fn_wake_visitor"); spawn_then_away(n0); W.step(2.5)
A = new_actors(n0)
check("V2 time end", since(lp):find("%(time%)"), since(lp))
check("V2 lasted 1.0-1.6 s", A[1] and A[1].dissolve_t and A[1].dissolve_t - A[1].t >= 0.95 and A[1].dissolve_t - A[1].t <= 1.65, A[1] and A[1].dissolve_t and (A[1].dissolve_t - A[1].t)); idle("V2")

-- V3 refused when not just woken (friend), cost untouched
reset(); lp = logpos(); local b0 = bud()
W.inbox("fx wake_visitor from=host"); W.step(0.6)
check("V3 refused", since(lp):find("only right after they wake up"), since(lp))
W.step(2.1); check("V3 not charged", bud() == b0, tostring(b0) .. "->" .. tostring(bud()))

-- V4 the real path: bought while asleep (held), a clatter held first; after waking the visitor goes first
W.settings({ budget_max = 40 }); W.step(2.1)
reset(); W.gm.isSleep = true; W.step(1); lp = logpos(); n0 = #W.actors
W.classes = { kitchen_C = { obj({ K2_GetActorLocation = function() return V(1000, 0, 0) end }) } }
W.inbox("fx clatter from=discord:amy#1"); W.inbox("fx wake_visitor from=discord:bob#2"); W.step(1)
check("V4 both held", since(lp):find("queued clatter") and since(lp):find("queued wake_visitor"), since(lp))
W.step(5)
check("V4 nothing while asleep", #new_actors(n0) == 0)
local tw = W.sim
W.gm.isSleep = false; W.step(0.6)
check("V4 wake noticed", since(lp):find("fnaf: the player woke up"), since(lp))
W.step(2)
A = new_actors(n0)
check("V4 figure after waking", #A == 1, #A)
check("V4 0.8-2.0 s after the wake", A[1] and A[1].t - tw >= 0.75 and A[1].t - tw <= 2.0, A[1] and (A[1].t - tw))   -- the wake is noticed by the 0.5 s loop
local L = since(lp)
local pv, pc = L:find("waited %d+ s, then played: wake%-up visitor"), L:find("waited %d+ s, then played: [^\n]*clatter")
check("V4 visitor released first", pv and (not pc or pv < pc), L)
W.step(12); idle("V4")

-- V5 no room in front: breath only
reset(); W.los_block = true; lp = logpos(); n0 = #W.actors; t0 = W.sim
W.inbox("test fn_wake_visitor"); W.step(4)
check("V5 breath only", since(lp):find("no room in front of them: a breath only") and #new_actors(n0) == 0 and cues_since(t0, "whispersGeneric") >= 1, since(lp)); idle("V5")

-- V6 entities rule off -> refused
reset(); W.sanity = W.sanity or obj({ scare = function() end }); W.sanity.rule_entities = false; lp = logpos()
W.inbox("test fn_wake_visitor"); W.step(3.2)
check("V6 entities off refused", since(lp):find("'entities' rule is off"), since(lp)); idle("V6"); W.sanity.rule_entities = true

-- V7 PANIC while the figure stands: destroyed
reset(); lp = logpos(); n0 = #W.actors
W.inbox("test fn_wake_visitor"); spawn_then_away(n0); W.step(0.1)
A = new_actors(n0)
W.inbox("panic"); W.step(0.6)
check("V7 panic destroyed it", A[1] and A[1].destroyed, since(lp)); idle("V7")
check("V7 logged", since(lp):find("wake_visitor: stopped %(panic%)"), since(lp))
W.settings({ enabled = 1 }); W.step(2.5)

-- V8 level change while it stands: old actor untouched, state cleared
reset(); lp = logpos(); n0 = #W.actors
W.inbox("test fn_wake_visitor"); spawn_then_away(n0); W.step(0.1)
A = new_actors(n0)
W.gm._dead = true; local g2 = obj({ dreaming = false }); g2.isSleep = false; W.gm = g2; W.step(0.6)
check("V8 forgot", since(lp):find("wake_visitor: stopped %(another level loaded%)"), since(lp))
check("V8 old actor not touched", A[1] and not A[1].destroyed and not A[1].dissolved)
check("V8 not busy", not F.busy()); if A[1] then A[1]._dead = true end
W.step(2)

-- V9 error in the watch -> ended, figure removed
reset(); lp = logpos(); n0 = #W.actors
W.inbox("test fn_wake_visitor"); spawn_then_away(n0); W.step(0.1)
A = new_actors(n0)
local old_cam = W.cam; W.cam = nil; W.step(0.3); W.cam = old_cam   -- camera() errors on a nil location
W.step(2)
check("V9 no stuck run", not F.busy(), since(lp)); check("V9 figure gone", A[1] and A[1]._dead)

-- V10 wake_steps
reset(); lp = logpos(); t0 = W.sim
W.inbox("test fn_wake_steps"); W.step(9)
check("V10 4 steps", cues_since(t0, "FootstepsSlow") == 4, cues_since(t0, "FootstepsSlow"))
check("V10 door bump", cues_since(t0, "doorImpact") == 1)
check("V10 logged", since(lp):find("wake_steps: 4 footsteps walked away"), since(lp)); idle("V10")
-- steps behind and going away
local st = {} for _, s in ipairs(W.sounds) do if s.t > t0 and s.cue:find("FootstepsSlow") then st[#st + 1] = s end end
check("V10 behind", st[1] and math.abs(ang(W.cam, st[1].at)) >= 149, st[1] and ang(W.cam, st[1].at))
check("V10 moving away", st[4] and hd(W.cam, st[4].at) > hd(W.cam, st[1].at))

---------------------------------------------------------------- 64 back_screen
W.settings({ big_gap = 0 }); W.step(2.1)
-- B1 not at a screen: refused
reset(); lp = logpos()
W.inbox("fx back_screen from=host"); W.step(0.6)
check("B1 refused", since(lp):find("they are not at a screen"), since(lp))
-- B2 at a screen: armed, status, leaves after 10 s -> figure behind, unseen -> gone after 2.5 s; charged 7
reset(); W.player.activeInterface = obj({}); W.step(2.1); lp = logpos(); n0 = #W.actors
b0 = bud()
W.inbox("fx back_screen from=host"); W.step(2.1)
check("B2 armed", since(lp):find("back from the screen: armed for 10 min"), since(lp))
check("B2 charged 7", bud() == b0 - 7, tostring(b0) .. "->" .. tostring(bud()))
check("B2 status", W.status():find("screen=1\n") and W.status():find("armed_fnaf=back_screen %d+"), W.status():match("armed_fnaf=[^\n]*"))
check("B2 armed is not busy", not F.busy())
W.step(8); local tl = W.sim
W.player.activeInterface = nil; W.step(0.5)
A = new_actors(n0)
check("B2 figure when they left", #A == 1, #A)
if A[1] then
    local d, a = hd(W.cam, A[1].at), math.abs(((ang(W.cam, A[1].at) - W.yaw + 540) % 360) - 180)
    check("B2 2.2-3.5 m behind", d >= 219 and d <= 351 and a >= 149, string.format("%.0f cm %.0f deg", d, a))
end
W.step(3)
check("B2 unseen -> gone", A[1] and A[1].destroyed and not A[1].dissolved, since(lp))
check("B2 logged", since(lp):find("never seen in 2.5 s"), since(lp)); idle("B2")
W.step(2.1); check("B2 status cleared", not W.status():find("armed_fnaf="))

-- B3 a quick peek (< 8 s) doesn't count
reset(); W.player.activeInterface = obj({}); W.step(0.5); lp = logpos(); n0 = #W.actors
W.inbox("test fn_back_screen"); W.step(3.2)
W.step(0.6); W.player.activeInterface = nil; W.step(1)   -- test min is 2 s: left after ~0.8 s
check("B3 peek ignored", #new_actors(n0) == 0, since(lp))
W.player.activeInterface = obj({}); W.step(3); W.yaw = 180; W.player.activeInterface = nil; W.step(0.5)
A = new_actors(n0)
check("B3 fires after a real use", #A == 1, since(lp))
-- B4 looked at: dissolves + sting
W.step(0.1)   -- the figure stands behind (yaw 180 means behind = 0 deg); look at it
W.yaw = A[1] and ang(W.cam, A[1].at) or 0; W.step(0.5)
check("B4 seen -> dissolved", A[1] and A[1].dissolved, since(lp))
check("B4 sting", since(lp):find("dissolved, sting scare"), since(lp)); idle("B4")

-- B5 armed test, never at a screen for 2 min: ends quietly
reset(); lp = logpos()
W.inbox("test fn_back_screen"); W.step(3.2); W.step(121)
check("B5 timeout", since(lp):find("they never left a screen: nothing"), since(lp)); idle("B5")

-- B6 PANIC while armed, and while the figure stands
reset(); W.player.activeInterface = obj({}); lp = logpos()
W.inbox("test fn_back_screen"); W.step(3.2); W.inbox("panic"); W.step(0.6)
check("B6a panic disarmed", since(lp):find("back_screen: stopped %(panic%)") and not W.status():find("armed_fnaf"), since(lp))
W.player.activeInterface = nil; W.step(1); check("B6a nothing after", alive() == 0)
W.settings({ enabled = 1 }); W.step(2.5)
reset(); W.yaw = 0; W.player.activeInterface = obj({}); n0 = #W.actors
W.inbox("test fn_back_screen"); W.step(5.5); W.player.activeInterface = nil; W.step(0.5)
A = new_actors(n0)
W.inbox("panic"); W.step(0.6)
check("B6b panic removed the figure", A[1] and A[1].destroyed); idle("B6b")
W.settings({ enabled = 1 }); W.step(2.5)

-- B7 mod off while armed
reset(); W.player.activeInterface = obj({}); lp = logpos()
W.inbox("test fn_back_screen"); W.step(3.2); W.settings({ enabled = 0 }); W.step(2.5)
check("B7 mod off disarmed", since(lp):find("back_screen: stopped %(Haunt mod turned off%)"), since(lp))
W.settings({ enabled = 1 }); W.step(2.5)

-- B8 level change while armed
reset(); W.player.activeInterface = obj({}); lp = logpos()
W.inbox("test fn_back_screen"); W.step(3.2)
W.gm._dead = true; g2 = obj({ dreaming = false }); g2.isSleep = false; W.gm = g2; W.step(0.6)
check("B8 level change disarmed", since(lp):find("back_screen: stopped %(another level loaded%)"), since(lp))

-- B9 a second screen scare while armed: refused; paused when leaving: nothing
reset(); W.player.activeInterface = obj({}); lp = logpos()
W.inbox("test fn_back_screen"); W.step(3.6); W.inbox("test fn_screen_breath"); W.step(3.6)
check("B9 second refused", since(lp):find("is already armed"), since(lp))
W.paused = true; W.player.activeInterface = nil; W.step(0.6); W.paused = false
check("B9 paused: nothing", since(lp):find("game is paused or they sleep: nothing"), since(lp)); idle("B9")

-- B10 screen_breath: breath + one step behind
reset(); W.player.activeInterface = obj({}); lp = logpos(); t0 = W.sim; n0 = #W.actors
W.inbox("test fn_screen_breath"); W.step(5.5); W.player.activeInterface = nil; W.step(2)
check("B10 breath", cues_since(t0, "whispersGeneric") >= 1)
check("B10 one step", cues_since(t0, "FootstepsMedium") == 1, cues_since(t0, "FootstepsMedium"))
check("B10 no figure", #new_actors(n0) == 0)
check("B10 logged", since(lp):find("screen_breath: they left the screen: a breath"), since(lp)); idle("B10")

-- B11 entities off: back_screen refused, screen_breath fine
reset(); W.sanity = W.sanity or obj({ scare = function() end }); W.sanity.rule_entities = false; W.player.activeInterface = obj({}); lp = logpos()
W.inbox("test fn_back_screen"); W.step(3.2)
check("B11 refused", since(lp):find("'entities' rule is off"), since(lp)); W.sanity.rule_entities = true

-- prices, menus, random
check("P1 prices", __EFFECTS.wake_visitor.cost == 6 and __EFFECTS.back_screen.cost == 7 and __EFFECTS.wake_steps.cost == 3 and __EFFECTS.screen_breath.cost == 3)
local st = W.status()
check("P2 status prices", st:find("cost_wake_visitor=6\n") and st:find("cost_back_screen=7\n") and st:find("cost_wake_steps=3\n") and st:find("cost_screen_breath=3\n"))
local okb = pcall(__FM.build); pcall(__FM.fill_tests)
local rows = {}
for _, r in ipairs(__FM.pages.sc_e.rows) do if r.def then rows[#rows + 1] = __FM.row_text(r) end end
check("P3 surprise hides 61-66", rows[6] == "Scare 66:  ON", table.concat(rows, " | "))
local t6, t7 = 0, 0
for _, r in ipairs(__FM.pages.tc5.rows) do if r.test and r.test.fx == "wake_visitor" then t6 = 1 end end   -- 6-8 points page
for _, r in ipairs(__FM.pages.tc5.rows) do if r.test and r.test.fx == "back_screen" then t7 = 1 end end
check("P4 tests on the 6-8 points page", t6 == 1 and t7 == 1)
-- random mode never picks 63-66
local picked = 0
W.settings({ random = 1, random_min = 1, fx_clatter = 0, fx_cut_off = 0 }); W.step(2.5)
lp = logpos(); W.step(600)
for _, id in ipairs({ "wake_visitor", "back_screen", "wake_steps", "screen_breath" }) do if since(lp):find("random mode: " .. id) or since(lp):find("skipped " .. id .. " from random") then picked = picked + 1 end end
check("P5 random never picks them", picked == 0)
W.settings({ random = 0 }); W.step(2.5)
local s = W.hlog()
local errs = {}
for line in s:gmatch("[^\n]+") do -- only fnaf errors count here: the heat meter's random "second piece" runs other scares the fake engine lacks
    local fnaf = line:find("wake_") or line:find("screen") or line:find("fnaf") or line:find("clatter") or line:find("cut_off")
    if fnaf and line:find("ERROR") and not line:find("PlaySoundAtLocation broke") and not line:find("wake_visitor watch ERROR") then errs[#errs + 1] = line end end
check("G1 no unexpected ERROR", #errs == 0, table.concat(errs, "\n"))
check("G2 no UE4SS timers", W.ue_timers == 0)
P(string.format("RESULT2: %d passed, %d failed", passes, fails))
