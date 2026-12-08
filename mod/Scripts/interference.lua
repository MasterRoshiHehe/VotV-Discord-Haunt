-- Haunt scare 42 "interference" (docs/TALL-FIGURE.md, spoilers). Loaded by main.lua (require "interference").
-- A tall figure appears OUTSIDE the player's view within a radius (indoors: behind them in the room, or in another
-- room), stands still, never moves while watched and never touches the player. A static loop starts quiet and rises
-- while the player holds eye contact; it lingers a little after they look away. After enough eye contact (or when
-- the player walks up to it, or it stays unseen too long) it is simply gone.
-- Evolving: every time it was actually SEEN, the next appearance is one stage closer (interf_far -> interf_near over
-- interf_steps sightings). The stage falls back to 0 after interf_reset_h hours without a sighting.
-- Model, first that works: (1) a cooked pak's static mesh (/Game/Mods/Haunt/Interference) if one is ever installed,
-- (2) the model built at runtime from interference_mesh.lua the way the game builds 3D-printed custom models
-- (printedObject_C: ProceduralMeshComponent.CreateMeshSection_LinearColor + mat_printedObjectPBR "tex"), with the
-- model's own colour maps loaded from disk (KismetRenderingLibrary.ImportFileAsTexture2D), (3) the game's own
-- hallucination figure (npc_insanity_genericFigure_C), 1.3x taller. Setting interf_look=1 forces (3).
-- Static: a pak sound if installed, else the game's noise_loop / radionoise.

local M = {}

-- Settings, appended to main.lua's DEFS (same file, both menus). Labels never say what the scare is.
M.DEFS = {
    { key = "interf_stage",     label = "Scare 42 progress (0 = farthest)", kind = "num", def = 0,   min = 0,   max = 10,  step = 1 },
    { key = "interf_far",       label = "Scare 42 first distance (m)",      kind = "num", def = 40,  min = 10,  max = 80,  step = 1 },
    { key = "interf_near",      label = "Scare 42 closest distance (m)",    kind = "num", def = 6,   min = 3,   max = 30,  step = 1 },
    { key = "interf_steps",     label = "Scare 42 sightings to closest",    kind = "num", def = 5,   min = 1,   max = 10,  step = 1 },
    { key = "interf_look_far",  label = "Scare 42 look time far (s)",       kind = "num", def = 4,   min = 0.5, max = 15,  step = 0.5 },
    { key = "interf_look_near", label = "Scare 42 look time close (s)",     kind = "num", def = 2,   min = 0.5, max = 15,  step = 0.5 },
    { key = "interf_vol_start", label = "Scare 42 static start volume",     kind = "num", def = 0.1, min = 0,   max = 1,   step = 0.05 },
    { key = "interf_vol_max",   label = "Scare 42 static max volume",       kind = "num", def = 2,   min = 0.1, max = 3,   step = 0.1 },
    { key = "interf_unseen",    label = "Scare 42 gone if unseen after (s)", kind = "num", def = 90, min = 20,  max = 300, step = 10 },
    { key = "interf_indoors",   label = "Scare 42 indoors too",             kind = "tog", def = 1 },
    { key = "interf_sting",     label = "Scare 42 sting when seen close",   kind = "tog", def = 1 },
    { key = "interf_move",      label = "Scare 42 moves once when unseen",  kind = "tog", def = 1 },
    { key = "interf_look",      label = "Scare 42 look", kind = "choice", def = 0, names = { "Model", "Stand-in" } },
    { key = "interf_snow",      label = "Scare 42 screen static",           kind = "tog", def = 1 },
    { key = "interf_snow_max",  label = "Scare 42 screen static strength",  kind = "num", def = 1,   min = 0.1, max = 3,   step = 0.1 },
    -- 1.9.50 (user 2026-12-05: static jumped 0 -> full and filled the screen): eased, rate-limited, scaled by distance
    { key = "interf_snow_far",  label = "Scare 42 static when far (share)",  kind = "num", def = 0.12, min = 0, max = 1, step = 0.02 },
    { key = "interf_snow_near", label = "Scare 42 static when close (share)", kind = "num", def = 0.8, min = 0.1, max = 1, step = 0.05 },
    { key = "interf_snow_rate", label = "Scare 42 static fade-in (per s)",   kind = "num", def = 0.25, min = 0.05, max = 2, step = 0.05 },
    { key = "interf_reset_h",   label = "Scare 42 auto reset after (h), 0=never", kind = "num", def = 2, min = 0, max = 24, step = 1 },
}

