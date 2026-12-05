-- batch 9: 89 night_shift, 90 friend_turns, 91 night_hour, 92 friend_glance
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
local function pts(who) local l = W.hlog(); local v; for n in l:gmatch("%[Spook Points of " .. who:gsub("%p", "%%%0") .. " (%d+)/") do v = tonumber(n) end return v end
local function s2d(t0, sub) local n = 0 for _, s in ipairs(W.sounds2d) do if s.t > t0 and s.cue:find(sub) then n = n + 1 end end return n end
local function lit(r) local n = 0 for _, l in ipairs(r.ls) do if l.on then n = n + 1 end end return n end
local RH = room(300, 0, true)
W.gm.usesp_light = true; W.gm.usesp_calc = true; W.gm.usesp_downl = true; W.gm.usesp_coords = true; W.gm.usesp_play = true
W.gm.setPower = function(s, a, b, c, d, e) s.usesp_light = e end
-- a Kerfur 5 m away
local function kerfur(x, y, t)
    local k = actor("kerfurOmega_C", x, y, 0, t or {})
    k.anim = obj({ customLookAt = false, isFace = false })
    k.lifeLight = obj({ LightColor = { R = 255, G = 156, B = 255, A = 255 }, Intensity = 100 })
    k.lifeLight.SetLightColor = function(s, c) s.LightColor = c end
    k.lifeLight.SetIntensity = function(s, i) s.Intensity = i end
    k.faceMaterialIndex = 1
    k.Mesh = obj({ SetMaterial = function(s, i, m) k.mat = m end })
    k.setFace = function(s) s.faced = (s.faced or 0) + 1; s.mat = "normal"; s.anim.isFace = false end
    return k
end
local K = kerfur(500, 0)
local KERFS = {}
W.classes.kerfurOmega_C = KERFS
local function reset()
    W.cam = V(0, 0, 170); W.yaw = 0; W.paused = false
    RH.isActive = true; RH:updLig(); W.gm.usesp_light = true
    K.anim.customLookAt = false; K.mat = nil; K.faced = 0; K.kill = false; K.remoteControl = false; K.isSpooky = false
    K.lifeLight.LightColor = { R = 255, G = 156, B = 255, A = 255 }; K.lifeLight.Intensity = 100
    KERFS[1] = K
    W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end return false end
end
local function idle(name) check(name .. ": not busy", not F.busy() and not F.RUNS().friend) end
local function start(id) W.inbox("test " .. id); W.step(3.6) end
local function calm() W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5) end

W.settings({ enabled = 1, budget_max = 40, big_gap = 0, daily_free = 0, per_minute = 30 }); W.step(2.5)

---------------------------------------------------------------- 89 night shift
-- N1: test 60 s: chime, discount -1 on a Discord scare, pool-only and night shift itself not discounted
reset(); local lp, t0 = logpos(), W.sim
start("fn_night_shift")
check("N1 started + chime", since(lp):find("night shift: 60 s, every scare costs 1 less") and s2d(t0, "gclock_chime") == 1, since(lp))
W.step(3); check("N1 status", W.status():find("nightshift=%d+|1"), W.status():match("night[^\n]*"))
W.inbox("fx breath from=discord:amy#1"); W.step(1)
local b1 = pts("u1")
W.inbox("fx echo from=discord:amy#1"); W.step(1)
check("N1 echo 8 -> 7", pts("u1") == b1 - 7 and since(lp):find("night shift: 7 instead of 8"), tostring(b1) .. " " .. tostring(pts("u1")) .. since(lp))
check("N1 price rules", F.price("lying_guide", 8, "discord:x") == 7 and F.price("clatter", 1, "discord:x") == 1 and F.price("night_hour", 11, "discord:x") == 11
    and F.price("long_night", 18, "discord:x") == 18 and F.price("tease_servers", 3, "discord:x") == 3 and F.price("noise_tap", 2, "discord:x") == 2 and F.price("echo", 8, "test") == 8)
