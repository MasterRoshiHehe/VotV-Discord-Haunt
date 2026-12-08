-- Haunt teases (1.9.27; docs/TEASES.md, docs/STAKES.md "Revision 3"). Loaded by main.lua after its scare table.
-- A tease is a cheap, harmless sound from one of the base's own systems. After it comes a random pause
-- (tease_wait_min..max s); tease_payoff_pct % of teases then get a payoff: an existing Haunt scare of the same theme,
-- free (it was part of the tease). The pause can't be timed, and most teases stay "only a sound".
-- Friends can buy (main.lua's run_effect: budget, cooldown, queue, caps unchanged):
--   tease_<theme>   the tease (tease_cost points), a payoff may follow
--   payoff_<theme>  the payoff now, at the payoff scare's price; tease_discount % off while the theme is "armed"
--                   (teased in the last tease_armed_min min)
--   spook_<theme>   tease now + a sure payoff after the pause, one purchase (tease + payoff price)
-- Batch 1 (user-approved 2026-12-03): servers, terminal, clock, kitchen. Batch 2 (1.9.31): door, atv, insanity.
-- Game facts (dumps, CL-18319896):
--  servers  serverBox_C.server_loop (AudioComponent, wave server_loop, VolumeMultiplier 0.1) and server_snd (server_Cue)
--           are the racks' own hum (setActive / powerChanged switch them). The tease fades them with
--           AudioComponent.AdjustVolume (a fader on top of the game's own volume) to 5 % and back to 100 % ~3 s later.
--           Nothing else of the rack is touched (never breakServer: it deletes the server's saved data). The racks
--           stand outside, so only racks within tease_server_m whose hum is playing count.
--  terminal /Game/audio/ui/terminalClick_Cue (one-shot, laptop_C's key click) at laptop_C (main PC), analogDScreenTest_C
--           (signal desk) or panel_SATconsole_C, 2.5 m+ from the player (so never the one they sit at).
--  clock    /Game/audio/effects/gclock_tick_Cue (one-shot; prop_gclock re-triggers its audio_tick every pendulum
--           swing), one tick a second, somewhere with no prop_gclock_C within 8 m.
--  kitchen  /Game/audio/effects/physics/impact/impact_fridgeDoor_Cue (one-shot; fridgeGlow_C's knocks use it) at a
--           fridge door (prop_fridgeDoor_C, prop_fridgeDoor2_C) or prop_fridge_C. Sound only: no door moves.
--  door     metalDoorKnock_Cue on the far side of a closed plain door_C 3-15 m away, then the door "tries to open": the
--           game's own jammed-door path (door_C.doorOpen with jammed = true plays the openJammed timeline: both halves
--           slide 16 cm and back, slide + clunk sounds), once or twice, then jammed goes back to false. Lockdown uses
--           the same wiggle. jam() is NOT used (it closes the door, sparks keypads and its jamCancel opens the door).
--  atv      the ATV's own engine loop (ATV_C.audio_car_drive_loop.Sound) 50-70 m behind the player (behind the ATV
--           while riding), 4-7 s, fading out. Only while riding or outdoors (indoors() = main.lua's check).
--  insanity one of the game's own hallucination sounds (insanityAudioEvents/insanitySfx_metalClings, _snapping,
--           _crackling, _audioShuffle_short/medium/long: what ticker_lightsanity plays at low sanity), 5-14 m away.
-- Payoffs (existing scares; their own on/off switch and cooldown apply): servers, terminal -> 11 power cut (restores
-- itself), clock -> 23 bang, kitchen -> 26 water, door -> 28 something behind a closed door (else 3 door),
-- atv -> 41 second engine / 39 headlights (riding) or 40 parked ATV rolls, insanity -> 9 stalker.
-- Timers: only Haunt's own list (H.after), set when a tease starts; pending payoffs are checked by M.tick() from
-- main.lua's 0.5 s loop. stop() (PANIC, mod off, level change): server hum back to full, clicks/ticks still to come
-- cancelled, pending payoffs dropped.

local M = {}

M.ORDER = { "servers", "terminal", "clock", "kitchen", "door", "atv", "insanity" }
local THEME = {
    servers  = { what = "the server hum dips",          payoff = { "power" } },
    terminal = { what = "clicks at an empty computer",   payoff = { "power" } },
    clock    = { what = "a clock ticks where there is none", payoff = { "bang" } },
    kitchen  = { what = "a fridge door slams",           payoff = { "water" } },
    door     = { what = "a knock, then the door tries to open", payoff = { "doorside", "door" } },
    atv      = { what = "a second ATV engine far behind", payoff = { "atv_engine", "atv_light", "atv_moved" } },
    insanity = { what = "a hallucination sound",          payoff = { "stalker" } },
}
M.THEME = THEME

M.DEFS = {
    { key = "tease_on",          label = "Teases (all)",                    kind = "tog", def = 1 },
    { key = "tease_on_servers",  label = "Tease: server hum dips",          kind = "tog", def = 1 },
    { key = "tease_on_terminal", label = "Tease: clicks at a computer",     kind = "tog", def = 1 },
    { key = "tease_on_clock",    label = "Tease: clock ticking",            kind = "tog", def = 1 },
    { key = "tease_on_kitchen",  label = "Tease: fridge door slam",         kind = "tog", def = 1 },
    { key = "tease_on_door",     label = "Tease: knock, door tries to open", kind = "tog", def = 1 },
    { key = "tease_on_atv",      label = "Tease: second ATV engine",        kind = "tog", def = 1 },
    { key = "tease_on_insanity", label = "Tease: hallucination sound",      kind = "tog", def = 1 },
    { key = "tease_payoff_pct",  label = "Teases with a payoff (%)",        kind = "num", def = 25, min = 0, max = 100, step = 5 },
    { key = "tease_wait_min",    label = "Payoff after tease from (s)",     kind = "num", def = 20, min = 5, max = 300, step = 5 },
    { key = "tease_wait_max",    label = "Payoff after tease to (s)",       kind = "num", def = 90, min = 5, max = 600, step = 5 },
    { key = "tease_armed_min",   label = "Tease stays armed (min)",         kind = "num", def = 5, min = 1, max = 30, step = 1 },
    { key = "tease_discount",    label = "Payoff discount when armed (%)",  kind = "num", def = 30, min = 0, max = 90, step = 5 },
    { key = "tease_cost",        label = "Tease price (points)",            kind = "num", def = 1, min = 0, max = 3, step = 1 },
    { key = "tease_volume",      label = "Tease volume",                    kind = "num", def = 1, min = 0, max = 2, step = 0.1 },
    { key = "tease_server_m",    label = "Server hum heard within (m)",     kind = "num", def = 30, min = 5, max = 100, step = 5 },
}

-- Test buttons (flat menu F7 and VR Haunt > Teases > Test teases): fire 3 s after the press, fixed placement, no
-- random payoff; the spook_ ones bring their payoff 20 s after the tease.
M.TESTS = {}
for _, th in ipairs(M.ORDER) do M.TESTS[#M.TESTS + 1] = { id = "tease_" .. th, label = "tease: " .. THEME[th].what, fx = "tease_" .. th } end
for _, th in ipairs(M.ORDER) do M.TESTS[#M.TESTS + 1] = { id = "spook_" .. th, label = "tease + payoff 20 s later (" .. th .. ")", fx = "spook_" .. th } end

local H, S = nil, nil
local V = { gen = 0, armed = {}, pending = {}, disarm = {}, dipped = {}, dip_tok = 0 }
local function log(s) H.log("tease: " .. s) end
local function rnd(a, b) return a + math.random() * (b - a) end

local FX = "/Game/audio/effects/"
local CLICK = "/Game/audio/ui/terminalClick_Cue.terminalClick_Cue"
local TICK = FX .. "gclock_tick_Cue.gclock_tick_Cue"
local FRIDGE = FX .. "physics/impact/impact_fridgeDoor_Cue.impact_fridgeDoor_Cue"
local KNOCK = FX .. "metalDoorKnock_Cue.metalDoorKnock_Cue"
local INS = FX .. "insanityAudioEvents/"
local HALLU = {}
for _, n in ipairs({ "metalClings", "snapping", "crackling", "audioShuffle_short", "audioShuffle_medium", "audioShuffle_long" }) do
    HALLU[#HALLU + 1] = INS .. "insanitySfx_" .. n .. "_Cue.insanitySfx_" .. n .. "_Cue"
end
local ATT_FAR = "/Game/audio/misc/att_far_noAO.att_far_noAO"
local ROT0 = { Pitch = 0, Yaw = 0, Roll = 0 }

-------------------------------------------------------------------------------- helpers
local function off_view(c, yaw, l) return math.abs(((math.deg(math.atan(l.Y - c.Y, l.X - c.X)) - yaw + 540) % 360) - 180) end
-- every actor of these classes (a subclass can be listed twice), with its location and distance to the camera
local function actors(classes, c, lo, hi)
    local out, seen = {}, {}
    for _, cls in ipairs(classes) do
        for _, a in ipairs(FindAllOf(cls) or {}) do
            if H.valid(a) then
                local ok, addr, l = pcall(function() return a:GetAddress(), H.loc(a) end)
                if ok and not seen[addr] then
                    seen[addr] = true
                    local d = H.dist(c, l)
                    if d >= lo and d <= hi then out[#out + 1] = { a = a, l = l, d = d } end
                end
            end
        end
    end
    return out
end
-- a random one the player isn't looking at (70 deg+ off where they look), else any
local function pick(list, c, yaw)
    if #list == 0 then return nil end
    local away = {}
    for _, x in ipairs(list) do if off_view(c, yaw, x.l) > 70 then away[#away + 1] = x end end
    local from = #away > 0 and away or list
    return from[math.random(#from)]
end
local function vol(v) return v * S.tease_volume end

-------------------------------------------------------------------------------- the teases: ok, message, spot
local T = {}

local function undip(fade)
    local n = 0
    for _, comp in ipairs(V.dipped) do
        if H.valid(comp) then pcall(function() comp:AdjustVolume(fade, 1.0) end); n = n + 1 end
    end
    V.dipped = {}
    return n
end

T.servers = function(fixed)
    local c = H.camera()
    if not c then return false, "no camera" end
    local got = actors({ "serverBox_C" }, c, 0, S.tease_server_m * 100)
    local racks, near = {}, nil
    for _, x in ipairs(got) do
        local ok, on = pcall(function() return x.a.server_loop:IsPlaying() end)
        if ok and on then racks[#racks + 1] = x; if not near or x.d < near.d then near = x end end
    end
    if #racks == 0 then return false, string.format("no server rack with its hum on within %d m (the racks stand outside)", S.tease_server_m) end
    if #V.dipped > 0 then return false, "the server hum is already dipped" end
    for _, x in ipairs(racks) do
        for _, name in ipairs({ "server_loop", "server_snd" }) do
            pcall(function()
                local comp = x.a[name]
                if H.valid(comp) and comp:IsPlaying() then comp:AdjustVolume(0.4, 0.05); V.dipped[#V.dipped + 1] = comp end
            end)
        end
    end
    local len = fixed and 3 or rnd(2.5, 3.5)
    V.dip_tok = V.dip_tok + 1
    local tok = V.dip_tok
    H.after(0.4 + len, function() if V.dip_tok == tok then undip(0.8) end end)
    return true, string.format("the hum of %d server rack(s) dipped for %.1f s (nearest %.0f m)", #racks, len, near.d / 100), near.l
end

T.terminal = function(fixed)
    local c, yaw = H.camera()
    if not c then return false, "no camera" end
    local x = pick(actors({ "laptop_C", "analogDScreenTest_C", "panel_SATconsole_C" }, c, 250, 2500), c, yaw)
    if not x then return false, "no computer 2.5-25 m away" end
    if not H.asset(CLICK) then return false, "sound asset not found: " .. CLICK end
    local at = { X = x.l.X, Y = x.l.Y, Z = x.l.Z + 50 }
    local n = fixed and 8 or math.random(6, 14)
    local g, t, paused = V.gen, 0, fixed
    for i = 1, n do
        H.after(t, function() if V.gen == g then H.play_at(CLICK, at, vol(0.8), false) end end)
        t = t + rnd(0.07, 0.22)
        if not paused and i > 2 and i < n - 1 and math.random() < 0.25 then t = t + rnd(0.4, 1.0); paused = true end   -- a typist's pause
    end
    local cls = ""; pcall(function() cls = x.a:GetClass():GetFName():ToString() end)
    return true, string.format("%d key clicks at %s %.0f m away", n, cls, x.d / 100), x.l
end

T.clock = function(fixed)
    local c, yaw = H.camera()
    if not c then return false, "no camera" end
    if not H.asset(TICK) then return false, "sound asset not found: " .. TICK end
    local clocks = actors({ "prop_gclock_C" }, c, 0, 1e9)
    local at = nil
    for try = 1, 8 do
        local ang = yaw + (fixed and 180 or rnd(100, 260))
        local p = H.around(c, ang, (fixed and 5 or rnd(4, 9)) * 100, fixed and 0 or rnd(-20, 60))
        local free = true
        for _, k in ipairs(clocks) do if H.dist(k.l, p) < 800 then free = false end end
        if free then at = p; break end
        if fixed then break end
    end
    if not at then return false, "a real grandfather clock is too close" end
    local n = fixed and 8 or math.random(6, 12)
    local g = V.gen
    for i = 0, n - 1 do
        H.after(i * 1.0 + rnd(-0.02, 0.02), function() if V.gen == g then H.play_at(TICK, at, vol(0.35), true) end end)
    end
    return true, string.format("%d clock ticks %.0f m away", n, H.dist(c, at) / 100), at
end

T.kitchen = function(fixed)
    local c, yaw = H.camera()
    if not c then return false, "no camera" end
    local x = pick(actors({ "prop_fridgeDoor_C", "prop_fridgeDoor2_C", "prop_fridge_C" }, c, 300, 3000), c, yaw)
    if not x then return false, "no fridge 3-30 m away" end
    local ok, e = H.play_at(FRIDGE, x.l, vol(1.3), fixed)
    if not ok then return false, e end
    return true, string.format("a fridge door slammed %.0f m away", x.d / 100), x.l
end

-- door: jammed = true only for the wiggle; V.jams = doors this mod set, put back by the timer or stop()
V.jams = {}
local function unjam(d)
    for i, x in ipairs(V.jams) do
        if x == d then
            table.remove(V.jams, i)
            if H.valid(d) then pcall(function() d.jammed = false end) end
            return true
        end
    end
end
T.door = function(fixed)
    local c, yaw = H.camera()
    if not c then return false, "no camera" end
    local list = {}
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        if H.valid(d) then
            local ok, good, l = pcall(function()
                return d.active and not d.isMoving and not d.jammed and not d.superClosed and not d.isOpened
                    and not H.valid(d.trigger_opened) and not H.valid(d.trigger_closed) and d.passlocks:GetArrayNum() == 0, H.loc(d)
            end)
            if ok and good then
                local dd = H.dist(c, l)
                if dd >= 300 and dd <= 1500 then list[#list + 1] = { a = d, l = l, d = dd } end
            end
        end
    end
    local x = pick(list, c, yaw)
    if not x then return false, "no closed plain door 3-15 m away" end
    local d = x.a
    -- knock from the far side: 60 cm past the door, away from the player, at hand height
    local dx, dy = x.l.X - c.X, x.l.Y - c.Y
    local n = math.max(1, math.sqrt(dx * dx + dy * dy))
    local at = { X = x.l.X + dx / n * 60, Y = x.l.Y + dy / n * 60, Z = x.l.Z + 110 }
    local ok, e = H.play_at(KNOCK, at, vol(1), fixed)
    if not ok then return false, e end
    local g = V.gen
    local t1 = fixed and 2 or rnd(1.5, 3)
    local twice = fixed or math.random() < 0.6
    local function wiggle()
        if V.gen ~= g or not H.valid(d) then return end
        pcall(function()
            if d.isOpened or d.isMoving then return end
            if not d.jammed then d.jammed = true; V.jams[#V.jams + 1] = d end
            d:doorOpen(false)   -- jammed: the game's openJammed wiggle, no opening
        end)
    end
    H.after(t1, wiggle)
    if twice then H.after(t1 + 1.6, wiggle) end
    H.after(t1 + (twice and 3.4 or 1.8), function() unjam(d) end)   -- always, even after a stop (stop unjams too)
    return true, string.format("knock on a door %.0f m away, then it tried to open %s", x.d / 100, twice and "twice" or "once"), x.l
end

-- atv: tracked looping sound (the engine loop), faded and destroyed by its own timers or stop()
V.comps = {}
local function kill_comps(fade)
    local n = 0
    for _, comp in ipairs(V.comps) do
        if H.valid(comp) then
            n = n + 1
            pcall(function() comp:Stop() end)
            if H.valid(comp) then pcall(function() comp:K2_DestroyComponent(comp) end) end
        end
    end
    V.comps = {}
    return n
end
T.atv = function(fixed)
    local c, yaw = H.camera()
    if not c then return false, "no camera" end
    local me = H.player()
    local ridden, any = nil, nil
    for _, a in ipairs(FindAllOf("ATV_C") or {}) do
        if H.valid(a) then
            any = any or a
            pcall(function() if a.isDriven and H.valid(a.player) and a.player:GetAddress() == me:GetAddress() then ridden = a end end)
        end
    end
    if not any then return false, "no ATV in the world (its engine sound is needed)" end
    local snd = nil
    pcall(function() snd = (ridden or any).audio_car_drive_loop.Sound end)
    if not H.valid(snd) then return false, "the ATV's engine sound was not found" end
    if not ridden and H.indoors and H.indoors() then return false, "the player is indoors and not riding" end
    local r = (fixed and 60 or rnd(50, 70)) * 100
    local at
    if ridden then
        local l, f = H.loc(ridden), ridden:GetActorForwardVector()
        at = { X = l.X - f.X * r, Y = l.Y - f.Y * r, Z = l.Z + 50 }
    else
        at = H.around(c, yaw + 180 + (fixed and 0 or rnd(-35, 35)), r, 0)
    end
    local comp = nil
    pcall(function()
        comp = H.gps():SpawnSoundAtLocation(me, snd, at, ROT0, math.max(0.01, S.volume * vol(0.5)), fixed and 0.9 or rnd(0.82, 0.95), 0, H.asset(ATT_FAR), nil, true)
    end)
    if not H.valid(comp) then return false, "could not start the engine sound" end
    V.comps[#V.comps + 1] = comp
    local len = fixed and 5 or rnd(4, 7)
    if HAUNT_TRACK then HAUNT_TRACK(comp, "tease", len + 3) end   -- 1.9.40: also on main's list (PANIC / watchdog)
    pcall(function() comp:FadeIn(1.0, 1.0, 0) end)
    H.after(len, function() if H.valid(comp) then pcall(function() comp:FadeOut(1.5, 0) end) end end)
    H.after(len + 1.7, function()   -- always (also after a stop: then already gone)
        for i, x in ipairs(V.comps) do if x == comp then table.remove(V.comps, i); break end end
        if H.valid(comp) then pcall(function() comp:Stop() end); if H.valid(comp) then pcall(function() comp:K2_DestroyComponent(comp) end) end end
    end)
    return true, string.format("a second ATV engine %.0f m behind %s for %.0f s", r / 100, ridden and "the ATV" or "the player", len), at
end

T.insanity = function(fixed)
    local c, yaw = H.camera()
    if not c then return false, "no camera" end
    local path = HALLU[math.random(#HALLU)]
    if fixed then path = HALLU[1] end
    local at = H.around(c, fixed and yaw + 120 or rnd(0, 360), (fixed and 7 or rnd(5, 14)) * 100, fixed and 0 or rnd(-40, 60))
    local ok, e = H.play_at(path, at, vol(1), fixed)
    if not ok then return false, e end
    return true, string.format("%s %.0f m away", path:match("insanitySfx_(.-)_Cue"), H.dist(c, at) / 100), at
end

-------------------------------------------------------------------------------- armed themes, payoffs
local function armed(th)
    local a = V.armed[th]
    return a ~= nil and not V.disarm[th] and os.time() - a.t < S.tease_armed_min * 60, a
end
local function payoff_base(th)
    local c = 0
    for _, x in ipairs(THEME[th].payoff) do local e = H.EFFECTS[x]; if e and e.cost > c then c = e.cost end end
    return c
end
local function payoff_cost(th)
    local c = payoff_base(th)
    if c > 0 and armed(th) then c = math.max(1, math.floor(c * (100 - S.tease_discount) / 100 + 0.5)) end
    return c
end

-- Runs the theme's payoff scare (free here; a bought payoff was charged by run_effect). ok, message.
local function fire(th, why, fixed)
    V.pending[th] = nil
    local now, reasons = os.time(), {}
    for _, x in ipairs(THEME[th].payoff) do
        local e = H.EFFECTS[x]
        local left = (e and not fixed and H.last_fx[x]) and math.min(e.cd, S.cd_max) - (now - H.last_fx[x]) or 0
        if not e then reasons[#reasons + 1] = x .. " missing"
        elseif S["fx_" .. x] == 0 then reasons[#reasons + 1] = x .. " scares are turned off"
        elseif left > 0 then reasons[#reasons + 1] = string.format("%s cooldown (%d s left)", x, left)
        else
            local ok, done, msg = pcall(e.run, {}, fixed)
            if ok and done then
                if not fixed then H.last_fx[x] = now end
                V.disarm[th] = true   -- disarmed on the next tick (run_effect still reads this payoff's price after it ran)
                log(string.format("%s payoff (%s): %s", th, why, tostring(msg)))
                return true, string.format("payoff (%s): %s", th, tostring(msg))
            end
            reasons[#reasons + 1] = x .. ": " .. tostring(ok and msg or done)
        end
    end
    local r = table.concat(reasons, "; ")
    log(string.format("%s payoff (%s) did not happen: %s", th, why, r))
    return false, "the payoff can't happen right now (" .. r .. ")"
end

local function run_tease(th, fixed, sure)
    if S.tease_on == 0 then return false, "teases are turned off in the player's menu" end
    if S["tease_on_" .. th] == 0 then return false, "this tease is turned off in the player's menu" end
    local ok, msg, spot = T[th](fixed)
    if not ok then return false, msg end
    local _, a = armed(th)
    V.disarm[th] = nil
    V.armed[th] = { n = (a and os.time() - a.t < S.tease_armed_min * 60 and a.n or 0) + 1, t = os.time() }
    msg = "tease (" .. th .. "): " .. msg
    if sure or (not fixed and math.random() * 100 < S.tease_payoff_pct) then
        local lo, hi = math.min(S.tease_wait_min, S.tease_wait_max), math.max(S.tease_wait_min, S.tease_wait_max)
        local w = (fixed and 20) or math.floor(rnd(lo, hi) + 0.5)
        local p = V.pending[th]
        if p then
            msg = msg .. "; a payoff is already coming"
        else
            V.pending[th] = { due = os.time() + w, made = os.time(), spot = spot, held = 0, fixed = fixed, said = nil }
            msg = msg .. string.format("; payoff in about %d s", w)
        end
    end
    return true, msg
end

-- main.lua's loop, every 0.5 s
function M.tick()
    local now = os.time()
    for th in pairs(V.disarm) do V.armed[th] = nil end
    V.disarm = {}
    for th, a in pairs(V.armed) do if now - a.t >= S.tease_armed_min * 60 then V.armed[th] = nil end end
    for th, p in pairs(V.pending) do
        if now >= p.due then
            local why = H.blocked()
            if S.enabled == 0 and not p.fixed then V.pending[th] = nil; log(th .. " payoff dropped: Haunt is off")
            elseif why then
                if now - p.due > S.queue_min * 60 then V.pending[th] = nil; log(string.format("%s payoff dropped: waited %d min (%s)", th, S.queue_min, why))
                elseif p.said ~= why then p.said = why; log(th .. " payoff waits: " .. why) end
            else
                local c = H.camera()
                if c and p.spot and H.dist(c, p.spot) < 400 and p.held < 60 then   -- they came to look: wait until they leave
                    if p.held == 0 then log(string.format("%s payoff holds back: the player is %.1f m from where the tease was", th, H.dist(c, p.spot) / 100)) end
                    p.due = now + 5; p.held = p.held + 5
                else
                    fire(th, p.held > 0 and "after the player left the spot" or "after the tease", p.fixed)
                end
            end
        end
    end
end

-- PANIC, mod off (forget = nil) and a level change (forget = true). Called once per scare-table entry: idempotent.
local function stop(why, forget, dream)   -- dream (1.9.62): waiting payoffs stay, they wait out the dream
    local np, n = 0, 0
    for _ in pairs(V.pending) do np = np + 1 end
    V.gen = V.gen + 1
    V.dip_tok = V.dip_tok + 1
    if forget then n = #V.dipped; V.dipped = {} else n = undip(0.3) end   -- old level's components: not touched
    local nj, nc = #V.jams, #V.comps
    if forget then V.jams, V.comps = {}, {}
    else
        while #V.jams > 0 do unjam(V.jams[1]) end
        kill_comps()
    end
    n = n + nj + nc
    if dream then np = 0 else V.pending, V.armed, V.disarm = {}, {}, {} end
    if np > 0 or n > 0 then log(string.format("stopped (%s): %d pending payoff(s) dropped, %d server sound(s)/door(s)/engine(s) %s", why, np, n, forget and "forgotten" or "back to full")) end
end
M.stop = stop

-- haunt_status.txt lines for HauntBot: prices, armed themes, cooldowns
function M.status(f)
    local now = os.time()
    f:write("tease_themes=" .. table.concat(M.ORDER, ",") .. "\n")
    for _, th in ipairs(M.ORDER) do
        if S.tease_on ~= 0 and S["tease_on_" .. th] ~= 0 then
            f:write(string.format("cost_tease_%s=%d\ncost_payoff_%s=%d\ncost_spook_%s=%d\n", th, S.tease_cost, th, payoff_cost(th), th, S.tease_cost + payoff_base(th)))
        else f:write("tease_off_" .. th .. "=1\n") end
        local on, a = armed(th)
        if on then f:write(string.format("armed_%s=%d %d\n", th, a.n, S.tease_armed_min * 60 - (now - a.t))) end
        for _, k in ipairs({ "tease_", "payoff_", "spook_" }) do
            local name = k .. th
            local e = H.EFFECTS[name]
            local left = H.last_fx[name] and math.min(e.cd, S.cd_max) - (now - H.last_fx[name]) or 0
            if left > 0 then f:write("cd_" .. name .. "=" .. left .. "\n") end
        end
    end
end

function M.init(helpers, defs, effects)
    H = helpers
    S = H.S
    H.EFFECTS = effects
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    for _, th in ipairs(M.ORDER) do
        effects["tease_" .. th] = setmetatable({ cd = 15, stop = stop,
            run = function(_, fx) return run_tease(th, fx, false) end },
            { __index = function(_, k) if k == "cost" then return S.tease_cost end end })
        effects["payoff_" .. th] = setmetatable({ cd = 60, stop = stop,
            run = function(_, fx) return fire(th, "bought", fx) end },
            { __index = function(_, k) if k == "cost" then return payoff_cost(th) end end })
        effects["spook_" .. th] = setmetatable({ cd = 60, stop = stop,
            run = function(_, fx) return run_tease(th, fx, true) end },
            { __index = function(_, k) if k == "cost" then return S.tease_cost + payoff_base(th) end end })
    end
    log(string.format("loaded (tease.lua): %d themes (%s), each tease_/payoff_/spook_", #M.ORDER, table.concat(M.ORDER, ", ")))
end

return M
