-- batch 8: 85 toy, 86 showtime, 87 toy_small, 88 showtime_short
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
-- flashlight: a beam from the camera; aim = a point it points at (nil = straight ahead, level)
local LR = obj({ vis = true })
LR.SetVisibility = function(s, v) s.vis = v end; LR.IsVisible = function(s) return s.vis end
LR.K2_GetComponentLocation = function() return W.cam end
local AIM = nil
LR.GetForwardVector = function()
    if not AIM then return V(math.cos(math.rad(W.yaw)), math.sin(math.rad(W.yaw)), 0) end
    local d = math.sqrt((AIM.X - W.cam.X) ^ 2 + (AIM.Y - W.cam.Y) ^ 2 + (AIM.Z - W.cam.Z) ^ 2)
    return V((AIM.X - W.cam.X) / d, (AIM.Y - W.cam.Y) / d, (AIM.Z - W.cam.Z) / d)
end
W.player.light_R = LR; W.player.flashlight = true
W.player.dropGrabObject = function(s) s.dropped = (s.dropped or 0) + 1; s.grabbing_actor = nil end
-- the game's prop spawn
local PROPS = {}
W.gm.spawnPropThroughGamemode = function(self, name, tr, n, out)
    local a = actor("prop_C", tr.Translation.X, tr.Translation.Y, tr.Translation.Z, { item = name, moves = 0 })
    a.StaticMesh = obj({ SetSimulatePhysics = function(s, v) a.phys = v end, AddImpulse = function(s, imp) a.imp = imp end })
    a.setPropProps = function(s, st, fr, ac, sl) s.sleep = sl end
    a.setIgnoreSave = function(s, v) s.ignoreSav = v end
    a.name = obj({ ToString = function() return name end })
    a.K2_SetActorLocationAndRotation = function(s, to, rot) s.at = V(to.X, to.Y, to.Z); s.moves = s.moves + 1; s.yaw = rot.Yaw end
    a.K2_DestroyActor = function(s) s._dead = true end
    PROPS[#PROPS + 1] = a; W.actors[#W.actors + 1] = a
    out[1] = a
end
local GENS = {}
W.classes.generator_C = GENS
local RH = room(200, 0, true)        -- lit room 2 m from the player
local DOOR = actor("door_C", 800, 100, 0, { isOpened = false })
local GEN = actor("generator_C", -5000, 0, 0, { IsBroken = false })
W.gm.usesp_light = true; W.gm.usesp_calc = true; W.gm.usesp_downl = true; W.gm.usesp_coords = true; W.gm.usesp_play = true
W.gm.setPower = function(s, a, b, c, d, e) s.usesp_light = e; s.powercalls = (s.powercalls or 0) + 1 end
local function reset()
    W.cam = V(0, 0, 170); W.yaw = 0; W.paused = false
    RH.isActive = true; RH:updLig(); LR.vis = true; W.player.flashlight = true; W.player.grabbing_actor = nil; AIM = nil
    W.gm.usesp_light = true; GEN.IsBroken = false
    for i = #DOORS, 1, -1 do DOORS[i] = nil end
    for i = #GENS, 1, -1 do GENS[i] = nil end
    -- open floor everywhere; down traces hit the floor (Z 0)
    W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end return false end
end
local function doll() return PROPS[#PROPS] end
local function idle(name) check(name .. ": not busy", not F.busy() and not F.RUNS().toy and not F.RUNS().show) end
local function start(id) W.inbox("test " .. id); W.step(3.6) end
local function calm() W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5) end
local function alive(cls) local n = 0 for _, a in ipairs(W.actors) do if not a._dead and (not cls or (a.cls or ""):find(cls)) then n = n + 1 end end return n end

W.settings({ enabled = 1, budget_max = 40, big_gap = 0 }); W.step(2.5)

---------------------------------------------------------------- 85 toy
-- T1: spawned 8-10 m in front, sleeping + never saved; creeps closer while the flashlight is off, reaches them: sting
reset(); LR.vis = false; W.player.flashlight = false; local lp, t0 = logpos(), W.sim
start("fn_toy")
local d = doll()
check("T1 started", since(lp):find("toy in the dark: a toy on the floor %d+ m away"), since(lp))
check("T1 keldoll 8-10 m in front", d and d.item == "keldoll" and hd(d.at, W.cam) >= 790 and hd(d.at, W.cam) <= 1010 and math.abs(math.deg(math.atan(d.at.Y, d.at.X))) <= 61, d and hd(d.at, W.cam))
check("T1 sleeping + ignoreSave", d and d.sleep == true and d.ignoreSav == true)
local d0 = hd(d.at, W.cam)
W.step(4)
check("T1 crept closer", d.moves >= 1 and hd(d.at, W.cam) < d0 - 100, d.moves .. " " .. hd(d.at, W.cam))
W.yaw = 180; W.step(4); W.yaw = 0   -- looking away: moves every 1.5 s
W.step(30)
check("T1 reached + sting", since(lp):find("toy: reached them: sting"), since(lp))
check("T1 doll gone", d._dead == true); idle("T1")
-- T2: flashlight on it 3 s: knocked over (physics + impulse, wood impact), gone 2 s later
reset(); lp, t0 = logpos(), W.sim
start("fn_toy"); d = doll(); AIM = V(d.at.X, d.at.Y, d.at.Z + 15)
W.step(3.5)
check("T2 falls", d.phys == true and d.imp ~= nil and #snds(t0, "softImpact_wood") == 1 and since(lp):find("toy: the flashlight held it 3%.%d s: it falls over"), since(lp))
check("T2 did not move while lit", d.moves == 0, d.moves)
W.step(2.3)
check("T2 gone, they win", d._dead == true and since(lp):find("toy: knocked over by the flashlight %(they win%)"), since(lp)); idle("T2")
-- T3: beam pointed away (30 deg off) or off: never knocked over; lit time adds up across gaps
reset(); lp = logpos()
start("fn_toy"); d = doll(); AIM = V(d.at.X - 300, d.at.Y + 600, d.at.Z)
W.step(2)
check("T3 wide beam ignored", not d.phys and F.RUNS().toy and F.RUNS().toy.lit == 0)
calm(); idle("T3")
-- T4: a wall between beam and toy blocks the light
reset(); lp = logpos()
start("fn_toy"); d = doll(); AIM = V(d.at.X, d.at.Y, d.at.Z + 15)
W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end
    if a.Z > 160 then return true, V((a.X + b.X) / 2, (a.Y + b.Y) / 2, b.Z) end return false end
local lit0 = F.RUNS().toy.lit
W.step(4)
check("T4 wall blocks the beam", not d.phys and F.RUNS().toy.lit == lit0, F.RUNS().toy and F.RUNS().toy.lit)
calm(); idle("T4")
-- T5: picked up: dropped, gone, quiet sting
reset(); LR.vis = false; lp = logpos()
start("fn_toy"); d = doll(); W.player.grabbing_actor = d; W.step(0.5)
check("T5 picked up", W.player.dropped and d._dead and since(lp):find("toy: picked up: dropped, gone, a quiet sting"), since(lp)); idle("T5")
-- T6: too bright refused (not test); no floor refused
reset(); lp = logpos()
local okr, mr = __EFFECTS.toy.run(nil, false)
check("T6 too bright", not okr and tostring(mr):find("too bright"), mr)
W.trace_fn = function() return true, V(0, 0, 0) end
okr, mr = __EFFECTS.toy.run(nil, true)
check("T6b no floor", not okr and tostring(mr):find("no open floor"), mr); idle("T6")
-- T7: PANIC removes it; 60 s cap
reset(); LR.vis = false; lp = logpos()
start("fn_toy"); d = doll(); W.inbox("panic"); W.step(0.6)
check("T7 panic", d._dead and since(lp):find("toy: stopped %(panic%)"), since(lp)); idle("T7")
W.settings({ enabled = 1 }); W.step(2.5)
reset(); LR.vis = false; W.settings({ fn_toy_cap = 20 }); lp = logpos()
start("fn_toy"); d = doll()
W.trace_fn = function(a, b) if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, V(a.X, a.Y, 0) end return true, b end   -- every step blocked
W.step(21)
check("T7b cap: fading, not gone at once (1.9.78)", not d._dead, since(lp))
W.step(2.5)
check("T7b cap", d._dead and d.moves == 0 and since(lp):find("toy: 20 s cap: gone unseen"), since(lp))
check("T7b cap: shadow smoke (1.9.78)", since(lp):find("toy's time is up: vanished in shadow smoke", 1, true), since(lp)); idle("T7b")
W.settings({ fn_toy_cap = 60 })
-- T8: 87 small: 6-8 m, 1.5 s of light, reaching = a breath
reset(); LR.vis = false; lp = logpos()
start("fn_toy_small"); d = doll()
check("T8 small 6-8 m", hd(d.at, W.cam) >= 590 and hd(d.at, W.cam) <= 810, hd(d.at, W.cam))
W.step(28)
check("T8 small reached = breath", since(lp):find("toy_small: reached them: a breath") or since(lp):find("toy_small: 30 s cap"), since(lp)); idle("T8")
reset(); lp = logpos()
start("fn_toy_small"); d = doll(); AIM = V(d.at.X, d.at.Y, d.at.Z + 15); W.step(2)
check("T8b small falls after 1.5 s", d.phys == true, since(lp)); W.step(2.5); idle("T8b")

---------------------------------------------------------------- 86 showtime
-- S1: a door 8 m ahead: own power cut, 12 notes at its near side, eyes, quiet, sting, power back
reset(); DOORS[1] = DOOR; lp, t0 = logpos(), W.sim
start("fn_showtime")
check("S1 started", since(lp):find("showtime: power cut, a 12%-note tune from a doorway 8 m away, then a sting"), since(lp))
check("S1 power off", W.gm.usesp_light == false)
W.step(2)
check("S1 eyes", alive("eyer") == 1 and since(lp):find("showtime: eyes at a doorway"), since(lp))
W.step(6)
local notes = snds(t0, "gclock_bell")
local okp = #notes == 12
for i, s in ipairs(notes) do local want = 0.9 * 2 ^ (({ 0, 4, 7, 12, 11, 7, 4, 5, 2, 7, 4, 0 })[i] / 12); if math.abs((s.pitch or 0) - want) > 0.001 then okp = false end end
check("S1 12 notes, pitches", okp, #notes)
check("S1 notes at the near side", notes[1] and hd(notes[1].at, DOOR.at) <= 61 and hd(notes[1].at, W.cam) < hd(DOOR.at, W.cam), notes[1] and hd(notes[1].at, DOOR.at))
local gaps = {}; for i = 2, #notes do gaps[#gaps + 1] = notes[i].t - notes[i - 1].t end
check("S1 last gaps slow", gaps[11] and gaps[11] > gaps[1] + 0.25 and gaps[9] < gaps[10] and gaps[10] < gaps[11], table.concat(gaps, ","))
W.step(4)
check("S1 sting + eyes gone", since(lp):find("showtime: 3 s quiet, then sting") and alive("eyer") == 0, since(lp))
W.step(1.5)
check("S1 power back", W.gm.usesp_light == true and since(lp):find("showtime: over %(12 notes%), power back"), since(lp))
check("S1 room back on", lit(RH) == 1); idle("S1")
-- S2: no door: open floor; base already dark (generator down): no cut made
reset(); GENS[1] = GEN; GEN.IsBroken = true; lp = logpos(); local pc0 = W.gm.powercalls or 0
start("fn_showtime")
check("S2 generator down, open floor", since(lp):find("showtime: the generator is down, a 12%-note tune from open floor"), since(lp))
W.step(14)
check("S2 no power calls", (W.gm.powercalls or 0) == pc0 and since(lp):find("dark stays as it was"), since(lp)); idle("S2")
-- S3: PANIC mid-tune: eyes gone, power back, notes stop
reset(); DOORS[1] = DOOR; lp, t0 = logpos(), W.sim
start("fn_showtime"); W.step(3); W.inbox("panic"); W.step(0.6)
local nn = #snds(t0, "gclock_bell")
check("S3 panic", W.gm.usesp_light == true and alive("eyer") == 0 and since(lp):find("showtime: stopped %(panic%)"), since(lp))
W.step(8); check("S3 tune stopped", #snds(t0, "gclock_bell") == nn); idle("S3")
W.settings({ enabled = 1 }); W.step(2.5)
-- S4: a big scare running: refused; power already cut by someone else: no own cut, theirs untouched
reset(); lp = logpos()
local okc = __EFFECTS.power.run(nil, true)
local okr2, mr2 = __EFFECTS.showtime.run(nil, true)
check("S4 runs in someone else's cut", okc and okr2 and (tostring(mr2):find("a power cut is already running") or tostring(mr2):find("lights are off on the panel")), mr2)
W.step(8)
check("S4 their cut untouched", not since(lp):find("power back %(showtime"), since(lp)); W.step(8); idle("S4")
calm()
-- S5: 88 short: 7 notes, no sting, power back
reset(); DOORS[1] = DOOR; lp, t0 = logpos(), W.sim
start("fn_showtime_short"); W.step(8)
check("S5 7 notes", #snds(t0, "gclock_bell") == 7, #snds(t0, "gclock_bell"))
W.step(3)
check("S5 over, no sting, power back", since(lp):find("showtime_short: tune over %(7 notes%), eyes gone, power back") and not since(lp):find("then sting") and W.gm.usesp_light == true and alive("eyer") == 0, since(lp)); idle("S5")
-- S6: running twice refused
reset(); lp = logpos()
start("fn_showtime"); local okr3, mr3 = __EFFECTS.showtime.run(nil, true)
check("S6 second refused", not okr3 and tostring(mr3):find("already running"), mr3); calm(); idle("S6")
-- S7: level change (forget): nothing touched, state cleared
reset(); lp = logpos()
start("fn_showtime"); F.stop("level change", true)
check("S7 forget clears", not F.RUNS().show and since(lp):find("showtime: stopped %(level change%)"), since(lp))
W.gm.usesp_light = true

---------------------------------------------------------------- prices, menus
check("M1 prices", __EFFECTS.toy.cost == 7 and __EFFECTS.showtime.cost == 10 and __EFFECTS.toy_small.cost == 4 and __EFFECTS.showtime_short.cost == 6)
local okb, eb = pcall(__FM.build); check("M2 build", okb, eb); pcall(__FM.fill_tests)
local function on(page, fx) local n = 0 for _, r in ipairs(__FM.pages[page].rows) do if r.test and r.test.fx == fx then n = n + 1 end end return n end
local function anyp(fx) local n = 0 for p in pairs(__FM.pages) do if p:match("^tc") then n = n + on(p, fx) end end return n end
check("M3 test rows", anyp("toy") == 1 and anyp("showtime") == 1 and anyp("toy_small") == 1 and anyp("showtime_short") == 1)
local errs = {}
for line in W.hlog():gmatch("[^\n]+") do
    if (line:find("toy") or line:find("showtime") or line:find("fnaf")) and (line:find("ERROR") or line:find("check failed")) then errs[#errs + 1] = line end end
check("E1 no ERROR", #errs == 0, table.concat(errs, "\n"))
check("E2 no UE4SS timers", W.ue_timers == 0)
P(string.format("RESULT8: %d passed, %d failed", passes, fails))