-- N2: the shift ends: chime again, Haunt's held dark ended, discount gone, a breath 20-40 s later
W.inbox("fx power from=host"); W.step(0.6)
check("N2 power cut held", W.gm.usesp_light == false)
local t1 = W.sim
W.step(60)
check("N2 ended calm", since(lp):find("night_shift: 60 s shift over %(6 AM chime, %d dark thing%(s%) ended%)") and s2d(t1, "gclock_chime") == 1, since(lp))
check("N2 dark ended", W.gm.usesp_light == true)
check("N2 discount gone", F.price("echo", 8, "discord:x") == 8 and not W.status():find("nightshift="))
W.step(42)
check("N2 breath after", since(lp):find("night_shift: %d+ s after the shift, a breath behind them"), since(lp))
-- N3: PANIC: no chime, no breath, discount gone at once
reset(); lp, t0 = logpos(), W.sim
start("fn_night_shift"); W.inbox("panic"); W.step(0.6)
check("N3 panic", since(lp):find("night_shift: stopped %(panic%) %(no chime, discount gone%)") and F.price("echo", 8, "discord:x") == 8, since(lp))
W.settings({ enabled = 1 }); W.step(45)
check("N3 no breath, one chime", not since(lp):find("a breath behind them") and s2d(t0, "gclock_chime") == 1); calm()
-- N4: pool only from Discord: a single buyer refused, a pot buys it (14), not discounted
reset(); lp = logpos()
W.inbox("fx night_shift from=discord:amy#1"); W.step(1)
check("N4 single refused", since(lp):find("pool%-only"), since(lp))
W.inbox("fx night_shift from=discord:pot pot=discord:amy#1~7,discord:bob#2~7"); W.step(1)
check("N4 pot bought", F.ns_on() and since(lp):find("night shift: 180 s"), since(lp))
W.step(3); check("N4 pool running", W.status():find("pooled=night_shift|1|"), W.status():match("pooled[^\n]*"))
calm()
-- N5: 91 short: 30 s test
reset(); lp = logpos()
start("fn_night_hour"); W.step(31)
check("N5 short over", since(lp):find("night_hour: 30 s shift over"), since(lp)); W.step(22)
check("N5 breath", since(lp):find("night_hour: %d+ s after the shift, a breath"), since(lp))

