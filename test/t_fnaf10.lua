-- batch 10: 93 noise, 94 shut_in, 95 noise_short, 96 shut_short
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra)
    if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local F = HAUNT_FNAF
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local function snds(t0, sub) local l = {} for _, s in ipairs(W.sounds) do if s.t > t0 and (not sub or s.cue:find(sub)) then l[#l + 1] = s end end return l end
local function arr(t) local a = obj({}); for i, v in ipairs(t) do rawset(a, i, v) end; a.GetArrayNum = function() return #t end; return a end
local function klass(n) return obj({ GetFName = function() return obj({ ToString = function() return n end }) end }) end
local function actor(cls, x, y, z, t) t = t or {}; t.at = V(x, y, z or 0); t.K2_GetActorLocation = function(s) return s.at end
    t.GetClass = function() return klass(cls) end; return obj(t) end
local ROOTS, SWITCHES, DOORS = {}, {}, {}
W.classes.trigger_lightRoot_C, W.classes.lightswitch_C, W.classes.door_C = ROOTS, SWITCHES, DOORS
local function room(x, y, lit_, nl)
    local ls = {}
    for i = 1, nl or 1 do local l = actor("ceilingLamp_C", x + i * 50, y, 250, { on = lit_ }); l.setActive = function(s, v) s.on = v end; ls[#ls + 1] = l end
    local r = actor("trigger_lightRoot_C", x, y, 0, { isActive = lit_, hasPower = true, active = true })
    r.lights = arr(ls); r.ambs = arr({}); r.ls = ls
    r.updLig = function(s) for i = 1, s.lights:GetArrayNum() do s.lights[i].on = s.isActive end end
    local sw = actor("lightswitch_C", x, y - 200, 120, { objects = arr({ r }) })
    ROOTS[#ROOTS + 1] = r; SWITCHES[#SWITCHES + 1] = sw
    return r, sw
end
local function lit(r) local n = 0 for _, l in ipairs(r.ls) do if l.on then n = n + 1 end end return n end
local function door(x, y, opened)
    local d = actor("door_C", x, y, 0, { active = true, isMoving = false, jammed = false, superClosed = false, isOpened = opened, passlocks = arr({}) })
    d.doorOpen = function(s, v) s.opens = (s.opens or 0) + 1; s.rattled_jammed = s.jammed end
    DOORS[#DOORS + 1] = d
    return d
end
local RH = room(300, 0, true)
-- player physics
local VEL, FALL = 0, false
rawset(W.player, "GetVelocity", function() return V(VEL, 0, 0) end)
rawset(W.player, "CharacterMovement", obj({ IsFalling = function() return FALL end }))
local function reset()
    W.cam = V(0, 0, 170); W.yaw = 0; W.paused = false; VEL, FALL = 0, false
    RH.isActive = true; RH:updLig()
    for i = #DOORS, 1, -1 do DOORS[i] = nil end
    W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end return false end
end
local function start(id) W.inbox("test " .. id); W.step(3.6) end
local function calm() W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5) end
local function meter() return F.RUNS().noise and F.RUNS().noise.pct end

W.settings({ enabled = 1, budget_max = 40, big_gap = 0, daily_free = 0, per_minute = 30 }); W.step(2.5)

---------------------------------------------------------------- 93 noise meter
reset(); local DN = door(400, 0, false); local lp, t0 = logpos(), W.sim
start("fn_noise")
check("N1 started", since(lp):find("noise meter: 90 s; the meter fills") and meter() == 0, since(lp))
W.step(3); check("N1 status", W.status():find("\nnoise=%d+|0|6|50"), W.status():match("noise[^\n]*"))
VEL = 800; W.step(2); VEL = 0
check("N2 running fills ~8", meter() and meter() >= 6 and meter() <= 10, meter())
local m = meter(); FALL = true; W.step(0.5); FALL = false; W.step(0.5)
check("N2 landing +8", meter() - m >= 7.5, meter() - m)
m = meter(); DN.isOpened = true; W.step(0.5)
check("N2 door +7", meter() - m >= 6.5, meter() - m)
m = meter(); W.step(6)
check("N3 quiet drains", meter() < m and meter() >= m - 7, tostring(m) .. " -> " .. tostring(meter()))
-- crouch-running is silent
m = meter(); rawset(W.player, "bIsCrouched", true); VEL = 800; W.step(1); VEL = 0; rawset(W.player, "bIsCrouched", false)
check("N3 crouch run silent", meter() <= m, meter())
-- tap
lp, t0 = logpos(), W.sim
W.inbox("fx noise_tap from=host"); W.step(3)
local taps = snds(t0, "Knock"); local cl = snds(t0, "metalClings")
check("N4 tap plays 2-3", #taps + #cl >= 2 and #taps + #cl <= 3, #taps + #cl)
check("N4 tap toward last noise", since(lp):find("toward their last noise") or since(lp):find("behind them"), since(lp))
W.inbox("fx noise_tap from=host"); W.step(1)
check("N4 tap 8 s apart", since(lp):find("taps are 8 s apart"), since(lp))
W.step(2); check("N4 status taps", W.status():find("\nnoise=%d+|%d+|5|50"), W.status():match("noise[^\n]*"))
-- unleash refused below 50 %
W.inbox("fx noise_unleash from=host"); W.step(1)
check("N5 unleash refused low", since(lp):find("the meter is only %d+ %% %(unleash from 50 %%%)") and F.RUNS().noise, since(lp))
-- 80 % -> unleash (HUNT or its fallback), session ends
lp, t0 = logpos(), W.sim
W.inbox("test fn_noise_80"); W.step(3.6)
check("N6 set 80", meter() >= 79, meter())
W.inbox("fx noise_unleash from=host"); W.step(1)
check("N6 unleashed", since(lp):find("UNLEASHED at %d+ %%: ") and not F.RUNS().noise, since(lp))
check("N6 hunt or fallback", since(lp):find("UNLEASHED at %d+ %%: the HUNT") or since(lp):find("HUNT refused"), since(lp))
W.step(6); calm()
W.step(3); check("N6 status gone", not W.status():find("\nnoise="))
-- 95 small: unleash at 80 = bangs at the closed door + flicker + steps, never the HUNT
reset(); local DC = door(600, 0, false); lp, t0 = logpos(), W.sim
start("fn_noise_short")
check("N7 small started", since(lp):find("noise meter %(small%): 90 s"), since(lp))
W.step(3); check("N7 3 taps", W.status():find("\nnoise=%d+|0|3|50"), W.status():match("noise[^\n]*"))
W.inbox("test fn_noise_80"); W.step(3.6)
W.inbox("fx noise_unleash from=host"); W.step(1.5)
check("N7 mid", since(lp):find("UNLEASHED at %d+ %%: 3 bangs at a door 6 m away, 1 light group%(s%) flicker") and not since(lp):find("UNLEASHED at %d+ %%: the HUNT"), since(lp))
check("N7 flickering", lit(RH) == 0 or lit(RH) == 1)
W.step(5)
check("N7 3 bangs", #snds(t0, "crematorDoorBang") == 3, #snds(t0, "crematorDoorBang"))
check("N7 steps off", #snds(t0, "insanityFootstepsFast") == 6, #snds(t0, "insanityFootstepsFast"))
check("N7 lights back", lit(RH) == 1 and since(lp):find("flicker over"), since(lp))
-- end command + fade + panic
lp = logpos(); start("fn_noise"); W.inbox("fx noise_end from=host"); W.step(1)
check("N8 ended quietly", since(lp):find("noise: ended by a haunter") and not F.RUNS().noise, since(lp))
W.inbox("fx noise_tap from=host"); W.step(1)
check("N8 tap without session", since(lp):find("no noise session is running"), since(lp))
lp = logpos(); start("fn_noise_short"); W.step(91)
check("N9 faded", since(lp):find("noise_short: faded at 0 %%"), since(lp))
lp = logpos(); start("fn_noise"); W.inbox("panic"); W.step(0.6)
check("N10 panic", since(lp):find("noise: stopped %(panic%)") and not F.RUNS().noise, since(lp)); W.settings({ enabled = 1 }); W.step(2.5)
-- a throw: held item let go fast
reset(); lp = logpos(); start("fn_noise")
local item = actor("prop_C", 50, 0, 100, { GetVelocity = function() return V(600, 0, 0) end })
rawset(W.player, "grabbing_actor", item); W.step(0.5); rawset(W.player, "grabbing_actor", nil); W.step(0.5)
check("N11 throw +12", meter() >= 11.5, meter())
calm()

---------------------------------------------------------------- 94 shut yourself in
-- S1: knocks at a plain door 20 m away; caught in the open
reset(); local DK = door(2000, 0, false); lp, t0 = logpos(), W.sim
start("fn_shut_in")
check("S1 started", since(lp):find("shut yourself in: 3 knocks at a door 20 m away; 4 s later it searches 20 s"), since(lp))
W.step(1.5); check("S1 3 knocks", #snds(t0, "metalDoorKnock") == 3, #snds(t0, "metalDoorKnock"))
for _ = 1, 40 do W.step(0.5); if since(lp):find("shut_in: caught") then break end end
check("S1 caught in the open", since(lp):find("shut_in: caught %(found them in the open"), since(lp))
check("S1 lights out", lit(RH) == 0, since(lp))
W.step(4)
check("S1 over, lights back", since(lp):find("shut_in over") and lit(RH) == 1 and not F.busy(), since(lp))
check("S1 steps", #snds(t0, "insanityFootstepsMedium") >= 8, #snds(t0, "insanityFootstepsMedium"))
-- S2: hidden behind a closed door (wall at x = 300 with the door in it): it rattles it once and leaves
reset(); DK = door(2000, 0, false); local DH = door(300, 0, false); W.cam = V(0, 0, 170)
W.trace_fn = function(a, b)
    if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end
    if (a.X - 300) * (b.X - 300) < 0 then return true, V(300, a.Y, a.Z) end
    return false
end
lp, t0 = logpos(), W.sim
start("fn_shut_in"); W.step(24.5)
check("S2 rattle", since(lp):find("shut_in: they hid behind a closed door %(%d+%.%d s%): it rattles the door once"), since(lp))
check("S2 jammed during rattle", DH.jammed == true and DH.rattled_jammed == true and DH.opens == 1)
W.step(2.5); check("S2 unjammed", DH.jammed == false)
W.step(4)
check("S2 over", since(lp):find("shut_in over %(they hid: it left%)") and lit(RH) == 1 and not F.busy(), since(lp))
-- S3: a big scare already running: refused
reset(); DK = door(2000, 0, false); lp = logpos()
start("fn_shut_in"); W.inbox("test fn_shut_short"); W.step(3.6)
check("S3 second refused", since(lp):find("not usable now: shut_in is still running"), since(lp))
calm()
check("S3 panic ends big", not F.busy() and since(lp):find("shut_in over"), since(lp))
-- S4: 96 short: 15 s, caught = breath (no lights out)
reset(); DK = door(1600, 0, false); lp, t0 = logpos(), W.sim
start("fn_shut_short")
check("S4 started", since(lp):find("shut yourself in %(short%): 3 knocks at a door 16 m away; 4 s later it searches 15 s"), since(lp))
W.step(16)
check("S4 caught = breath", since(lp):find("shut_short: caught .-a breath"), since(lp))
W.step(4); check("S4 over", not F.busy() and lit(RH) == 1)
-- S5: no door 15-25 m away: a bang behind a wall
reset(); W.trace_fn = function(a, b) return true, V((a.X + b.X) / 2, (a.Y + b.Y) / 2, a.Z) end
lp, t0 = logpos(), W.sim
start("fn_shut_short"); W.step(1.5)
check("S5 wall bangs", since(lp):find("3 bangs behind a wall %d+ m away") and #snds(t0, "crematorDoorBang") == 3, since(lp))
calm()
-- S6: no door, no wall: refused
reset(); W.trace_fn = function() return false end; lp = logpos()
start("fn_shut_in")
check("S6 refused", since(lp):find("no door 15%-25 m away and no wall"), since(lp))
check("S6 no big", not F.busy())

---------------------------------------------------------------- wiring
check("W1 order", F.ORDER[#F.ORDER] == "shut_short" and F.ORDER[#F.ORDER - 3] == "noise")
check("W2 controls not in order", (function() for _, n in ipairs(F.ORDER) do if n:find("^noise_") and n ~= "noise_short" then return false end end return true end)())
check("W3 not random", F.NOT_RANDOM.noise and F.NOT_RANDOM.shut_in and not F.NOT_RANDOM.noise_short)
check("W4 prices", F.EFFECTS.noise.cost == 6 and F.EFFECTS.shut_in.cost == 9 and F.EFFECTS.noise_short.cost == 4 and F.EFFECTS.shut_short.cost == 5
    and F.EFFECTS.noise_tap.cost == 1 and F.EFFECTS.noise_unleash.cost == 2 and F.EFFECTS.noise_end.cost == 0)
check("W5 no errors", #W.errors == 0, table.concat(W.errors, "\n"))

P(string.format("RESULT10: %d passed, %d failed", passes, fails))
