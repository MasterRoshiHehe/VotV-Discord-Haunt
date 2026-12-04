-- Haunt reactive scares (1.9.25; what they do: docs/REACTIVE.md, spoilers). Loaded by main.lua after its scare table:
-- M.init() adds M.DEFS to the settings and wraps the scares below, so each runs its reactive version while its switch
-- (react_<name>) and the master switch (react_on) are on, else the old one. Costs, cooldowns, queue and caps are
-- main.lua's, unchanged.
-- Batch 1: 9 stalker, 8 breath, 49 copied steps (mimic_steps), 13 knock, 1 sound.
-- Player signals (checked in the dumps, mainPlayer_C): GetVelocity (walk = defSpeed 400 cm/s, run = 2x via input_run,
-- updateSpeed), isRunning, bIsCrouched (Character; the game calls Crouch/UnCrouch), flashlight (bool), door_C.isOpened.
-- Every reaction is a random pick, and react_skip % of the time the scare ignores the player, so it can't be learned.
-- Sounds: tracked SpawnSoundAtLocation components (stopped on PANIC / mod off). Timers: only Haunt's own list (H.after).

local M = {}

M.DEFS = {
    { key = "react_on",          label = "Reactive scares (all)",        kind = "tog", def = 1 },
    { key = "react_stalker",     label = "Scare 9 reacts to you",       kind = "tog", def = 1 },
    { key = "react_breath",      label = "Scare 8 reacts to you",       kind = "tog", def = 1 },
    { key = "react_mimic_steps", label = "Scare 49 reacts to you",      kind = "tog", def = 1 },
    { key = "react_knock",       label = "Scare 13 reacts to you",      kind = "tog", def = 1 },
    { key = "react_sound",       label = "Scare 1 reacts to you",       kind = "tog", def = 1 },
    { key = "react_skip",        label = "Reactions ignored (%)",       kind = "num", def = 15, min = 0, max = 60, step = 5 },
    { key = "react_run_speed",   label = "Running counts from (cm/s)",  kind = "num", def = 550, min = 300, max = 800, step = 50 },
}

local H, S = nil, nil
local function log(s) H.log("reactive " .. s) end
local function rnd(a, b) return a + math.random() * (b - a) end
local function chance(p) return math.random() < p end
local function skip() return math.random() * 100 < S.react_skip end

local FX = "/Game/audio/effects/"
local INS = FX .. "insanityAudioEvents/"
local WHISPER = INS .. "insanityVoice_whispersGeneric_Cue.insanityVoice_whispersGeneric_Cue"
local SHUFFLE = INS .. "insanitySfx_audioShuffle_medium_Cue.insanitySfx_audioShuffle_medium_Cue"
local STEP_FAST = INS .. "insanityFootstepsFast_Cue.insanityFootstepsFast_Cue"
local STEP_MED = INS .. "insanityFootstepsMedium_Cue.insanityFootstepsMedium_Cue"
local STEP_IN = FX .. "physics/footsteps/foot_def_Cue.foot_def_Cue"
local STEP_OUT = FX .. "physics/footsteps/foot_grass_Cue.foot_grass_Cue"
local KNOCK = FX .. "metalDoorKnock_Cue.metalDoorKnock_Cue"
local DOORHIT = FX .. "physics/impact/doorImpact_Cue.doorImpact_Cue"
local BELLS = { FX .. "doorbell1.doorbell1", FX .. "doorbell2.doorbell2", FX .. "doorbell3.doorbell3", FX .. "doorbell4.doorbell4" }
local ATT_NEAR = "/Game/audio/misc/att_default_noAO.att_default_noAO"
local ATT_FAR = "/Game/audio/misc/att_far_noAO.att_far_noAO"
local ROT0 = { Pitch = 0, Yaw = 0, Roll = 0 }

