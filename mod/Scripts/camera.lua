-- Haunt: camera spooks (docs/CAMERA-SPOOKS.md, user picks 2026-12-08). Loaded by main.lua after sikke.lua; global
-- HAUNT_CAM. Spooks that show up on the player's own security cameras, only if they have any.
--
-- Game facts (decompiled, build CL-18319896; files read: objects/prop_camera_bad, prop_camera*, umg/interfaces/
-- ui_laptop, objects/prop_tv2, objects/tickers/ticker_surveilanceMaster, objects/wisp, misc/grayEventController,
-- npc/npc_insanity_genericFigure):
--  * Cameras = prop_camera_bad_C and subclasses (wall props). mainGamemode.allSecurityCameras lists every one placed.
--    Component "cam" (SceneCaptureComponent2D, FOV 135, zoom 30-135; cam_ir is its IR twin) only captures on demand.
--  * Laptop (ui_laptop_C, the player's activeInterface while used): cameras tab = switcher index 5, selected camera =
--    .cam; it calls cam:capture() every updRate while the player is within 2 m and the camera is active, else the
--    feed is cleared to black.
--  * Security TVs (prop_tv2_C.bindedCamera): ticker_surveilanceMaster (gamemode.ticker_securityMaster) captures
--    each of activeSecurityTvs at its camera's updRate, only if renderCam, the TV was rendered in the last 0.2 s and
--    the player is in front of it (forward component).
--  * Switching a camera off the game's way (wisp, gray events): cam.active = false; cam:updState() (red light, black
--    feed). We switch it back with active = true; updState() on every exit path.
--  * The shadow figure's own "Check View Dissolve" uses only the player's frustum + a trace from the player camera
--    (within 10 m), so a camera seeing it never dissolves it.
-- Camera-only: the spook's actor is owned by the player pawn and its meshes are OwnerNoSee. The player's view has the
-- pawn as view actor, a scene capture has the camera prop, so only cameras draw it (the game hides its own third-
-- person body from the player the same way). Proof row: "camera: invisible figure in front of you".
-- User 2026-12-08: mostly camera-only, cam_real_pct % of the time it is really there; armed: waits up to
-- cam_wait_min for them to open a feed; radar dots yes (spawn helpers add them).

local M = {}
local H, S = nil, nil
local function log(m) H.log("camera: " .. m) end

M.DEFS = {
    { key = "cam_wait_min", label = "Camera spooks: wait for them to open a camera (min)", kind = "num", def = 10, min = 1, max = 30, step = 1 },
    { key = "cam_real_pct", label = "Camera spooks: chance it is REALLY there, not only on camera (%)", kind = "num", def = 40, min = 0, max = 100, step = 5 },
    { key = "cam_fig_min", label = "Camera figure: nearest to the camera (m)", kind = "num", def = 4, min = 1, max = 20, step = 0.5 },
    { key = "cam_fig_max", label = "Camera figure: farthest from the camera (m)", kind = "num", def = 15, min = 3, max = 40, step = 1 },
    { key = "cam_fig_s", label = "Camera figure: stays on the feed up to (s)", kind = "num", def = 40, min = 5, max = 180, step = 5 },
    { key = "cam_near_m", label = "Camera spooks: gone when the player comes within (m)", kind = "num", def = 4, min = 1, max = 15, step = 0.5 },
    { key = "cam_lens_cm", label = "Sikke at the lens: face distance from the camera (cm)", kind = "num", def = 45, min = 20, max = 150, step = 5 },
    { key = "cam_lens_s", label = "Sikke at the lens: face shows for (s) before the feed dies", kind = "num", def = 2.5, min = 0.5, max = 10, step = 0.5 },
    { key = "cam_cut_s", label = "Sikke at the lens: feed dead for (s)", kind = "num", def = 4, min = 1, max = 20, step = 1 },
    { key = "cam_lens_light", label = "Sikke at the lens: light on his face (0 = none)", kind = "num", def = 500, min = 0, max = 5000, step = 100 },
    { key = "cam_lens_away_s", label = "Sikke at the lens: gone when they look away from that camera for (s)", kind = "num", def = 1.5, min = 0.5, max = 10, step = 0.5 },
    { key = "cam_lens_max_s", label = "Sikke at the lens: gone after at most (s), whatever happens", kind = "num", def = 20, min = 5, max = 60, step = 5 },
    { key = "cam_vol", label = "Camera spooks: sound from the screen volume", kind = "num", def = 1, min = 0, max = 3, step = 0.1 },
}
M.ORDER = { "cam_watcher", "cam_lens" }
M.LABEL = { cam_watcher = "camera: figure on the feed", cam_lens = "camera: Sikke at the lens" }
M.BOT_NAME = { cam_watcher = "Camera: a figure stares into their security camera", cam_lens = "Camera: Sikke's face at the camera lens" }
M.NOT_RANDOM = { cam_watcher = true, cam_lens = true }   -- cameras are rare; friends and tests only until tested
M.TESTS = {
    { id = "cam_t_info", label = "camera: list my cameras and what I'm watching (log)", fx = "cam_info", free = true },
    { id = "cam_t_ghost", label = "camera: invisible figure 3 m in front of you for 30 s (see it only on a camera)", fx = "cam_ghost", free = true },
    { id = "cam_t_watcher", label = "camera: figure on the feed (open a camera within 3 min)", fx = "cam_watcher", args = { test = true } },
    { id = "cam_t_watcher_real", label = "camera: figure on the feed, REALLY there", fx = "cam_watcher", args = { test = true, real = true }, free = true },
    { id = "cam_t_lens", label = "camera: Sikke at the lens (open a camera within 3 min)", fx = "cam_lens", args = { test = true } },
}

