-- Haunt: the glitched "Paused" title (1.9.63, docs/PAUSED-AND-DAMAGE.md part 1). Loaded by main.lua after caught.lua.
--
-- Game facts (decompiled, build CL-18319896):
--  * The pause menu is ui_menu (gamemode.pause_mainMenu). Its title text_name says mainText = "Paused"
--    (ui_menu.setMainText). ui_menu.enterPause() (Esc) resets the title (text, transform, white colour) on every open,
--    then pauses the game with SetGamePaused(true) ONLY when lib.getEvent() is false. During an event the menu opens
--    with a blur, the world keeps running, Save is greyed out and "Quit to menu" / Exit do nothing.
--  * ticker_paused (spawned by the gamemode, ticks while paused): every frame, while the menu is visible AND
--    lib.getEvent() is true, it shakes the title (Translation 0-100/0-20, Scale 1->0, Shear 0-45, Angle 0-5, each
--    Ease(0, +-1, rand, EaseIn, 100)), flashes it white->red->black and replace() swaps up to len*rand^20 letters
--    for random bytes. That is the vanilla flicker.
--  * lib.getEvent = gamemode.activeEvents > 0 (or the camera more than 900 m from the map centre).
--    lib.setEvent(true, false, sender) = activeEvents + 1 and sender added to activeEvents_senders (+ a MetaP log
--    line). setEvent(false, false, sender) = activeEvents - 1, sender removed; below 0 the game shows a "negative
--    event" warning and sets it to 0, so Haunt only lowers what it raised itself, on the same gamemode.
--  * While an event is active the game also refuses sleep ("I do not want to sleep..."), saving, area transitions,
--    ends dreams (dreamBase), and plays its threat ambience if the player has that audio setting on.
--
-- Two parts:
--  A  "event": while a real hunt runs (any HUNT build-up, the false ones too, so pausing never tells which is which;
--     Lockdown, The Chase, Shut yourself in, Sikke SHOCK / Hide and Sikke / field trip) Haunt raises the game's own
--     event flag. Esc no longer pauses: the vanilla glitched title, the world keeps going. Lowered when the scare ends,
--     after pause_event_max s at the latest, on PANIC / mod off, and never raised while asleep, dreaming or dead.
--     Lowered while the menu is open: the menu is re-entered (enterPause) so it becomes a normal pause at once.
--  B  "glitch": no event flag. For pause_glitch_s after a spook of pause_glitch_cost+ points (and all through a big
--     scare), opening the pause menu shows the same glitched title, copied here (the game still pauses normally,
--     nothing is blocked). enterPause heals the title on the next open; Haunt puts it back itself when the window ends.
-- Fairness: HAUNT_PAUSE_GRACE() = the menu is open or closed less than pause_grace_s ago. caught.lua, fnaf.lua's shut
-- in and sikke.lua's knock-down ask it: nobody is caught or knocked down while they are in the menu.
-- One loop made at load (LoopInGameThreadWithDelay 33 ms, never re-armed from inside itself); idle = returns at once.

local M = {}
local H, S = nil, nil

M.DEFS = {
    { key = "pause_glitch_on",   label = "Glitched 'Paused' after spooks",          kind = "tog", def = 1 },
    { key = "pause_glitch_s",    label = "Glitched 'Paused': window after a spook (s)", kind = "num", def = 60, min = 10, max = 300, step = 10 },
    { key = "pause_glitch_cost", label = "Glitched 'Paused': spooks from (points)",  kind = "num", def = 4, min = 1, max = 15, step = 1 },
    { key = "pause_event_on",    label = "Hunts: Esc can't pause (game's event)",    kind = "tog", def = 1 },
    { key = "pause_event_max",   label = "Hunts: Esc can't pause, at most (s)",      kind = "num", def = 90, min = 30, max = 180, step = 10 },
    { key = "pause_grace_s",     label = "Never caught in the menu or (s) after it", kind = "num", def = 2, min = 0, max = 10, step = 0.5 },
    { key = "pause_glitch_test", label = "TEST: glitched 'Paused' every time",       kind = "tog", def = 0 },
}
M.TESTS = {
    { id = "pause_glitch", label = "glitched 'Paused' for 5 min (press Esc)",          fx = "pause_test", args = { "glitch" } },
    { id = "pause_event",  label = "Esc can't pause for 30 s (game's event, press Esc)", fx = "pause_test", args = { "event" } },
}

-- the scares during which A is up (main.lua big_running() names; HUNT and its fake build-ups = hunt_busy)
local EVENT_BIG = { lockdown = true, chase = true, shut_in = true, sk_shock = true, sk_hide = true, sk_field = true }
local GLYPH = { "#", "%", "&", "@", "?", "!", "/", "\\", "|", "*", "~", "^", "0", "§", "¤", "¿", "Ø", "¶", "_", "=" }

