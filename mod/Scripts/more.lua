-- Haunt scares 47-52 (1.9.14, the user's picks; what they are: docs/SCARES.md, spoilers). Loaded by main.lua like
-- interference.lua; main.lua adds M.EFFECTS to its scare table and M.DEFS to its settings.
--  47 watcher      a figure stands outside a base window at night, looking in (gone when seen, or after 2 min)
--  48 vent_doll    a wooden doll's head pokes out of a ceiling vent above the player; looking straight at it plays a
--                  jumpscare sound, looking away after that removes it
--  49 mimic_steps  footsteps behind the player that copy theirs and stop when they stop
--  50 fake_safe    a jumpscare, a long quiet, then a smaller second scare
--  51 lights_toward light groups go out one by one from the farthest to the player's own, a loud breaker per light
--  52 dont_move    a heartbeat starts: standing still is safe, moving gets punished (scare or HUNT, menu)
-- Every jumpscare sound here comes from M.jump(): never the same sound twice in a row.
-- Each scare has a stop(why, forget) that main.lua calls on PANIC, mod off and (forget) a level change.

local M = {}

M.DEFS = {
    { key = "dontmove_punish", label = "Scare 52 punishment", kind = "choice", def = 0, names = { "Scare", "HUNT" } },
    { key = "dontmove_sanity", label = "Scare 52 sanity loss (%)", kind = "num", def = 10, min = 0, max = 50, step = 5 },
    { key = "fakesafe_quiet",  label = "Scare 50 quiet (s)", kind = "num", def = 60, min = 20, max = 180, step = 10 },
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
    W.a = a
    W.gen = W.gen + 1
    local gen, t = W.gen, 0
    local function tick()
        if W.gen ~= gen then return end
        if not H.valid(a) or a.dissolved then log(string.format("watcher: seen and gone after %d s", t)); W.a = nil; return end
        t = t + 1
        if t >= 120 then watcher_stop("time"); return end
        H.after(1, tick)
    end
    H.after(1, tick)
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
local function doll_stop(why, forget)
    D.gen = D.gen + 1
    if not forget and H.valid(D.a) then kill(D.a); log("vent doll gone (" .. tostring(why) .. ")") end
    D.a = nil
end
local function doll_spot(cam, yaw, fixed)
    local best, bd = nil, 1e9
    for _, cls in ipairs({ "prop_vent_C", "prop_ventStatic_C" }) do
        for _, v in ipairs(FindAllOf(cls) or {}) do
            if H.valid(v) then
                local ok, l = pcall(H.loc, v)
                if ok and l.Z > cam.Z + 60 and l.Z < cam.Z + 500 then
                    local hd = hdist(l, cam)
                    if hd > 150 and hd < 800 and hd < bd and not H.trace(cam, short_of(cam, l, 20)) then best, bd = { X = l.X, Y = l.Y, Z = l.Z - 8 }, hd end
                end
            end
        end
    end
    if best then return best, "vent" end
    if not H.indoors() then return nil, "no vent above the player and not indoors" end
    for _ = 1, 16 do
        local ang = yaw + (fixed and 180 or (math.random() < 0.5 and rnd(80, 180) or rnd(-180, -80)))
        local r = (fixed and 3 or rnd(2.5, 5)) * 100
        local base = H.around(cam, ang, r, 0)
        if not H.trace(cam, base) then
            local up, hl = H.trace(base, { X = base.X, Y = base.Y, Z = base.Z + 500 })
            if up and hl and hl.Z - cam.Z > 60 then
                local at = { X = base.X, Y = base.Y, Z = hl.Z - 6 }
                if not H.trace(cam, short_of(cam, at, 20)) then return at, "ceiling" end
            end
        end
    end
    return nil, "no vent or ceiling spot above the player"
end
local function doll_run(fixed)
    if H.valid(D.a) then return false, "already there" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    local at, where = doll_spot(cam, yaw, fixed)
    if not at then return false, where end
    local pitch = math.deg(math.atan(cam.Z - at.Z, math.max(1, hdist(at, cam))))   -- negative: it looks down at them
    local a, kind = spawn_head(at, { Pitch = pitch, Yaw = face_yaw(at, cam), Roll = 0 })
    if not a then return false, kind end
    D.a = a
    D.gen = D.gen + 1
    local gen, t0, seen = D.gen, os.clock(), false
    local function tick()
        if D.gen ~= gen then return end
        if not H.valid(a) then D.a = nil; return end
        local ok, ang, d, eye = pcall(look_angle, at)
        if ok then
            if not seen and ang < 8 and d < 1500 and not H.trace(eye, short_of(eye, at, 20)) then
                seen = true
                local snd = M.jump(short_of(eye, at, 30), 2)
                log(string.format("vent doll: looked at from %.1f m, jumpscare %s", d / 100, tostring(snd)))
            elseif seen and ang > 30 then doll_stop("looked away"); return
            elseif not seen and (os.clock() - t0 > 300 or d > 2000) then doll_stop(d > 2000 and "player left" or "never seen"); return end
        end
        H.after(0.1, tick)
    end
    H.after(0.1, tick)
    return true, string.format("a doll's head pokes out of the %s %.1f m away, %.1f m above the eyes (%s)", where,
        H.dist(at, cam) / 100, (at.Z - cam.Z) / 100, kind)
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

-------------------------------------------------------------------------------- API for main.lua
M.EFFECTS = {
    watcher       = { cost = 3, cd = 900,  stop = watcher_stop, run = function(_, fx) return watcher_run(fx) end },
    vent_doll     = { cost = 3, cd = 900,  stop = doll_stop,    run = function(_, fx) return doll_run(fx) end },
    mimic_steps   = { cost = 2, cd = 600,  stop = steps_stop,   run = function(_, fx) return steps_run(fx) end },
    fake_safe     = { cost = 3, cd = 900,  stop = fake_stop,    run = function(_, fx) return fake_run(fx) end },
    lights_toward = { cost = 5, cd = 1200, stop = toward_stop,  run = function(_, fx) return toward_run(fx) end },
    dont_move     = { cost = 4, cd = 1200, stop = dm_stop,      run = function(_, fx) return dm_run(fx) end },
}
function M.busy() return H.valid(W.a) or H.valid(D.a) or F.on or FS.on or DM.on end
function M.init(helpers)
    H = helpers
    S = H.S
    log("scares 47-52 loaded (more.lua)")
end

return M