local MESH = "/Game/Mods/Haunt/Interference/SM_Interference.SM_Interference"
local SOUND_PAK = "/Game/Mods/Haunt/Interference/S_Static.S_Static"
local SOUND_GAME = { "/Game/audio/effects/noise_loop.noise_loop", "/Game/audio/effects/radionoise.radionoise" }
local FIGURE = "/Game/objects/npc/npc_insanity_genericFigure.npc_insanity_genericFigure_C"
-- The game's own material for 3D-printed custom models (printedObject_C: CreateMeshSection_LinearColor, then a
-- dynamic instance of mat_printedObjectPBR with texture params tex / pbr / normal / emissive). We set "tex" only.
local PRINT_MAT = "/Game/materials/basic/mat_printedObjectPBR.mat_printedObjectPBR"
-- Screen static (1.9.10): the game's own TV-noise post-process material (ppmat_tvNoise; the reactor's camera view uses
-- ppmat_tvNoise_Inst), in an unbound PostProcessComponent on the figure, so it is drawn in the scene's post process
-- (both eyes in VR, no flat card) and is gone with the figure. Its "amount" follows the look level.
local SNOW_MAT = "/Game/materials/unsorted/ppmat_tvNoise_Inst.ppmat_tvNoise_Inst"
local STANDIN_SCALE = 1.3
local C0 = { R = 0, G = 0, B = 0, A = 0 }
local OUT_OF_VIEW = 75     -- deg off the view direction that count as "not in view" (flat ~45, VR ~55 half FOV)
local LOOK_DEG = 10        -- eye contact: within this many deg of the figure (or its own width, when closer)
local TICK = 0.1

local H = nil              -- helpers from main.lua (init)
local S = nil
local run = nil            -- the appearance running now (one at a time)
local seen_at = 0          -- os.time() of the last sighting (own file, survives restarts)
local STATEF = nil

local function log(s) H.log("interference: " .. s) end
local function rnd(a, b) return a + math.random() * (b - a) end
local function around(c, deg, r) local a = math.rad(deg); return { X = c.X + math.cos(a) * r, Y = c.Y + math.sin(a) * r, Z = c.Z } end
local function hdist(a, b) local dx, dy = a.X - b.X, a.Y - b.Y; return math.sqrt(dx * dx + dy * dy) end
local function face_yaw(from, to) return math.deg(math.atan(to.Y - from.Y, to.X - from.X)) end
local function yaw_off(cam, yaw, l) return math.abs(((face_yaw(cam, l) - yaw + 540) % 360) - 180) end
local function yaw_quat(deg) local h = math.rad(deg) / 2; return { X = 0, Y = 0, Z = math.sin(h), W = math.cos(h) } end

