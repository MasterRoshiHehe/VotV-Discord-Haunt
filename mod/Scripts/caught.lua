-- Haunt caught / safe (1.9.31, docs/STAKES.md "Caught / Safe, how it would really work"). Loaded by main.lua after heat.lua.
-- Only scares with something that hunts the player along a line of sight, where hiding makes sense:
--   15 HUNT and 31 Lockdown (its HUNT): the footsteps now come from one point in the world (the hunter), which walks
--      toward the player and can't pass walls; 29 The Chase: the game's own corpse walking in with MoveTo.
-- Every 0.5 s a line from the hunter's eyes (1.6 m up) to the player's eyes (the game's own LineTraceSingle on Visibility,
-- as Haunt's other placement checks):
--   hidden = the line is blocked (a wall, a closed door) caught_hide_s s in a row while the hunter is within 20 m
--            -> SAFE: the hunter leaves (steps walk away / the corpse dissolves), lights come back, nothing else.
--   caught = a clear line within caught_dist m, or running (faster than react_run_speed) in its sight within 12 m
--            for 3 s, or a clear line when the HUNT ends -> CAUGHT: blackout, sting, and one reversible cost
--            (caught_cost: stakes.lua's drop / flashlight dies / room stays dark / it took something).
-- No health, food or sleep changes. Caught adds caught_heat to the heat meter, safe takes safe_heat off.
-- Friends see the last verdict in /haunt-status (caught_last=...). Timers: main.lua's own list only (H.after),
-- every chain stops on PANIC / mod off / level change (gen).

local M = {}

M.DEFS = {
    { key = "caught_on",     label = "Caught/safe in hunts",               kind = "tog", def = 1 },
    { key = "caught_hide_s", label = "Caught/safe: hidden after (s)",      kind = "num", def = 4, min = 1, max = 15, step = 0.5 },
    { key = "caught_dist",   label = "Caught/safe: caught within (m)",     kind = "num", def = 2.5, min = 1, max = 6, step = 0.5 },
    { key = "caught_cost",   label = "Caught/safe: cost when caught",      kind = "choice", def = 0, names = { "Random", "Drop held item", "Flashlight dies", "Room stays dark", "None" } },
    { key = "caught_heat",   label = "Caught/safe: heat when caught",      kind = "num", def = 15, min = 0, max = 50, step = 5 },
    { key = "safe_heat",     label = "Caught/safe: heat off when safe",    kind = "num", def = 10, min = 0, max = 50, step = 5 },
}

local FX = "/Game/audio/effects/"
local INS = FX .. "insanityAudioEvents/"
local STEP_FAST = INS .. "insanityFootstepsFast_Cue.insanityFootstepsFast_Cue"
local STEP_MED = INS .. "insanityFootstepsMedium_Cue.insanityFootstepsMedium_Cue"
local EYE = 160    -- hunter's eyes above its feet (cm)
local NEAR = 2000  -- hiding only counts within 20 m

local H, S = nil, nil
local V = { gen = 0, hunt = nil, last = nil }
local function log(s) H.log("caught/safe: " .. s) end
local function rnd(a, b) return a + math.random() * (b - a) end
local function hd(a, b) local dx, dy = a.X - b.X, a.Y - b.Y; return math.sqrt(dx * dx + dy * dy) end
local function on() return S.caught_on ~= 0 end
function M.enabled() return on() end
-- 1.9.63: nobody is caught while the pause menu is open or just closed (paused.lua; during hunts Esc doesn't pause)
local function grace() return HAUNT_PAUSE_GRACE ~= nil and HAUNT_PAUSE_GRACE() end

-- clear line from the hunter's eyes to the player's eyes?
local function sees(eye, cam) return not H.trace(eye, cam) end

-- one reversible cost, by the menu's choice. Uses stakes.lua's costs (same durations, undone on PANIC) when it is there
-- (its cost_now works even while the consequence roll is off: caught/safe has its own switch); else the game's own drop
-- (mainPlayer.dropGrabObject) or the room's switches (lights out).
local KINDS = { { "drop", "flash", "dark", "took" }, { "drop" }, { "flash" }, { "dark" } }
local function cost(name)
    local want = S.caught_cost
    if want == 4 then return "no cost (setting: None)" end
    local st = H.stakes()
    if st and st.cost_now then
        local ok, t = pcall(st.cost_now, name, KINDS[want + 1] or KINDS[1])
        if ok and t then return t end
        if not ok then log("stakes cost ERROR: " .. tostring(t)) end
    end
    if (want == 0 or want == 1) and H.held() ~= nil then
        if pcall(function() H.player():dropGrabObject() end) then return "dropped what the player held (mainPlayer.dropGrabObject)" end
    end
    if want == 0 or want == 3 then
        local ok, done, m = pcall(H.lights_out)
        if ok and done then return "room lights switched off at the switch (" .. tostring(m) .. ")" end
    end
    return "no cost possible right now (nothing held, no lit room, flashlight off)"
end

-- name: the scare; caught: true/false; why: plain words. o.blackout: 3 s blackout first; o.no_sting: the scare plays its own.
function M.verdict(name, caught, why, o)
    o = o or {}
    V.last = { name = name, caught = caught, t = os.time(), why = why }
    local heat = H.heat()
    if caught then
        local gen = V.gen
        if o.blackout then H.blackout(3) end
        if not o.no_sting then H.sting() end
        H.after(o.blackout and 3.2 or 0.5, function()
            if gen ~= V.gen then return end
            log(name .. ": cost: " .. cost(name))
            if HAUNT_HURT then HAUNT_HURT(name, name, o.from or (V.hunt and V.hunt.at)) end   -- 1.9.75 pain (off by default)
        end)
        if heat and S.caught_heat > 0 then pcall(heat.add, S.caught_heat, name .. " caught") end
    else
        if heat and S.safe_heat > 0 then pcall(heat.add, -S.safe_heat, name .. " safe") end
    end
    log(string.format("%s: %s, %s", name, caught and "CAUGHT" or "SAFE", why))
end

-- effective values as one sentence, again whenever one changes (every 0.5 s from main.lua's loop)
function M.tick()
    local sig = table.concat({ S.caught_on, S.caught_hide_s, S.caught_dist, S.caught_cost, S.caught_heat, S.safe_heat }, " ")
    if sig == V.sig then return end
    V.sig = sig
    if S.caught_on == 0 then log("off: HUNT, Lockdown and The Chase play as before (no verdict)"); return end
    local names = { "random", "drop held item", "flashlight dies", "room stays dark", "none" }
    log(string.format("on for HUNT, Lockdown and The Chase: safe after %.1f s with the line blocked (within 20 m), caught within %.1f m with a clear line or after 3 s running in its sight; cost when caught: %s; heat +%d caught, -%d safe",
        S.caught_hide_s, S.caught_dist, names[S.caught_cost + 1] or "?", S.caught_heat, S.safe_heat))
end

-------------------------------------------------------------------------------- HUNT hunter
-- A floor spot behind the player (100-260 deg off the view), r_lo..r_hi m away, with a clear line to the player's eyes.
local function spot(r_lo, r_hi, a_lo, a_hi)
    local cam, yaw = H.camera()
    if not cam then return nil end
    local fz = H.feet_z()
    for _ = 1, 16 do
        local ang = math.rad(yaw + rnd(a_lo, a_hi))
        local r = rnd(r_lo, r_hi) * 100
        local at = { X = cam.X + math.cos(ang) * r, Y = cam.Y + math.sin(ang) * r, Z = fz }
        if sees({ X = at.X, Y = at.Y, Z = fz + EYE }, cam) then return at, r / 100 end
    end
    return nil
end

-- Called by hunt_run instead of its old player-relative steps. T = seconds until the reveal.
-- done(verdict): main.lua ends the hunt early on "safe" / "caught". Returns false (old steps) when no spot is found.
function M.hunt_start(T, fixed, done)
    if not on() then return false end
    local at, r = spot(10, 22, 110, 250)
    if not at then at, r = spot(5, 14, -180, 180) end
    if not at then log("HUNT: no spot with a clear line 5-22 m away, plain footsteps instead"); return false end
    V.gen = V.gen + 1
    local gen = V.gen
    local h = { at = at, t = 0, hidden = 0, run = 0, T = T, done = done, seen = true, over = false }
    V.hunt = h
    local speed = math.max(60, (r * 100 - 200) / math.max(4, T - 1))   -- cm/s: reaches ~2 m by the end if never blocked
    log(string.format("HUNT: the hunter starts %.0f m away with a clear line to you, walks %.1f m/s; hidden after %.1f s behind a wall or closed door, caught within %.1f m",
        r, speed / 100, S.caught_hide_s, S.caught_dist))
    local step_t = 0
    local function tick()
        if gen ~= V.gen or h.over then return end
        if not H.hunt_busy() then h.over = true; return end
        h.t = h.t + 0.5
        local cam = H.camera()
        if not cam then return end
        local fz = H.feet_z()
        -- walk toward the player; a wall in the way stops it (it searches where it is)
        local dx, dy = cam.X - h.at.X, cam.Y - h.at.Y
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 150 then
            local s = math.min(d - 150, speed * 0.5)
            local nx = { X = h.at.X + dx / d * s, Y = h.at.Y + dy / d * s, Z = fz }
            if not H.trace({ X = h.at.X, Y = h.at.Y, Z = h.at.Z + EYE }, { X = nx.X, Y = nx.Y, Z = fz + EYE }) then h.at = nx end
        end
        local eye = { X = h.at.X, Y = h.at.Y, Z = h.at.Z + EYE }
        d = hd(eye, cam)
        h.seen = sees(eye, cam)
        -- its steps, from where it is
        step_t = step_t + 0.5
        if step_t >= (h.seen and 0.5 or 1) then
            step_t = 0
            H.play_at(d < 800 and STEP_FAST or STEP_MED, { X = h.at.X, Y = h.at.Y, Z = fz + 10 }, 0.7 + 0.5 * math.max(0, 1 - d / 2500))
        end
        if not h.seen and d < NEAR then h.hidden = h.hidden + 0.5 else h.hidden = 0 end
        if h.seen and d < 1200 and H.speed() > (S.react_run_speed or 550) then h.run = h.run + 0.5 else h.run = 0 end
        if h.hidden >= S.caught_hide_s then
            h.over = true
            log(string.format("HUNT: hidden %.1f s (line blocked, hunter %.1f m away)", h.hidden, d / 100))
            -- it walks away: three quiet steps going off
            for i = 1, 3 do H.after(0.6 * i, function() local c = H.camera(); if c and gen == V.gen then
                H.play_at(STEP_MED, { X = h.at.X + (h.at.X - c.X) * 0.3 * i, Y = h.at.Y + (h.at.Y - c.Y) * 0.3 * i, Z = fz + 10 }, 0.5 - 0.1 * i) end end) end
            done("safe", string.format("the player hid behind a wall or closed door for %.0f s", h.hidden))
            return
        end
        if h.seen and (d <= S.caught_dist * 100 or h.run >= 3) and not grace() then
            h.over = true
            done("caught", h.run >= 3 and string.format("the player ran in its sight %.1f m away", d / 100)
                or string.format("it reached the player in the open (%.1f m, clear line)", d / 100))
            return
        end
        H.after(0.5, tick)
    end
    H.after(0.5, tick)
    return true
end

-- At the reveal: caught if the hunter still has a clear line to the player, else safe. nil = no hunter this run.
function M.hunt_end()
    local h = V.hunt
    V.hunt = nil
    if not h or h.over then return nil end
    h.over = true
    local cam = H.camera()
    if not cam then return nil end
    if grace() then return "safe", "the pause menu was open at the reveal (nobody is caught in the menu)" end
    local eye = { X = h.at.X, Y = h.at.Y, Z = h.at.Z + EYE }
    local d = hd(eye, cam)
    if sees(eye, cam) then return "caught", string.format("when the HUNT ended it had a clear line to the player (%.1f m)", d / 100) end
    return "safe", string.format("when the HUNT ended the player was out of its sight (%.1f m, line blocked)", d / 100)
end

-------------------------------------------------------------------------------- The Chase
-- Every 0.1 s from fx_chase's tick: a = the corpse, d = its distance (cm). Returns "safe" when hidden long enough.
local CH = { a = nil, hidden = 0, run = 0, acc = 0 }
function M.chase_tick(a, d)
    if not on() then return nil end
    if CH.a ~= a then CH.a, CH.hidden, CH.run, CH.acc = a, 0, 0, 0 end
    CH.acc = CH.acc + 0.1
    if CH.acc < 0.5 then return nil end
    CH.acc = 0
    if grace() then CH.run = 0; return nil end   -- 1.9.63
    local cam = H.camera()
    if not cam then return nil end
    local l = H.loc(a)
    local eye = { X = l.X, Y = l.Y, Z = H.feet_z() + EYE }
    local seen = sees(eye, cam)
    if not seen and d < NEAR then CH.hidden = CH.hidden + 0.5 else CH.hidden = 0 end
    if seen and d < 1200 and H.speed() > (S.react_run_speed or 550) then CH.run = CH.run + 0.5 else CH.run = 0 end
    if CH.hidden >= S.caught_hide_s then return "safe", string.format("the player hid behind a wall or closed door for %.0f s (it was %.1f m away)", CH.hidden, d / 100) end
    if CH.run >= 3 then return "caught", string.format("the player ran in its sight %.1f m away", d / 100) end
    return nil
end
-- the chase's own catch distance (2.3 m) only counts with a clear line; through a wall it keeps looking
function M.chase_can_catch(a)
    if grace() then return false end   -- 1.9.63: it waits while the menu is open
    if not on() then return true end
    local cam = H.camera()
    if not cam then return true end
    local l = H.loc(a)
    return sees({ X = l.X, Y = l.Y, Z = H.feet_z() + EYE }, cam)
end

-- PANIC / mod off / level change: every chain stops.
function M.stop(why)
    V.gen = V.gen + 1
    V.hunt = nil
    CH.a = nil
end

-- haunt_status.txt: caught_last=<scare> <caught|safe> <unix time> <why>
function M.status(f)
    f:write("caught_on=" .. S.caught_on .. "\n")
    local l = V.last
    if l then f:write(string.format("caught_last=%s %s %d %s\n", l.name, l.caught and "caught" or "safe", l.t, (tostring(l.why):gsub("[\r\n]", " ")))) end
end

function M.init(helpers, defs)
    H = helpers
    S = H.S
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    log("loaded (caught.lua): HUNT (15), Lockdown (31) and The Chase (29) end caught or safe")
end

return M
