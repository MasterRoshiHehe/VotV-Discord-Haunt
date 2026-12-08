-- Haunt: radar dots (1.9.73, docs/RADAR-SPOOKS.md step a). Loaded by main.lua after paused.lua; global HAUNT_RADAR.
--
-- Game facts (decompiled, build CL-18319896):
--  * The base radar is part of the control room screens (test/analogDScreenTest_C, widget umg_radar = ui_radar_C).
--    calculate_radar walks mainGamemode.radarObjects (Array of Actor) every frame; a dot (ui_radarPoint_C) is made for
--    an object when the sweep line passes it (one turn = 5 s, 2 s with speed upgrades), then fades out. Centred on
--    world (0,0), 700 m radius on 500 px. Not while gamemode.isSleep.
--  * radarObjects is filled by objects/components/comp_radarPoint_C: ReceiveBeginPlay -> gamemode.addRadar(owner) and
--    binds owner.OnDestroyed -> removeRadar(owner). Fields: active (default true; false = skipped by the radar),
--    important (default false; true = bigger dot AND the sweep runs the base alarm trigger: never set here, user
--    2026-12-08), color (default red; only shown with the colours module).
--  * The game already gives eyer_C and kerfurOmega_C their own comp_radarPoint; the shadow figure, Kel, ghost and
--    hallucination corpse (npc_insanity_*) have none, nor do Sikke and the scare 42 figure (Haunt's own actors).
-- What this file does: adds a comp_radarPoint_C to the spook's own actor (AddComponentByClass, same call Sikke's body
-- uses for its mesh), so the game draws it and removes the dot itself when the actor is destroyed. Never touches
-- radarObjects directly. A watchdog switches a dot off (active = false) after radar_max_min; PANIC / mod off / level
-- change switch every dot off. One loop made at load (LoopInGameThreadWithDelay 500 ms), never re-armed inside itself.

local M = {}
local H, S = nil, nil

M.DEFS = {
    { key = "radar_on",      label = "Radar: spooks show as dots on the base radar", kind = "tog", def = 1 },
    { key = "radar_max_min", label = "Radar: a spook's dot goes off after at most (min)", kind = "num", def = 10, min = 1, max = 30, step = 1 },
}
M.TESTS = {
    { id = "radar_dot", label = "radar: a dot circles you 25 m out for 60 s (look at the base radar)", fx = "radar_test" },
}

local COMP = "/Game/objects/components/comp_radarPoint.comp_radarPoint_C"
local SPOT = "/Game/objects/radarSpot.radarSpot_C"
-- the game's figures Haunt spawns (main.lua spawn_facing): these get a dot; eyer_C / kerfur already have their own
local FIG = {
    ["/Game/objects/npc/npc_insanity_genericFigure.npc_insanity_genericFigure_C"] = "shadow figure",
    ["/Game/objects/npc/npc_insanity_genericKel.npc_insanity_genericKel_C"] = "Kel figure",
    ["/Game/objects/npc/npc_insanity_ghost.npc_insanity_ghost_C"] = "ghost",
    ["/Game/objects/npc/npc_insanity_corpse.npc_insanity_corpse_C"] = "corpse",
}
local DOTS = {}            -- { a = actor, c = comp, tag = string, t0 = os.clock() }
local T = nil              -- the test dot: { a = radarSpot, t0, gen }
local last_log = {}        -- tag -> os.clock() of the last "dot on" line (rate limit 20 s per tag)
local function log(s) H.log("radar: " .. s) end
local function valid(o) return H.valid(o) end

local function cam() local ok, c = pcall(H.camera); if ok then return c end end
local function m_from_player(a)
    local c = cam(); if not c then return -1 end
    local ok, l = pcall(function() return a:K2_GetActorLocation() end)
    if not ok or not l then return -1 end
    local dx, dy = l.X - c.X, l.Y - c.Y
    return math.sqrt(dx * dx + dy * dy) / 100
end

