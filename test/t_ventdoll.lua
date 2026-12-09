-- Haunt 1.9.77 vent doll vs People Multipack grilles (standalone, mocks UE). Usage: lua5.4 t_ventdoll.lua <path to more.lua>
-- A mounted grille (prop_vent_C, valid PM_VentAnchor, static=true) over the chosen vent must refuse the scare
-- (run returns false = main.lua charges nothing); a knocked-off grille or a vanilla vent prop must not.
local now, T = 0, {}
os.clock = function() return now end
local function vec(x, y, z) return { X = x, Y = y, Z = z } end
local function name(s) return { GetFName = function() return { ToString = function() return s end } end } end
local VENT = vec(300, 0, 400)   -- bottom of a flat ceiling vent mesh, 2.3 m above the eyes, 3 m away
local mesh = { IsValid = function() return true end, StaticMesh = setmetatable({ IsValid = function() return true end }, { __index = name("base3vents_vent1") }) }
local classes = {}
function FindAllOf(c) if c == "StaticMeshComponent" then return { mesh } end return classes[c] end
local ksl = { GetComponentBounds = function(_, c, o, e) o.X, o.Y, o.Z = VENT.X, VENT.Y, VENT.Z + 5; e.X, e.Y, e.Z = 40, 40, 5 end }
local kml = { MakeRotFromXZ = function() return { Pitch = 0, Yaw = 0, Roll = 0 } end }
function StaticFindObject(p) if p:find("KismetSystem") then return ksl end return kml end
function FName(s) return s end
local spawned = 0
local gm = { spawnPropThroughGamemode = function(_, n, tr, k, out) spawned = spawned + 1
    out[1] = { dead = false, StaticMesh = { SetSimulatePhysics = function() end, SetCollisionEnabled = function() end },
        setIgnoreSave = function() end, K2_SetActorLocationAndRotation = function() end, K2_DestroyActor = function(a) a.dead = true end } end }
local cm = { GetCameraLocation = function() return vec(0, 0, 170) end, GetCameraRotation = function() return { Pitch = 0, Yaw = 180, Roll = 0 } end }
local S = { vd_ceiling = 0 }
local H = { S = S, log = function() end,
    valid = function(x) return x ~= nil and not x.dead end,
    camera = function() return vec(0, 0, 170), 0 end,
    trace = function() return false end,
    loc = function(a) return a.loc end,
    dist = function(a, b) local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z; return math.sqrt(dx * dx + dy * dy + dz * dz) end,
    after = function(s, fn) T[#T + 1] = fn end, gamemode = function() return gm end,
    first = function() return { PlayerCameraManager = cm } end, indoors = function() return true end }
local M = dofile(arg[1])
for _, d in ipairs(M.DEFS) do if S[d.key] == nil then S[d.key] = d.def end end
M.init(H)
local fails = 0
local function check(c, m) if c then print("ok: " .. m) else fails = fails + 1; print("FAIL: " .. m) end end
local function grille(anchor, static) return { loc = vec(VENT.X, VENT.Y, VENT.Z + 2), static = static,
    PM_VentAnchor = anchor and { IsValid = function() return true end } or nil } end
local function try(list)
    classes.prop_vent_C = list; spawned = 0; T = {}
    local ok, msg = M.EFFECTS.vent_doll.run({}, false)
    if ok then M.EFFECTS.vent_doll.stop("test") end
    return ok, tostring(msg)
end
local ok, msg = try(nil)
check(ok and spawned == 1, "no Multipack: doll comes out of the vent (" .. msg .. ")")
ok, msg = try({ grille(true, true) })
check(not ok and spawned == 0 and msg:find("grille"), "mounted grille: refused, nothing spawned (" .. msg .. ")")
ok, msg = try({ grille(true, false) })
check(ok and spawned == 1, "grille knocked off (static=false): doll comes out")
ok, msg = try({ grille(false, true) })
check(ok and spawned == 1, "vanilla prop_vent (no PM_VentAnchor): doll comes out")
local far = grille(true, true); far.loc = vec(3000, 0, 400)
ok, msg = try({ far })
check(ok and spawned == 1, "mounted grille 27 m away from the chosen vent: doll still comes out")
S.vd_grille = 0
ok, msg = try({ grille(true, true) })
check(ok, "block radius 0 = check off")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