local FIGURE = "/Game/objects/npc/npc_insanity_genericFigure.npc_insanity_genericFigure_C"
local STATIC = "/Game/audio/newsounds/effects/sparksZaps/spark_pofinStatic_Cue.spark_pofinStatic_Cue"

local function valid(x) return H.valid(x) end
-- 1.9.90: same UObject? UE4SS hands out a new Lua object on every property read, so "f.cam == cam" was never true in
-- game: the lens tick never saw the player watching, never screamed/cut the feed, and only ended after the armed time
-- (cam_wait_min + 1 min, 11 min). Compare addresses like the rest of Haunt (fnaf.lua, main.lua).
local function same(a, b)
    if a == nil or b == nil then return false end
    if a == b then return true end
    local ok, r = pcall(function() return a:GetAddress() == b:GetAddress() end)
    return ok and r or false
end
local function cname(a) local n = "?"; pcall(function() n = a:GetClass():GetFName():ToString() end); return n end
local function rnd(a, b) return a + math.random() * (b - a) end
local function v3(v) return { X = v.X, Y = v.Y, Z = v.Z } end
local function yaw_to(from, to) return math.deg(math.atan(to.Y - from.Y, to.X - from.X)) end

-------------------------------------------------------------------------------- cameras and feeds
local function cameras()
    local list, on = {}, 0
    local g = H.gamemode()
    if not g then return list, 0 end
    pcall(function()
        local arr = g.allSecurityCameras
        for i = 1, arr:GetArrayNum() do
            local c = arr[i]
            if valid(c) then list[#list + 1] = c; if c.active then on = on + 1 end end
        end
    end)
    return list, on
end
local function cam_name(c) local n = "?"; pcall(function() n = c.cameraName:ToString() end); if n == "?" then pcall(function() n = tostring(c.cameraName) end) end; return n end
-- the camera's lens: world location, rotation, forward, FOV
local function lens(c)
    local r = nil
    pcall(function()
        local comp = c.cam
        local l, ro, f = comp:K2_GetComponentLocation(), comp:K2_GetComponentRotation(), comp:GetForwardVector()
        r = { at = v3(l), yaw = ro.Yaw, pitch = ro.Pitch, f = v3(f), fov = comp.FOVAngle or 90 }
    end)
    return r
end
-- What the player watches right now: { cam, via = "laptop"|"tv", screen = actor } or nil.
local function feed()
    local p = H.player()
    if not valid(p) then return nil end
    local w = nil
    pcall(function() w = p.activeInterface end)
    if valid(w) and cname(w) == "ui_laptop_C" then
        local idx = -1
        pcall(function() idx = w.switcher:GetActiveWidgetIndex() end)
        if idx < 0 then pcall(function() idx = w.switcher.ActiveWidgetIndex end) end
        local c = nil
        pcall(function() c = w.cam end)
        if idx == 5 and valid(c) and c.active then
            local scr = nil
            pcall(function() scr = w.laptop end)
            return { cam = c, via = "laptop", screen = valid(scr) and scr or nil }
        end
    end
    local g = H.gamemode()
    local eye = H.camera()
    if not g or not eye then return nil end
    local hit = nil
    pcall(function()
        local tk = g.ticker_securityMaster
        local arr = tk.activeSecurityTvs
        for i = 1, arr:GetArrayNum() do
            local tv = arr[i]
            if valid(tv) and valid(tv.bindedCamera) and tv.bindedCamera.active and tv.renderCam then
                local tl = H.loc(tv)
                if H.dist(tl, eye) < 600 and tv:WasRecentlyRendered(0.25) then
                    local f = tv.forward:GetForwardVector()
                    if (eye.X - tl.X) * f.X + (eye.Y - tl.Y) * f.Y + (eye.Z - tl.Z) * f.Z > 0 then
                        hit = { cam = tv.bindedCamera, via = "tv", screen = tv }
                        break
                    end
                end
            end
        end
    end)
    return hit
end
local function feed_text(fd) if not fd then return "none" end; return fd.via .. " " .. cam_name(fd.cam) end

-- camera off / on the game's way (wisp, grays); OFF = cameras we switched off, all switched back on any exit
local OFF = {}
local function cam_set(c, on, why)
    if not valid(c) then return end
    pcall(function() c.active = on; c:updState() end)
    if on then OFF[c] = nil else OFF[c] = true end
    log(string.format("%s switched %s (%s)", cam_name(c), on and "back on" or "off", tostring(why)))
end
local function cams_restore(why) for c in pairs(OFF) do cam_set(c, true, why) end; OFF = {} end

-------------------------------------------------------------------------------- camera-only actors
local function hide_from_player(a)
    local n = 0
    pcall(function() a:SetOwner(H.player()) end)
    pcall(function()
        local cls = StaticFindObject("/Script/Engine.PrimitiveComponent")
        local comps = a:K2_GetComponentsByClass(cls)
        for i = 1, comps:GetArrayNum() do
            local c = comps[i]
            if valid(c) then pcall(function() c:SetOwnerNoSee(true) end); n = n + 1 end
        end
    end)
    return n
end
local function kill(a) if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
local function light_at(p, inten, radius)
    local tr = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = p, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), StaticFindObject("/Script/Engine.PointLight"), tr, 2, nil)
    if not valid(a) then return nil end
    H.gps():FinishSpawningActor(a, tr)
    pcall(function()
        local lc = a.PointLightComponent
        lc:SetMobility(2); lc:SetIntensity(inten); lc:SetAttenuationRadius(radius); lc:SetLightColor({ R = 0.75, G = 0.85, B = 1, A = 1 }, true)
        lc:SetCastShadows(false)
    end)
    return a