---------------------------------------------------------------- 90 the friend turns
-- F1: lights out, head turns to the camera, face + red light, one step at 60 %, then everything back
reset(); lp, t0 = logpos(), W.sim
start("fn_friend_turns")
check("F1 started", since(lp):find("the friend turns: a Kerfur 5 m away turns its head to them for %d+ s %(1 light group%(s%) off, face changed, red light%)"), since(lp))
check("F1 dark + look + face + red", lit(RH) == 0 and K.anim.customLookAt == true and K.anim.lookAt and K.anim.lookAt.X == 0 and K.mat and K.mat.path and K.mat.path:find("Inst_kerfusFace_") and K.lifeLight.LightColor.R == 1 and K.lifeLight.LightColor.G == 0)
check("F1 never spooky", not K.isSpooky)
W.cam = V(0, 100, 170); W.step(0.5)
check("F1 follows the camera", K.anim.lookAt.Y == 100)
W.step(13)
check("F1 one step", #snds(t0, "insanityFootstepsMedium") == 1, #snds(t0, "insanityFootstepsMedium"))
check("F1 back to normal", since(lp):find("friend_turns: %d+ s over, lights back, Kerfur back to normal") and K.anim.customLookAt == false and K.faced == 1 and K.lifeLight.Intensity == 100 and K.lifeLight.LightColor.G == 156 and lit(RH) == 1, since(lp)); idle("F1")
-- F2: lights switched back on early: restored at once
reset(); lp = logpos()
start("fn_friend_turns"); W.inbox("panic"); W.step(0.6)
check("F2 panic restores", K.anim.customLookAt == false and K.faced == 1 and lit(RH) == 1 and since(lp):find("friend_turns: stopped %(panic%)"), since(lp)); idle("F2")
W.settings({ enabled = 1 }); W.step(2.5)
-- F3: no Kerfur / busy Kerfur (remote control, spooky, killed) / out of sight -> refused
reset(); KERFS[1] = nil; lp = logpos()
start("fn_friend_turns")
check("F3 none refused", since(lp):find("no Kerfur near"), since(lp))
for _, f in ipairs({ "remoteControl", "isSpooky", "kill" }) do
    reset(); K[f] = true; lp = logpos(); start("fn_friend_turns")
    check("F3 " .. f .. " refused", since(lp):find("no Kerfur near"), since(lp))
end
reset(); W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end return true, V(250, 0, 170) end
lp = logpos(); start("fn_friend_turns")
check("F3 wall refused", since(lp):find("no Kerfur near"), since(lp))
reset(); K.at = V(2000, 0, 0); lp = logpos(); start("fn_friend_turns")
check("F3 far refused", since(lp):find("no Kerfur near"), since(lp)); K.at = V(500, 0, 0)
-- F4: level change: forget (nothing touched)
reset(); lp = logpos(); start("fn_friend_turns"); local fc = K.faced; F.stop("level change", true)
check("F4 forget", K.faced == fc and not F.RUNS().friend, since(lp))
-- F5: 92 glance: 4 s, lights and face untouched, red light, back
reset(); lp, t0 = logpos(), W.sim
start("fn_friend_glance")
check("F5 glance", since(lp):find("the friend glances: a Kerfur 5 m away turns its head to them for 4 s %(lights left as they are%)") and lit(RH) == 1 and K.mat == nil and K.anim.customLookAt == true, since(lp))
W.step(4.5)
check("F5 back", K.anim.customLookAt == false and K.lifeLight.Intensity == 100 and K.faced == 0 and #snds(t0, "insanityFootstepsMedium") == 0, since(lp)); idle("F5")
-- F6: running twice refused; Kerfur removed mid-way
reset(); lp = logpos(); start("fn_friend_turns")
local okr, mr = __EFFECTS.friend_turns.run(nil, true)
check("F6 second refused", not okr and tostring(mr):find("already staring"), mr)
K._dead = true; W.step(0.5)
check("F6 gone", since(lp):find("friend_turns: the Kerfur is gone") and lit(RH) == 1, since(lp)); K._dead = nil; idle("F6")

---------------------------------------------------------------- prices, menus
check("M1 prices", __EFFECTS.night_shift.cost == 14 and __EFFECTS.friend_turns.cost == 5 and __EFFECTS.night_hour.cost == 11 and __EFFECTS.friend_glance.cost == 2)
check("M2 not random", F.NOT_RANDOM.night_shift and F.NOT_RANDOM.night_hour)
local okb, eb = pcall(__FM.build); check("M3 build", okb, eb); pcall(__FM.fill_tests)
local function on(page, fx) local n = 0 for _, r in ipairs(__FM.pages[page].rows) do if r.test and r.test.fx == fx then n = n + 1 end end return n end
local function anyp(fx) local n = 0 for p in pairs(__FM.pages) do if p:match("^tc") then n = n + on(p, fx) end end return n end
check("M4 test rows", anyp("night_shift") == 1 and anyp("friend_turns") == 1 and anyp("night_hour") == 1 and anyp("friend_glance") == 1,
    anyp("night_shift") .. anyp("friend_turns") .. anyp("night_hour") .. anyp("friend_glance"))
local errs = {}
for line in W.hlog():gmatch("[^\n]+") do
    if (line:find("night") or line:find("friend") or line:find("fnaf")) and (line:find("ERROR") or line:find("check failed")) then errs[#errs + 1] = line end end
check("E1 no ERROR", #errs == 0, table.concat(errs, "\n"))
check("E2 no UE4SS timers", W.ue_timers == 0)
P(string.format("RESULT9: %d passed, %d failed", passes, fails))