-------------------------------------------------------------------------------- tracked sounds
local COMPS = {}
local function spawn(path, at, vol, pitch)
    local cue = H.asset(path)
    if not cue then return nil end
    local cam = H.camera()
    local far = cam and H.dist(cam, at) > 1200
    local c = nil
    pcall(function()
        c = H.gps():SpawnSoundAtLocation(H.player(), cue, at, ROT0, math.max(0.01, S.volume * (vol or 1)), pitch or rnd(0.92, 1.08),
            0, H.asset(far and ATT_FAR or ATT_NEAR), nil, true)
    end)
    if not H.valid(c) then return nil end
    if HAUNT_TRACK then HAUNT_TRACK(c, "reactive") end   -- 1.9.40: also on main's list (PANIC / watchdog)
    local keep = {}
    for _, x in ipairs(COMPS) do if H.valid(x) then keep[#keep + 1] = x end end
    keep[#keep + 1] = c
    COMPS = keep
    return c
end
local function cut(c)
    if not H.valid(c) then return end
    pcall(function() c:Stop() end)
    if H.valid(c) then pcall(function() c:K2_DestroyComponent(c) end) end
end
local function cut_all(forget)
    local n = 0
    if not forget then for _, c in ipairs(COMPS) do if H.valid(c) then n = n + 1; cut(c) end end end
    COMPS = {}
    return n
end

-------------------------------------------------------------------------------- what the player does
-- st keeps the edges between calls (flashlight off -> on, how long the player has stood still).
local function sense(st, src)
    local p = H.player()
    local cam, yaw = H.camera()
    if not p or not cam then return nil end
    local now = os.clock()
    local dt = st.t_last and (now - st.t_last) or 0
    st.t_last = now
    local v = 0
    pcall(function() local x = p:GetVelocity(); v = math.sqrt(x.X * x.X + x.Y * x.Y) end)
    local running, crouch, light = false, false, false
    pcall(function() running = p.isRunning == true end)
    pcall(function() crouch = p.bIsCrouched == true end)
    pcall(function() light = p.flashlight == true end)
    local s = { cam = cam, yaw = yaw, v = v, crouch = crouch, light = light }
    s.run = v > S.react_run_speed or (running and v > 300)
    s.still = v < 20
    st.still_t = s.still and ((st.still_t or 0) + dt) or 0
    s.still_t = st.still_t
    s.light_on = light and st.light_prev == false   -- switched on since the last call
    st.light_prev = light
    if src then
        s.d = H.dist(cam, src)
        s.off = math.abs(((math.deg(math.atan(src.Y - cam.Y, src.X - cam.X)) - yaw + 540) % 360) - 180)
        s.look = s.off < 35
    end
    return s
end

-- A closed door_C (isOpened false) on the line from a to b: its root (doorway middle) within 1.1 m of the line,
-- between the two ends, at about the same height. Door list: main.lua's kept scan (door_C is level-placed).
local function door_between(a, b)
    local sx, sy = b.X - a.X, b.Y - a.Y
    local L2 = sx * sx + sy * sy
    if L2 < 1 then return nil end
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        if H.valid(d) then
            local ok, opened = pcall(function() return d.isOpened end)
            if ok and opened == false then
                local l = H.loc(d)
                if math.abs(l.Z - a.Z) < 250 then
                    local t = ((l.X - a.X) * sx + (l.Y - a.Y) * sy) / L2
                    if t > 0.03 and t < 0.97 then
                        local px, py = a.X + sx * t - l.X, a.Y + sy * t - l.Y
                        if px * px + py * py < 110 * 110 then return d end
                    end
                end
            end
        end
    end
    return nil
end

local function yaw_diff(a, b) return math.abs(((a - b + 540) % 360) - 180) end

-- A tiny per-session queue of follow-up sounds: { t, fn }. The session ends when its queue runs dry (tail mode).
local function q_add(st, delay, fn) st.q[#st.q + 1] = { os.clock() + delay, fn } end
local function q_run(st)
    local now, keep = os.clock(), {}
    for _, e in ipairs(st.q) do if e[1] <= now then pcall(e[2]) else keep[#keep + 1] = e end end
    st.q = keep
end

-------------------------------------------------------------------------------- 9 stalker
-- Footsteps walk from 12-22 m behind to right behind the player (5-8 steps over 6-11 s), placed around the player's
-- current head each step, so they follow. Reactions (each at most once):
--   running      steps come 2.2x as often and close in 1.6x as far per step
--   stand still  (1.2 s, after 2+ steps) freeze then a breath (50 %), one more step right behind (30 %), ignore (20 %)
--   look at it   (within 10 m) the steps cut off; one step from the other side 2-4 s later (60 %) or gone (40 %)
--   hide         (crouch, or a closed door between) slower and quieter, stops 3 m away: knocks on that door, else a shuffle
--   flashlight   switched on: it runs off (2-3 steps going away)
--   arrives      a breath (50 %), a jumpscare sound (25 %), silence (25 %)
local ST = { gen = 0, on = false }
local function stalker_stop(why, forget, keep)
    ST.gen = ST.gen + 1
    local n = keep and 0 or cut_all(forget)
    if (ST.on or n > 0) and not forget then log(string.format("stalker over (%s), %d sound(s) cut", tostring(why), n)) end
    ST.on = false
end
local function stalker_run(fixed)
    if ST.on then return false, "already stalking" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    ST.on = true
    ST.gen = ST.gen + 1
    local gen = ST.gen
    local st = { q = {} }
    sense(st)
    local r0 = (fixed and 15 or rnd(12, 22)) * 100
    local stop_r = (fixed and 1.2 or rnd(0.8, 1.6)) * 100
    local n = fixed and 6 or math.random(5, 8)
    local total = fixed and 7 or rnd(6, 11)
    local base, per = total / n, (r0 - stop_r) / (n - 1)
    local r, ang, steps = r0, yaw + 180 + rnd(-50, 50), 0
    local mode, next_t, t0, look_t, hide_chk = "come", os.clock() + 0.1, os.clock(), 0, 0
    local hide_door, flee_left = nil, 0
    local done = {}
    local function finish(why) if ST.gen == gen then stalker_stop(why, nil, true) end end
    local function where(c, rr) return H.around(c, ang, rr, -120) end
    local function arrive(s)
        local k = math.random(100)
        if k <= 50 then q_add(st, rnd(0.8, 2), function() H.breath(false) end); mode = "tail"; log("stalker reached them: a breath next")
        elseif k <= 75 and H.jump then q_add(st, rnd(0.3, 0.8), function() H.jump(H.around(s.cam, s.yaw + 180, 60, 0), 1.4) end); mode = "tail"; log("stalker reached them: a jumpscare sound next")
        else finish("reached them: silence") end
    end
    local function tick()
        if ST.gen ~= gen then return end
        local now = os.clock()
        if H.blocked() then finish("game paused or asleep"); return end
        if now - t0 > 40 then finish("time"); return end
        local cam_now = H.camera()
        if not cam_now then finish("no camera"); return end
        local s = sense(st, where(cam_now, r))
        if not s then finish("no player"); return end
        if mode == "tail" then
            q_run(st)
            if #st.q == 0 then finish("done") return end
            H.after(0.1, tick); return
        end
        if mode == "come" then
            if s.light_on and not done.light then
                done.light = true
                if skip() then log("stalker: flashlight on, ignored (skip roll)")
                else mode = "flee"; flee_left = math.random(2, 3); next_t = now + 0.2; log(string.format("stalker: flashlight on at %.1f m, it runs off", r / 100)) end
            end
        end
        if mode == "come" and s.look and r < 1000 and steps > 0 then look_t = look_t + 0.1 else look_t = 0 end
        if mode == "come" and look_t >= 0.3 and not done.look then
            done.look = true
            if skip() then log("stalker: looked at it, ignored (skip roll)")
            elseif chance(0.6) then mode = "side"; next_t = now + rnd(2, 4); log(string.format("stalker: they turned to it at %.1f m, steps cut off, one step from the other side next", r / 100))
            else finish(string.format("they turned to it at %.1f m: gone", r / 100)); return end
        end
        if mode == "come" and s.still_t >= 1.2 and steps >= 2 and not done.still then
            done.still = true
            local k = math.random(100)
            if skip() or k > 80 then log("stalker: they stood still, it keeps coming")
            elseif k <= 50 then mode = "freeze"; next_t = now + rnd(1.5, 3); log(string.format("stalker: they stood still, it stops too at %.1f m; a breath in %.1f s", r / 100, next_t - now))
            else r = math.min(r, stop_r * 1.3); mode = "last"; next_t = now + rnd(0.6, 1.2); log("stalker: they stood still, one more step right behind") end
        end
        if mode == "come" and now >= hide_chk and not done.hide then
            hide_chk = now + 0.3
            local door = door_between(s.cam, where(s.cam, r))
            if s.crouch or door then
                done.hide = true
                if skip() then log("stalker: they hid, ignored (skip roll)")
                else mode = "hide"; hide_door = door; log(string.format("stalker: they hid (%s), it slows down and stops 3 m away", door and "closed door between" or "crouching")) end
            end
        end
        if now >= next_t then
            if mode == "come" or mode == "hide" then
                local f = 1 - (r - stop_r) / math.max(1, r0 - stop_r)
                local run = s.run and mode == "come"
                local path = (run or f >= 0.4) and STEP_FAST or STEP_MED
                ang = ang + rnd(-8, 8)
                spawn(path, where(s.cam, r), (mode == "hide" and 0.45 or 1) * (0.6 + 0.6 * f))
                steps = steps + 1
                if run and not done.run then done.run = true; log(string.format("stalker: they run (%.0f cm/s), the steps speed up", s.v)) end
                local stop_at = mode == "hide" and 300 or stop_r
                if r <= stop_at + 1 then
                    if mode == "hide" then
                        if hide_door and H.valid(hide_door) then
                            local at = H.loc(hide_door)
                            for i = 0, math.random(1, 2) do q_add(st, 1 + i * rnd(0.35, 0.55), function() spawn(KNOCK, at, 0.9) end) end
                            log("stalker: stopped at the closed door, knocks on it")
                        else
                            local at = where(s.cam, stop_at)
                            q_add(st, rnd(1, 2), function() spawn(SHUFFLE, at, 0.7) end)
                            log("stalker: stopped 3 m away, a shuffle")
                        end
                        mode = "tail"
                    else arrive(s) end
                else
                    r = math.max(stop_at, r - per * (run and 1.6 or 1))
                    next_t = now + base * (run and 0.45 or (mode == "hide" and 1.8 or 1)) * rnd(0.85, 1.15)
                end
            elseif mode == "flee" then
                r = r + 300
                spawn(STEP_FAST, where(s.cam, r), 0.5 + 0.2 * flee_left)
                flee_left = flee_left - 1
                if flee_left <= 0 then finish("flashlight: it ran off"); return end
                next_t = now + 0.3
            elseif mode == "freeze" then
                H.breath(false); finish("stood still: it stopped and breathed"); return
            elseif mode == "last" then
                spawn(STEP_FAST, where(s.cam, r), 1.2); finish("stood still: one more step, then silence"); return
            elseif mode == "side" then
                spawn(STEP_FAST, H.around(s.cam, ang + 180, 250, -120), 1.1); finish("looked: one step from the other side"); return
            end
        end
        H.after(0.1, tick)
    end
    H.after(0.1, tick)
    return true, string.format("stalker (reactive): %d steps over %.0f s from %.0f m, reacts to running, stopping, looking, hiding, flashlight", n, total, r0 / 100)
end

-------------------------------------------------------------------------------- 8 breath
-- Waits for the player to stand still 0.8 s (at most 20 s), then a whisper 40-70 cm behind the head (crouched: lower,
-- 30-45 cm). Before it: flashlight on = no breath (60 %) or a breath cut short (40 %). 3 s after it: flashlight on cuts
-- it; turning round = a second whisper behind them again (50 %) or nothing; running off = two steps running after.
local BR = { gen = 0, on = false }
local function breath_stop(why, forget, keep)
    BR.gen = BR.gen + 1
    local n = keep and 0 or cut_all(forget)
    if (BR.on or n > 0) and not forget then log(string.format("breath over (%s), %d sound(s) cut", tostring(why), n)) end
    BR.on = false
end
local function breath_run(fixed)
    if BR.on then return false, "already waiting to breathe" end
    if not H.camera() then return false, "no camera" end
    BR.on = true
    BR.gen = BR.gen + 1
    local gen = BR.gen
    local st = { q = {} }
    sense(st)
    local t0, wait, phase = os.clock(), fixed and 4 or 20, "wait"
    local comp, at, yaw0, t_b, done = nil, nil, 0, 0, {}
    local function finish(why) if BR.gen == gen then breath_stop(why, nil, true) end end
    local function breathe(s, short)
        local side = fixed and 160 or (chance(0.5) and rnd(130, 170) or rnd(190, 230))
        local r = s.crouch and rnd(30, 45) or (fixed and 50 or rnd(40, 70))
        at = H.around(s.cam, s.yaw + side, r, s.crouch and -40 or rnd(-10, 10))
        comp = spawn(WHISPER, at, 0.7)
        yaw0, t_b = s.yaw, os.clock()
        log(string.format("breath %.0f cm from the head after %.1f s (%s%s)", r, t_b - t0,
            s.still_t >= 0.8 and "they stood still" or "waited long enough", s.crouch and ", crouched: lower" or ""))
        if short then local c = comp; q_add(st, 0.4, function() cut(c) end); phase = "tail"
        else phase = "after" end
    end
    local function tick()
        if BR.gen ~= gen then return end
        if H.blocked() then finish("game paused or asleep"); return end
        local now = os.clock()
        local s = sense(st, at)
        if not s then finish("no player"); return end
        if phase == "wait" then
            if s.light_on and not done.light then
                done.light = true
                if skip() then log("breath: flashlight on, ignored (skip roll)")
                elseif chance(0.6) then finish("flashlight came on before it breathed: nothing"); return
                else log("breath: flashlight came on, the breath is cut short"); breathe(s, true) end
            end
            if phase == "wait" and (s.still_t >= 0.8 or now - t0 >= wait) then breathe(s, false) end
        elseif phase == "after" then
            if s.light_on and not done.light2 then
                done.light2 = true
                if not skip() then cut(comp); finish("flashlight on: the breath cut off"); return end
            end
            if not done.turn and yaw_diff(s.yaw, yaw0) > 100 then
                done.turn = true
                if not skip() then
                    if chance(0.5) then
                        q_add(st, rnd(0.6, 1.2), function() local c, y = H.camera(); if c then spawn(WHISPER, H.around(c, y + 180 + rnd(-30, 30), 60, 0), 0.6) end end)
                        phase = "tail"; log("breath: they turned round, a second whisper behind them again")
                    else finish("they turned round: nothing there"); return end
                end
            end
            if phase == "after" and s.run and not done.run then
                done.run = true
                if not skip() then
                    for i = 0, 1 do q_add(st, 0.4 + i * 0.5, function() local c, y = H.camera(); if c then spawn(STEP_FAST, H.around(c, y + 180, 300, -120), 0.9) end end) end
                    phase = "tail"; log(string.format("breath: they ran off (%.0f cm/s), steps run after them", s.v))
                end
            end
            if phase == "after" and now - t_b > 3 then finish("no reaction"); return end
        end
        if phase == "tail" then q_run(st); if #st.q == 0 then finish("done"); return end end
        H.after(0.1, tick)
    end
    H.after(0.1, tick)
    return true, string.format("breath (reactive): waits up to %.0f s for the player to stand still", wait)
end

-------------------------------------------------------------------------------- 49 copied steps
-- Every 75 cm the player walks, one footstep behind them 0.2 s late (as more.lua's), 40-75 s. Reactions:
--   running   the follow distance shrinks 25 cm per step (3 m -> 1.2 m); walking lets it drift back
--   crouching its steps go soft (vol 0.45)
--   stop      one late step (50 %, at most 2), or after 6+ steps and 10 s a breath and it ends (25 %), or nothing
--   look back at the spot where the next step would be: that step is skipped and it drops back 1 m
--   flashlight switched on: it stops for good (80 %) or one fast step, then stops
local MS = { gen = 0, on = false }
local function mimic_stop(why, forget, keep)
    MS.gen = MS.gen + 1
    local n = keep and 0 or cut_all(forget)
    if (MS.on or n > 0) and not forget then log(string.format("copied steps over (%s), %d sound(s) cut", tostring(why), n)) end
    MS.on = false
end
local function mimic_run(fixed)
    if MS.on then return false, "already following" end
    if not H.camera() then return false, "no camera" end
    MS.on = true
    MS.gen = MS.gen + 1
    local gen = MS.gen
    local st = { q = {} }
    sense(st)
    local T, t0, last = fixed and 40 or rnd(40, 75), os.clock(), os.clock()
    local acc, n, path, checked, fd, late, moving, tail = 0, 0, STEP_IN, -99, 300, 0, false, false
    local done = {}
    local function finish(why) if MS.gen == gen then mimic_stop(why, nil, true) end end
    local function behind(c, y, d) return H.around(c, y + 180 + rnd(-12, 12), d, -150) end
    local function tick()
        if MS.gen ~= gen then return end
        if H.blocked() then finish("game paused or asleep"); return end
        local now = os.clock()
        if tail then q_run(st); if #st.q == 0 then finish("done"); return end; H.after(0.1, tick); return end
        if now - t0 > T then finish(string.format("%d step(s) copied", n)); return end
        local cam, yaw = H.camera()
        if not cam then finish("no camera"); return end
        local s = sense(st, H.around(cam, yaw + 180, fd, -150))
        if not s then finish("no player"); return end
        q_run(st)
        if now - checked > 5 then checked = now; path = H.indoors() and STEP_IN or STEP_OUT end
        if s.light_on and not done.light then
            done.light = true
            if skip() then log("copied steps: flashlight on, ignored (skip roll)")
            elseif chance(0.8) then finish("flashlight on: the steps stopped"); return
            else q_add(st, 0.3, function() local c, y = H.camera(); if c then spawn(STEP_FAST, behind(c, y, fd * 0.7), 1) end end); tail = true
                log("copied steps: flashlight on, one fast step, then it stops") end
        end
        if s.v < 15 then
            acc = 0
            if moving and s.still_t >= 0.3 then
                moving = false
                local k = math.random(100)
                if skip() then
                elseif k <= 50 and late < 2 then
                    late = late + 1
                    q_add(st, rnd(0.3, 0.7), function() local c, y = H.camera(); if c then spawn(path, behind(c, y, fd), 1) end end)
                    log(string.format("copied steps: they stopped, one late step (%d of 2)", late))
                elseif k <= 75 and n >= 6 and now - t0 > 10 then
                    q_add(st, rnd(1, 2), function() H.breath(false) end); tail = true
                    log("copied steps: they stopped, a breath, then it ends")
                else log("copied steps: they stopped, it stops too") end
            end
        else
            moving = true
            acc = acc + s.v * (now - last)
            if acc >= 75 then
                acc = acc - 75
                if s.look then
                    fd = math.min(400, fd + 100)
                    log(string.format("copied steps: they looked back, a step skipped, it drops back to %.1f m", fd / 100))
                else
                    if s.run then fd = math.max(120, fd - 25) else fd = math.min(300, fd + 10) end
                    if s.run and not done.run then done.run = true; log(string.format("copied steps: they run (%.0f cm/s), it catches up", s.v)) end
                    local vol, d = s.crouch and 0.45 or 0.9, fd
                    q_add(st, 0.2, function()
                        local c, y = H.camera()
                        if c then spawn(path, behind(c, y, d), vol); n = n + 1 end
                    end)
                end
            end
        end
        last = now
        H.after(0.1, tick)
    end
    H.after(0.1, tick)
    return true, string.format("copied steps (reactive) for %.0f s: catch up when running, late steps, look back, flashlight", T)
end

-------------------------------------------------------------------------------- 13 knock
-- 2-4 knocks (or a door hit, or the doorbell) at the nearest door_C 1.5-30 m away. Up to 25 s after:
--   walk to it   (within 2.5 m, or 3 m closer) it stops dead; one soft knock up close (40 %)
--   open it      (isOpened turns true) nothing there; steps running off behind it (30 %)
--   flashlight   switched on: knocking stops; one last knock 2-4 s later (50 %)
--   ignored      another round 4-7 s later, 30 % louder each, 3 rounds (bell: 2); round 3 can be a bang (40 %)
local KN = { gen = 0, on = false }
local function knock_stop(why, forget, keep)
    KN.gen = KN.gen + 1
    local n = keep and 0 or cut_all(forget)
    if (KN.on or n > 0) and not forget then log(string.format("knock over (%s), %d sound(s) cut", tostring(why), n)) end
    KN.on = false
end
local function knock_run(fixed)
    if KN.on then return false, "already knocking" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local best, bd = nil, 3001
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        if H.valid(d) then local dd = H.dist(H.loc(d), cam); if dd >= 150 and dd < bd then best, bd = d, dd end end
    end
    if not best then return false, "no door within 30 m" end
    KN.on = true
    KN.gen = KN.gen + 1
    local gen, door, at = KN.gen, best, H.loc(best)
    local st = { q = {} }
    sense(st, at)
    local kind = fixed and 1 or math.random(1, 3)
    local opened0 = false
    pcall(function() opened0 = door.isOpened == true end)
    local round, rounds_max, t0, next_round, d_round = 0, kind == 3 and 2 or 3, os.clock(), 0, bd
    local done, tail = {}, false
    local function finish(why) if KN.gen == gen then knock_stop(why, nil, true) end end
    local function play_round(s)
        round = round + 1
        local louder = 1 + 0.3 * (round - 1)
        if kind == 3 then
            spawn(BELLS[math.random(#BELLS)], at, louder)
        else
            local bang = round == 3 and chance(0.4)
            local path = (bang or kind == 2) and DOORHIT or KNOCK
            local n = bang and 3 or (fixed and 3 or math.random(2, 4))
            for i = 0, n - 1 do q_add(st, 0.05 + i * rnd(0.3, 0.55), function() spawn(path, at, louder * (bang and 1.4 or 1)) end) end
            if bang then log("knock: round 3 is a bang") end
        end
        d_round = s and s.d or d_round
        next_round = os.clock() + 1.8 + rnd(4, 7)
        log(string.format("knock: round %d (%s) at a door %.0f m away, volume x%.1f", round, kind == 3 and "bell" or "knocks", d_round / 100, louder))
    end
    play_round(nil)
    local function tick()
        if KN.gen ~= gen then return end
        if H.blocked() then finish("game paused or asleep"); return end
        local now = os.clock()
        local s = sense(st, at)
        if not s then finish("no player"); return end
        q_run(st)
        if tail then if #st.q == 0 then finish("done") return end H.after(0.2, tick); return end
        if now - t0 > 25 then finish("time"); return end
        if not H.valid(door) then finish("door gone"); return end
        local opened = false
        pcall(function() opened = door.isOpened == true end)
        if opened and not opened0 then
            st.q = {}; tail = true
            if chance(0.3) and not skip() then
                local dx, dy = at.X - s.cam.X, at.Y - s.cam.Y
                local n = math.max(1, math.sqrt(dx * dx + dy * dy))
                for i = 1, 3 do local p = { X = at.X + dx / n * 200 * i, Y = at.Y + dy / n * 200 * i, Z = at.Z - 80 }
                    q_add(st, 0.3 * i, function() spawn(STEP_FAST, p, 1.1 - 0.25 * i) end) end
                log("knock: they opened the door: nothing there, steps run off behind it")
            else log("knock: they opened the door: nothing there") end
        elseif s.light_on and not done.light then
            done.light = true
            if not skip() then
                st.q = {}; tail = true
                if chance(0.5) then q_add(st, rnd(2, 4), function() spawn(KNOCK, at, 0.8) end); log("knock: flashlight on, knocking stops; one last knock")
                else log("knock: flashlight on, knocking stops") end
            end
        elseif (s.d < 250 or bd - s.d > 300) and not done.near then
            done.near = true
            if not skip() then
                st.q = {}; tail = true
                if chance(0.4) then q_add(st, rnd(0.8, 1.5), function() spawn(KNOCK, at, 0.35) end); log(string.format("knock: they came to the door (%.1f m): it stops dead, one soft knock", s.d / 100))
                else log(string.format("knock: they came to the door (%.1f m): it stops dead", s.d / 100)) end
            else log("knock: they came to the door, ignored (skip roll)") end
        elseif #st.q == 0 and now >= next_round then
            if round < rounds_max and d_round - s.d < 150 then play_round(s)
            else finish(round >= rounds_max and string.format("%d rounds, nobody came", round) or "they moved toward it"); return end
        end
        H.after(0.2, tick)
    end
    H.after(0.2, tick)
    return true, string.format("knock (reactive): %s at a door %.0f m away; louder if ignored, stops if they come", kind == 3 and "doorbell" or "knocks", bd / 100)
end

-------------------------------------------------------------------------------- 1 sound
-- One of scare 1's sounds, never from where the player looks (random mode: moved behind them). Up to 8 s after:
--   light on it  flashlight switched on while looking at it: the sound cuts off
--   walk to it   (2.5 m closer) the same sound from behind them (50 %), or silence
--   run away     (2 m farther, running) two steps follow 5 m behind
--   turn to it   a whisper from the other side (30 %)
--   crouch still (2 s) it lost them (75 %), or a quieter repeat at the same spot
local SO = { gen = 0, on = false }
local function sound_stop(why, forget, keep)
    SO.gen = SO.gen + 1
    local n = keep and 0 or cut_all(forget)
    if (SO.on or n > 0) and not forget then log(string.format("sound over (%s), %d sound(s) cut", tostring(why), n)) end
    SO.on = false
end
local DIRS = { behind = { 180, 4 }, left = { -90, 5 }, right = { 90, 5 }, front = { 0, 6 }, far = { nil, 20 } }
local function sound_run(name, dir)
    if SO.on then sound_stop("a new sound starts", nil, true) end
    name = name or H.SOUND_NAMES[math.random(#H.SOUND_NAMES)]
    local path = H.SOUNDS[name]
    if not path then return false, "unknown sound '" .. tostring(name) .. "'" end
    local cam, yaw = H.camera()
    if not cam then return false, "no camera" end
    local d = DIRS[dir]
    local ang, r
    if d then
        ang = yaw + (d[1] or math.random(0, 359)); r = d[2] * 100
    else
        ang = math.random(0, 359)
        if yaw_diff(ang, yaw) < 60 then ang = yaw + 180 + rnd(-60, 60) end   -- never from where they look
        local lo, hi = math.min(S.snd_near, S.snd_far), math.max(S.snd_near, S.snd_far)
        r = rnd(lo, hi) * 100
    end
    local at = H.around(cam, ang, r, math.random(-60, 40))
    local comp = spawn(path, at, 1, d and 1 or nil)
    if not comp then return false, "sound asset not found: " .. path end
    SO.on = true
    SO.gen = SO.gen + 1
    local gen = SO.gen
    local st = { q = {} }
    local s0 = sense(st, at)
    local d0, looked0, t0, tail, done = r, s0 and s0.look, os.clock(), false, {}
    local function finish(why) if SO.gen == gen then sound_stop(why, nil, true) end end
    local function tick()
        if SO.gen ~= gen then return end
        if H.blocked() then finish("game paused or asleep"); return end
        local now = os.clock()
        local s = sense(st, at)
        if not s then finish("no player"); return end
        q_run(st)
        if tail then if #st.q == 0 then finish("done") return end H.after(0.2, tick); return end
        if now - t0 > 8 then finish("no reaction"); return end
        if s.light_on and s.look and not done.light then
            done.light = true
            if not skip() then cut(comp); finish("flashlight on it: cut off"); return end
        end
        if d0 - s.d >= 250 and not done.near then
            done.near = true
            if not skip() then
                if chance(0.5) then
                    q_add(st, rnd(0.5, 1), function() local c, y = H.camera(); if c then spawn(path, H.around(c, y + 180 + rnd(-40, 40), rnd(300, 500), 0), 0.9) end end)
                    tail = true; log("sound: they walked toward it, it comes again from behind them")
                else finish("they walked toward it: silence"); return end
            end
        elseif s.run and s.d - d0 >= 200 and not done.flee then
            done.flee = true
            if not skip() then
                for i = 0, 1 do q_add(st, 0.5 + i * 0.6, function() local c, y = H.camera(); if c then spawn(STEP_MED, H.around(c, y + 180, 500, -120), 0.9) end end) end
                tail = true; log(string.format("sound: they ran away (%.0f cm/s), two steps follow", s.v))
            end
        elseif s.look and not looked0 and not done.look then
            done.look = true
            if chance(0.3) and not skip() then
                q_add(st, 0.4, function() local c, y = H.camera(); if c then spawn(WHISPER, H.around(c, y + 180, 250, 0), 0.7) end end)
                tail = true; log("sound: they turned to it, a whisper from the other side")
            end
        elseif s.crouch and s.still_t >= 2 and not done.hide then
            done.hide = true
            if not skip() then
                if chance(0.75) then finish("they crouched still: it lost them"); return end
                q_add(st, rnd(0.5, 1.5), function() spawn(path, at, 0.5) end); tail = true
                log("sound: they crouched still, a quieter repeat")
            end
        end
        H.after(0.2, tick)
    end
    H.after(0.2, tick)
    return true, string.format("played %s %.1f m away, %.0f deg from where the player looks (reactive%s)", name, r / 100,
        ((ang - yaw + 540) % 360) - 180, d and ", test, fixed" or "")
end

-------------------------------------------------------------------------------- API for main.lua
M.IMPL = {
    stalker     = { run = function(_, fx) return stalker_run(fx) end, stop = stalker_stop, on = function() return ST.on end },
    breath      = { run = function(_, fx) return breath_run(fx) end,  stop = breath_stop,  on = function() return BR.on end },
    mimic_steps = { run = function(_, fx) return mimic_run(fx) end,   stop = mimic_stop,   on = function() return MS.on end },
    knock       = { run = function(_, fx) return knock_run(fx) end,   stop = knock_stop,   on = function() return KN.on end },
    sound       = { run = function(a, fx) return sound_run(a[1], fx and a[2] or nil) end, stop = sound_stop, on = function() return SO.on end },
}
function M.busy() for _, i in pairs(M.IMPL) do if i.on() then return true end end return false end
-- helpers: main.lua's functions; defs / effects: its DEFS and EFFECTS tables (changed in place).
function M.init(helpers, defs, effects)
    H = helpers
    S = H.S
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    local n = 0
    for name, impl in pairs(M.IMPL) do
        local orig = effects[name]
        if orig then
            local e = {}
            for k, v in pairs(orig) do e[k] = v end
            local key = "react_" .. name
            e.run = function(a, fx)
                if S.react_on ~= 0 and S[key] ~= 0 then return impl.run(a or {}, fx) end
                return orig.run(a, fx)
            end
            e.stop = function(why, forget)
                pcall(impl.stop, why, forget)
                if orig.stop then pcall(orig.stop, why, forget) end
            end
            effects[name] = e
            n = n + 1
        end
    end
    log(string.format("loaded (reactive.lua): %d scares wrapped (9, 8, 49, 13, 1)", n))
end

return M