-- Give actor a its own radar dot. tag = what it is (log). Returns comp or nil, why.
function M.attach(a, tag)
    if not S or S.radar_on == 0 then return nil, "radar dots off (radar_on=0)" end
    if not valid(a) then return nil, "no actor" end
    local cls = H.asset(COMP)
    if not cls then log("comp_radarPoint_C not found: no dot for " .. tostring(tag)); return nil, "class missing" end
    local c
    local ok, e = pcall(function()
        c = a:AddComponentByClass(cls, false, { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }, false)
    end)
    if not ok or not valid(c) then log("could not add a dot to " .. tostring(tag) .. ": " .. tostring(e)); return nil, "AddComponentByClass failed" end
    pcall(function() c.important = false; c.active = true end)
    DOTS[#DOTS + 1] = { a = a, c = c, tag = tag or "?", t0 = os.clock() }
    local now = os.clock()
    if not last_log[tag] or now - last_log[tag] > 20 then
        last_log[tag] = now
        log(string.format("dot on %s, %.0f m from the player (the game's radar shows it when its sweep passes; gone with it)", tostring(tag), m_from_player(a)))
    end
    return c
end

-- main.lua spawn_facing: a dot only for the game's figure classes
function M.attach_class(a, path)
    local tag = FIG[path]
    if tag then return M.attach(a, tag) end
end

local function dot_off(d, why)
    if valid(d.c) then pcall(function() d.c.active = false end) end
    if why then log(string.format("dot on %s off (%s)", d.tag, why)) end
end

-- PANIC / mod off / level change: every dot off, the test dot gone
function M.stop(why)
    local n = 0
    for _, d in ipairs(DOTS) do if valid(d.a) and valid(d.c) then dot_off(d); n = n + 1 end end
    DOTS = {}
    if T then
        if valid(T.a) then pcall(function() T.a:K2_DestroyActor() end) end
        T = nil
        log("test dot removed (" .. tostring(why) .. ")")
    end
    if n > 0 then log(string.format("%d dot(s) switched off (%s)", n, tostring(why))) end
end

local function tick()
    -- forget destroyed actors (the game removed their dots); switch off dots older than radar_max_min
    local keep, now = {}, os.clock()
    for _, d in ipairs(DOTS) do
        if valid(d.a) and valid(d.c) then
            if now - d.t0 > S.radar_max_min * 60 then dot_off(d, string.format("on for %d min, radar_max_min", math.floor(S.radar_max_min)))
            elseif S.radar_on == 0 then dot_off(d, "radar_on switched off")
            else keep[#keep + 1] = d end
        end
    end
    DOTS = keep
    -- test dot: circles the player 25 m out, one turn per 20 s, 60 s
    if T then
        local t = now - T.t0
        local c = cam()
        if t > 60 or not valid(T.a) then
            if valid(T.a) then pcall(function() T.a:K2_DestroyActor() end) end
            T = nil
            log("test dot done after 60 s")
        elseif c then
            local ang = t / 20 * 2 * math.pi
            local p = { X = c.X + math.cos(ang) * 2500, Y = c.Y + math.sin(ang) * 2500, Z = c.Z }
            pcall(function() T.a:K2_SetActorLocation(p, false, {}, false) end)
        end
    end
end

local function run_test()
    if T then return false, "test dot already running" end
    local c = cam()
    if not c then return false, "no camera" end
    local cls = H.asset(SPOT)
    if not cls then return false, "radarSpot_C not found" end
    local tr = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = c.X + 2500, Y = c.Y, Z = c.Z }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a
    pcall(function()
        a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), cls, tr, 1, nil)
        if valid(a) then H.gps():FinishSpawningActor(a, tr) end
    end)
    if not valid(a) then return false, "spawn failed" end
    T = { a = a, t0 = os.clock() }
    return true, "the game's radarSpot_C circles you 25 m out for 60 s (radar_on does not matter for this test)"
end

function M.init(helpers, defs, effects)
    H = helpers
    S = H.S
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    effects.radar_test = { cost = 0, cd = 0, run = function() return run_test() end, stop = function(why) M.stop(why) end }
    HAUNT_RADAR = M
    LoopInGameThreadWithDelay(500, H.safe("radar", function()
        local ok, e = pcall(tick)
        if not ok then log("ERROR " .. tostring(e)) end
    end))
    log(string.format("loaded (radar.lua): dots on spooks %s, max %d min, never important (no base alarm)",
        S.radar_on ~= 0 and "on" or "off", S.radar_max_min))
end

return M
