-- Haunt scares 47-52 (1.9.14, the user's picks; what they are: docs/SCARES.md, spoilers). Loaded by main.lua like
-- interference.lua; main.lua adds M.EFFECTS to its scare table and M.DEFS to its settings.
--  47 watcher      a figure stands outside a base window at night, looking in (gone when seen, or after 2 min)
--  48 vent_doll    a mokujin lies in a ceiling vent above the player, head out over the edge (1.9.50); looking
--                  straight at it plays a jumpscare sound, looking away after that removes it
--  49 mimic_steps  footsteps behind the player that copy theirs and stop when they stop
--  50 fake_safe    a jumpscare, a long quiet, then a smaller second scare
--  51 lights_toward light groups go out one by one from the farthest to the player's own, a loud breaker per light
--  52 dont_move    a heartbeat starts: standing still is safe, moving gets punished (scare or HUNT, menu)
--  53 infrasound   a very low rumble for 20-40 s
--  54 red_light    the lights near the player turn red for 10-20 s, with uneasy music
--  55 shadow_corner / 56 jerky   a figure seen only while the light blinks back on (56: closer each blink)
--  57 lurker       a 10-15 min session: a far figure that is sometimes there (lurker_now / lurker_end for 1 point)
--  58 fake_out     the HUNT's build-up, then nothing; a small scare 20-40 s later
--  59 long_night   (pool only) about 4-5 min in three acts with quiet gaps, a HUNT, then a fake-out
--  60 lurker_finale (pool only) a short lurker session, then it walks up behind the player and the lights die
-- Every jumpscare sound here comes from M.jump(): never the same sound twice in a row.
-- Each scare has a stop(why, forget) that main.lua calls on PANIC, mod off and (forget) a level change.

local M = {}

M.DEFS = {
    { key = "dontmove_punish", label = "Scare 52 punishment", kind = "choice", def = 0, names = { "Scare", "HUNT" } },
    { key = "dontmove_sanity", label = "Scare 52 sanity loss (%)", kind = "num", def = 10, min = 0, max = 50, step = 5 },
    { key = "fakesafe_quiet",  label = "Scare 50 quiet (s)", kind = "num", def = 60, min = 20, max = 180, step = 10 },
    { key = "pooled_cd",       label = "Pool-only spooks cooldown (min)", kind = "num", def = 10, min = 5, max = 60, step = 5 },
    { key = "reveal_light",    label = "Scares 55-56 light", kind = "choice", def = 0, names = { "Auto", "Room lights", "Flashlight" } },
}

local H, S = nil, nil
local function log(s) H.log(s) end
local function rnd(a, b) return a + math.random() * (b - a) end
local function hdist(a, b) local dx, dy = a.X - b.X, a.Y - b.Y; return math.sqrt(dx * dx + dy * dy) end
local function face_yaw(from, to) return math.deg(math.atan(to.Y - from.Y, to.X - from.X)) end
local function mod_dir() return (debug.getinfo(1, "S").source or ""):match("^@(.*[\\/])") or "" end

local FX = "/Game/audio/effects/"
local INS = FX .. "insanityAudioEvents/"
local HEART = FX .. "heartbeat1.heartbeat1"
local BREAKER = FX .. "leverOff.leverOff"
local STEP_IN = FX .. "physics/footsteps/foot_def_Cue.foot_def_Cue"
local STEP_OUT = FX .. "physics/footsteps/foot_grass_Cue.foot_grass_Cue"
local FIGURE = "/Game/objects/npc/npc_insanity_genericFigure.npc_insanity_genericFigure_C"
local WHISPER = INS .. "insanityVoice_whispersGeneric_Cue.insanityVoice_whispersGeneric_Cue"   -- 1.9.50 watcher, once
local PRINT_MAT = "/Game/materials/basic/mat_printedObjectPBR.mat_printedObjectPBR"
local KELDOLL = "/Game/meshes/keldoll/keldoll.keldoll"

-------------------------------------------------------------------------------- jumpscare sounds
-- The game's own scare stings (insanityAudioEvents scare-01..07, scare2-01..03, scare3). A random one, never the one
-- played last time (user rule for every Haunt jumpscare from 1.9.14 on).
local JUMPS = {}
for i = 1, 7 do JUMPS[#JUMPS + 1] = INS .. "scare-0" .. i .. ".scare-0" .. i end
for i = 1, 3 do JUMPS[#JUMPS + 1] = INS .. "scare2-0" .. i .. ".scare2-0" .. i end
JUMPS[#JUMPS + 1] = INS .. "scare3.scare3"
local last_jump = nil
function M.jump(at, vol)
    local pool = {}
    for _, p in ipairs(JUMPS) do if p ~= last_jump then pool[#pool + 1] = p end end
    for _ = 1, #pool do
        local i = math.random(#pool)
        local p = pool[i]
        if H.asset(p) then
            last_jump = p
            if at then H.play_at(p, at, vol or 1.5, true) else H.play_2d(p, vol or 1.2) end
            return p:match("([^/.]+)$")
        end
        table.remove(pool, i)
    end
    return nil
end

-------------------------------------------------------------------------------- helpers
local function night()
    local h = 12
    pcall(function() h = H.gamemode().daynightCycle.timeZ.X end)   -- daynightCycle.getTime: Hour = timeZ.X
    return h >= 20 or h < 5, h
end
-- angle (deg) between where the player looks (pitch too) and a point, its distance, and the eye position
local function look_angle(at)
    local cm = H.first("PlayerController").PlayerCameraManager
    local l, r = cm:GetCameraLocation(), cm:GetCameraRotation()
    local p, y = math.rad(r.Pitch), math.rad(r.Yaw)
    local dx, dy, dz = at.X - l.X, at.Y - l.Y, at.Z - l.Z
    local n = math.sqrt(dx * dx + dy * dy + dz * dz)
    if n < 1 then return 0, 0, l end
    local c = (math.cos(p) * math.cos(y) * dx + math.cos(p) * math.sin(y) * dy + math.sin(p) * dz) / n
    return math.deg(math.acos(math.max(-1, math.min(1, c)))), n, l
end
-- a point 'by' cm from b towards a (so a trace to it does not hit b's own surface)
local function short_of(a, b, by)
    local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
    local n = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
    return { X = b.X + dx / n * by, Y = b.Y + dy / n * by, Z = b.Z + dz / n * by }
end
local function speed()
    local v = 0
    pcall(function() local x = H.player():GetVelocity(); v = math.sqrt(x.X * x.X + x.Y * x.Y) end)
    return v
end
local function kill(a) if H.valid(a) then pcall(function() a:K2_DestroyActor() end) end end

-------------------------------------------------------------------------------- 47 watcher
-- Base windows are baseWindow_C (the cleanable ones), each with an ArrowComponent "inside". The figure is the game's
-- hallucination figure (scare 5's), 1.5 m beyond the window on the side away from the player, on the ground, facing
-- in. The game's own figure logic dissolves it when the player sees it within 10 m; Haunt removes it after 120 s.
local W = { gen = 0, a = nil }
local function watcher_stop(why, forget)
    W.gen = W.gen + 1
    if not forget and H.valid(W.a) then pcall(function() W.a:dissolve() end); log("watcher gone (" .. tostring(why) .. ")") end
    W.a = nil
end
local function watcher_run(fixed)
    if H.valid(W.a) then return false, "already watching" end
    local is_night, hour = night()
    if not fixed and not is_night then return false, string.format("only at night (it is %d:00)", hour) end
    if not H.indoors() then return false, "not usable now: the player is outside" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local spots, near = {}, 0
    for _, w in ipairs(FindAllOf("baseWindow_C") or {}) do
        if H.valid(w) then
            local ok, wl = pcall(H.loc, w)
            local d = ok and H.dist(wl, cam) or 1e9
            if d > 200 and d < 1500 then
                near = near + 1
                local f = nil
                pcall(function() local v = w.inside:GetForwardVector(); f = { X = v.X, Y = v.Y } end)
                if f then
                    local n = math.max(0.01, math.sqrt(f.X * f.X + f.Y * f.Y)); f.X, f.Y = f.X / n, f.Y / n
                    -- point f to the player's side, whatever the arrow means; the figure stands on the other side
                    if (cam.X - wl.X) * f.X + (cam.Y - wl.Y) * f.Y < 0 then f.X, f.Y = -f.X, -f.Y end
                    local seen_from = { X = wl.X + f.X * 30, Y = wl.Y + f.Y * 30, Z = wl.Z }
                    if not H.trace(cam, seen_from) then
                        local out = { X = wl.X - f.X * 150, Y = wl.Y - f.Y * 150, Z = wl.Z }
                        local down, hl = H.trace({ X = out.X, Y = out.Y, Z = wl.Z + 50 }, { X = out.X, Y = out.Y, Z = wl.Z - 400 })
                        if down and hl and wl.Z - hl.Z < 250 then spots[#spots + 1] = { X = out.X, Y = out.Y, Z = hl.Z + 95 } end
                    end
                end
            end
        end
    end
    if #spots == 0 then return false, string.format("no window the player can see within 15 m (%d window(s) near)", near) end
    local at = spots[math.random(#spots)]
    local a, e = H.spawn_facing(FIGURE, at, function(x) H.figure_setup(x, false) end)
    if not a then return false, e end
    -- 1.9.50 (user 2026-12-05: "watcher sound is stuck"). The game figure's BeginPlay starts timer_whisper, a looping
    -- 1 s timer that plays insanityVoice_whispersGeneric at its eyes until dissolve() clears it (dumps
    -- npc_insanity_genericFigure ubergraph 04FD/0A8A/078F). The game dissolves it when seen within 10 m with a clear
    -- line (Check View Dissolve), but the window glass blocks that trace, so it whispered every second for the full
    -- 2 min. Now: its whisper timer is cleared at once (as interference.lua does for its stand-in), one whisper plays
    -- when the player first looks at it, and Haunt does the "seen" check itself (looked at for 0.6 s -> dissolve).
    local ksl = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    local still = "?"
    pcall(function() ksl:K2_ClearTimer(a, "timer_whisper") end)
    pcall(function() still = tostring(ksl:K2_IsTimerActive(a, "timer_whisper")) end)
    log("watcher: figure's own 1 s whisper timer cleared (still active: " .. still .. ")")
    W.a = a
    W.gen = W.gen + 1
    local gen, t, look, said = W.gen, 0, 0, false
    local eyes = { X = at.X, Y = at.Y, Z = at.Z + 60 }
    local function tick()
        if W.gen ~= gen then return end
        if not H.valid(a) or a.dissolved then log(string.format("watcher: seen and gone after %.0f s", t)); W.a = nil; return end
        t = t + 0.2
        local ok, ang, d = pcall(look_angle, eyes)
        local seen = false
        if ok and ang < 12 and d < 1600 then pcall(function() seen = a:WasRecentlyRendered(0.25) end) end
        if seen then
            look = look + 0.2
            if not said then said = true; pcall(function() H.play_at(WHISPER, eyes, 0.9, true) end) end
            if look >= 0.6 then
                log(string.format("watcher: looked at from %.1f m for %.1f s, it dissolves", d / 100, look))
                pcall(function() a:dissolve() end)
                W.a = nil
                return
            end
        else look = 0 end
        if t >= 120 then watcher_stop("time"); return end
        H.after(0.2, tick)
    end
    H.after(0.2, tick)
    return true, string.format("a figure stands outside a window %.1f m away (%d window(s) possible)", H.dist(at, cam) / 100, #spots)
end

-------------------------------------------------------------------------------- 48 vent doll
-- A wooden doll's head (built at runtime like scare 42's model: ProceduralMeshComponent + the game's printed-object
-- material with mod/assets/doll_wood.png; the game's keldoll mesh if that fails) pokes out of a vent above the player:
-- the nearest vent prop (prop_vent_C / prop_ventStatic_C) 0.6-5 m above the eyes and 1.5-8 m away that the player can
-- see, else a spot on the ceiling 2.5-5 m away beside or behind them (indoors only). Looking straight at it (within
-- 8 deg, clear line) plays a jumpscare; looking away (30 deg+) after that removes it. Gone unseen after 5 min.
local D = { gen = 0, a = nil }
local HEAD = nil
local function head_mesh()
    if HEAD then return HEAD end
    local V, N, U, T = {}, {}, {}, {}
    local SEG, RING = 24, 16
    for r = 0, RING do
        local th = math.pi * r / RING
        for s = 0, SEG do
            local ph = 2 * math.pi * s / SEG + math.pi   -- u = 0.5 (the face) points along +X
            local nx, ny, nz = math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), math.cos(th)
            V[#V + 1] = { X = nx * 11, Y = ny * 11, Z = nz * 13 }
            N[#N + 1] = { X = nx, Y = ny, Z = nz }
            U[#U + 1] = { X = s / SEG, Y = r / RING }
        end
    end
    for r = 0, RING - 1 do
        for s = 0, SEG - 1 do
            local a = r * (SEG + 1) + s
            local b = a + SEG + 1
            -- both windings: no two-sided material, so the outside shows whichever winding the engine culls
            for _, i in ipairs({ a, b, a + 1, a + 1, b, b + 1, a, a + 1, b, a + 1, b + 1, b }) do T[#T + 1] = i end
        end
    end
    HEAD = { V = V, N = N, U = U, T = T }
    return HEAD
end
local function spawn_head(at, rot)
    local tr = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
    local pmc_cls = StaticFindObject("/Script/ProceduralMeshComponent.ProceduralMeshComponent")
    local a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), cls, tr, 2, nil)
    if not H.valid(a) then return nil, "spawn failed" end
    pcall(function() a.StaticMeshComponent:SetMobility(2) end)
    H.gps():FinishSpawningActor(a, tr)
    if not H.valid(a) then return nil, "spawn failed" end
    local kind = nil
    if H.valid(pmc_cls) then
        pcall(function()
            local comp = a:AddComponentByClass(pmc_cls, false, { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }, false)
            if not H.valid(comp) then return end
            comp:SetCollisionEnabled(0)
            local m = head_mesh()
            comp:CreateMeshSection_LinearColor(0, m.V, m.T, m.N, m.U, {}, {}, {}, {}, {}, false)
            kind = "wooden head (runtime model, no colour map)"
            local base = H.asset(PRINT_MAT)
            local krl = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
            if base and H.valid(krl) then
                local mid = comp:CreateDynamicMaterialInstance(0, base, FName("None"))
                local tex = krl:ImportFileAsTexture2D(H.player(), mod_dir() .. "..\\assets\\doll_wood.png")
                if H.valid(mid) and H.valid(tex) then mid:SetTextureParameterValue(FName("tex"), tex); kind = "wooden head (runtime model)" end
            end
        end)
    end
    if not kind then
        local mesh = H.asset(KELDOLL)
        if not mesh then kill(a); return nil, "no model could be made" end
        pcall(function() local c = a.StaticMeshComponent; c:SetStaticMesh(mesh); c:SetCollisionEnabled(0) end)
        kind = "the game's doll (stand-in)"
    end
    pcall(function() a:K2_SetActorRotation(rot, false) end)
    return a, kind
end
-- 1.9.50 (user 2026-12-05, screenshot: the head stuck out of a bare ceiling tile next to the vent; then: "a full
-- mokujin doll, lying down in the vent with the head sticking out over the edge, watching from above").
-- Cause of the bug: haunt.log "slow scan: prop_vent_C, 0 objects" / "prop_ventStatic_C, 0 objects": the base's ceiling
-- vents are not vent props, so it always fell back to a random ceiling spot. Now: the ceiling vents are found among
-- the level's static meshes (mesh name with "vent", flat and facing down, e.g. baseBuilding's base3vents_* meshes),
-- once per level in the background and logged. The doll is the game's store mokujin (list_props mann1, as scare 34),
-- frozen (no physics, not saved), lying in the vent tilted head-down, its head out of the vent toward the player; the
-- body is above the ceiling, out of sight. No ceiling vent near = refused (vd_ceiling = old bare-ceiling fallback).
M.DEFS[#M.DEFS + 1] = { key = "vd_tilt",  label = "Vent doll: head-down tilt (deg)", kind = "num", def = 35, min = 5, max = 80, step = 5 }
M.DEFS[#M.DEFS + 1] = { key = "vd_drop",  label = "Vent doll: head below the vent (cm)", kind = "num", def = 22, min = 0, max = 80, step = 2 }
M.DEFS[#M.DEFS + 1] = { key = "vd_out",   label = "Vent doll: head past vent centre (cm)", kind = "num", def = 10, min = -40, max = 60, step = 2 }
M.DEFS[#M.DEFS + 1] = { key = "vd_len",   label = "Vent doll: doll height (cm)", kind = "num", def = 180, min = 120, max = 220, step = 5 }
M.DEFS[#M.DEFS + 1] = { key = "vd_ceiling", label = "Vent doll: bare ceiling if no vent", kind = "tog", def = 0 }
M.DEFS[#M.DEFS + 1] = { key = "vd_grille", label = "Vent doll: mounted Multipack grille blocks a vent within (cm)", kind = "num", def = 150, min = 0, max = 500, step = 10 }
local VENTS = { list = nil, busy = false, n = 0, ms = 0 }
local function vent_scan(sync)
    if VENTS.busy then return end
    VENTS.busy = true
    local t0 = os.clock()
    local all = FindAllOf("StaticMeshComponent") or {}
    local ksl = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    local found, i, names = {}, 0, {}
    local function chunk()
        local stop = math.min(#all, i + (sync and #all or 1500))
        for j = i + 1, stop do
            local c = all[j]
            pcall(function()
                if not c:IsValid() then return end
                local m = c.StaticMesh
                if not m or not m:IsValid() then return end
                local nm = m:GetFName():ToString():lower()
                if not nm:find("vent") or nm:find("event") or nm:find("invent") or nm:find("prevent") then return end
                local o, e, r = {}, {}, {}
                ksl:GetComponentBounds(c, o, e, r)
                if not o.X or not e.X then return end
                found[#found + 1] = { X = o.X, Y = o.Y, Z = o.Z, ex = e.X, ey = e.Y, ez = e.Z, name = nm }
                names[nm] = (names[nm] or 0) + 1
            end)
        end
        i = stop
        if i < #all then H.after(0.05, chunk); return end
        VENTS.list, VENTS.busy, VENTS.n, VENTS.ms = found, false, #all, (os.clock() - t0) * 1000
        local t = {}
        for k, v in pairs(names) do t[#t + 1] = k .. " x" .. v end
        log(string.format("vent doll: %d vent mesh(es) among %d static meshes (%s), %.0f ms%s", #found, #all,
            #t > 0 and table.concat(t, ", ") or "none", VENTS.ms, sync and " in one frame" or " spread over frames"))
    end
    chunk()
end
M.vent_scan = vent_scan
local function doll_kill(a)
    if not H.valid(a) then return end
    local g = H.gamemode()
    local before = g and g.mannDest   -- prop_mannequin's destroy adds 0.1 to gamemode.mannDest (as main's mann_kill)
    pcall(function() a:K2_DestroyActor() end)
    if g and before then pcall(function() g.mannDest = before end) end
end
local function doll_stop(why, forget)
    D.gen = D.gen + 1
    if forget then VENTS.list = nil end   -- level change: scan again
    if H.valid(D.a) then doll_kill(D.a); if not forget then log("vent doll gone (" .. tostring(why) .. ")") end end
    D.a = nil
end
-- A ceiling vent above the player: { at = centre of its lower face, kind }. Flat (height < half its width) and
-- 0.6-5 m above the eyes, 1.5-8 m away, its lower face in clear view.
local function doll_spot(cam, yaw, fixed)
    if not VENTS.list then vent_scan(true) end
    local best, bd = nil, 1e9
    for _, v in ipairs(VENTS.list or {}) do
        local bottom = { X = v.X, Y = v.Y, Z = v.Z - v.ez }
        if v.ez < 0.5 * math.min(v.ex, v.ey) and bottom.Z > cam.Z + 60 and bottom.Z < cam.Z + 500 then
            local hd = hdist(bottom, cam)
            if hd > 150 and hd < 800 and hd < bd and not H.trace(cam, short_of(cam, bottom, 15)) then
                best, bd = { at = bottom, kind = "vent " .. v.name }, hd
            end
        end
    end
    -- 1.9.77 (user 2026-12-09): People Multipack restores 4 vent grilles (prop_vent_C with a valid PM_VentAnchor; its
    -- `static` stays true until the crowbar or a hook knocks the grille off). A doll can't come out through one.
    local grilles = {}
    for _, v in ipairs(FindAllOf("prop_vent_C") or {}) do
        local ok, on = pcall(function() return H.valid(v) and v.PM_VentAnchor and v.PM_VentAnchor:IsValid() and v.static == true end)
        if ok and on then grilles[#grilles + 1] = H.loc(v) end
    end
    for _, cls in ipairs({ "prop_vent_C", "prop_ventStatic_C" }) do
        for _, v in ipairs(FindAllOf(cls) or {}) do
            if H.valid(v) then
                local ok, l = pcall(H.loc, v)
                if ok and l.Z > cam.Z + 60 and l.Z < cam.Z + 500 then
                    local hd = hdist(l, cam)
                    if hd > 150 and hd < 800 and hd < bd and not H.trace(cam, short_of(cam, l, 20)) then best, bd = { at = l, kind = "vent prop" }, hd end
                end
            end
        end
    end
    if best then
        for _, g in ipairs(grilles) do
            if H.dist(g, best.at) < S.vd_grille then
                return nil, string.format("a People Multipack vent grille is in place over the nearest vent (%.1f m from it, %d grille(s) mounted, block radius %d cm)",
                    H.dist(g, best.at) / 100, #grilles, S.vd_grille)
            end
        end
        return best.at, best.kind
    end
    if S.vd_ceiling == 0 then
        return nil, string.format("no ceiling vent in view 1.5-8 m away (%d vent mesh(es) in this level)", #(VENTS.list or {}))
    end
    if not H.indoors() then return nil, "no vent above the player and not indoors" end
    for _ = 1, 16 do
        local ang = yaw + (fixed and 180 or (math.random() < 0.5 and rnd(80, 180) or rnd(-180, -80)))
        local r = (fixed and 3 or rnd(2.5, 5)) * 100
        local base = H.around(cam, ang, r, 0)
        if not H.trace(cam, base) then
            local up, hl = H.trace(base, { X = base.X, Y = base.Y, Z = base.Z + 500 })
            if up and hl and hl.Z - cam.Z > 60 then
                local at = { X = base.X, Y = base.Y, Z = hl.Z }
                if not H.trace(cam, short_of(cam, at, 20)) then return at, "bare ceiling" end
            end
        end
    end
    return nil, "no vent or ceiling spot above the player"
end
-- Lying pose: up axis (feet -> head) points toward the player and vd_tilt down; face (+X, as scare 34 turns it) down.
local function doll_pose(vent, cam)
    local dx, dy = cam.X - vent.X, cam.Y - vent.Y
    local n = math.max(1, math.sqrt(dx * dx + dy * dy)); dx, dy = dx / n, dy / n
    local t = math.rad(S.vd_tilt)
    local U = { X = dx * math.cos(t), Y = dy * math.cos(t), Z = -math.sin(t) }
    local F = { X = -dx * math.sin(t), Y = -dy * math.sin(t), Z = -math.cos(t) }
    local top = { X = vent.X + dx * S.vd_out, Y = vent.Y + dy * S.vd_out, Z = vent.Z - S.vd_drop }
    local feet = { X = top.X - U.X * S.vd_len, Y = top.Y - U.Y * S.vd_len, Z = top.Z - U.Z * S.vd_len }
    local head = { X = top.X - U.X * 12, Y = top.Y - U.Y * 12, Z = top.Z - U.Z * 12 }
    local kml = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
    local rot = kml:MakeRotFromXZ(F, U)
    return feet, { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll }, head
end
local function doll_run(fixed)
    if H.valid(D.a) then return false, "already there" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    local vent, where = doll_spot(cam, yaw, fixed)
    if not vent then return false, where end
    local okp, feet, rot, head = pcall(doll_pose, vent, cam)
    if not okp then return false, "pose failed: " .. tostring(feet) end
    local out, m = {}, nil
    pcall(function()
        H.gamemode():spawnPropThroughGamemode(FName("mann1"), { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = feet, Scale3D = { X = 1, Y = 1, Z = 1 } }, 1, out)
    end)
    for _, v in pairs(out) do if H.valid(v) then m = v end end
    if not m then return false, "mokujin spawn failed" end
    pcall(function() m.StaticMesh:SetSimulatePhysics(false) end)   -- frozen in the pose, can't be grabbed (scare 34)
    pcall(function() m.StaticMesh:SetCollisionEnabled(0) end)      -- it overlaps the ceiling; nothing to bump
    pcall(function() m:setIgnoreSave(true) end)                     -- never in a save
    pcall(function() m:K2_SetActorLocationAndRotation(feet, rot, false, {}, true) end)
    D.a = m
    D.gen = D.gen + 1
    local gen, t0, seen = D.gen, os.clock(), false
    local function tick()
        if D.gen ~= gen then return end
        if not H.valid(m) then D.a = nil; return end
        local ok, ang, d, eye = pcall(look_angle, head)
        if ok then
            if not seen and ang < 8 and d < 1500 then
                seen = true
                local snd = M.jump(short_of(eye, head, 30), 2)
                log(string.format("vent doll: looked at from %.1f m, jumpscare %s", d / 100, tostring(snd)))
            elseif seen and ang > 30 then doll_stop("looked away"); return
            elseif not seen and (os.clock() - t0 > 300 or d > 2000) then doll_stop(d > 2000 and "player left" or "never seen"); return end
        end
        H.after(0.1, tick)
    end
    H.after(0.1, tick)
    return true, string.format("a mokujin lies in the %s %.1f m away, head out %.1f m above the eyes (tilt %d deg, pose P%.0f Y%.0f R%.0f)",
        where, H.dist(vent, cam) / 100, (head.Z - cam.Z) / 100, S.vd_tilt, rot.Pitch, rot.Yaw, rot.Roll)
end

-------------------------------------------------------------------------------- 49 mimic steps
-- Every 75 cm the player walks, one footstep 3 m behind them, 0.2 s late; standing still = silence. Surface sound:
-- the game's foot_def (indoors) or foot_grass (outdoors) cue (checked every 5 s). 40-75 s.
local F = { gen = 0, on = false }
local function steps_stop(why, forget)
    F.gen = F.gen + 1
    if F.on and not forget then log("copied footsteps over (" .. tostring(why) .. ")") end
    F.on = false
end
local function steps_run(fixed)
    if F.on then return false, "already following" end
    if not H.camera() then return false, "no camera" end
    F.on = true
    F.gen = F.gen + 1
    local gen, T, t0, last = F.gen, fixed and 40 or rnd(40, 75), os.clock(), os.clock()
    local acc, n, path, checked = 0, 0, STEP_IN, -99
    local function tick()
        if F.gen ~= gen then return end
        local now = os.clock()
        if now - t0 > T then steps_stop(string.format("%d step(s) copied", n)); return end
        if now - checked > 5 then checked = now; path = H.indoors() and STEP_IN or STEP_OUT end
        local v = speed()
        if v < 15 then acc = 0
        else
            acc = acc + v * (now - last)
            if acc >= 75 then
                acc = acc - 75
                H.after(0.2, function()
                    if F.gen ~= gen then return end
                    local c, y = H.camera()
                    if c then H.play_at(path, H.around(c, y + 180 + rnd(-12, 12), 300, -150), 0.9, true); n = n + 1 end
                end)
            end
        end
        last = now
        H.after(0.1, tick)
    end
    H.after(0.1, tick)
    return true, string.format("footsteps copy the player's for %.0f s (stop when they stop)", T)
end

-------------------------------------------------------------------------------- 50 fake safe
-- A jumpscare 2.5 m behind-ish (and a light flicker if a lit room is near), fakesafe_quiet s (+-20 %) of nothing,
-- then a smaller one: a breath at the head.
local FS = { gen = 0, on = false }
local function fake_stop(why, forget)
    FS.gen = FS.gen + 1
    if FS.on and not forget then log("fake safe over (" .. tostring(why) .. ")") end
    FS.on = false
end
local function fake_run(fixed)
    if FS.on then return false, "already running" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    local snd = M.jump(H.around(cam, yaw + rnd(120, 240), 250, 0), 1.6)
    if not snd then return false, "no jumpscare sound found" end
    local fl = false
    pcall(function() fl = H.flicker() and true or false end)
    FS.on = true
    FS.gen = FS.gen + 1
    local gen, T = FS.gen, S.fakesafe_quiet * (fixed and 1 or rnd(0.8, 1.2))
    H.after(T, function()
        if FS.gen ~= gen then return end
        local ok, msg = H.breath(false)
        log("fake safe: second scare after " .. math.floor(T) .. " s: " .. tostring(ok and msg or "could not run"))
        FS.on = false
    end)
    return true, string.format("jumpscare %s%s, then quiet for %.0f s, then a smaller one", snd, fl and " with a flicker" or "", T)
end

-------------------------------------------------------------------------------- 51 lights toward you
-- The lit, powered light groups (trigger_lightRoot_C) within 40 m, at most 8 nearest, go out one at a time from the
-- farthest to the nearest, the game's leverOff sound at each, 1-1.8 s apart. 4-7 s of darkness, then every group
-- back as its switch says (updLig, scare 1's way). Uses main.lua's light lock, so PANIC puts them back.
local L = { gen = 0 }
local function toward_stop(why, forget) L.gen = L.gen + 1 end
local function toward_run(fixed)
    if H.lights_busy() then return false, "lights are busy" end
    if H.big() then return false, "a big scare is running" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local groups = H.lit_groups(40)
    if #groups < 2 then return false, string.format("needs 2+ lit rooms within 40 m (%d)", #groups) end
    table.sort(groups, function(a, b) return H.dist(H.loc(a), cam) < H.dist(H.loc(b), cam) end)
    while #groups > 8 do table.remove(groups) end
    local order = {}
    for i = #groups, 1, -1 do order[#order + 1] = groups[i] end
    H.lights_take(groups)
    L.gen = L.gen + 1
    local gen, gap, i = L.gen, fixed and 1.3 or rnd(1.0, 1.8), 0
    local hold = fixed and 5 or rnd(4, 7)
    local function step()
        if L.gen ~= gen or H.lights_busy() ~= groups then return end
        i = i + 1
        local g = order[i]
        if not g then H.after(hold, function() if H.lights_busy() == groups then H.lights_restore("lights toward you done") end end); return end
        if H.valid(g) then
            pcall(H.lamps_set, { g }, false)
            local c = H.camera() or cam
            local lamp = H.nearest_lamp({ g }, c)
            H.play_at(BREAKER, lamp and H.loc(lamp) or H.loc(g), 2, true)
        end
        H.after(gap, step)
    end
    step()
    return true, string.format("%d light group(s) go out one by one toward the player, %.1f s apart, then %.0f s dark", #order, gap, hold)
end

-------------------------------------------------------------------------------- 52 don't move
-- A heartbeat for 15-25 s (getting faster). After 1.5 s grace, if the player's body moves faster than 60 cm/s
-- (walking; turning the head does not count) the heartbeat stops and the punishment comes: "Scare" = a jumpscare
-- right behind the head, the lights within 15 m out for 5 s, sanity - dontmove_sanity %; "HUNT" = the HUNT (the
-- scare if a HUNT can't start). Standing still the whole time: the heartbeat fades, nothing else.
local DM = { gen = 0, on = false }
local function dm_stop(why, forget)
    DM.gen = DM.gen + 1
    if DM.on and not forget then log("don't move over (" .. tostring(why) .. ")") end
    DM.on = false
end
local function punish(v)
    local how = "scare"
    if S.dontmove_punish == 1 then
        local ok, msg = H.hunt()
        if ok then log(string.format("don't move: the player moved (%.0f cm/s): HUNT", v)); return end
        how = "scare (HUNT could not start: " .. tostring(msg) .. ")"
    end
    local cam, yaw = H.camera()
    local snd = cam and M.jump(H.around(cam, yaw + 180, 40, 0), 2.2) or nil
    local lost = 0
    local ls = H.sanity()
    if ls and S.dontmove_sanity > 0 then
        pcall(function() local s0 = ls.sanity; ls.sanity = math.max(0, s0 - S.dontmove_sanity / 100); lost = s0 - ls.sanity end)
    end
    local dark = 0
    if not H.lights_busy() and not H.big() then
        local g = H.lit_groups(15)
        if #g > 0 then
            H.lights_take(g); pcall(H.lamps_set, g, false); dark = #g
            H.after(5, function() if H.lights_busy() == g then H.lights_restore("don't move punishment done") end end)
        end
    end
    log(string.format("don't move: the player moved (%.0f cm/s): %s, jumpscare %s, sanity -%.0f %%, %d light group(s) out", v, how, tostring(snd), lost * 100, dark))
end
local function dm_run(fixed)
    if DM.on then return false, "already running" end
    if not H.camera() then return false, "no camera" end
    DM.on = true
    DM.gen = DM.gen + 1
    local gen, T, t0 = DM.gen, fixed and 15 or rnd(15, 25), os.clock()
    local beat, next_beat = 1.0, os.clock()
    local function tick()
        if DM.gen ~= gen then return end
        local t = os.clock() - t0
        if t > T then
            H.play_2d(HEART, 0.4)
            dm_stop("stood still: safe"); return
        end
        if os.clock() >= next_beat then
            H.play_2d(HEART, 0.6 + 0.4 * t / T)
            beat = math.max(0.55, beat * 0.95); next_beat = os.clock() + beat
        end
        if t > 1.5 then
            local v = speed()
            if v > 60 then dm_stop("moved"); pcall(punish, v); return end
        end
        H.after(0.1, tick)
    end
    tick()
    return true, string.format("heartbeat for %.0f s: moving gets punished (%s)", T, S.dontmove_punish == 1 and "HUNT" or "scare")
end

-------------------------------------------------------------------------------- 1.9.16: scares 53-58
-- 2D sounds Haunt can stop (SpawnSound2D components); every one is stopped on its scare's end, PANIC and mod off.
local function sound2d(path, vol, pitch)
    local snd = H.asset(path)
    if not snd then return nil end
    local c = nil
    pcall(function() c = H.gps():SpawnSound2D(H.player(), snd, math.max(0.01, S.volume * vol), pitch or 1, 0, nil, false, false) end)
    if H.valid(c) and HAUNT_TRACK then HAUNT_TRACK(c, "more") end   -- 1.9.40: also on main's list (PANIC / watchdog)
    return H.valid(c) and c or nil
end
local function sound_off(c) if H.valid(c) then pcall(function() c:Stop() end); pcall(function() c:K2_DestroyComponent(c) end) end end
-- 53 Infrasound: the game's signal_bassechos1_low at half pitch (a deep rumble), fading in over 6 s, held, fading out
-- over 6 s; 20-40 s in all. Restarted if the wave ends early.
local IS = { gen = 0, c = nil }
local RUMBLE = FX .. "signals/signal_bassechos1_low.signal_bassechos1_low"
local function infra_stop(why, forget)
    IS.gen = IS.gen + 1
    if IS.c then if not forget then sound_off(IS.c); log("infrasound off (" .. tostring(why) .. ")") end end
    IS.c = nil
end
local function infra_run(fixed)
    if IS.c then return false, "already rumbling" end
    local c = sound2d(RUMBLE, 0.05, 0.5)
    if not c then return false, "rumble sound not found" end
    IS.c = c
    IS.gen = IS.gen + 1
    local gen, T, t0 = IS.gen, fixed and 20 or rnd(20, 40), os.clock()
    local function tick()
        if IS.gen ~= gen then return end
        local t = os.clock() - t0
        if t >= T then infra_stop("time"); return end
        local v = math.min(1, t / 6, (T - t) / 6)
        local playing = false
        pcall(function() playing = IS.c:IsPlaying() end)
        -- SpawnSound2D(bAutoDestroy false): a finished wave's component stays until destroyed, so drop it first
        if not playing then sound_off(IS.c); IS.c = sound2d(RUMBLE, 0.05, 0.5) end
        if IS.c then pcall(function() IS.c:SetVolumeMultiplier(math.max(0.01, S.volume * 1.6 * v)) end) end
        H.after(0.25, tick)
    end
    H.after(0.25, tick)
    return true, string.format("low rumble for %.0f s", T)
end

-- 54 Red light: every lamp of the lit light groups within 30 m (ceilingLamp_C.PointLight, ambientLight_C top/bottom
-- RectLight) turns deep red (SetLightColor, sRGB off) for 10-20 s while the game's ambience_threat plays; the old
-- colours are read first and written back on every end (time, PANIC, mod off). Holds the light lock meanwhile.
local RL = { gen = 0, saved = nil, c = nil, groups = nil }
local THREAT = "/Game/audio/ambience/ambience_threat.ambience_threat"
local function lamp_lights(groups)
    local out = {}
    for _, lr in ipairs(groups) do
        if H.valid(lr) then
            pcall(function() for i = 1, lr.lights:GetArrayNum() do local l = lr.lights[i]; if H.valid(l) and H.valid(l.PointLight) then out[#out + 1] = l.PointLight end end end)
            pcall(function() for i = 1, lr.ambs:GetArrayNum() do local a = lr.ambs[i]
                if H.valid(a) then for _, k in ipairs({ "bottomLight", "topLight" }) do if H.valid(a[k]) then out[#out + 1] = a[k] end end end end end)
        end
    end
    return out
end
local function red_stop(why, forget)
    RL.gen = RL.gen + 1
    if forget then RL.saved, RL.c, RL.groups = nil, nil, nil; return end
    if RL.saved then
        local n = 0
        for _, e in ipairs(RL.saved) do
            if H.valid(e[1]) then
                local c = e[2]
                if pcall(function() e[1]:SetLightColor({ R = c.R / 255, G = c.G / 255, B = c.B / 255, A = c.A / 255 }, false) end) then n = n + 1 end
            end
        end
        log(string.format("red light over (%s): %d of %d light(s) back to their colour", tostring(why), n, #RL.saved))
    end
    sound_off(RL.c)
    if RL.groups and H.lights_busy() == RL.groups then H.lights_restore("red light " .. tostring(why)) end
    RL.saved, RL.c, RL.groups = nil, nil, nil
end
local function red_run(fixed)
    if RL.saved then return false, "already red" end
    if H.lights_busy() then return false, "lights are busy" end
    if H.big() then return false, "a big scare is running" end
    local groups = H.lit_groups(30)
    if #groups == 0 then return false, "no lit room within 30 m" end
    local saved = {}
    for _, l in ipairs(lamp_lights(groups)) do
        local ok, col = pcall(function() local c = l.LightColor; return { R = c.R, G = c.G, B = c.B, A = c.A } end)
        if ok and col then saved[#saved + 1] = { l, col } end
    end
    if #saved == 0 then return false, "no lamp colour could be read" end
    H.lights_take(groups)
    RL.groups, RL.saved = groups, saved
    for _, e in ipairs(saved) do pcall(function() e[1]:SetLightColor({ R = 1, G = 0.02, B = 0.01, A = 1 }, false) end) end
    RL.c = sound2d(THREAT, 0.9, 1)
    RL.gen = RL.gen + 1
    local gen, T = RL.gen, fixed and 12 or rnd(10, 20)
    H.after(T, function() if RL.gen == gen then red_stop("time") end end)
    return true, string.format("%d light(s) in %d group(s) red for %.0f s%s", #saved, #groups, T, RL.c and ", uneasy music" or "")
end

-- 55 Shadow in the corner / 56 Jerky figure ("flicker reveal"). The room lights within 12 m (or the flashlight, menu
-- "Scares 55-56 light": Auto = room lights if lit, else the flashlight if it is on) go dark; the game's shadow figure
-- is shown ONLY during the short moments the light blinks back on. 55: it stands still at the edge of the room (near a
-- wall ahead, off to one side); 56: each blink it is closer, the last one right in front of the face with a
-- jumpscare. Before the light comes back for good it is gone. Room lights use the light lock, the flashlight its own.
local RV = { gen = 0, a = nil, kind = nil, groups = nil, flash = nil }
local function rv_light(on)
    if RV.kind == "room" then
        if RV.groups and H.lights_busy() == RV.groups then pcall(H.lamps_set, RV.groups, on) end
    elseif RV.kind == "flash" then
        local p = H.player()
        if p and H.flash_busy() == RV.flash then pcall(function() p.light_R:SetVisibility(on, false) end) end
    end
end
local function rv_stop(why, forget)
    RV.gen = RV.gen + 1
    if not forget then
        kill(RV.a)
        if RV.kind == "room" and RV.groups and H.lights_busy() == RV.groups then H.lights_restore("flicker reveal " .. tostring(why)) end
        if RV.kind == "flash" and RV.flash and H.flash_busy() == RV.flash then H.flash_restore("flicker reveal " .. tostring(why)) end
    end
    RV.a, RV.kind, RV.groups, RV.flash = nil, nil, nil, nil
end
-- a floor point d cm out along yaw (deg) with a clear line from the eyes; nil if a wall is closer
local function floor_at(cam, yaw, d)
    local p = H.around(cam, yaw, d, 0)
    if H.trace(cam, p) then return nil end
    local down, hl = H.trace(p, { X = p.X, Y = p.Y, Z = p.Z - 400 })
    if not (down and hl) then return nil end
    return { X = p.X, Y = p.Y, Z = hl.Z + 95 }
end
local function reveal_run(jerky, fixed)
    if RV.kind then return false, "already running" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    local p = H.player()
    local mode = S.reveal_light
    local groups = (mode ~= 2 and not H.lights_busy() and not H.big()) and H.lit_groups(12) or {}
    local flash_ok = p and H.valid(p.light_R) and p.flashlight and not H.flash_busy()
    local kind
    if mode == 1 then kind = #groups > 0 and "room" or nil
    elseif mode == 2 then kind = flash_ok and "flash" or nil
    else kind = (#groups > 0 and "room") or (flash_ok and "flash") or nil end
    if not kind then return false, mode == 2 and "flashlight off" or (mode == 1 and "no lit room within 12 m" or "no lit room within 12 m and the flashlight is off") end
    -- spots: 55 one spot ahead, off to one side, a bit before the wall; 56 a line from 6-8 m to 1 m straight ahead
    local spread = kind == "flash" and 6 or 30
    local spots = {}
    if jerky then
        local side = rnd(-spread / 3, spread / 3)
        local far = fixed and 700 or rnd(600, 800)
        local hit = nil
        for d = far, 150, -50 do if floor_at(cam, yaw + side, d) then hit = d; break end end
        if not hit then return false, "no room ahead for it" end
        for i = 0, 4 do
            local d = hit + (100 - hit) * i / 4
            local at = floor_at(cam, yaw + side, d) or floor_at(cam, yaw, d)
            if at then spots[#spots + 1] = at end
        end
    else
        for _ = 1, 12 do
            local ang = yaw + (math.random() < 0.5 and -1 or 1) * rnd(spread / 3, spread)
            local wall, hl = H.trace(cam, H.around(cam, ang, 900, 0))
            local d = (wall and hl) and (H.dist(cam, hl) - 60) or rnd(500, 700)
            if d >= 300 then local at = floor_at(cam, ang, d); if at then spots[1] = at; break end end
        end
    end
    if #spots == 0 then return false, "no spot for it in view" end
    if kind == "room" then H.lights_take(groups); RV.groups = groups
    else RV.flash = {}; H.flash_take(RV.flash) end
    RV.kind = kind
    local a, e = H.spawn_facing(FIGURE, spots[1], function(x) H.figure_setup(x, true) end)
    if not a then rv_stop("spawn failed"); return false, e end
    RV.a = a
    pcall(function() a:SetActorHiddenInGame(true) end)
    rv_light(false)
    RV.gen = RV.gen + 1
    local gen, k = RV.gen, 0
    local blinks = jerky and #spots or (fixed and 3 or math.random(3, 4))
    local function step()
        if RV.gen ~= gen then return end
        k = k + 1
        if k > blinks then rv_stop(jerky and "reached them" or "done"); return end
        if jerky then
            local at = spots[k]
            local c2 = H.camera() or cam
            pcall(function() a:K2_SetActorLocationAndRotation(at, { Pitch = 0, Yaw = face_yaw(at, c2), Roll = 0 }, false, {}, true) end)
        end
        pcall(function() a:SetActorHiddenInGame(false) end)
        rv_light(true)
        if jerky and k == blinks then M.jump(nil, 1.4) end
        H.after(jerky and rnd(0.15, 0.3) or rnd(0.12, 0.25), function()
            if RV.gen ~= gen then return end
            pcall(function() a:SetActorHiddenInGame(true) end)
            rv_light(false)
            H.after(k == blinks and 0.6 or rnd(0.6, 1.3), step)
        end)
    end
    H.after(1.0, step)
    return true, string.format("%s with the %s: %d blink(s), first at %.1f m", jerky and "jerky figure" or "shadow in the corner",
        kind == "room" and string.format("room lights (%d group(s))", #groups) or "flashlight", blinks, H.dist(spots[1], cam) / 100)
end

-- 57 Lurker (docs/IDEAS.md): a 10-15 min session. Every 30-90 s a roll: about 40 % of them the game's shadow figure
-- stands far off at the edge of the view (outdoors 60-80 / 40-55 / 25-35 m for appearance 1/2/3; indoors the far end
-- of the room or corridor that way, then 70 % and 50 % of it, never under 5 m), the rest nothing. Looking at it for
-- 1.5 s or walking 4 m toward it makes it fade (the game's dissolve). A figure nobody saw is gone at the next roll.
-- After 3 appearances, on time, sleep, PANIC or mod off the session ends. lurker_now (1 pt) = an appearance now,
-- lurker_end (1 pt) = end it. Friends see it in /haunt-status (MORE.status).
local LK = { gen = 0, on = false, a = nil, till = 0, left = 3, force = false, finale = false, dark = nil, fl = nil }
local lk_finale   -- 60, below
local function lk_clear(dissolve)
    if H.valid(LK.a) then pcall(function() if dissolve then LK.a:dissolve() else LK.a:K2_DestroyActor() end end) end
    LK.a = nil
end
local function lurker_stop(why, forget)
    LK.gen = LK.gen + 1
    if LK.on and not forget then
        lk_clear(true); log("lurker " .. (LK.finale and "finale" or "session") .. " over (" .. tostring(why) .. ")")
        if LK.dark and H.lights_busy() == LK.dark then H.lights_restore("lurker finale " .. tostring(why)) end
        if LK.fl and H.flash_busy() == LK.fl then H.flash_restore("lurker finale " .. tostring(why)) end
    end
    LK.on, LK.a, LK.force, LK.finale, LK.dark, LK.fl = false, nil, false, false, nil, nil
end
local function lk_place(stage)
    local cam, yaw = H.camera()
    if not cam then return nil end
    local inside = H.indoors()
    for _ = 1, 16 do
        local ang = yaw + (math.random() < 0.5 and -1 or 1) * rnd(35, 60)
        local d
        if inside then
            local wall, hl = H.trace(cam, H.around(cam, ang, 3000, 0))
            local free = (wall and hl) and (H.dist(cam, hl) - 100) or 3000
            d = math.max(500, free * ({ 1, 0.7, 0.5 })[stage])
            if free < 500 then d = nil end
        else
            d = ({ rnd(6000, 8000), rnd(4000, 5500), rnd(2500, 3500) })[stage]
        end
        if d then
            local at = floor_at(cam, ang, d)
            if at then return at, d end
        end
    end
end
local function lk_roll(gen)
    if LK.gen ~= gen or not LK.on then return end
    local now = os.time()
    local why = H.blocked()
    if why and why ~= "game is paused" then lurker_stop(why); return end
    if now >= LK.till then lurker_stop("time"); return end
    if H.valid(LK.a) and not LK.a.dissolved then lk_clear(false) end
    LK.a = nil
    if LK.left <= 0 then if LK.finale then lk_finale(gen) else lurker_stop("3 appearances done") end return end
    if LK.force or LK.finale or math.random() < 0.4 then
        LK.force = false
        local stage = 4 - LK.left
        local at, d = lk_place(stage)
        if at then
            local a = H.spawn_facing(FIGURE, at, function(x) H.figure_setup(x, true) end)
            if a then
                LK.a = a
                LK.left = LK.left - 1
                local c0 = H.camera()
                local d0, looked = c0 and H.dist(c0, at) or d, 0
                log(string.format("lurker: appearance %d of 3, %.0f m away", stage, d / 100))
                local function watch()
                    if LK.gen ~= gen or LK.a ~= a then return end
                    if not H.valid(a) or a.dissolved then LK.a = nil; return end
                    local ok, ang, dd = pcall(look_angle, at)
                    if ok then
                        if ang < math.max(3, math.deg(math.atan(60, math.max(1, dd)))) then looked = looked + 0.2 else looked = 0 end
                        if looked >= 1.5 or d0 - dd > 400 then
                            pcall(function() a:dissolve() end)
                            log("lurker: " .. (looked >= 1.5 and "looked at" or "walked toward") .. ", it faded")
                            LK.a = nil; return
                        end
                    end
                    H.after(0.2, watch)
                end
                H.after(0.2, watch)
            end
        end
    end
    H.after(LK.finale and rnd(25, 45) or rnd(30, 90), function() lk_roll(gen) end)
end
local function lurker_run(fixed)
    if LK.on then return false, "a lurker session is already running" end
    if not H.camera() then return false, "no camera" end
    LK.on, LK.left, LK.force = true, 3, fixed and true or false
    LK.till = os.time() + math.floor(fixed and 600 or rnd(600, 900))
    LK.gen = LK.gen + 1
    local gen = LK.gen
    H.after(fixed and 2 or rnd(30, 90), function() lk_roll(gen) end)
    return true, string.format("lurker session for %d min (up to 3 appearances)", math.floor((LK.till - os.time()) / 60))
end
local function lurker_now()
    if not LK.on then return false, "no lurker session is running (start one with lurker)" end
    if LK.finale then return false, "not during the lurker finale" end
    if H.valid(LK.a) then return false, "it is already out there" end
    LK.force = true
    LK.gen = LK.gen + 1
    local gen = LK.gen
    H.after(0.5, function() lk_roll(gen) end)
    return true, "the lurker shows itself in a moment"
end
local function lurker_end()
    if not LK.on then return false, "no lurker session is running" end
    if LK.finale then return false, "the lurker finale can't be ended" end
    lurker_stop("ended by a friend")
    return true, "lurker session ended"
end
function M.status(f)
    if LK.on and not LK.finale then f:write(string.format("lurker=%d|%d\n", LK.till, LK.left)) end
    if M.pool.name then f:write(string.format("pooled=%s|%d|%d\n", M.pool.name, M.pool_running(M.pool.name) and 1 or 0, M.pool.ready)) end
end

-- 58 Fake-out (docs/IDEAS.md): the HUNT's own build-up (hunt_run fake mode: flicker, heartbeat, steps) and then
-- nothing; 20-40 s later one small scare (a random one of sound, breath, knock, bang that is on). Shares the HUNT
-- cooldown both ways (last_fx.hunt), so friends and the player can't tell them apart. At most one fake-out per two
-- real HUNTs (the first one is free); counted while the game runs.
M.hunts, M.fakes = 0, 0
local function small_scare()
    local pool = {}
    for _, n in ipairs({ "sound", "breath", "knock", "bang" }) do if S["fx_" .. n] ~= 0 and M.ALL and M.ALL[n] then pool[#pool + 1] = n end end
    if #pool == 0 then return "none is on" end
    local n = pool[math.random(#pool)]
    local ok, done, msg = pcall(M.ALL[n].run, {}, false)
    return n .. ": " .. tostring(ok and (done and msg or ("could not: " .. tostring(msg))) or done)
end
local function fake_out_run(fixed)
    local now = os.time()
    if not fixed then
        local lf = M.last_fx and M.last_fx.hunt
        local cd = math.min(M.ALL and M.ALL.hunt and M.ALL.hunt.cd or 1800, S.cd_max)
        if lf and now - lf < cd then return false, string.format("hunt cooldown (%d s left)", cd - (now - lf)) end
        if M.fakes > math.floor(M.hunts / 2) then return false, "not now (at most one fake-out per two real HUNTs)" end
    end
    local ok, msg = H.hunt_run(fixed, true, function() log("fake-out follow-up: " .. small_scare()) end)
    if not ok then return false, msg end
    if not fixed then M.fakes = M.fakes + 1; if M.last_fx then M.last_fx.hunt = now end end
    return true, "fake-out: " .. tostring(msg)
end

-- 59 The Long Night (pool only, docs/POOLED-SPOOKS.md #3; the user: paced, shorter and more intense, about 4-5 min).
-- Three acts with quiet gaps, each piece is an existing scare's own code: act 1 (0-50 s) a low rumble, a knock,
-- footsteps that copy theirs; quiet; act 2 (100-165 s) red light, the shadow in the corner, a breath; quiet; act 3
-- (200 s) a real HUNT, and when it is over, about 25 s later, the fake-out (its build-up, then nothing, then a small
-- sound). A piece that can't run now (off in the menu, lights busy) becomes a plain sound. Sleep, PANIC, mod off or a
-- level change end the night; each piece cleans up after itself as it always does.
local NL = { gen = 0, on = false }
local function night_stop(why, forget)
    NL.gen = NL.gen + 1
    if NL.on and not forget then log("long night over (" .. tostring(why) .. ")") end
    NL.on = false
end
local function nl_piece(n)
    local e = M.ALL and M.ALL[n]
    local ok, done, msg = true, false, "off in the menu"
    if e and S["fx_" .. n] ~= 0 then ok, done, msg = pcall(e.run, {}, false) end
    if ok and done then return n .. ": " .. tostring(msg) end
    local ok2, d2, m2 = false, false, "no sound scare"
    if M.ALL and M.ALL.sound then ok2, d2, m2 = pcall(M.ALL.sound.run, {}, false) end
    return string.format("%s could not run (%s), a sound instead: %s", n, tostring(ok and msg or done), tostring(ok2 and d2 and m2 or "none"))
end
local function night_run(fixed)
    if NL.on then return false, "already running" end
    if H.big() then return false, "a big scare is running" end
    if not H.camera() then return false, "no camera" end
    NL.on = true
    NL.gen = NL.gen + 1
    local gen, k = NL.gen, fixed and 1 or rnd(0.9, 1.15)
    local function live()
        if NL.gen ~= gen or not NL.on then return false end
        local why = H.blocked()
        if why and why ~= "game is paused" then night_stop(why); return false end
        return true
    end
    local function finale()
        if not live() then return end
        local ok, msg = H.hunt_run(false, true, function()
            if NL.gen ~= gen then return end
            log("long night: fake-out follow-up: " .. small_scare()); night_stop("done")
        end)
        log("long night: act 3, fake-out: " .. tostring(msg))
        if not ok then night_stop("done") end
    end
    local plan = { { 0, "infrasound", 1 }, { 25, "knock", 1 }, { 50, "mimic_steps", 1 }, { 100, "red_light", 2 },
        { 135, "shadow_corner", 2 }, { 165, "breath", 2 }, { 200, "hunt", 3 } }
    for _, x in ipairs(plan) do
        H.after(x[1] * k + 0.5, function()
            if not live() then return end
            log(string.format("long night: act %d, %s", x[3], nl_piece(x[2])))
            if x[2] ~= "hunt" then return end
            local waited = 0
            local function wait_hunt()   -- the fake-out comes about 25 s after the HUNT is over
                if not live() then return end
                waited = waited + 2
                if H.big() and waited < 240 then H.after(2, wait_hunt); return end
                H.after(fixed and 10 or rnd(20, 30), finale)
            end
            H.after(2, wait_hunt)
        end)
    end
    return true, string.format("long night: three acts over about %.0f min, ends with a HUNT and a fake-out", (200 * k + 120) / 60)
end

-- 60 Lurker Finale (pool only, #15): a short lurker session (3 sure appearances 25-45 s apart, closer each time, the
-- same rules as 57), then it comes: it stands 6 m behind the player and steps closer every 0.8 s with footsteps
-- (4.5, 3, 1.5 m) while they don't look; a breath at 1.5 m, then a blackout: lit room lights within 15 m and the
-- flashlight off for 4 s, a jumpscare sound, and it is gone when the light comes back. Turning to look at it early
-- starts the blackout at once. lurker_now / lurker_end don't work on it.
lk_finale = function(gen)
    if LK.gen ~= gen then return end
    local dists, k, done = { 600, 450, 300, 150 }, 0, false
    local function blackout(why)
        if LK.gen ~= gen or done then return end
        done = true
        local groups = (not H.lights_busy() and not H.big()) and H.lit_groups(15) or {}
        if #groups > 0 then H.lights_take(groups); LK.dark = groups; pcall(H.lamps_set, groups, false) end
        local p = H.player()
        if p and H.valid(p.light_R) and p.flashlight and not H.flash_busy() then
            LK.fl = {}; H.flash_take(LK.fl); pcall(function() p.light_R:SetVisibility(false, false) end)
        end
        local snd = M.jump(nil, 1.5)
        lk_clear(false)
        log(string.format("lurker finale: blackout (%s), %d light group(s), flashlight %s, sound %s", why, #groups, LK.fl and "off" or "untouched", tostring(snd)))
        H.after(4, function() if LK.gen == gen then lurker_stop("finale done") end end)
    end
    local function step()
        if LK.gen ~= gen or done then return end
        if H.valid(LK.a) then
            local ok, ang = pcall(look_angle, H.loc(LK.a))
            if ok and ang < 35 then blackout("they turned and looked"); return end
        end
        k = k + 1
        local c, y = H.camera()
        if not c then lurker_stop("no camera"); return end
        local at
        for _, off in ipairs({ 0, -20, 20, -40, 40 }) do at = floor_at(c, y + 180 + off, dists[k]); if at then break end end
        if at then
            if H.valid(LK.a) then
                pcall(function() LK.a:K2_SetActorLocationAndRotation(at, { Pitch = 0, Yaw = face_yaw(at, c), Roll = 0 }, false, {}, true) end)
            else
                LK.a = H.spawn_facing(FIGURE, at, function(x) H.figure_setup(x, true) end)
            end
            H.play_at(H.indoors() and STEP_IN or STEP_OUT, { X = at.X, Y = at.Y, Z = at.Z - 90 }, 1.2, true)
            log(string.format("lurker finale: it is %.1f m behind them", dists[k] / 100))
        end
        if k < #dists then H.after(0.8, step); return end
        pcall(H.breath, false)
        H.after(1.5, function() blackout("it reached them") end)
    end
    log("lurker finale: the last appearance is done, it comes now")
    H.after(rnd(4, 8), step)
end
local function finale_run(fixed)
    if LK.on then return false, "a lurker session is running (end it first)" end
    if H.big() then return false, "a big scare is running" end
    if not H.camera() then return false, "no camera" end
    LK.on, LK.finale, LK.left, LK.force = true, true, 3, true
    LK.till = os.time() + 600   -- safety end
    LK.gen = LK.gen + 1
    local gen = LK.gen
    H.after(fixed and 2 or rnd(10, 20), function() lk_roll(gen) end)
    return true, "lurker finale: 3 appearances, closer each time, then it comes for them (about 2-3 min)"
end

-- pool-only rules (1.9.17): bought only through a fear pot (/haunt-pot, HauntBot asks a second friend to confirm),
-- one at a time, a shared cooldown (menu: pooled_cd) after each. main.lua asks pool_why before and calls pool_started.
M.POOL = { long_night = true, lurker_finale = true, lockdown = true, storm = true }
M.pool = { name = nil, ready = 0 }
function M.pool_why(name, payers)
    if not payers then return "pool-only: friends buy it together with /haunt-pot" end
    local left = M.pool.ready - os.time()
    if left > 0 then return string.format("pool-only spooks cooldown (%d min left)", math.ceil(left / 60)) end
end
function M.pool_started(name) M.pool.name = name; M.pool.ready = os.time() + 60 * S.pooled_cd end
function M.pool_running(n)
    if n == "long_night" then return NL.on end
    if n == "lurker_finale" then return LK.on and LK.finale end
    return H.big() == n
end

-------------------------------------------------------------------------------- API for main.lua
M.EFFECTS = {
    watcher       = { cost = 3, cd = 900,  stop = watcher_stop, run = function(_, fx) return watcher_run(fx) end },
    vent_doll     = { cost = 3, cd = 900,  stop = doll_stop,    run = function(_, fx) return doll_run(fx) end },
    mimic_steps   = { cost = 4, cd = 600,  stop = steps_stop,   run = function(_, fx) return steps_run(fx) end },
    fake_safe     = { cost = 3, cd = 900,  stop = fake_stop,    run = function(_, fx) return fake_run(fx) end },
    lights_toward = { cost = 5, cd = 1200, stop = toward_stop,  run = function(_, fx) return toward_run(fx) end },
    dont_move     = { cost = 4, cd = 1200, stop = dm_stop,      run = function(_, fx) return dm_run(fx) end },
    infrasound    = { cost = 2, cd = 900,  stop = infra_stop,   run = function(_, fx) return infra_run(fx) end },
    red_light     = { cost = 3, cd = 900,  stop = red_stop,     run = function(_, fx) return red_run(fx) end },
    shadow_corner = { cost = 4, cd = 900,  stop = rv_stop,      run = function(_, fx) return reveal_run(false, fx) end },
    jerky         = { cost = 7, cd = 1200, stop = rv_stop,      run = function(_, fx) return reveal_run(true, fx) end },
    lurker        = { cost = 4, cd = 1800, stop = lurker_stop,  run = function(_, fx) return lurker_run(fx) end },
    lurker_now    = { cost = 1, cd = 0,    run = function() return lurker_now() end },
    lurker_end    = { cost = 1, cd = 0,    run = function() return lurker_end() end },
    fake_out      = { cost = 4, cd = 1800, run = function(_, fx) return fake_out_run(fx) end },
    long_night    = { cost = 18, cd = 3600, stop = night_stop, run = function(_, fx) return night_run(fx) end },
    lurker_finale = { cost = 16, cd = 2400, run = function(_, fx) return finale_run(fx) end },
}
function M.busy() return H.valid(W.a) or H.valid(D.a) or F.on or FS.on or DM.on or IS.c ~= nil or RL.saved ~= nil or RV.kind ~= nil or LK.on or NL.on end
function M.init(helpers)
    H = helpers
    S = H.S
    log("scares 47-58 loaded (more.lua)")
end

return M
