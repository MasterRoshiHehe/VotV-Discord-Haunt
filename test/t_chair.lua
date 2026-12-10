-- Offline test: Sikke in a chair (1.9.87). Run: python run.py <Scripts> test/t_chair.lua test/fnaf_harness.lua
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra)
    if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local SK = HAUNT_SIKKE
check("sikke loaded", SK ~= nil)
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
-- body + voice stand-ins (the real ones need the game's mesh/media classes)
local bodies, says = {}, {}
SK.body_spawn = function(at, yaw, clips, tag)
    local a = obj({ at = at }); a.K2_GetActorLocation = function(x) return x.at end; a.K2_DestroyActor = function(x) x._dead = true end
    a.K2_GetActorRotation = function() return { Pitch = 0, Yaw = yaw, Roll = 0 } end
    a.K2_SetActorLocationAndRotation = function(x, p) x.at = p end
    local b = { a = a, first = { [clips[1]] = 0 }, poses = {}, tag = tag, at = at, yaw = yaw, clip = clips[1] }
    bodies[#bodies + 1] = b
    return b
end
SK.say = function(name, at, vol) says[#says + 1] = { name = name, at = at, vol = vol, t = W.sim }; return true end
local function cls(name) return obj({ GetClass = function() return obj({ GetFName = function() return obj({ ToString = function() return name end }) end }) end }) end
local function sitbox(x, y, z, yaw, parent, upz)
    local par = cls(parent or "prop_sitChair_C")
    local sb = cls("sitBox_C")
    setmetatable(sb, nil)
    sb.loc = V(x, y, z); sb.yaw = yaw or 0
    sb.K2_GetActorLocation = function(s) return s.loc end
    sb.K2_GetActorRotation = function(s) return { Pitch = 0, Yaw = s.yaw, Roll = 0 } end
    sb.GetActorUpVector = function() return V(0, 0, upz or 1) end
    sb.GetParentActor = function() return par end
    sb.IsValid = function(s) return not rawget(s, "_dead") end
    sb.GetAddress = function(s) return tostring(s):sub(8) end
    return obj(sb)
end
local lamp_calls = { off = 0 }
local lamp = obj({ K2_GetActorLocation = function() return V(0, 0, 300) end, setActive = function(_, on) if not on then lamp_calls.off = lamp_calls.off + 1 end end })
local root = obj({ isActive = true, hasPower = true, lights = obj({ GetArrayNum = function() return 1 end, [1] = lamp }),
    ambs = obj({ GetArrayNum = function() return 0 end }), updLig = function() lamp_calls.upd = (lamp_calls.upd or 0) + 1 end })
W.trace_fn = function() return false end   -- open room, nothing blocks
W.settings({ enabled = 1 }); W.step(1)

-- C1 no seats: refused, nothing charged
W.classes = { trigger_lightRoot_C = { root } }
local lp = logpos()
W.inbox("test sk_t_chair"); W.step(4)
check("C1 refused without seats", since(lp):find("no seat") ~= nil, since(lp))
check("C1 no body", #bodies == 0)

-- C2 a seat in view, one behind, a swing behind, a tipped chair behind: sits on the one behind
W.cam = V(0, 0, 170); W.yaw = 0
local front = sitbox(500, 0, 45, 180)
local back = sitbox(-500, 0, 45, 0)
local swing = sitbox(-300, 100, 45, 0, "prop_sitSwingSeat_C")
local tipped = sitbox(-300, -100, 45, 0, nil, 0.2)
W.classes = { trigger_lightRoot_C = { root }, sitBox_C = { front, swing, tipped, back } }
lp = logpos()
W.inbox("test sk_t_chair"); W.step(4)
local log2 = since(lp)
check("C2 one body", #bodies == 1, #bodies)
local b = bodies[1]; if not b then P(log2); P("FAILS so far " .. fails); return end
check("C2 on the seat behind", b and b.at.X == -500 and b.at.Y == 0 and b.at.Z == 45, b and (b.at.X .. "," .. b.at.Y))
check("C2 faces the seat's way", b and b.yaw == 0)
check("C2 a sit pose", b and (b.clip == "sit1" or b.clip == "sit2" or b.clip == "sit3"), b and b.clip)
check("C2 placement logged", log2:find("Sikke sits on prop_sitChair_C") ~= nil and log2:find("player's room") ~= nil, log2)
P(log2); W.step(5)
check("C2 stays while not looked at", b and not b.a._dead and #says == 0)

-- C3 looked at: lights flicker, dark, a 'no', smoke, lights back
W.yaw = 180
local t0 = W.sim
W.step(0.6)
check("C3 still there during the flicker", not b.a._dead)
check("C3 lights flickering", lamp_calls.off > 0, lamp_calls.off)
W.step(1.0)
check("C3 a 'no' line", #says == 1 and says[1].name:match("^no%d$") ~= nil, says[1] and says[1].name)
check("C3 'no' at his head", says[1] and math.abs(says[1].at.Z - 125) < 1, says[1] and says[1].at.Z)
check("C3 body gone", b.a._dead == true)
W.step(2)
check("C3 lights back (updLig)", (lamp_calls.upd or 0) >= 1, lamp_calls.upd)
check("C3 over", since(lp):find("lights back, over") ~= nil)

-- C4 dark room, no flashlight: gone at once with a 'no'
root.isActive = false
bodies, says = {}, {}
W.yaw = 0
W.inbox("test sk_t_chair"); W.step(4)
local b4 = bodies[1]
check("C4 sits", b4 ~= nil)
lp = logpos()
W.yaw = 180; W.step(0.5)
check("C4 gone without flicker", b4 and b4.a._dead and #says == 1, since(lp))
check("C4 log says no light", since(lp):find("no light on") ~= nil)

-- C5 every seat in view: waits, sits once the player looks away
root.isActive = true
W.step(5)
bodies, says = {}, {}
W.classes = { trigger_lightRoot_C = { root }, sitBox_C = { front } }
W.yaw = 0
lp = logpos()
W.inbox("test sk_t_chair"); W.step(4)
check("C5 waits (no body yet)", #bodies == 0 and since(lp):find("waiting for the player to look away") ~= nil, since(lp))
W.yaw = 180; W.step(1)
check("C5 sits after looking away", #bodies == 1 and bodies[1].at.X == 500)
-- C6 PANIC/stop cleans up
W.inbox("panic"); W.step(1)
check("C6 body removed on stop", bodies[1].a._dead == true)

P(string.format("RESULT: %d passed, %d failed", passes, fails))
