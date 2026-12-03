-- Haunt stakes (1.9.26, docs/STAKES.md Revision 2 idea 1 "consequence roll"). Loaded by main.lua after reactive.lua.
-- After a scare that supports it, a stakes_pct % chance (stakes_big_pct % for big scares, cost 6+; plus up to
-- stakes_heat_pct % more with the heat meter, when it exists) that ONE reversible cost comes with it, a few seconds later:
--   flash = the flashlight dies for stakes_flash_min..max s (player.light_R hidden; the game's flashlight key does
--           nothing until then; the game's own "Flashlight Update" puts it back = SetVisibility(player.flashlight))
--   drop  = the item held in the hand is dropped (mainPlayer.dropGrabObject(), the game's own drop; only the game's grab,
--           i.e. player.grabbing_actor; nothing to undo)
--   dark  = the lit room the player is in stays dark for stakes_dark_min..max s (its lamps setActive(false) every
--           0.3 s, the way main.lua's flicker does; switching it on does nothing until then; restore = the group's own
--           updLig(), so the room ends as its switch and power say)
--   took  = 1.9.28 "it took something" (STAKES idea 2): the item in the hand, else the last item the player held (still
--           loose, not on screen, within 20 m) is MOVED, never destroyed: teleported to the floor of a dark room
--           (trigger_lightRoot_C switched off or without power, 6-30 m away, out of sight), else 8-15 m behind the
--           player out of sight. Found = the player comes within 2.5 m of it or picks it up. Else after stakes_took_min it
--           goes back where it was taken from while nobody looks. A clue email ("look where it is dark") after
--           stakes_clue_min. The move is written to haunt_taken.txt; after a save load / restart the item (same class,
--           within 1.5 m of the hidden spot) is put back where it was taken. The equipped flashlight is inventory data
--           (mainPlayer.inventoryComponent_player.slotArray_B), not an object in the world, so it is never taken.
-- House remembers (1.9.29, STAKES idea 4; user: VERY low chance, VERY low impact): while the heat meter is at least
--   "uneasy" (heat_uneasy), once a minute a house_pct % chance of ONE quiet change, never during a scare cost:
--   dim  = the lit room nearest the player glows at house_dim % for house_min..max s (ceilingLamp.PointLight
--          SetIntensity only; the lamp's saved strength is untouched; restore = the lamp's own upd()), or
--   door = one closed plain door 4-20 m away, out of sight, is found open (door_C.doorOpen(false), as Haunt's door
--          scare); it is closed again when time is up, if nobody is near or looking and it is still open.
--   Sleeping, PANIC, mod/stakes/house off end it at once. A save made while a door stands open keeps it open.
-- Nothing here is saved by the game (light_R visibility and lamp setActive are visual only; door_C.jammed IS saved, so
-- door jams are not a cost). PANIC, mod off and stakes off restore at once (M.stop); a level change / save load just
-- forgets (the new level's player and lamps start clean). Timers: only Haunt's own list (H.after), one tick chain.
-- Off by default (opt-in): stakes_on. stakes_always = every supported scare (test buttons too) rolls, for testing. Friends see the cost in the scare's reply ("Stakes: ..."), the player never.

local M = {}

M.DEFS = {
    { key = "stakes_on",        label = "Consequence roll (stakes)",       kind = "tog", def = 0 },
    { key = "stakes_pct",       label = "Stakes: chance small scares (%)", kind = "num", def = 15, min = 0, max = 50, step = 5 },
    { key = "stakes_big_pct",   label = "Stakes: chance big scares (%)",   kind = "num", def = 25, min = 0, max = 50, step = 5 },
    { key = "stakes_heat_pct",  label = "Stakes: extra at full heat (%)",  kind = "num", def = 10, min = 0, max = 30, step = 5 },
    { key = "stakes_flash",     label = "Stakes: flashlight dies",         kind = "tog", def = 1 },
    { key = "stakes_drop",      label = "Stakes: held item dropped",       kind = "tog", def = 1 },
    { key = "stakes_dark",      label = "Stakes: room stays dark",         kind = "tog", def = 1 },
    { key = "stakes_flash_min", label = "Stakes: flashlight dead from (s)", kind = "num", def = 60, min = 10, max = 300, step = 10 },
    { key = "stakes_flash_max", label = "Stakes: flashlight dead to (s)",  kind = "num", def = 120, min = 10, max = 300, step = 10 },
    { key = "stakes_dark_min",  label = "Stakes: room dark from (s)",      kind = "num", def = 60, min = 10, max = 300, step = 10 },
    { key = "stakes_dark_max",  label = "Stakes: room dark to (s)",        kind = "num", def = 120, min = 10, max = 300, step = 10 },
    { key = "stakes_took",      label = "Stakes: it took something",       kind = "tog", def = 1 },
    { key = "stakes_took_min",  label = "Stakes: taken item back after (min)", kind = "num", def = 10, min = 2, max = 30, step = 1 },
    { key = "stakes_clue",      label = "Stakes: clue email when taken",   kind = "tog", def = 1 },
    { key = "stakes_clue_min",  label = "Stakes: clue email after (min)",  kind = "num", def = 3, min = 1, max = 20, step = 1 },
    { key = "house_on",         label = "House remembers",                 kind = "tog", def = 1 },
    { key = "house_pct",        label = "House: chance per minute (%)",    kind = "num", def = 2, min = 0, max = 10, step = 1 },
    { key = "house_dim",        label = "House: dim lights to (%)",        kind = "num", def = 80, min = 50, max = 95, step = 5 },
    { key = "house_min",        label = "House: lasts from (s)",           kind = "num", def = 180, min = 30, max = 600, step = 30 },
    { key = "house_max",        label = "House: lasts to (s)",             kind = "num", def = 360, min = 30, max = 900, step = 30 },
    { key = "stakes_gap_s",     label = "Stakes: no new roll for (s)",     kind = "num", def = 30, min = 0, max = 600, step = 10 },
    { key = "stakes_always",    label = "Stakes: always roll (testing)",   kind = "tog", def = 0 },
}

-- Which scares can carry which cost (the rest never roll). Lights scares: the light fails. Startles: the hand flinches
-- (drop) or the light fails. Hunts and the other big ones: any of the three. Not here: scares that already take the
-- lights or power (power, lights out, eyes, storm, lockdown, light on), outdoor/ATV, trip (already drops you), email,
-- Discord sounds/voice, items/moved/rearranged, interference, ritual, quiet, the long night and the lurker finale.
local LIGHT, STARTLE, BIG = { "flash", "dark" }, { "drop", "flash", "took" }, { "drop", "flash", "dark", "took" }
M.SUPPORT = {
    flicker = LIGHT, flashlight_flicker = LIGHT, switch = LIGHT,
    sound = STARTLE, breath = STARTLE, knock = STARTLE, bang = STARTLE, sting = STARTLE, throw = STARTLE, tip = STARTLE,
    door = STARTLE, cupboard = STARTLE, cupboards = STARTLE, doorside = STARTLE, stalker = STARTLE, mimic_steps = STARTLE,
    figure = STARTLE, ghost = STARTLE, jerky = STARTLE, shadow_corner = STARTLE, vent_doll = STARTLE,
    hunt = BIG, chase = BIG, false_hunt = BIG, fog_hunt = BIG, dont_look = BIG, ceiling = BIG, presence = BIG,
    mannequin = BIG, fake_out = BIG, lurker = BIG,
}
local NAME = { flash = "flashlight dies", drop = "held item dropped", dark = "room stays dark", took = "it took something" }
local FLASH_SND = "/Game/audio/effects/flashlight.flashlight"   -- the game's flashlight click (mainPlayer "Flashlight Update")

local H, S = nil, nil
local function log(s) H.log("stakes: " .. s) end
local function rnd(a, b) return a + math.random() * (b - a) end
local function span(lo, hi) return rnd(math.min(lo, hi), math.max(lo, hi)) end

-- Running costs: A.flash = { till, token }, A.dark = { till, token, group }. gen bumps on stop: old ticks end.
local A = { gen = 0 }
local house_tick, house_end   -- defined in "the house remembers" (used by M.tick / M.stop above it)
M.last = nil   -- "flashlight dies 84 s (after hunt)" for the status file
M.heat = nil   -- heat meter hook: H.heat from main.lua (heat.lua's value while heat_on), or set M.heat = function() return 0..100 end

local function heat()
    local fn = (H and H.heat) or M.heat
    if type(fn) ~= "function" then return nil end
    local ok, h = pcall(fn)
    return ok and tonumber(h) or nil
end

local function chance_for(cost)
    local p = (cost or 0) >= 6 and S.stakes_big_pct or S.stakes_pct
    local h = heat()
    if h then p = p + S.stakes_heat_pct * math.max(0, math.min(100, h)) / 100 end
    return p, h
end

-------------------------------------------------------------------------------- the three costs
local function flash_end(why)
    if not A.flash then return end
    A.flash = nil
    local p = H.player()
    if p and H.valid(p.light_R) then pcall(function() p.light_R:SetVisibility(p.flashlight, false) end) end
    log("flashlight works again (" .. why .. "): " .. ((p and p.flashlight) and "on" or "off"))
end

local function flash_start(T)
    local p = H.player()
    if not p or not H.valid(p.light_R) then return false, "no flashlight light on the player" end
    if H.flash_busy() then return false, "the flashlight flicker scare is running" end
    local was = p.flashlight and p.light_R:IsVisible()
    pcall(function() p.light_R:SetVisibility(false, false) end)
    if was then pcall(H.play_2d, FLASH_SND, 0.6) end
    local tok = {}
    A.flash = { till = os.clock() + T, tok = tok }
    local gen = A.gen
    local function tick()
        if A.gen ~= gen or not A.flash or A.flash.tok ~= tok then return end
        if S.stakes_on == 0 or S.enabled == 0 then flash_end("stakes or the mod turned off"); return end
        if os.clock() >= A.flash.till then flash_end("timer"); return end
        local pl = H.player()
        if pl and H.valid(pl.light_R) and pl.light_R:IsVisible() then pcall(function() pl.light_R:SetVisibility(false, false) end) end
        H.after(0.25, tick)
    end
    H.after(0.25, tick)
    return true, string.format("flashlight dead for %.0f s (it was %s)", T, was and "on" or "off")
end

local function dark_end(why)
    if not A.dark then return end
    local g = A.dark.group
    A.dark = nil
    if H.valid(g) then pcall(function() g:updLig() end) end
    log("room lights work again (" .. why .. ")")
end

local function lamps_off(g)
    for i = 1, g.lights:GetArrayNum() do local l = g.lights[i]; if H.valid(l) then l:setActive(false) end end
    for i = 1, g.ambs:GetArrayNum() do local a = g.ambs[i]; if H.valid(a) then a:setActive(false) end end
end

local function dark_start(T)
    if H.lights_busy() then return false, "a lights or power scare is running" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local best, bd = nil, 1200   -- the lit group nearest the player, within 12 m
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) and lr.isActive and lr.hasPower then
            local d = H.dist(H.loc(lr), cam)
            if d < bd then best, bd = lr, d end
        end
    end
    if not best then return false, "no lit room within 12 m" end
    local ok, e = pcall(lamps_off, best)
    if not ok then return false, "lamps: " .. tostring(e) end
    pcall(H.play_at, H.SPARK, H.loc(best), 0.6)
    local tok = {}
    A.dark = { till = os.clock() + T, tok = tok, group = best }
    local gen = A.gen
    local function tick()
        if A.gen ~= gen or not A.dark or A.dark.tok ~= tok then return end
        if S.stakes_on == 0 or S.enabled == 0 then dark_end("stakes or the mod turned off"); return end
        if os.clock() >= A.dark.till then dark_end("timer"); return end
        if not H.valid(best) then A.dark = nil; return end
        if not H.lights_busy() then pcall(lamps_off, best) end   -- a flicker/power scare owns the lamps meanwhile
        H.after(0.3, tick)
    end
    H.after(0.3, tick)
    return true, string.format("room %.0f m away dark for %.0f s", bd / 100, T)
end

local function drop_now()
    local p = H.player()
    if not p then return false, "no player" end
    local a = nil
    pcall(function() a = p.grabbing_actor end)
    if not H.valid(a) then return false, "nothing held in the hand" end
    local n = a:GetFName():ToString()
    local ok, e = pcall(function() p:dropGrabObject() end)
    if not ok then return false, "drop: " .. tostring(e) end
    return true, "dropped " .. n
end

-------------------------------------------------------------------------------- it took something
-- A.took = { a = actor, cls, from = {loc, rot}, to = loc, t0, back_at, clue_at, gen }. A.seen = last held prop.
-- A.pending = record from the file whose actor must be found after a load ({ cls, from, to }).
local function cls(a) local ok, n = pcall(function() return a:GetClass():GetFName():ToString() end); return ok and n or "?" end
local function loose(a)
    local ok, good = pcall(function()
        local m = a.StaticMesh
        return H.valid(m) and m:IsSimulatingPhysics(FName("None")) and not H.valid(a:GetAttachParentActor())
    end)
    return ok and good
end
local function held()
    local p = H.player()
    if not p then return nil end
    local ok, a = pcall(function() return p.grabbing_actor end)
    if ok and H.valid(a) then return a end
end
local function view_off(cam, yaw, l) return math.abs(((math.deg(math.atan(l.Y - cam.Y, l.X - cam.X)) - yaw + 540) % 360) - 180) end
local function on_screen(l)
    local cam, yaw = H.camera()
    if not cam then return false end
    if H.dist(cam, l) > 3000 then return false end
    if view_off(cam, yaw or 0, l) > 70 then return false end
    return not H.trace(cam, l)   -- clear line = seen
end
local function vec(l) return { X = l.X, Y = l.Y, Z = l.Z } end
local function rotof(a) local r = a:K2_GetActorRotation(); return { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll } end
local function put(a, l, r)
    a:K2_SetActorLocationAndRotation(l, r, false, {}, true)
    pcall(function() a.StaticMesh:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None")) end)
    pcall(function() a.StaticMesh:SetPhysicsAngularVelocityInDegrees({ X = 0, Y = 0, Z = 0 }, false, FName("None")) end)
end

local TAKEN_F = nil
local function save_record(t)
    local f = io.open(TAKEN_F, "w")
    if not f then return end
    if t then f:write(string.format("%s %.1f %.1f %.1f %.1f %.1f %.1f %.1f %.1f %.1f %d\n", t.cls, t.from.l.X, t.from.l.Y, t.from.l.Z,
        t.from.r.Pitch, t.from.r.Yaw, t.from.r.Roll, t.to.X, t.to.Y, t.to.Z, os.time())) end
    f:close()
end
local function load_record()
    local f = io.open(TAKEN_F, "r")
    if not f then return nil end
    local l = f:read("*l"); f:close()
    if not l then return nil end
    local c, a, b, z, p, y, r, tx, ty, tz = l:match("^(%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+)")
    if not tz then return nil end
    return { cls = c, from = { l = { X = tonumber(a), Y = tonumber(b), Z = tonumber(z) }, r = { Pitch = tonumber(p), Yaw = tonumber(y), Roll = tonumber(r) } },
        to = { X = tonumber(tx), Y = tonumber(ty), Z = tonumber(tz) } }
end

-- The item: the one in the hand, else the last one held if still loose, off screen, within 20 m.
local function candidate()
    local a = held()
    if a and cls(a):find("^prop") and pcall(function() return a.StaticMesh end) and H.valid(a.StaticMesh) then return a, true end
    a = A.seen
    if not H.valid(a) or not loose(a) then return nil end
    local cam = H.camera()
    local ok, l = pcall(H.loc, a)
    if not cam or not ok or H.dist(cam, l) > 2000 or on_screen(l) then return nil end
    return a, false
end

-- A dark room's floor 6-30 m away, out of sight; else 8-15 m behind the player, out of sight.
local function hide_spot()
    local cam = H.camera()
    if not cam then return nil end
    local best = {}
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) and not (lr.isActive and lr.hasPower) then
            local ok, l = pcall(H.loc, lr)
            if ok then
                local d = H.dist(cam, l)
                if d > 600 and d < 3000 then best[#best + 1] = l end
            end
        end
    end
    for i = #best, 2, -1 do local j = math.random(i); best[i], best[j] = best[j], best[i] end
    for _, l in ipairs(best) do
        local blk, fl = H.trace({ X = l.X, Y = l.Y, Z = l.Z + 50 }, { X = l.X, Y = l.Y, Z = l.Z - 800 })
        if blk and fl then
            local at = { X = fl.X + rnd(-60, 60), Y = fl.Y + rnd(-60, 60), Z = fl.Z + 25 }
            if not on_screen(at) then return at, "a dark room" end
        end
    end
    local _, yaw = H.camera()
    local fz = H.feet_z()
    for _ = 1, 12 do   -- like main.lua's find_spot: behind, wall in between, floor under it
        local r = rnd(8, 15) * 100
        local a = math.rad((yaw or 0) + rnd(120, 240))
        local at = { X = cam.X + math.cos(a) * r, Y = cam.Y + math.sin(a) * r, Z = fz }
        if H.trace(cam, { X = at.X, Y = at.Y, Z = fz + 130 }) then
            local down, hl = H.trace({ X = at.X, Y = at.Y, Z = fz + 150 }, { X = at.X, Y = at.Y, Z = fz - 300 })
            if down and hl then at.Z = hl.Z + 25; if not on_screen(at) then return at, string.format("%.0f m behind", r / 100) end end
        end
    end
    return nil
end

local function took_end(why, back)
    local t = A.took
    if not t then return end
    A.took = nil
    if back and H.valid(t.a) then
        pcall(put, t.a, t.from.l, t.from.r)
        log(string.format("%s put back where it was taken (%s)", t.cls, why))
    else
        log(string.format("%s: taken item is the player's again (%s)", t.cls, why))
    end
    save_record(nil)
end

local function took_now()
    local a, in_hand = candidate()
    if not a then return false, "no item to take (nothing held, and the last held item is gone, seen or far)" end
    local to, where = hide_spot()
    if not to then return false, "no hidden spot out of sight" end
    local ok0, from = pcall(function() return { l = vec(H.loc(a)), r = rotof(a) } end)
    if not ok0 then return false, "item lost" end
    if in_hand then
        local p = H.player()
        local ok, e = pcall(function() p:dropGrabObject() end)
        if not ok then return false, "drop: " .. tostring(e) end
    end
    local ok, e = pcall(put, a, to, from.r)
    if not ok then return false, "move: " .. tostring(e) end
    local now = os.clock()
    A.took = { a = a, cls = cls(a), from = from, to = to, back_at = now + S.stakes_took_min * 60,
        clue_at = S.stakes_clue ~= 0 and (now + S.stakes_clue_min * 60) or nil, give_up = now + S.stakes_took_min * 60 + 180 }
    save_record(A.took)
    if in_hand then pcall(H.play_2d, H.WHISPER, 0.5) end
    return true, string.format("took %s %s (%s, %.0f m away), back in %d min unless found", A.took.cls, in_hand and "out of the hand" or "while not looked at",
        where, H.dist(from.l, to) / 100, S.stakes_took_min)
end

-- Every 0.5 s (main loop): remember the held item, watch the taken one, put a pending one back after a load.
function M.tick()
    if not H then return end
    local okh, eh = pcall(house_tick)
    if not okh and not A.house_err then A.house_err = true; log("house ERROR: " .. tostring(eh)) end
    local a = held()
    if a then pcall(function() if cls(a):find("^prop") then A.seen = a end end) end
    if A.pending then
        local p = A.pending
        if os.clock() > p.until_t then log("taken " .. p.cls .. " not found near its hidden spot after the load: left where it is"); A.pending = nil; save_record(nil); return end
        if not H.player() or os.clock() < (p.next_scan or 0) then return end
        p.next_scan = os.clock() + 5   -- a prop_C scan costs ~10 ms: every 5 s at most
        for _, pr in ipairs(FindAllOf("prop_C") or {}) do
            if H.valid(pr) then
                local ok, hit = pcall(function() return cls(pr) == p.cls and H.dist(H.loc(pr), p.to) < 150 end)
                if ok and hit then
                    pcall(put, pr, p.from.l, p.from.r)
                    log("after the load: taken " .. p.cls .. " put back where it was taken")
                    A.pending = nil; save_record(nil); return
                end
            end
        end
        return
    end
    local t = A.took
    if not t then return end
    if not H.valid(t.a) then log("taken item no longer exists (put in the inventory or used)"); A.took = nil; save_record(nil); return end
    if S.enabled == 0 or S.stakes_on == 0 or S.stakes_took == 0 then took_end("the mod, stakes or this cost turned off", true); return end
    local cam = H.camera()
    local ok, l = pcall(H.loc, t.a)
    if not cam or not ok then return end
    if held() == t.a or H.dist(cam, l) < 250 then took_end("found", false); return end
    local now = os.clock()
    if t.clue_at and now >= t.clue_at then
        t.clue_at = nil
        if not H.blocked() then pcall(H.email, "lost something?", "look where it is dark.") ; log("clue email sent") end
    end
    if now >= t.back_at then
        if now >= t.give_up or (not on_screen(l) and not on_screen(t.from.l) and H.dist(cam, t.from.l) > 150) then
            took_end("time is up", true)
        end
    end
end

-------------------------------------------------------------------------------- the house remembers
-- A.house = { kind = "dim"|"door", till, lamps = { {lamp} } | door = door_C }. A.house_at = next roll time.
house_end = function(why, forget)
    local h = A.house
    if not h then return end
    A.house = nil
    if forget then return end
    if h.kind == "dim" then
        for _, l in ipairs(h.lamps) do if H.valid(l) then pcall(function() l:upd() end) end end
        log("house: lights back to full (" .. why .. ")")
    elseif h.kind == "door" then
        local d = h.door
        if H.valid(d) and d.isOpened and not d.isMoving then pcall(function() d:doorClose(false) end); log("house: the open door closed again (" .. why .. ")")
        else log("house: door left as it is (" .. why .. ")") end
    end
end

local function house_dim(T)
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local best, bd = nil, 1500
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) and lr.isActive and lr.hasPower then
            local ok, d = pcall(function() return H.dist(H.loc(lr), cam) end)
            if ok and d < bd then best, bd = lr, d end
        end
    end
    if not best then return false, "no lit room within 15 m" end
    local lamps, k = {}, S.house_dim / 100
    for i = 1, best.lights:GetArrayNum() do
        local l = best.lights[i]
        if H.valid(l) then
            local ok = pcall(function() l.PointLight:SetIntensity(l.strength * l.strengthMult * k) end)
            if ok then lamps[#lamps + 1] = l end
        end
    end
    if #lamps == 0 then return false, "the room has no ceiling lamps" end
    A.house = { kind = "dim", till = os.clock() + T, lamps = lamps }
    return true, string.format("lights of the room %.0f m away at %d %% for %.0f s (%d lamps)", bd / 100, S.house_dim, T, #lamps)
end

local function house_door(T)
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local list = {}
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        local ok, good = pcall(function()
            if not (H.valid(d) and d.active and not d.isOpened and not d.isMoving and not d.jammed and not d.superClosed
                and not H.valid(d.trigger_opened) and not H.valid(d.trigger_closed) and d.passlocks:GetArrayNum() == 0) then return false end
            local l = H.loc(d)
            local dd = H.dist(l, cam)
            return dd >= 400 and dd <= 2000 and not on_screen(l)
        end)
        if ok and good then list[#list + 1] = d end
    end
    if #list == 0 then return false, "no closed plain door 4-20 m away out of sight" end
    local d = list[math.random(#list)]
    local ok, e = pcall(function() d:doorOpen(false) end)
    if not ok then return false, "door: " .. tostring(e) end
    A.house = { kind = "door", till = os.clock() + T, door = d }
    return true, string.format("a door %.0f m away out of sight is open for %.0f s", H.dist(H.loc(d), cam) / 100, T)
end

house_tick = function()
    local h = A.house
    local why = H.blocked()
    if h then
        if S.enabled == 0 or S.stakes_on == 0 or S.house_on == 0 then house_end("turned off"); return end
        if why == "player is asleep" then house_end("the player slept"); return end
        if os.clock() < h.till then return end
        if h.kind == "door" and H.valid(h.door) then   -- close only unseen, with nobody near
            local cam = H.camera()
            local ok, l = pcall(H.loc, h.door)
            if cam and ok and (on_screen(l) or H.dist(cam, l) < 300) and os.clock() < h.till + 300 then return end
        end
        house_end("time is up")
        return
    end
    if S.enabled == 0 or S.stakes_on == 0 or S.house_on == 0 or why then return end
    local now = os.clock()
    if now < (A.house_at or 0) then return end
    A.house_at = now + 60
    local ht = heat()
    local always = S.stakes_always ~= 0   -- testing: every minute, any heat
    if not always and (not ht or ht < (S.heat_uneasy or 30)) then return end
    if A.flash or A.dark or A.took then return end
    if not always and math.random() * 100 >= S.house_pct then return end
    local T = span(S.house_min, S.house_max)
    local ok, m
    if math.random() < 0.5 then ok, m = house_dim(T) else ok, m = house_door(T) end
    log(string.format("house remembers (heat %s%s): %s", tostring(ht), always and ", always roll" or "", ok and m or ("nothing, " .. m)))
end
-------------------------------------------------------------------------------- roll
-- Costs that fit right now (switch on, and the world allows it). Checked at roll time so the friend is told only
-- something that can happen; checked again when it lands.
local function usable(kind)
    if S["stakes_" .. kind] == 0 or A[kind] then return false end
    local p = H.player()
    if not p then return false end
    if kind == "flash" then return H.valid(p.light_R) and not H.flash_busy() end
    if kind == "drop" then local ok, a = pcall(function() return p.grabbing_actor end); return ok and H.valid(a) end
    if kind == "dark" then return not H.lights_busy() end
    if kind == "took" then return not A.pending and candidate() ~= nil end
    return false
end

local function land(kind, name)
    if S.enabled == 0 or S.stakes_on == 0 then log(NAME[kind] .. " after " .. name .. " dropped: stakes or the mod turned off"); return end
    local why = H.blocked()
    if why then log(NAME[kind] .. " after " .. name .. " dropped: " .. why); return end
    local ok, m
    if kind == "flash" then ok, m = flash_start(span(S.stakes_flash_min, S.stakes_flash_max))
    elseif kind == "dark" then ok, m = dark_start(span(S.stakes_dark_min, S.stakes_dark_max))
    elseif kind == "took" then ok, m = took_now()
    else ok, m = drop_now() end
    if ok then M.last = { t = os.time(), text = NAME[kind] .. " (after " .. name .. "): " .. m } end
    log(string.format("%s after %s: %s", NAME[kind], name, ok and m or ("did not happen, " .. m)))
end

-- Called after a scare started. Returns text for the friend, or nil.
local function roll(name, cost)
    if S.stakes_on == 0 or S.enabled == 0 then return nil end
    local kinds = M.SUPPORT[name]
    if not kinds then return nil end
    local p, h = chance_for(cost)
    if S.stakes_always ~= 0 then p = 100
    elseif os.clock() < (A.next_at or 0) then return nil end   -- one roll per stakes_gap_s (heat's free second pieces too)
    local r = math.random() * 100
    if r >= p then return nil end
    local can = {}
    for _, k in ipairs(kinds) do if usable(k) then can[#can + 1] = k end end
    if #can == 0 then log(string.format("%s rolled %.0f < %.0f %% but no cost fits now", name, r, p)); return nil end
    local k = can[math.random(#can)]
    A.next_at = os.clock() + S.stakes_gap_s
    local delay = cost >= 6 and rnd(3, 8) or rnd(1.5, 4)
    log(string.format("%s rolled %.0f < %.0f %%%s: %s in %.1f s", name, r, p, h and string.format(" (heat %.0f)", h) or "", NAME[k], delay))
    H.after(delay, function() land(k, name) end)
    return "Stakes: " .. NAME[k] .. "."
end

-------------------------------------------------------------------------------- API for main.lua
-- PANIC / mod off (forget = false): put everything back now. Level change / save load (forget = true): the objects
-- are gone, just drop the state.
function M.stop(why, forget)
    A.gen = A.gen + 1
    if forget then
        A.flash, A.dark, A.seen = nil, nil, nil
        house_end(why, true)
        if A.took then   -- the level is gone: put it back from the record after the next load
            A.pending = { cls = A.took.cls, from = A.took.from, to = A.took.to, until_t = os.clock() + 600 }; A.took = nil
        end
        return
    end
    flash_end(why)
    dark_end(why)
    took_end(why, true)
    house_end(why)
end

-- Called every status write (main.lua write_status): friends' side.
function M.status(f)
    f:write(string.format("stakes=%d %d %d\n", S.stakes_on, S.stakes_pct, S.stakes_big_pct))
    if M.last and os.time() - M.last.t < 3600 then f:write("stakes_last=" .. M.last.t .. "|" .. (M.last.text:gsub("[\r\n|]", " ")) .. "\n") end
end

function M.init(helpers, defs, effects)
    H = helpers
    S = H.S
    TAKEN_F = H.base .. "haunt_taken.txt"
    local rec = load_record()   -- a game closed while an item was taken: put it back once the save is loaded
    if rec then rec.until_t = os.clock() + 1800; A.pending = rec; log("an item taken last session (" .. rec.cls .. ") goes back once a game is loaded") end
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    local n = 0
    for name in pairs(M.SUPPORT) do
        local orig = effects[name]
        if orig then
            local e = {}
            for k, v in pairs(orig) do e[k] = v end
            e.run = function(a, fx)
                local ok, msg = orig.run(a, fx)
                if ok and (not fx or S.stakes_always ~= 0) then   -- fx = test button: rolls only with "always roll" on
                    local r, t = pcall(roll, name, e.cost)
                    if not r then log("roll ERROR: " .. tostring(t))
                    elseif t then msg = tostring(msg) .. " " .. t end
                end
                return ok, msg
            end
            effects[name] = e
            n = n + 1
        end
    end
    log(string.format("loaded (stakes.lua): %d scares can roll a consequence", n))
end


-- 1.9.31 caught / safe (caught.lua): when the player is caught in a HUNT, Lockdown or The Chase, ONE cost now from kinds
-- (no chance roll; stakes_on not needed, the caught verdict has its own switch; the per-cost switches still count).
-- Same functions, durations and undo (M.stop) as the roll. Returns text for the log, or nil when none fits now.
function M.cost_now(name, kinds)
    local can = {}
    for _, k in ipairs(kinds) do if usable(k) then can[#can + 1] = k end end
    if #can == 0 then return nil end
    local k = can[math.random(#can)]
    local ok, m
    if k == "flash" then ok, m = flash_start(span(S.stakes_flash_min, S.stakes_flash_max))
    elseif k == "dark" then ok, m = dark_start(span(S.stakes_dark_min, S.stakes_dark_max))
    elseif k == "took" then ok, m = took_now()
    else ok, m = drop_now() end
    if ok then M.last = { t = os.time(), text = NAME[k] .. " (caught by " .. name .. "): " .. tostring(m) } end
    return ok and (NAME[k] .. ": " .. tostring(m)) or nil
end

return M