end
local function figure_quiet(a)   -- the figure's own looping 1 s whisper timer (see more.lua watcher, 1.9.50)
    local ksl = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    pcall(function() ksl:K2_ClearTimer(a, "timer_whisper") end)
end
-- the player can see point p with their own eyes (clear line, within 40 m)
local function eyes_see(p)
    local eye = H.camera()
    if not eye then return false end
    if H.dist(eye, p) > 4000 then return false end
    return not H.trace(eye, p)
end
local function screen_sound(path, fd, vol)
    local at = fd and fd.screen and valid(fd.screen) and H.loc(fd.screen) or H.camera()
    if at then pcall(H.play_at, path, at, (vol or 1) * S.cam_vol, true) end
end

-------------------------------------------------------------------------------- shared run: armed until a feed shows
-- R = the running camera spook: { id, gen, a (actor), b (Sikke body), lt (light), cam, real, state, t0, till }
local R = nil
M.gen = 0
local function finish(why)
    if not R then return end
    local r = R
    R = nil
    M.gen = M.gen + 1
    if r.b and HAUNT_SIKKE then pcall(HAUNT_SIKKE.body_kill, r.b, why) end
    if valid(r.a) then
        if r.real and not r.hidden then pcall(function() r.a:dissolve() end) else kill(r.a) end
    end
    kill(r.lt)
    cams_restore(why)
    log(string.format("%s over: %s", r.id, tostring(why)))
