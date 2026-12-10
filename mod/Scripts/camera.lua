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
    { key = "cam_o_scream", label = "Sikke at the lens outcome: scream + dead feed", kind = "tog", def = 1 },
    { key = "cam_o_heat", label = "Sikke at the lens outcome: go to the camera = Sikke spook by heat", kind = "tog", def = 1 },
    { key = "cam_o_turn", label = "Sikke at the lens outcome: turns round to face you", kind = "tog", def = 1 },
    { key = "cam_o_hop", label = "Sikke at the lens outcome: hops to cameras nearer you (2+ cameras)", kind = "tog", def = 1 },
    { key = "cam_o_freeze", label = "Sikke at the lens outcome: frozen picture, he moves", kind = "tog", def = 1 },
    { key = "cam_o_blink", label = "Sikke at the lens outcome: gone in a blink + door bangs", kind = "tog", def = 1 },
    { key = "cam_go_s", label = "Sikke heat outcome: time to walk to the camera (s)", kind = "num", def = 120, min = 20, max = 600, step = 10 },
    { key = "cam_turn_s", label = "Sikke turn outcome: turning takes (s)", kind = "num", def = 3, min = 0.5, max = 10, step = 0.5 },
    { key = "cam_hop_max", label = "Sikke hop outcome: most hops", kind = "num", def = 3, min = 1, max = 8, step = 1 },
    { key = "cam_hop_max_s", label = "Sikke hop outcome: gone after at most (s)", kind = "num", def = 60, min = 10, max = 180, step = 5 },
    { key = "cam_hop_away_s", label = "Sikke hop outcome: gone when no camera is open for (s)", kind = "num", def = 6, min = 1, max = 30, step = 1 },
    { key = "cam_frz_s", label = "Sikke freeze outcome: picture freezes after (s)", kind = "num", def = 2, min = 0.5, max = 10, step = 0.5 },
    { key = "cam_frz_back_s", label = "Sikke freeze outcome: wait for them to look back (s)", kind = "num", def = 15, min = 3, max = 60, step = 1 },
    { key = "cam_frz_far_cm", label = "Sikke freeze outcome: first spot from the camera (cm)", kind = "num", def = 250, min = 80, max = 800, step = 10 },
    { key = "cam_blink_s", label = "Sikke blink outcome: gone after (s) on screen", kind = "num", def = 1.5, min = 0.3, max = 10, step = 0.1 },
    { key = "cam_blink_door_s", label = "Sikke blink outcome: door bangs after (s)", kind = "num", def = 2, min = 0, max = 15, step = 0.5 },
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
    { id = "cam_t_lens", label = "camera: Sikke at the lens, random outcome (open a camera within 3 min)", fx = "cam_lens", args = { test = true } },
    { id = "cam_t_lens_scream", label = "camera: Sikke at the lens: scream + dead feed", fx = "cam_lens", args = { test = true, outcome = "scream" } },
    { id = "cam_t_lens_heat", label = "camera: Sikke at the lens: then walk to that camera (heat spook)", fx = "cam_lens", args = { test = true, outcome = "heat" } },
    { id = "cam_t_lens_turn", label = "camera: Sikke at the lens: turns to face you", fx = "cam_lens", args = { test = true, outcome = "turn" } },
    { id = "cam_t_lens_hop", label = "camera: Sikke at the lens: hops to nearer cameras (needs 2+)", fx = "cam_lens", args = { test = true, outcome = "hop" } },
    { id = "cam_t_lens_freeze", label = "camera: Sikke at the lens: frozen picture (look away, look back)", fx = "cam_lens", args = { test = true, outcome = "freeze" } },
    { id = "cam_t_lens_blink", label = "camera: Sikke at the lens: gone in a blink + door", fx = "cam_lens", args = { test = true, outcome = "blink" } },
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
local lens_outcome   -- C3, defined below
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
    if M.freeze_restore then pcall(M.freeze_restore) end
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
    if id == "cam_lens" then R.outcome = lens_outcome(args) end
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
    return true, string.format("%s armed for %d min (%d camera(s), %d on; %s%s; watching now: %s)", M.LABEL[id], math.floor(wait / 60),
        #list, on, real and "really there" or "camera only", R.outcome and (", outcome " .. R.outcome) or "", feed_text(fd))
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
-- Sikke's face cam_lens_cm in front of the watched camera's lens (camera higher than 2.1 m above the floor: he hangs
-- upside down from above, as the window's top spots, else he stands). Only ever on the camera (1.9.90, user).
-- 1.9.90 (user 2026-12-10): one random outcome per run, each switchable in F7 > Debug > Scare tuning > Other:
--  scream    watch him cam_lens_s: scream, the feed dies for cam_cut_s (the 1.9.74 ending)
--  heat      he just stares; once they leave the feed, walking up to that camera (cam_near_m) within cam_go_s starts a
--            Sikke spook picked by the heat meter: calm = big (creep, closer, SHOCK), uneasy = middle (behind, peek,
--            window), hot = small (behind, don't)
--  turn      back to the lens, he turns round to face it over cam_turn_s, then the scream ending
--  hop       (2+ cameras on) each camera they open that is nearer to them than his last one has him; the nearest camera
--            (or cam_hop_max hops) = static cut and a "hello" right behind them
--  freeze    after cam_frz_s the picture freezes with him in it (capture target taken away, the game's last frame
--            stays); look away and back within cam_frz_back_s: he is somewhere else, closer, then the static cut
--  blink     after cam_blink_s one static blip, he is gone, cam_blink_door_s later a door near them bangs
local EYE = 150
local OUTCOMES = { "scream", "heat", "turn", "hop", "freeze", "blink" }
local HEAT_PICK = { { "sk_creep", "sk_closer", "sk_shock" }, { "sk_behind", "sk_peek", "sk_window" }, { "sk_behind", "sk_dont" } }

-- where his face goes in front of camera c: { L, face, feet, high, yaw } or nil, why
local function lens_place(c, cm)
    local L = lens(c)
    if not L then return nil, "camera has no lens" end
    cm = cm or S.cam_lens_cm
    local face = { X = L.at.X + L.f.X * cm, Y = L.at.Y + L.f.Y * cm, Z = L.at.Z + L.f.Z * cm }
    if H.trace(L.at, face) then return nil, string.format("something is in front of %s's lens", cam_name(c)) end
    local down, hl = H.trace(face, { X = face.X, Y = face.Y, Z = face.Z - 600 })
    local high = (not down) or (face.Z - hl.Z > 210)
    local feet = high and { X = face.X, Y = face.Y, Z = face.Z + EYE } or { X = face.X, Y = face.Y, Z = face.Z - EYE }
    return { L = L, face = face, feet = feet, high = high, yaw = L.yaw + 180, cam = c }
end
local function body_put(b, P, yaw)
    pcall(function() b.a:K2_SetActorLocationAndRotation(P.feet, { Pitch = 0, Yaw = yaw or P.yaw, Roll = P.high and 180 or 0 }, false, {}, true) end)
end
local function light_put(P)
    if S.cam_lens_light <= 0 then return end
    local p = { X = P.face.X - P.L.f.X * 25, Y = P.face.Y - P.L.f.Y * 25, Z = P.face.Z - P.L.f.Z * 25 + 10 }
    if valid(R.lt) then pcall(function() R.lt:K2_SetActorLocation(p, false, {}, true) end); return end
    R.lt = light_at(p, S.cam_lens_light, 180)
    -- 1.9.90: the light lit the wall by the camera in the room too (a glow with nobody there). Lighting channel 1
    -- only: it lights Sikke's body (channels 0 + 1) and nothing else.
    local lc_ok = pcall(function() R.lt.PointLightComponent:SetLightingChannels(false, true, false) end)
    local bc_ok = R.b and pcall(function() R.b.comp:SetLightingChannels(true, true, false) end)
    if not (lc_ok and bc_ok) then log(string.format("cam_lens: lighting channels light %s body %s", tostring(lc_ok), tostring(bc_ok))) end
end

-- freeze: the camera's capture components lose their render target, so CaptureScene draws nothing and the screen keeps
-- the last frame (prop_camera_bad.capture() = cam or cam_ir :CaptureScene()). Put back on every exit.
local FROZEN = {}
local function freeze(c, on)
    if on then
        for _, n in ipairs({ "cam", "cam_ir" }) do
            pcall(function()
                local comp = c[n]
                local rt = comp.TextureTarget
                if valid(comp) and valid(rt) then FROZEN[#FROZEN + 1] = { comp = comp, rt = rt }; comp.TextureTarget = nil end
            end)
        end
        log(string.format("%s picture frozen (%d capture targets held)", cam_name(c), #FROZEN))
    else
        local n = 0
        for _, f in ipairs(FROZEN) do
            pcall(function() if valid(f.comp) and not valid(f.comp.TextureTarget) then f.comp.TextureTarget = f.rt; n = n + 1 end end)
        end
        if #FROZEN > 0 then log(string.format("picture unfrozen (%d of %d targets put back)", n, #FROZEN)) end
        FROZEN = {}
    end
end
M.freeze_restore = function() freeze(nil, false) end

lens_outcome = function(args)
    if args and args.outcome then return args.outcome end
    local list, on = cameras()
    local pool = {}
    for _, o in ipairs(OUTCOMES) do
        if (S["cam_o_" .. o] or 1) ~= 0 and not (o == "hop" and on < 2) and not (o == "heat" and not H.run_free) then pool[#pool + 1] = o end
    end
    if #pool == 0 then return "scream" end
    return pool[math.random(#pool)]
end

local function lens_start(fd, gen)
    if not HAUNT_SIKKE then finish("sikke.lua is missing"); return end
    local out = R.outcome or "scream"
    if out == "hop" then local _, on = cameras(); if on < 2 then log("cam_lens: hop needs 2+ cameras on, scream instead"); out = "scream" end end
    local P, why0 = nil, nil
    if out == "freeze" then P = lens_place(fd.cam, S.cam_frz_far_cm) end   -- starts farther off, comes to the lens
    if not P then P, why0 = lens_place(fd.cam) end
    if not P then finish(why0); return end
    local cam = fd.cam
    cam_set(cam, false, "lens flicker")
    H.after(0.4, function()
        if not R or R.gen ~= gen then return end
        local b, why = HAUNT_SIKKE.body_spawn(P.feet, P.yaw, { "idle", "scream" }, "camera lens")
        if not b then cam_set(cam, true, "lens flicker"); finish("body: " .. tostring(why)); return end
        R.b = b
        local yaw0 = out == "turn" and P.L.yaw or P.yaw   -- turn: starts with his back to the lens
        body_put(b, P, yaw0)
        local n = hide_from_player(b.a); R.hidden = true
        light_put(P)
        HAUNT_SIKKE.body_play(b, "idle", true)
        cam_set(cam, true, "lens flicker")
        log(string.format("cam_lens: face %.0f cm in front of %s, %s, camera only (%d meshes hidden), outcome %s", S.cam_lens_cm, cam_name(cam),
            P.high and "hanging from above" or "standing", n, out))
        local said, t, away, born = false, 0, 0, os.clock()
        local st = { cut = false, frozen = false, moved = false, hops = 0, gone_at = nil, back = 0 }
        if out == "hop" then   -- already on the camera nearest to them: this is the last one
            local eye0 = H.camera()
            local L0 = P.L
            local nearest = true
            if eye0 then for _, c in ipairs((cameras())) do local Lc = c.active and lens(c); if Lc and H.dist(Lc.at, eye0) < H.dist(L0.at, eye0) - 1 then nearest = false end end end
            st.last = nearest
        end
        local function cut(why2, then_fn)   -- scream + static + feed dead cam_cut_s, body gone
            if st.cut then return end
            st.cut = true
            HAUNT_SIKKE.body_play(b, "scream", false)
            local f = feed()
            screen_sound(STATIC, f, 0.8)
            H.after(0.35, function()
                if not R or R.gen ~= gen then return end
                local c = P.cam
                if st.frozen then freeze(nil, false); st.frozen = false end
                cam_set(c, false, "lens cut")
                HAUNT_SIKKE.body_kill(b, "feed cut (" .. why2 .. ")"); R.b = nil
                kill(R.lt); R.lt = nil
                if then_fn then pcall(then_fn) end
                H.after(S.cam_cut_s, function() if R and R.gen == gen then finish("feed back on, empty (" .. why2 .. ")") end end)
            end)
        end
        local function blip_gone(why2, then_fn)   -- one short static blip, body gone, feed back at once
            if st.cut then return end
            st.cut = true
            local c, f = P.cam, feed()
            screen_sound(STATIC, f, 0.6)
            cam_set(c, false, "blink")
            HAUNT_SIKKE.body_kill(b, why2); R.b = nil
            kill(R.lt); R.lt = nil
            H.after(0.3, function()
                cam_set(c, true, "blink")
                if then_fn then pcall(then_fn) end
            end)
        end
        local function behind_hello()
            local eye, yaw = H.camera()
            if eye and yaw then pcall(HAUNT_SIKKE.say, "hello", H.around(eye, yaw + 180, 90, -10), 1.2 * S.cam_vol, false) end
        end
        local tick
        tick = function()
            if not R or R.gen ~= gen then return end
            local eye = H.camera()
            -- heat: he has left the feed; walking up to the camera starts a Sikke spook picked by heat
            if st.gone_at then
                if os.clock() - st.gone_at > S.cam_go_s then finish(string.format("heat: they did not go to the camera within %.0f s", S.cam_go_s)); return end
                if eye and H.dist(eye, P.L.at) < S.cam_near_m * 100 then
                    local band = H.heat_band and H.heat_band() or 1
                    -- his band's spooks in random order first; if none can start here, the next smaller band's
                    local list, seen = {}, {}
                    for bb = band, 3 do
                        local part = {}
                        for _, x in ipairs(HEAT_PICK[bb]) do if not seen[x] then seen[x] = true; part[#part + 1] = x end end
                        for i = #part, 2, -1 do local j = math.random(i); part[i], part[j] = part[j], part[i] end
                        for _, x in ipairs(part) do list[#list + 1] = x end
                    end
                    local tried = {}
                    for _, id in ipairs(list) do
                        local ok, msg = H.run_free(id, "camera Sikke (heat band " .. band .. ")")
                        tried[#tried + 1] = id .. ": " .. tostring(msg)
                        if ok then finish(string.format("heat band %d (%s): they came to the camera, %s started", band, band == 1 and "calm" or band == 2 and "uneasy" or "hot", id)); return end
                    end
                    finish("heat: no Sikke spook could start here (" .. table.concat(tried, "; ") .. ")")
                    return
                end
                H.after(0.25, tick)
                return
            end
            if st.cut then return end
            local cap = out == "hop" and S.cam_hop_max_s or out == "freeze" and (S.cam_lens_max_s + S.cam_frz_back_s) or S.cam_lens_max_s
            if os.clock() - born > cap then
                if out == "heat" then st.gone_at = os.clock(); HAUNT_SIKKE.body_kill(b, "heat: time on the feed up"); R.b = nil; kill(R.lt); R.lt = nil
                    log("cam_lens heat: he left the feed after " .. cap .. " s, waiting for them at the camera"); H.after(0.25, tick); return end
                finish(string.format("on the camera %.0f s, time is up", cap)); return
            end
            if out ~= "heat" and eye and H.dist(eye, P.L.at) < S.cam_near_m * 100 then finish(string.format("the player came within %.0f m of the camera", S.cam_near_m)); return end
            local f = feed()
            local watching = f and same(f.cam, P.cam)
            -- hop: they opened a different camera; nearer to them than his = he is on it now
            if out == "hop" and f and not watching then
                local list = cameras()
                local function d(c) local Lc = lens(c); return (Lc and eye) and H.dist(Lc.at, eye) or 1e9 end
                local nd, od = d(f.cam), d(P.cam)
                if nd < od then
                    local P2 = lens_place(f.cam)
                    if P2 then
                        P = P2; st.hops = st.hops + 1; body_put(b, P); light_put(P); t = 0; watching = true
                        local nearest = true
                        for _, c in ipairs(list) do if c.active and d(c) < nd - 1 then nearest = false end end
                        st.last = nearest or st.hops >= S.cam_hop_max
                        log(string.format("cam_lens hop %d: now on %s (%.1f m from them, was %.1f m)%s", st.hops, cam_name(f.cam), nd / 100, od / 100, st.last and ", last one" or ""))
                    end
                end
            end
            if watching then
                if st.frozen and st.moved and not st.back_seen then st.back_seen = true; freeze(nil, false); st.frozen = false; t = 0
                    log("cam_lens freeze: they came back, the picture moves again, he is somewhere else") end
                t = t + 0.2; away = 0
                if out == "scream" or out == "turn" then
                    if not said and t >= 0.6 then said = true; pcall(HAUNT_SIKKE.say, "look_at_you", (f.screen and valid(f.screen)) and H.loc(f.screen) or H.camera(), 0.7 * S.cam_vol, false) end
                end
                if out == "scream" then
                    if t >= S.cam_lens_s then cut("watched " .. S.cam_lens_s .. " s"); return end
                elseif out == "turn" then
                    local k = math.min(1, t / math.max(0.2, S.cam_turn_s))
                    pcall(function() b.a:K2_SetActorRotation({ Pitch = 0, Yaw = P.L.yaw + 180 * k, Roll = P.high and 180 or 0 }, false) end)
                    if t >= S.cam_turn_s + 0.8 then cut("turned to face them"); return end
                elseif out == "hop" then
                    if st.last and t >= 1.5 then cut("hop " .. st.hops .. ", nearest camera", function() H.after(1.0, behind_hello) end); return end
                elseif out == "freeze" then
                    if st.back_seen and t >= 1.2 then cut("freeze, seen in his new spot"); return end
                    if not st.frozen and not st.back_seen and t >= S.cam_frz_s then freeze(P.cam, true); st.frozen = true end
                elseif out == "blink" then
                    if t >= S.cam_blink_s then
                        blip_gone("blink", function()
                            local g = gen
                            H.after(S.cam_blink_door_s, function()
                                if not R or R.gen ~= g then return end
                                local ok, msg = false, "no door helper"
                                if H.door then ok, msg = H.door() end
                                finish("blink: door near them: " .. tostring(msg))
                            end)
                        end)
                        return
                    end
                end
            else
                away = away + 0.2
                if out == "freeze" and st.frozen then
                    -- frozen: they looked away; he moves closer (to the lens) unseen, the picture stays frozen
                    if not st.moved and away >= 0.4 then
                        st.moved = true
                        local P2 = lens_place(P.cam) or P   -- right at the lens (no room there: same spot, turned)
                        P = P2; body_put(b, P, P.yaw + rnd(-20, 20)); light_put(P)
                        log("cam_lens freeze: they looked away, he moved while the picture is frozen")
                    end
                    if away >= S.cam_frz_back_s then finish(string.format("freeze: they did not come back within %.0f s", S.cam_frz_back_s)); return end
                elseif out == "hop" then
                    if away >= S.cam_hop_away_s then finish(string.format("hop: no camera open for %.0f s", S.cam_hop_away_s)); return end
                elseif out == "heat" then
                    if away >= S.cam_lens_away_s then
                        st.gone_at = os.clock()
                        HAUNT_SIKKE.body_kill(b, "heat: they left the feed"); R.b = nil
                        kill(R.lt); R.lt = nil
                        log(string.format("cam_lens heat: they left the feed after %.1f s; going to %s within %.0f s starts a Sikke spook", t, cam_name(P.cam), S.cam_go_s))
                    end
                elseif away >= S.cam_lens_away_s then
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

-- H (optional 1.9.90: run_free, heat_band, door): S, log, valid, camera, around, gps, player, after, feet_z, dist, loc, trace, gamemode, play_at, spawn_facing, figure_setup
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
