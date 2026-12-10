-- Haunt: pain, real damage that never kills (1.9.75, docs/PAUSED-AND-DAMAGE.md part 2). Loaded by main.lua after paused.lua.
--
-- Game facts (decompiled, build CL-18319896, dumps\blueprints\main\mainPlayer.txt):
--  * mainPlayer."Add Player Damage"(damage, damageLocation, fullBody, blood, source, damageFromBloodLoss, callDamageEvent):
--    returns at once when gamemode.immortal, dreaming, dead or startInvinc. Otherwise
--    save_health = clamp(save_health - damage * (isStrong and 0.75 or 1), 0, save_maxHealth), red hit arrow from
--    damageLocation (Vec 0 = all sides), and kill() when the result is <= 0. blood = true starts the bloodLoss effect
--    (keeps hurting, drops items), so Haunt always passes blood = false.
--  * mainPlayer.punch() = ragdoll + "Add Player Damage" with blood = TRUE, so Haunt never calls punch(); knock-downs stay
--    the plain ragdollMode(true, false, false) and the damage is a separate call.
--  * The game heals 1 health every 6 s by itself.
-- Never kills: the hit is cut to (health - floor) right before the call, read from save_health in the same frame, and
-- the floor is at least 10. A hit that would leave less than the floor is cut or skipped, never "rounded up".
-- On by default since 1.9.82 (pain_on = 1, user 2026-12-10). When off, the would-be hit is only logged.

local M = {}
local H, S = nil, nil

M.DEFS = {
    { key = "pain_on",    label = "Pain: spooks really hurt (never kills)",   kind = "tog", def = 1 },
    { key = "pain_floor", label = "Pain: health never below",                 kind = "num", def = 40, min = 10, max = 90, step = 5 },
    { key = "pain_max",   label = "Pain: most damage per hit",                kind = "num", def = 20, min = 5, max = 50, step = 5 },
    { key = "pain_x",     label = "Pain: damage x",                           kind = "num", def = 1, min = 0.25, max = 3, step = 0.25 },
    { key = "pain_gap_s", label = "Pain: at most one hit every (s)",          kind = "num", def = 60, min = 0, max = 600, step = 15 },
    { key = "pain_load_s", label = "Pain: no hits after loading a save for (s)", kind = "num", def = 60, min = 0, max = 300, step = 15 },
}
M.TESTS = {
    { id = "pain_hit", label = "pain: one 15 damage hit now (setting on/off is obeyed)", fx = "pain_test", args = { 15 } },
    { id = "pain_big", label = "pain: one 200 damage hit (proves the floor)",            fx = "pain_test", args = { 200 } },
}
-- base damage per scare (before heat and the x setting), docs/PAUSED-AND-DAMAGE.md table
M.BASE = { hunt = 15, lockdown = 20, chase = 15, shut_in = 15, shut_in_small = 8, runner = 5, trip = 6, sikke = 12, test = 15 }

local P = { last_hit = -1e9, pl = nil, pl_t = 0, sig = nil }
local function log(s) H.log("pain: " .. s) end
local function valid(o) return H.valid(o) end
local function num(v) v = tonumber(v); return v end

-- the cut, pure (tested offline): returns damage to deal (0 = none) and why
function M.plan(hp, maxhp, want, floor, maxhit)
    hp, maxhp, want = num(hp), num(maxhp) or 100, num(want) or 0
    if not hp then return 0, "health unknown" end
    floor = math.max(10, num(floor) or 40)
    floor = math.min(floor, maxhp - 1)
    want = math.min(want, num(maxhit) or 20)
    if want < 1 then return 0, "nothing to deal" end
    local room = math.floor(hp - floor)
    if room < 1 then return 0, string.format("health %.0f is already at the floor %.0f", hp, floor) end
    local d = math.min(want, room)
    if hp - d < floor or hp - d <= 0 then return 0, "safety: would go below the floor" end
    return d, d < want and string.format("cut from %.0f to %.0f by the floor %.0f", want, d, floor) or nil
end

function M.floor() return math.max(10, tonumber(S.pain_floor) or 40) end   -- effective floor (offline test)
local function zero() return { X = 0, Y = 0, Z = 0 } end