local E = { on = false, sender = nil, gm = nil, t0 = 0, why = nil, capped = false, test_until = 0 }
local G = { until_t = 0, active = false, open = false, closed_t = -100, logged = false }
local function log(s) H.log("paused: " .. s) end
local function valid(o) return H.valid(o) end
local function lib() local l = StaticFindObject("/Game/main/lib.Default__lib_C"); if valid(l) then return l end end
local function menu() local g = H.gamemode(); if g and valid(g.pause_mainMenu) then return g.pause_mainMenu, g end end
local function lerp(a, b, t) return a + (b - a) * t end
local function sgn() return math.random() < 0.5 and -1 or 1 end
-- Ease(0, s, rand, EaseIn, exp) = s * rand^exp (the game uses exp 100 at every frame; this loop runs at ~30 Hz,
-- so exp 50 gives about the same number of spikes per second)
local function spike(exp, signed) return (signed and sgn() or 1) * math.random() ^ exp end

local function menu_open()
    local m = menu()
    if not m then return false end
    local ok, v = pcall(function() return m:IsVisible() end)
    return ok and v == true
end
local function event_active(g)
    local n = 0
    pcall(function() n = g.activeEvents end)
    return (tonumber(n) or 0) > 0
end

-------------------------------------------------------------------------------- B: the glitched title
local function glitch_frame(m)
    local t = m.text_name
    if not valid(t) then return end
    local tr = {
        Translation = { X = lerp(0, 100, spike(50, true)), Y = lerp(0, 20, spike(50, true)) },
        Scale = { X = lerp(1, 0, spike(50, true)), Y = lerp(1, 0, spike(50, true)) },
        Shear = { X = lerp(0, 45, spike(50, true)), Y = 0 },
        Angle = lerp(0, 5, spike(50, true)),
    }
    pcall(function() t:SetRenderTransform(tr) end)
    local a, b = spike(50), spike(50)
    local r, gg, bb = 1, lerp(1, 0, a), lerp(1, 0, a)           -- white -> red
    r, gg, bb = lerp(r, 0, b), lerp(gg, 0, b), lerp(bb, 0, b)    -- -> black
    pcall(function() t:SetColorAndOpacity({ SpecifiedColor = { R = r, G = gg, B = bb, A = 1 }, ColorUseRule = 0 }) end)
    local s = "Paused"
    pcall(function() local x = m.mainText:ToString(); if type(x) == "string" and #x > 0 then s = x end end)
    local chars = {}
    for c in s:gmatch(".") do chars[#chars + 1] = c end
    local n = math.floor(#chars * math.random() ^ 10 + 0.5)      -- game: len * rand^20 per frame (exp 10 at ~30 Hz)
    for _ = 1, n do chars[math.random(1, #chars)] = GLYPH[math.random(1, #GLYPH)] end
    pcall(function() t:SetText(FText(table.concat(chars))) end)
end
local function glitch_reset(m, why)
    local t = m and m.text_name
    if not valid(t) then return end
    pcall(function() t:SetRenderTransform({ Translation = { X = 0, Y = 0 }, Scale = { X = 1, Y = 1 }, Shear = { X = 0, Y = 0 }, Angle = 0 }) end)
    pcall(function() t:SetColorAndOpacity({ SpecifiedColor = { R = 1, G = 1, B = 1, A = 1 }, ColorUseRule = 0 }) end)
    pcall(function() m:setMainText() end)
    log("title back to normal (" .. why .. ")")
end

-------------------------------------------------------------------------------- A: the game's event flag
local function event_up(why)
    local g = H.gamemode()
    local l = lib()
    local snd = FindFirstOf("ticker_paused_C")   -- Haunt's own sender: unique, never a vanilla event's sender
    if not (g and l and valid(snd)) then log("event flag NOT raised (" .. why .. "): " .. (not g and "no gamemode" or not l and "no lib" or "no ticker_paused")); E.capped = true; return end
    local ok, e = pcall(function() l:setEvent(true, false, snd) end)
    if not ok then log("event flag NOT raised (" .. why .. "): " .. tostring(e)); E.capped = true; return end
    E.on, E.sender, E.gm, E.t0, E.why = true, snd, g:GetAddress(), os.clock(), why
    local n = 0; pcall(function() n = g.activeEvents end)
    log(string.format("event flag raised for %s: Esc won't pause and the title glitches (game's own), saving and sleep wait; activeEvents now %s, at most %d s",
        why, tostring(n), S.pause_event_max))
end
local function event_down(why, forget)
    if not E.on then return end
    E.on = false
    local g = H.gamemode()
    local same = g and E.gm and g:GetAddress() == E.gm
    if forget or not same or not valid(E.sender) then
        log("event flag forgotten (" .. why .. "): " .. (forget and "level change" or "another level / sender gone") .. ", nothing lowered")
        E.sender, E.gm = nil, nil
        return
    end
    if not event_active(g) then
        log("event flag already cleared by the game (" .. why .. "), nothing lowered")
    else
        local l = lib()
        local ok, e = pcall(function() l:setEvent(false, false, E.sender) end)
        local n = 0; pcall(function() n = g.activeEvents end)
        log(string.format("event flag lowered after %.0f s (%s): %s; activeEvents now %s", os.clock() - E.t0, why, ok and "ok" or ("ERROR " .. tostring(e)), tostring(n)))
    end
    E.sender, E.gm = nil, nil
    -- the menu was opened while the flag was up (no real pause): re-enter it, it now pauses like a normal Esc
    local m = menu()
    if m and menu_open() and not event_active(g) then
        local ok = pcall(function() m:enterPause() end)
        log("pause menu was open: re-entered so the game is paused now (" .. (ok and "ok" or "failed") .. ")")
    end
end
local function want_event()
    if S.enabled == 0 then return nil end
    local p, g = H.player(), H.gamemode()
    if not p or not g then return nil end
    local bad = false
    pcall(function() bad = g.isSleep or g.dreaming or p.dead end)
    if bad then return nil end
    if os.clock() < E.test_until then return "test" end
    if S.pause_event_on == 0 then return nil end
    if H.hunt_busy() then return "HUNT" end
    local b = H.big_running()
    if b and EVENT_BIG[b] then return b end
    return nil
end

-------------------------------------------------------------------------------- loop
local last_set = nil
local function tick()
    local now = os.clock()
    -- log the effective settings once, and again whenever one changes
    local sig = string.format("glitch %s, window %d s, from %d points, test %s; hunts' event flag %s, max %d s; grace %.1f s",
        S.pause_glitch_on ~= 0 and "on" or "off", S.pause_glitch_s, S.pause_glitch_cost, S.pause_glitch_test ~= 0 and "ON" or "off",
        S.pause_event_on ~= 0 and "on" or "off", S.pause_event_max, S.pause_grace_s)
    if sig ~= last_set then last_set = sig; log("settings: " .. sig) end
    -- A
    local w = want_event()
    if not w then E.capped = false end
    if E.on then
        if not w then event_down("scare over")
        elseif now - E.t0 > S.pause_event_max then event_down(string.format("time limit %d s", S.pause_event_max)); E.capped = true end
    elseif w and not E.capped then event_up(w) end
    -- menu state (grace)
    local open = menu_open()
    if G.open and not open then G.closed_t = now end
    G.open = open
    -- B: the window stays open all through a big scare / hunt
    if S.pause_glitch_on ~= 0 and (H.hunt_busy() or H.big_running()) then G.until_t = math.max(G.until_t, now + S.pause_glitch_s) end
    local m, g = menu()
    local on = open and m and S.enabled ~= 0 and (S.pause_glitch_test ~= 0 or (S.pause_glitch_on ~= 0 and now < G.until_t))
    if on and event_active(g) then on = false end   -- the game's own ticker does it (A, or a vanilla event)
    if on then
        if not G.active then log(string.format("pause menu opened in the glitch window (%.0f s left): title glitches", math.max(0, G.until_t - now))) end
        G.active = true
        glitch_frame(m)
    elseif G.active then
        G.active = false
        if open then glitch_reset(m, "glitch window over") end   -- closed: enterPause heals it on the next open
    end
end

function M.on_scare(name, cost)
    if S.pause_glitch_on == 0 or (tonumber(cost) or 0) < S.pause_glitch_cost then return end
    G.until_t = math.max(G.until_t, os.clock() + S.pause_glitch_s + 30)
end
function M.menu_open() return G.open end
function M.grace() return G.open or os.clock() - G.closed_t < S.pause_grace_s end

-- PANIC / mod off: flag down now, title back. Level change (forget): the old gamemode is gone, just forget.
function M.stop(why, forget)
    event_down(why or "stop", forget)
    E.capped, E.test_until = false, 0
    G.until_t = 0
    if G.active then G.active = false; if not forget then glitch_reset(menu(), why or "stop") end end
end

function M.status(f)
    f:write(string.format("pause_event=%s\n", E.on and (E.why or "on") or "off"))
end

local function run_test(args, test)
    if not test then return false, "test button only" end
    if args[1] == "event" then
        E.test_until = os.clock() + 30; E.capped = false
        return true, "the game's event flag goes up for 30 s: press Esc now (title glitches, the game keeps running)"
    end
    G.until_t = os.clock() + 300
    return true, "glitch window open for 5 min: press Esc to see the glitched 'Paused'"
end

function M.init(helpers, defs, effects)
    H = helpers
    S = H.S
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    effects.pause_test = { cost = 0, cd = 0, run = function(args, test) return run_test(args or {}, test) end }
    HAUNT_PAUSE_GRACE = function() return M.grace() end
    HAUNT_PAUSE_MENU = function() return G.open end
    LoopInGameThreadWithDelay(33, H.safe("paused", function()
        local ok, e = pcall(tick)
        if not ok then log("ERROR " .. tostring(e)); pcall(event_down, "error") end
    end))
    log(string.format("loaded (paused.lua): glitch %s (%d s after %d+ point spooks), hunts' event flag %s (max %d s), grace %.1f s",
        S.pause_glitch_on ~= 0 and "on" or "off", S.pause_glitch_s, S.pause_glitch_cost, S.pause_event_on ~= 0 and "on" or "off", S.pause_event_max, S.pause_grace_s))
end

return M