end
-- wait for a feed (poll 0.5 s), then start(fd); refused at once with no cameras
local function arm(id, args, fixed, start)
    if R then return false, "not usable now: a camera spook is already running (" .. R.id .. ")" end
    local list, on = cameras()
    if #list == 0 then return false, "not usable now: they have no security cameras" end
    if on == 0 then return false, string.format("not usable now: all %d of their cameras are switched off", #list) end
    if id == "cam_lens" and HAUNT_SIKKE == nil then return false, "not usable now: Sikke (sikke.lua) did not load" end
    local wait = (args and args.test) and 180 or S.cam_wait_min * 60
    local real
    if args and args.real ~= nil then real = args.real else real = math.random(100) <= S.cam_real_pct end
    if id == "cam_lens" then real = false end   -- user 2026-12-10: Sikke at the lens shows ONLY on the camera, never in the room
    M.gen = M.gen + 1
    R = { id = id, gen = M.gen, real = real, state = "armed", t0 = os.clock(), till = os.clock() + wait }
    local gen = M.gen
    local function poll()
        if not R or R.gen ~= gen then return end
        if R.state ~= "armed" then return end
        local fd = feed()
        if fd then
            R.state = "running"; R.cam = fd.cam
            log(string.format("%s: they opened %s after %.0f s (%s)", id, feed_text(fd), os.clock() - R.t0, real and "REALLY there" or "camera only"))
            local ok, e = pcall(start, fd, gen)
            if not ok then log(id .. " start failed: " .. tostring(e)); finish("start error") end
            return
        end
        if os.clock() >= R.till then
            -- never watched: their camera's light blinks off and on once (the game's red light), nothing else
            local c = list[math.random(#list)]
            if valid(c) and c.active then cam_set(c, false, id .. " blink"); H.after(1.5, function() cam_set(c, true, id .. " blink") end) end
            local r = R; R = nil; M.gen = M.gen + 1
            log(string.format("%s: armed %d min, they never opened a camera: one camera blinked", r.id, math.floor(wait / 60)))
            return
        end
        H.after(0.5, poll)
    end
    poll()
    local fd = feed()
    return true, string.format("%s armed for %d min (%d camera(s), %d on; %s; watching now: %s)", M.LABEL[id], math.floor(wait / 60),
        #list, on, real and "really there" or "camera only", feed_text(fd))
end

-------------------------------------------------------------------------------- C1 cam_watcher
-- The game's shadow figure on the floor cam_fig_min..max m in front of the watched camera, inside half its FOV, clear
-- line from the lens to its chest, not where the player's own eyes can see it, facing the lens.
local function figure_spot(L)
    local eye = H.camera()
    for _ = 1, 30 do
        local yaw = L.yaw + rnd(-1, 1) * math.min(50, L.fov * 0.3)
        local r = rnd(S.cam_fig_min, math.max(S.cam_fig_min, S.cam_fig_max)) * 100
        local p = { X = L.at.X + math.cos(math.rad(yaw)) * r, Y = L.at.Y + math.sin(math.rad(yaw)) * r, Z = L.at.Z }
        local down, hl = H.trace({ X = p.X, Y = p.Y, Z = L.at.Z + 30 }, { X = p.X, Y = p.Y, Z = L.at.Z - 600 })
        if down and hl then
            local feet = { X = p.X, Y = p.Y, Z = hl.Z }
            local chest = { X = p.X, Y = p.Y, Z = hl.Z + 130 }
            local ok = not H.trace(L.at, chest)
            -- in view vertically too (pitch): the chest within half the FOV of the lens axis
            if ok then
                local dx, dy, dz = chest.X - L.at.X, chest.Y - L.at.Y, chest.Z - L.at.Z
                local n = math.sqrt(dx * dx + dy * dy + dz * dz)
                local c = (L.f.X * dx + L.f.Y * dy + L.f.Z * dz) / math.max(1, n)
                ok = math.deg(math.acos(math.max(-1, math.min(1, c)))) < L.fov * 0.4
            end
            if ok and eye and H.dist(eye, feet) < S.cam_near_m * 100 + 200 then ok = false end
            if ok and eyes_see(chest) then ok = false end
            if ok then return feet end
        end
    end
    return nil
end
local watcher_start
watcher_start = function(fd, gen)
    local L = lens(fd.cam)
    if not L then finish("camera has no lens"); return end
    local feet = figure_spot(L)
    if not feet then
        -- this camera has no usable view: keep waiting for them to open another one
        log("cam_watcher: no floor spot " .. S.cam_fig_min .. "-" .. S.cam_fig_max .. " m in front of " .. cam_name(fd.cam) .. " that the player can't see; waiting for another camera")
        R.state = "armed"; R.cam = nil
        local bad = fd.cam
        local function poll2()
            if not R or R.gen ~= gen or R.state ~= "armed" then return end
            local f = feed()
            if f and not same(f.cam, bad) then R.state = "running"; R.cam = f.cam; local ok, e = pcall(watcher_start, f, gen); if not ok then finish("start error: " .. tostring(e)) end; return end
            if os.clock() >= R.till then finish("armed time over, no camera with a usable view"); return end
            H.after(0.5, poll2)
        end
        H.after(0.5, poll2)
        return
    end
    local at = { X = feet.X, Y = feet.Y, Z = feet.Z + 95 }   -- capsule centre (more.lua watcher)
    local camonly = not R.real
    local a, e = H.spawn_facing(FIGURE, at, function(x) H.figure_setup(x, camonly) end)
    if not a then finish("spawn failed: " .. tostring(e)); return end
    figure_quiet(a)
    pcall(function() a:K2_SetActorRotation({ Pitch = 0, Yaw = yaw_to(feet, L.at), Roll = 0 }, false) end)
    local n = 0
    if camonly then n = hide_from_player(a); R.hidden = true end
    R.a = a
    log(string.format("cam_watcher: figure %.1f m in front of %s (%s, %d meshes hidden from the player)", H.dist(feet, L.at) / 100, cam_name(fd.cam),
        camonly and "camera only" or "REALLY there", n))
    local shown, away, t0 = 0, 0, os.clock()
    local cam = fd.cam
    local function tick()
        if not R or R.gen ~= gen then return end
        if not valid(a) or a.dissolved then finish("the player saw it and it dissolved"); return end
        local eye = H.camera()
        if eye and H.dist(eye, feet) < S.cam_near_m * 100 then finish(string.format("the player came within %.0f m", S.cam_near_m)); return end
        local f = feed()
        if f and same(f.cam, cam) then
            shown = shown + 0.25; away = 0
            if shown >= S.cam_fig_s then finish(string.format("on the feed for %.0f s", shown)); return end
        else
            away = away + 0.25
            -- they looked away from that feed: when they come back it is gone (it is never there twice)
            if shown >= 1 and away >= 0.5 then finish(string.format("feed left after %.1f s on it (%s)", shown, feed_text(f))); return end
            if shown < 1 and os.clock() - t0 > 60 then finish("feed left before it was seen"); return end
        end
        H.after(0.25, tick)
    end
    H.after(0.25, tick)
end

-------------------------------------------------------------------------------- C3 cam_lens
-- Feed flickers (camera off 0.4 s), Sikke's face cam_lens_cm in front of the lens on its axis, looking in; quiet
-- "look at you" from the screen; cam_lens_s later he screams and the feed dies (camera off the game's way) for
-- cam_cut_s; he is gone when it comes back. Camera higher than 2.1 m above the floor: he hangs upside down from above
-- (body above, as the window's top spots), else he stands.
local EYE = 150
local function lens_start(fd, gen)
    if not HAUNT_SIKKE then finish("sikke.lua is missing"); return end
    local L = lens(fd.cam)
    if not L then finish("camera has no lens"); return end
    local face = { X = L.at.X + L.f.X * S.cam_lens_cm, Y = L.at.Y + L.f.Y * S.cam_lens_cm, Z = L.at.Z + L.f.Z * S.cam_lens_cm }
    if H.trace(L.at, face) then finish(string.format("something is in front of %s's lens", cam_name(fd.cam))); return end
    local down, hl = H.trace(face, { X = face.X, Y = face.Y, Z = face.Z - 600 })
    local high = (not down) or (face.Z - hl.Z > 210)
    local yaw = L.yaw + 180
    local cam = fd.cam
    cam_set(cam, false, "lens flicker")
    H.after(0.4, function()
        if not R or R.gen ~= gen then return end
        local feet = high and { X = face.X, Y = face.Y, Z = face.Z + EYE } or { X = face.X, Y = face.Y, Z = face.Z - EYE }
        local b, why = HAUNT_SIKKE.body_spawn(feet, yaw, { "idle", "scream" }, "camera lens")
        if not b then cam_set(cam, true, "lens flicker"); finish("body: " .. tostring(why)); return end
        R.b = b
        if high then pcall(function() b.a:K2_SetActorRotation({ Pitch = 0, Yaw = yaw, Roll = 180 }, false) end) end
        local n = 0
        if not R.real then n = hide_from_player(b.a); R.hidden = true end
        if S.cam_lens_light > 0 then
            R.lt = light_at({ X = face.X - L.f.X * 25, Y = face.Y - L.f.Y * 25, Z = face.Z - L.f.Z * 25 + 10 }, S.cam_lens_light, 180)
            -- 1.9.90: the light lit the wall by the camera in the room too (a glow with nobody there). Lighting channel 1
            -- only: it lights Sikke's body (channels 0 + 1) and nothing else.
            local lc_ok = pcall(function() R.lt.PointLightComponent:SetLightingChannels(false, true, false) end)
            local bc_ok = pcall(function() b.comp:SetLightingChannels(true, true, false) end)
            if not (lc_ok and bc_ok) then log(string.format("cam_lens: lighting channels light %s body %s", tostring(lc_ok), tostring(bc_ok))) end
        end
        HAUNT_SIKKE.body_play(b, "idle", true)
        cam_set(cam, true, "lens flicker")
        log(string.format("cam_lens: face %.0f cm in front of %s, %s, %s (%d meshes hidden)", S.cam_lens_cm, cam_name(cam), high and "hanging from above" or "standing",
            R.real and "REALLY there" or "camera only", n))
        local said = false
        local t, away, born = 0, 0, os.clock()
        local function tick()
            if not R or R.gen ~= gen then return end
            -- 1.9.90 sane ends: hard cap, the player walks up to the camera, or they stop watching that camera
            if os.clock() - born > S.cam_lens_max_s then finish(string.format("on the camera %.0f s, time is up", S.cam_lens_max_s)); return end
            local eye = H.camera()
            if eye and H.dist(eye, L.at) < S.cam_near_m * 100 then finish(string.format("the player came within %.0f m of the camera", S.cam_near_m)); return end
            local f = feed()
            local watching = f and same(f.cam, cam)
            if watching then
                t = t + 0.2; away = 0
                if not said and t >= 0.6 then said = true; pcall(HAUNT_SIKKE.say, "look_at_you", (f.screen and valid(f.screen)) and H.loc(f.screen) or H.camera(), 0.7 * S.cam_vol, false) end
                if t >= S.cam_lens_s then
                    HAUNT_SIKKE.body_play(b, "scream", false)
                    screen_sound(STATIC, f, 0.8)
                    H.after(0.35, function()
                        if not R or R.gen ~= gen then return end
                        cam_set(cam, false, "lens cut")
                        HAUNT_SIKKE.body_kill(b, "feed cut"); R.b = nil
                        kill(R.lt); R.lt = nil
                        H.after(S.cam_cut_s, function() if R and R.gen == gen then finish("feed back on, empty") end end)
                    end)
                    return
                end
            else
                away = away + 0.2
                if away >= S.cam_lens_away_s then
                    finish(string.format("they were off that camera %.1f s (%.1f s watched, now: %s)", away, t, feed_text(f)))
                    return
                end
            end
            H.after(0.2, tick)
        end
        H.after(0.2, tick)
    end)
end

-------------------------------------------------------------------------------- tests
local G = { a = nil, gen = 0 }
local function ghost_test()
    if valid(G.a) then kill(G.a) end
    local eye, yaw = H.camera()
    if not eye then return false, "no camera" end
    local p = H.around(eye, yaw, 300, 0)
    local down, hl = H.trace(p, { X = p.X, Y = p.Y, Z = p.Z - 600 })
    local at = { X = p.X, Y = p.Y, Z = (down and hl and hl.Z or H.feet_z()) + 95 }
    local a, e = H.spawn_facing(FIGURE, at, function(x) H.figure_setup(x, true) end)
    if not a then return false, e end
    figure_quiet(a)
    local n = hide_from_player(a)
    G.a = a; G.gen = G.gen + 1
    local gen = G.gen
    H.after(30, function() if G.gen == gen then kill(G.a); G.a = nil; log("ghost test: figure removed after 30 s") end end)
    log(string.format("ghost test: camera-only figure 3 m in front of the player, %d meshes OwnerNoSee", n))
    return true, string.format("an invisible figure stands 3 m in front of you for 30 s (%d parts hidden): you should NOT see it; a camera pointed at it should", n)
end
local function info()
    local list, on = cameras()
    local lines = {}
    for _, c in ipairs(list) do
        local L = lens(c)
        lines[#lines + 1] = string.format("%s %s %s fov %.0f upd %.3f%s", cam_name(c), cname(c), c.active and "on" or "off", L and L.fov or -1,
            c.updRate or -1, c.isIR and " IR" or "")
    end
    local fd = feed()
    log(string.format("%d camera(s), %d on; watching: %s; %s", #list, on, feed_text(fd), table.concat(lines, " | ")))
    return true, string.format("%d camera(s), %d on; watching now: %s (details in haunt.log)", #list, on, feed_text(fd))
end

M.EFFECTS = {
    cam_watcher = { cost = 3, cd = 900, stop = function(why) finish(why or "stop") end, run = function(a, fixed) return arm("cam_watcher", a, fixed, watcher_start) end },
    cam_lens    = { cost = 5, cd = 1200, stop = function(why) finish(why or "stop") end, run = function(a, fixed) return arm("cam_lens", a, fixed, lens_start) end },
    cam_ghost   = { cost = 0, cd = 0, run = function() return ghost_test() end },
    cam_info    = { cost = 0, cd = 0, run = function() return info() end },
}

function M.stop(why)
    finish(why or "stop")
    if valid(G.a) then kill(G.a) end
    G.a = nil; G.gen = G.gen + 1
    cams_restore(why or "stop")
end
function M.busy() return R ~= nil and R.state == "running" end
function M.status(f)
    local list, on = cameras()
    f:write(string.format("cameras=%d %d\nfeed=%s\n", #list, on, feed_text(feed())))
    if R then f:write(string.format("armed_cam=%s %s %d\n", R.id, R.state, math.max(0, math.floor(R.till - os.clock())))) end
end

-- H: S, log, valid, camera, around, gps, player, after, feet_z, dist, loc, trace, gamemode, play_at, spawn_facing, figure_setup
function M.init(helpers, effects)
    H = helpers
    S = H.S
    for _, k in ipairs({ "log", "valid", "camera", "around", "gps", "player", "after", "feet_z", "dist", "loc", "trace", "gamemode", "play_at", "spawn_facing", "figure_setup" }) do
        assert(type(H[k]) == "function", "camera.lua: helper '" .. k .. "' missing")
    end
    for _, d in ipairs(M.DEFS) do if S[d.key] == nil then S[d.key] = d.def end end
    if effects then for id, e in pairs(M.EFFECTS) do effects[id] = e end end
    log("camera spooks ready (cam_watcher, cam_lens)")
end

return M