local function refuse(p)
    local g = H.gamemode()
    if not valid(p) then return "no player" end
    if p.dead then return "player is dead" end
    if p.startInvinc then return "game's start invincibility" end
    if g and g.immortal then return "game is set to immortal" end
    if g and (g.dreaming or g.isSleep) then return "player is asleep or dreaming" end
    if HAUNT_PAUSE_GRACE and HAUNT_PAUSE_GRACE() then return "the pause menu is open" end
    if os.clock() - P.pl_t < S.pain_load_s then return string.format("only %.0f s since the save loaded", os.clock() - P.pl_t) end
    if os.clock() - P.last_hit < S.pain_gap_s then return string.format("last hit %.0f s ago (gap %d s)", os.clock() - P.last_hit, S.pain_gap_s) end
    return nil
end

-- scare: name for the log; base: number or M.BASE key; from: world location for the hit arrow (nil = all sides)
function M.hurt(scare, base, from, force)
    local b = type(base) == "number" and base or M.BASE[base or scare] or 10
    local heat = 0
    pcall(function() local h = H.heat(); if h then heat = h.value() or 0 end end)
    -- scares: base x heat (0.75 calm .. 1.25 at heat 100) x setting; a number (test buttons) is dealt as given
    local want = type(base) == "number" and b or math.floor(b * (0.75 + 0.5 * heat / 100) * S.pain_x + 0.5)
    if S.enabled == 0 then return false, "mod off" end
    if S.pain_on == 0 then
        log(string.format("%s would hurt %d (base %d, heat %d) but Pain is off (F7 > Debug > Heat and consequences > Pain)", scare, want, b, heat)); return false, "pain off"
    end
    local p = H.player()
    local why = refuse(p)
    if why and not (force and why:find("^last hit")) then log(string.format("%s: no hit (%s)", scare, why)); return false, why end
    local hp, maxhp = nil, 100
    pcall(function() hp = p.save_health; maxhp = p.save_maxHealth end)
    local d, note = M.plan(hp, maxhp, want, S.pain_floor, S.pain_max)
    if d < 1 then log(string.format("%s: no hit (%s)", scare, note)); return false, note end
    local ok, e = pcall(function() p["Add Player Damage"](p, d, from or zero(), zero(), false, p, false, true) end)
    if not ok then log(string.format("%s: Add Player Damage ERROR %s", scare, tostring(e))); return false, "error" end
    P.last_hit = os.clock()
    local after = nil
    pcall(function() after = p.save_health end)
    log(string.format("%s hurt the player: %d damage (base %d, heat %d, x%.2f, most %d%s), health %.0f -> %s of %.0f, floor %d",
        scare, d, b, heat, S.pain_x, S.pain_max, note and ("; " .. note) or "", hp, after and string.format("%.0f", after) or "?",
        maxhp, S.pain_floor))
    if after and after < S.pain_floor then log(string.format("WARNING: health %.1f below the floor %d after a Haunt hit", after, S.pain_floor)) end
    return true, string.format("%d damage, health %.0f -> %s", d, hp, after and string.format("%.0f", after) or "?")
end

local function tick()
    local p = H.player()
    if p ~= P.pl then
        local same = false
        pcall(function() same = p and P.pl and p:GetAddress() == P.pl:GetAddress() end)
        if not same then P.pl = p; P.pl_t = os.clock() end
    end
    local sig = table.concat({ S.pain_on, S.pain_floor, S.pain_max, S.pain_x, S.pain_gap_s, S.pain_load_s }, " ")
    if sig ~= P.sig then
        P.sig = sig
        log(string.format("settings: pain %s, health never below %d, most %d per hit, x%.2f, one hit per %d s, none for %d s after loading",
            S.pain_on ~= 0 and "ON" or "off", S.pain_floor, S.pain_max, S.pain_x, S.pain_gap_s, S.pain_load_s))
    end
end

function M.status(f)
    pcall(function() f:write(string.format("pain=%s floor=%d\n", S.pain_on ~= 0 and "on" or "off", S.pain_floor)) end)
end

function M.init(helpers, defs, effects)
    H = helpers
    S = H.S
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    -- tests obey the on/off switch, the floor and the max; only the gap is skipped so the button always tries
    effects.pain_test = { cost = 0, cd = 0, run = function(args)
        local n = (args and tonumber(args[1])) or 15
        local ok, r = M.hurt("test", n, nil, true)
        if S.pain_on == 0 then return true, "Pain is off: logged only (turn it on in Heat and consequences > Pain)" end
        return ok, r
    end }
    HAUNT_HURT = function(scare, base, from) local ok, r = pcall(M.hurt, scare, base, from); if not ok then log("ERROR " .. tostring(r)) end end
    LoopInGameThreadWithDelay(1000, H.safe("pain", function() pcall(tick) end))
    tick()
    log("loaded (pain.lua)")
end

return M