-- Camera position, yaw and pitch (PlayerCameraManager, as main.lua's camera()).
local function view()
    local pc = H.first("PlayerController")   -- 1.9.19: kept by main.lua; FindFirstOf walks every object, 10x/s here
    if not H.valid(pc) then return nil end
    local cm = pc.PlayerCameraManager
    if not H.valid(cm) then return nil end
    local l, r = cm:GetCameraLocation(), cm:GetCameraRotation()
    return { X = l.X, Y = l.Y, Z = l.Z }, r.Yaw, r.Pitch
end

local function trace(a, b)
    local hit = {}
    local ok, blk = pcall(function() return H.ksl():LineTraceSingle(H.player(), a, b, 0, false, {}, 0, hit, true, C0, C0, 0) end)
    return ok and blk, hit.Location
end

local function feet_z()
    local p = H.player(); local half = 90
    pcall(function() half = p.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
    local l = p:K2_GetActorLocation()
    return l.Z - half
end

-- Indoors = a ceiling within 6 m above the head and walls on 3 of 4 sides within 12 m (as main.lua's scare 35).
local function indoors(cam)
    local up = trace(cam, { X = cam.X, Y = cam.Y, Z = cam.Z + 600 })
    if not up then return false end
    local walls = 0
    for i = 0, 3 do if trace(cam, around(cam, i * 90, 1200)) then walls = walls + 1 end end
    return walls >= 3
end

-------------------------------------------------------------------------------- progress
local function save_state()
    local f = io.open(STATEF, "w")
    if f then f:write(string.format("seen_at=%d\n", seen_at)); f:close() end
end
local function load_state()
    local f = io.open(STATEF, "r")
    if not f then return end
    local t = f:read("*a"); f:close()
    seen_at = tonumber(t:match("seen_at=(%d+)")) or 0
end
local function steps() return math.max(1, math.floor(S.interf_steps)) end
local function stage() return math.max(0, math.min(steps(), math.floor(S.interf_stage))) end
local function set_stage(n, why)
    n = math.max(0, math.min(steps(), n))
    if n ~= S.interf_stage then S.interf_stage = n; H.save() end
    log(string.format("progress now %d of %d (%s)", n, steps(), why))
end
-- Falls back to 0 after interf_reset_h hours without a sighting (counts while the game is closed too).
local function auto_reset()
    if S.interf_reset_h <= 0 or stage() == 0 or seen_at == 0 then return end
    local h = (os.time() - seen_at) / 3600
    if h >= S.interf_reset_h then set_stage(0, string.format("auto reset: last seen %.1f h ago, limit %d h", h, S.interf_reset_h)) end
end
-- Distance (m) for a stage: interf_far at 0, interf_near at the last stage.
local function stage_dist(n)
    local far, near = math.max(S.interf_far, S.interf_near), math.min(S.interf_far, S.interf_near)
    return far - (far - near) * n / steps()
end
local function look_limit(n)
    return S.interf_look_far + (S.interf_look_near - S.interf_look_far) * n / steps()
end

-------------------------------------------------------------------------------- placing
-- Standing room at a floor point: floor below, 2.6 m headroom, and nothing within 45 cm around it at hip height
-- (inward traces, so a spot inside a wall is found too).
local function stand_ok(at)
    if trace({ X = at.X, Y = at.Y, Z = at.Z + 20 }, { X = at.X, Y = at.Y, Z = at.Z + 260 }) then return false end
    local c = { X = at.X, Y = at.Y, Z = at.Z + 100 }
    for i = 0, 3 do
        local o = around(c, i * 90, 45)
        if trace(o, c) then return false end
    end
    return true
end
-- Clear line from the eyes to its head or chest (a hit on the figure itself counts as clear).
local function line_clear(cam, at, fig)
    for _, dz in ipairs({ 190, 130 }) do
        local to = { X = at.X, Y = at.Y, Z = at.Z + dz }
        local blk, hl = trace(cam, to)
        if not blk then return true end
        if fig and hl and hdist(hl, at) < 80 then return true end
    end
    return false
end

-- mode "open": out of view but in the open (turning around shows it). mode "room": out of view and behind a wall
-- (another room, seen through a doorway or when walking in). Same floor level as the player.
local function pick_spot(d_m, mode, fixed)
    local cam, yaw = view()
    if not cam then return nil, "no camera" end
    local fz = feet_z()
    for try = 1, 24 do
        local ang = fixed and (yaw + 180 + (try - 1) * 7 * ((try % 2 == 0) and 1 or -1)) or (yaw + rnd(OUT_OF_VIEW, 360 - OUT_OF_VIEW))
        local r = (fixed and d_m or rnd(d_m * 0.85, d_m * 1.1)) * 100
        local at = around({ X = cam.X, Y = cam.Y, Z = fz }, ang, r)
        local down, hl = trace({ X = at.X, Y = at.Y, Z = fz + 150 }, { X = at.X, Y = at.Y, Z = fz - 300 })
        if down and hl and math.abs(hl.Z - fz) < 150 then
            at.Z = hl.Z
            if yaw_off(cam, yaw, at) >= OUT_OF_VIEW and stand_ok(at) then
                local clear = line_clear(cam, at, false)
                if (mode == "open" and clear) or (mode == "room" and not clear) then return at, r / 100, try end
            end
        end
    end
    return nil, "no free spot " .. mode .. " about " .. math.floor(d_m) .. " m away"
end

-------------------------------------------------------------------------------- the figure and its sound
-- Folder of this file (mod\Scripts\), for the mesh data and the colour maps (mod\assets\).
local function mod_dir()
    local src = debug.getinfo(1, "S").source or ""
    return src:match("^@(.*[\\/])") or ""
end
local MESHDATA = nil   -- nil = not loaded yet, false = missing/broken
local function mesh_data()
    if MESHDATA == nil then
        local path = mod_dir() .. "interference_mesh.lua"
        local ok, m = pcall(dofile, path)
        if ok and type(m) == "table" and m[1] then
            -- the engine takes Lua tables for its TArray parameters: FVector / FVector2D as {X=,Y=,Z=} tables
            for _, sec in ipairs(m) do
                local V, N, U = {}, {}, {}
                for i = 0, #sec.v // 3 - 1 do
                    V[i + 1] = { X = sec.v[3 * i + 1], Y = sec.v[3 * i + 2], Z = sec.v[3 * i + 3] }
                    N[i + 1] = { X = sec.n[3 * i + 1], Y = sec.n[3 * i + 2], Z = sec.n[3 * i + 3] }
                    U[i + 1] = { X = sec.u[2 * i + 1], Y = sec.u[2 * i + 2] }
                end
                sec.V, sec.N, sec.U = V, N, U
                sec.v, sec.n, sec.u = nil, nil, nil
            end
            MESHDATA = m
            log(string.format("model data loaded: %d parts, %d + %d vertices", #m, #m[1].V, m[2] and #m[2].V or 0))
        else
            MESHDATA = false
            log("model data not loaded (" .. path .. "): " .. tostring(m))
        end
    end
    return MESHDATA or nil
end

-- (2) runtime model: an empty movable StaticMeshActor holding one ProceduralMeshComponent, one section per material.
local function spawn_runtime_model(tr)
    local data = mesh_data()
    if not data then return nil, "no model data" end
    local pmc_cls = StaticFindObject("/Script/ProceduralMeshComponent.ProceduralMeshComponent")
    if not H.valid(pmc_cls) then return nil, "ProceduralMeshComponent class missing" end
    local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
    local a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), cls, tr, 2, nil)
    if not H.valid(a) then return nil, "spawn failed" end
    pcall(function() a.StaticMeshComponent:SetMobility(2) end)
    H.gps():FinishSpawningActor(a, tr)
    local comp = nil
    local ok, e = pcall(function()
        comp = a:AddComponentByClass(pmc_cls, false, { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }, false)
    end)
    if not ok or not H.valid(comp) then pcall(function() a:K2_DestroyActor() end); return nil, "AddComponentByClass failed: " .. tostring(e) end
    pcall(function() comp:SetCollisionEnabled(0) end)
    local made, t0 = 0, os.clock()
    for i, sec in ipairs(data) do
        local ok2, e2 = pcall(function() comp:CreateMeshSection_LinearColor(i - 1, sec.V, sec.t, sec.N, sec.U, {}, {}, {}, {}, {}, false) end)
        if ok2 then made = made + 1 else log("mesh section " .. sec.part .. " failed: " .. tostring(e2)) end
    end
    local mesh_ms = (os.clock() - t0) * 1000
    if made == 0 then pcall(function() a:K2_DestroyActor() end); return nil, "no mesh section could be made" end
    -- colours: the game's printed-object material with the model's own colour map in its "tex" slot. 1.9.19: one map per
    -- 0.1 s timer step, not all in the spawn frame (PNG decode 0.4 + 1 MB, the figure stands out of view meanwhile).
    local base = H.asset(PRINT_MAT)
    local krl = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
    for i, sec in ipairs(data) do
        H.after(0.1 * i, function()
            if not H.valid(comp) or not base then return end
            local t1, ok3 = os.clock(), false
            pcall(function()
                local mid = comp:CreateDynamicMaterialInstance(i - 1, base, FName("None"))
                local png = mod_dir() .. "..\\assets\\interference_" .. sec.part .. ".png"
                local tex = H.valid(krl) and krl:ImportFileAsTexture2D(H.player(), png) or nil
                if H.valid(mid) and H.valid(tex) then mid:SetTextureParameterValue(FName("tex"), tex); ok3 = true end
            end)
            log(string.format("colour map %s %s in %.0f ms", sec.part, ok3 and "set" or "FAILED", (os.clock() - t1) * 1000))
        end)
    end
    -- proof: the component's real bounds (a broken mesh shows up as 0 size)
    local size = "?"
    pcall(function() local b = comp.Bounds; size = string.format("%.0f x %.0f x %.0f cm", b.BoxExtent.X * 2, b.BoxExtent.Y * 2, b.BoxExtent.Z * 2) end)
    return a, string.format("model (runtime, %d/%d parts in %.0f ms, colour maps next 0.%d s, %s)", made, #data, mesh_ms, #data, size)
end

local function spawn_figure(at, cam)
    local tr = { Rotation = yaw_quat(face_yaw(at, cam)), Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local mesh = S.interf_look == 0 and H.asset(MESH) or nil
    if not mesh and S.interf_look == 0 then
        local a, kind = spawn_runtime_model(tr)
        if a then return a, kind end
        log("runtime model failed (" .. tostring(kind) .. "), using the stand-in")
    end
    if mesh then
        local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
        local a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), cls, tr, 2, nil)
        if not H.valid(a) then return nil, "spawn failed" end
        pcall(function()
            local c = a.StaticMeshComponent
            c:SetMobility(2)
            c:SetStaticMesh(mesh)
            c:SetCollisionEnabled(0)
        end)
        H.gps():FinishSpawningActor(a, tr)
        return a, "model"
    end
    -- stand-in: the game's hallucination figure, its own dissolving / wandering / whispering switched off
    local cls = H.asset(FIGURE)
    if not cls then return nil, "figure class not found" end
    tr.Translation = { X = at.X, Y = at.Y, Z = at.Z + 95 * STANDIN_SCALE }
    tr.Scale3D = { X = STANDIN_SCALE, Y = STANDIN_SCALE, Z = STANDIN_SCALE }
    local a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), cls, tr, 2, nil)
    if not H.valid(a) then return nil, "spawn failed" end
    pcall(function()
        a.disappearBelowTier = 0; a.spawnPlayerFocusOnDissolve = false; a.scarePlayerOnDissolve = false
        a.randomMove = false; a.dissolveInView = false; a.dissolveDistance = 0
    end)
    H.gps():FinishSpawningActor(a, tr)
    if not H.valid(a) then return nil, "spawn failed" end
    pcall(function() H.ksl():K2_ClearTimer(a, "timer_whisper") end)
    return a, "stand-in (game figure x" .. STANDIN_SCALE .. ")"
end

-- Every static component this module ever made, so nothing can be left playing (stop_all on every end).
local sounds = {}
local function stop_comp(c, why)
    if not H.valid(c) then return end
    pcall(function() c:SetVolumeMultiplier(0.001) end)
    pcall(function() c:Stop() end)
    -- proof: check it really stopped; if not, stop again and say so in the log
    H.after(0.5, function()
        if not H.valid(c) then return end
        local playing = false
        pcall(function() playing = c:IsPlaying() end)
        if playing then
            pcall(function() c:Stop() end)
            pcall(function() c:K2_DestroyComponent(c) end)
            log("static was STILL playing 0.5 s after stop (" .. why .. "): stopped again and destroyed")
        else
            log("static stopped (" .. why .. "), checked: not playing")
        end
    end)
end
local function stop_all(why)
    for _, c in ipairs(sounds) do stop_comp(c, why) end
    sounds = {}
end

local function start_static()
    local snd, which = H.asset(SOUND_PAK), "pak"
    if not snd then
        for _, p in ipairs(SOUND_GAME) do snd = H.asset(p); if snd then which = p:match("([%w_]+)$"); break end end
    end
    if not snd then return nil, "none" end
    local comp = nil
    pcall(function() comp = H.gps():SpawnSound2D(H.player(), snd, 0.001, 1, 0, nil, false, false) end)
    if H.valid(comp) then sounds[#sounds + 1] = comp end
    return comp, which
end
-- Only called while the appearance runs (tick checks run == r first), so a finished one is never restarted.
local function set_vol(comp, v)
    if not H.valid(comp) then return end
    pcall(function()
        comp:SetVolumeMultiplier(math.max(0.001, v))
        if not comp:IsPlaying() then comp:Play(0) end   -- keeps a sound that isn't looping going
    end)
end

-- screen static: made on the first look, then only its amount changes; off (bEnabled false) at level 0
local function snow_make(r)
    r.snow_tried = true
    local inst = H.asset(SNOW_MAT)
    if not inst then log("screen static: material not found"); return end
    local ok, e = pcall(function()
        local pp = r.a:AddComponentByClass(StaticFindObject("/Script/Engine.PostProcessComponent"), false, { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }, false)
        local mid = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary"):CreateDynamicMaterialInstance(H.player(), inst, FName("None"), 0)
        pp.bUnbound = true
        pp.Priority = 10
        pp.BlendWeight = 1
        pp:AddOrUpdateBlendable(mid, 1)
        pp.bEnabled = false
        r.pp, r.mid = pp, mid
        r.snow_base = mid:K2_GetScalarParameterValue(FName("amount"))
        -- 1.9.50: log the material's other values once, to tune the look from the next test's log
        local vals = {}
        for _, n in ipairs({ "mul", "power", "pow", "dist_m", "dist_p" }) do
            local okv, v = pcall(function() return mid:K2_GetScalarParameterValue(FName(n)) end)
            vals[#vals + 1] = n .. "=" .. (okv and string.format("%.3f", tonumber(v) or -1) or "?")
        end
        log("screen static material: amount=" .. string.format("%.3f", r.snow_base or -1) .. " " .. table.concat(vals, " "))
    end)
    if not ok or not H.valid(r.pp) then log("screen static: could not be made (" .. tostring(e) .. ")"); r.pp = nil; return end
    if not r.snow_base or r.snow_base <= 0 then r.snow_base = 1 end
    log(string.format("screen static ready (game material amount %.2f, strength x%.1f)", r.snow_base, S.interf_snow_max))
end
local function snow_set(r, level)
    if S.interf_snow == 0 or level <= 0 then
        if H.valid(r.pp) and r.snow_on then pcall(function() r.pp.bEnabled = false end); r.snow_on = false end
        return
    end
    if not r.snow_tried then snow_make(r) end
    if not H.valid(r.pp) then return end
    pcall(function()
        r.mid:SetScalarParameterValue(FName("amount"), r.snow_base * S.interf_snow_max * level)
        if not r.snow_on then r.pp.bEnabled = true; r.snow_on = true end
    end)
end

-- 1.9.50: how strong the static may get at distance d (cm): interf_snow_far at the first stage's distance or more,
-- interf_snow_near at 3 m (where an appearance ends), curved so it stays subtle until he is fairly close.
local function snow_cap(d)
    local far, near = math.max(400, stage_dist(0) * 100), 300
    local f = 1 - math.max(0, math.min(1, (d - near) / (far - near)))
    return S.interf_snow_far + (S.interf_snow_near - S.interf_snow_far) * f * f
end
-- eased (smoothstep of the look level) and rate-limited: up at interf_snow_rate per s, down twice as fast
local function snow_ease(r, level, d)
    local x = math.max(0, math.min(1, level))
    local tgt = x * x * (3 - 2 * x) * snow_cap(d)
    local cur = r.snow_cur or 0
    if tgt > cur then cur = math.min(tgt, cur + TICK * S.interf_snow_rate)
    else cur = math.max(tgt, cur - TICK * S.interf_snow_rate * 2) end
    r.snow_cur = cur
    return cur
end

-------------------------------------------------------------------------------- one appearance
local function finish(r, why, advance)
    if run ~= r then return end
    run = nil
    r.done = true
    r.snd = nil
    stop_all(why)
    if H.valid(r.pp) then pcall(function() r.pp.bEnabled = false end) end   -- static off before the figure goes
    if H.valid(r.a) then pcall(function() r.a:K2_DestroyActor() end) end
    local msg = string.format("gone after %.1f s (%s): looked %.1f of %.1f s, closest %.1f m, %s",
        r.t, why, r.look, r.limit, r.closest / 100, r.seen and "was seen" or "never seen")
    if advance and r.seen and not r.fixed then
        seen_at = os.time(); save_state()
        set_stage(stage() + 1, "seen")
    elseif r.seen and not r.fixed then
        seen_at = os.time(); save_state()
    end
    log(msg .. (r.fixed and " (test: progress unchanged)" or ""))
end

local step
local function tick(r)
    if run ~= r then return end
    if not H.valid(r.a) then finish(r, "figure removed by the game", false); return end
    local why = H.blocked()
    if why then finish(r, "stopped: " .. why, false); return end
    local cam, yaw, pitch = view()
    r.t = r.t + TICK
    if not cam then
        if r.t >= S.interf_unseen + 60 then finish(r, "no camera", false); return end
        H.after(TICK, function() step(r) end)
        return
    end
    local feet = r.at
    local d = hdist(cam, feet)
    r.closest = math.min(r.closest, d)
    -- eye contact: within LOOK_DEG (or its own width) sideways, not looking far up/down, clear line, rendered
    local off = yaw_off(cam, yaw, feet)
    local width = math.deg(math.atan(60, math.max(d, 1)))
    local up = math.deg(math.atan(feet.Z + 160 - cam.Z, math.max(d, 1)))
    local looking = off <= math.max(LOOK_DEG, width) and math.abs((pitch or up) - up) < 35
    if looking then
        looking = line_clear(cam, feet, true)
        if looking then
            local rendered = true
            pcall(function() rendered = r.a:WasRecentlyRendered(0.2) end)
            looking = rendered
        end
    end
    if looking then
        if not r.seen then
            r.seen = true
            log(string.format("first seen after %.1f s at %.1f m (%.0f deg off, stage %d)", r.t, d / 100, off, r.stage))
            if S.interf_sting ~= 0 and r.stage >= 2 and d < 1500 then pcall(H.sting) end
        end
        r.look = r.look + TICK
        r.level = math.min(1, r.level + TICK / math.max(0.5, r.limit * 0.9))
        r.away = 0
    else
        r.level = math.max(0, r.level - TICK / 2.5)   -- lingers ~2.5 s after looking away
        if r.seen then r.away = r.away + TICK end
    end
    -- 1.9.10: always turned to the player's head (yaw only; the location is not touched, so he never slides)
    local fy = face_yaw(feet, cam)
    if not r.yaw or math.abs(((fy - r.yaw + 540) % 360) - 180) > 0.5 then
        r.yaw = fy
        pcall(function() r.a:K2_SetActorRotation({ Pitch = 0, Yaw = fy, Roll = 0 }, false) end)
    end
    snow_set(r, snow_ease(r, r.level, d))
    local near = 1 - math.min(1, d / (stage_dist(0) * 100))
    set_vol(r.snd, S.volume * (S.interf_vol_start + (S.interf_vol_max - S.interf_vol_start) * r.level) * (1 + 0.5 * near))
    -- once per appearance (stage 3+): seen, then out of view 1 s -> stands somewhere else, a bit closer, out of view
    if r.seen and not r.moved and S.interf_move ~= 0 and r.stage >= 3 and r.away >= 1 and off >= OUT_OF_VIEW then
        r.moved = true
        local to = pick_spot(math.max(S.interf_near, d / 100 * 0.7), "open", false)
        if to then
            r.at = to
            local zoff = r.kind:find("^stand") and 95 * STANDIN_SCALE or 0
            pcall(function() r.a:K2_SetActorLocationAndRotation({ X = to.X, Y = to.Y, Z = to.Z + zoff }, { Pitch = 0, Yaw = face_yaw(to, cam), Roll = 0 }, false, {}, true) end)
            log(string.format("moved while unseen: now %.1f m away (was %.1f m)", hdist(cam, to) / 100, d / 100))
        end
    end
    if r.look >= r.limit then
        set_vol(r.snd, S.volume * S.interf_vol_max * 1.2)
        snow_set(r, math.max(r.snow_cur or 0, snow_cap(d)))   -- 1.9.50: peaks at the distance cap, not full screen
        r.dying = true   -- no more ticks; static peaks for a moment, then it is gone
        H.after(0.25, function() finish(r, "looked at long enough", true) end)
        return
    end
    if d < 300 then finish(r, string.format("player walked up to %.1f m", d / 100), true); return end
    if not r.seen and r.t >= S.interf_unseen then finish(r, "never noticed", false); return end
    if r.t >= S.interf_unseen + 60 then finish(r, "time", true); return end
    H.after(TICK, function() step(r) end)
end

-- Every tick goes through here: an error ends the appearance (figure and static gone) instead of stopping the
-- ticks with the sound still playing.
step = function(r)
    if run ~= r or r.dying or r.done then return end
    local ok, e = pcall(tick, r)
    if not ok then log("ERROR in tick: " .. tostring(e)); finish(r, "error", false) end
end

-------------------------------------------------------------------------------- API for main.lua
function M.init(helpers)
    H = helpers
    S = H.S
    STATEF = H.base .. "haunt_interference.txt"
    load_state()
    auto_reset()
    mesh_data()   -- parse the model now (plain Lua, ~0.1 s), not at the scare
    log(string.format("loaded: progress %d of %d, distances %d..%d m, look %.1f..%.1f s, auto reset %d h, last seen %s, model %s",
        stage(), steps(), S.interf_far, S.interf_near, S.interf_look_far, S.interf_look_near, S.interf_reset_h,
        seen_at > 0 and os.date("%Y-%m-%d %H:%M", seen_at) or "never", "checked on first use"))
end

function M.busy() return run ~= nil end

-- fixed = test button: current stage, straight behind the player (or the nearest free spot), progress unchanged.
function M.run(fixed)
    if run then return false, "already there" end
    auto_reset()
    local cam = view()
    if not cam then return false, "no camera" end
    local n = stage()
    local d = stage_dist(n)
    local inside = S.interf_indoors ~= 0 and indoors(cam)
    local mode = "open"
    if inside then
        d = math.min(d, 12)   -- rooms: same order of closeness, capped to room size
        if not fixed and math.random() < 0.4 then mode = "room" end
    end
    local at, r_m, tries = pick_spot(d, mode, fixed)
    if not at and mode == "room" then mode = "open"; at, r_m, tries = pick_spot(d, mode, fixed) end
    if not at and fixed then at, r_m, tries = pick_spot(d, mode, false) end
    if not at then return false, r_m end
    local a, kind = spawn_figure(at, cam)
    if not a then return false, kind end
    if HAUNT_RADAR then pcall(HAUNT_RADAR.attach, a, "scare 42 figure") end   -- 1.9.73 radar dot, gone with the figure
    local snd, which = start_static()
    local rr = { a = a, at = at, kind = kind, snd = snd, stage = n, limit = look_limit(n), t = 0, look = 0, level = 0,
                 away = 0, seen = false, moved = false, closest = 1e9, fixed = fixed }
    run = rr
    set_vol(snd, S.volume * S.interf_vol_start)
    H.after(TICK, function() step(rr) end)
    -- watchdog, independent of the ticks: whatever happens, this appearance and its static end in time
    H.after(S.interf_unseen + 90, function()
        if run == rr then finish(rr, "watchdog", false) end
        if run == nil then stop_all("watchdog sweep") end
    end)
    return true, string.format("stands %.1f m away (%s, %s, stage %d of %d, look limit %.1f s), %s, static %s",
        r_m, inside and "indoors" or "outdoors", mode == "room" and "behind a wall" or "out of view", n, steps(), rr.limit, kind, which)
end

-- PANIC / mod off: gone at once, progress unchanged.
function M.stop(why)
    if run and run.a then finish(run, why, false) end
    run = nil
    stop_all(why)
end

-- Reset button: progress back to 0 (farthest).
function M.reset(why)
    seen_at = 0; save_state()
    set_stage(0, why or "reset button")
    return true, "progress reset"
end

return M
