-- Haunt teases (1.9.27; docs/TEASES.md, docs/STAKES.md "Revision 3"). Loaded by main.lua after its scare table.
-- A tease is a cheap, harmless sound from one of the base's own systems. After it comes a random pause
-- (tease_wait_min..max s); tease_payoff_pct % of teases then get a payoff: an existing Haunt scare of the same theme,
-- free (it was part of the tease). The pause can't be timed, and most teases stay "only a sound".
-- Friends can buy (main.lua's run_effect: budget, cooldown, queue, caps unchanged):
--   tease_<theme>   the tease (tease_cost points), a payoff may follow
--   payoff_<theme>  the payoff now, at the payoff scare's price; tease_discount % off while the theme is "armed"
--                   (teased in the last tease_armed_min min)
--   spook_<theme>   tease now + a sure payoff after the pause, one purchase (tease + payoff price)
-- Batch 1 (user-approved 2026-12-03): servers, terminal, clock, kitchen.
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
-- Payoffs (existing scares; their own on/off switch and cooldown apply): servers, terminal -> 11 power cut (restores
-- itself), clock -> 23 bang, kitchen -> 26 water.
-- Timers: only Haunt's own list (H.after), set when a tease starts; pending payoffs are checked by M.tick() from
-- main.lua's 0.5 s loop. stop() (PANIC, mod off, level change): server hum back to full, clicks/ticks still to come
-- cancelled, pending payoffs dropped.

local M = {}

M.ORDER = { "servers", "terminal", "clock", "kitchen" }
local THEME = {
    servers  = { what = "the server hum dips",          payoff = { "power" } },
    terminal = { what = "clicks at an empty computer",   payoff = { "power" } },
    clock    = { what = "a clock ticks where there is none", payoff = { "bang" } },
    kitchen  = { what = "a fridge door slams",           payoff = { "water" } },
}
M.THEME = THEME

M.DEFS = {
    { key = "tease_on",          label = "Teases (all)",                    kind = "tog", def = 1 },
    { key = "tease_on_servers",  label = "Tease: server hum dips",          kind = "tog", def = 1 },
    { key = "tease_on_terminal", label = "Tease: clicks at a computer",     kind = "tog", def = 1 },
    { key = "tease_on_clock",    label = "Tease: clock ticking",            kind = "tog", def = 1 },
    { key = "tease_on_kitchen",  label = "Tease: fridge door slam",         kind = "tog", def = 1 },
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
        local left = (e and not fixed and H.last_fx[x]) and e.cd - (now - H.last_fx[x]) or 0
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
local function stop(why, forget)
    local np, n = 0, 0
    for _ in pairs(V.pending) do np = np + 1 end
    V.gen = V.gen + 1
    V.dip_tok = V.dip_tok + 1
    if forget then n = #V.dipped; V.dipped = {} else n = undip(0.3) end   -- old level's components: not touched
    V.pending, V.armed, V.disarm = {}, {}, {}
    if np > 0 or n > 0 then log(string.format("stopped (%s): %d pending payoff(s) dropped, %d server sound(s) %s", why, np, n, forget and "forgotten" or "back to full")) end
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
            local left = H.last_fx[name] and e.cd - (now - H.last_fx[name]) or 0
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
