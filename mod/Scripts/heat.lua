-- Haunt heat meter (1.9.26, docs/STAKES.md "Heat meter, concretely"). Loaded by main.lua after its scare table.
-- A hidden number 0-100 for the player. Every scare that happens adds to it (tests too, so the test buttons show it);
-- it falls 1 point every heat_fall_s seconds (heat_sleep_x times faster while asleep, not at all while paused).
-- Bands: quiet below heat_uneasy, uneasy below heat_hot, hot from heat_hot. The band changes how the same scare plays:
-- figures, the HUNT's figure and sounds come closer (heat_dist_*), blackouts, power cuts, stalker steps and the HUNT last
-- longer (heat_len_*), and when hot a scare may bring an uncharged second piece a few seconds later (heat_extra %).
-- Friends see the heat in /haunt-status and HauntBot's Player board; the player never sees it (their own window hides it).
-- Timers: only main.lua's own list (H.after). PANIC and mod off: heat back to 0, a pending second piece is dropped.

local M = {}

M.DEFS = {
    { key = "heat_on",         label = "Heat meter",                        kind = "tog", def = 1 },
    { key = "heat_gain",       label = "Heat: gain per scare (%)",          kind = "num", def = 100, min = 25, max = 300, step = 25 },
    { key = "heat_fall_s",     label = "Heat: seconds per point down",      kind = "num", def = 20, min = 5, max = 120, step = 5 },
    { key = "heat_sleep_x",    label = "Heat: falls faster asleep (x)",     kind = "num", def = 3, min = 1, max = 10, step = 1 },
    { key = "heat_uneasy",     label = "Heat: uneasy from",                 kind = "num", def = 30, min = 5, max = 90, step = 5 },
    { key = "heat_hot",        label = "Heat: hot from",                    kind = "num", def = 60, min = 10, max = 100, step = 5 },
    { key = "heat_dist_uneasy", label = "Heat: distance when uneasy (%)",   kind = "num", def = 65, min = 20, max = 100, step = 5 },
    { key = "heat_dist_hot",   label = "Heat: distance when hot (%)",       kind = "num", def = 40, min = 20, max = 100, step = 5 },
    { key = "heat_len_uneasy", label = "Heat: length when uneasy (%)",      kind = "num", def = 130, min = 100, max = 300, step = 10 },
    { key = "heat_len_hot",    label = "Heat: length when hot (%)",         kind = "num", def = 170, min = 100, max = 300, step = 10 },
    { key = "heat_extra",      label = "Heat: second piece when hot (%)",   kind = "num", def = 60, min = 0, max = 100, step = 10 },
    -- 1.9.61 (user 2026-12-08): friends' prices follow the heat, so a big group slows down on its own (Spook Points page)
    { key = "price_heat",      label = "Prices follow the heat (calm cheaper, scared dearer)", kind = "tog", def = 1 },
    { key = "price_calm",      label = "Price when the player is calm (%)", kind = "num", def = 75, min = 25, max = 100, step = 5 },
    { key = "price_hot",       label = "Price when the player is very scared (%)", kind = "num", def = 150, min = 100, max = 300, step = 10 },
}

-- Points per scare (docs/STAKES.md). Scares not listed: 2 + 2 x their Spook Points price, at most 25.
local ADD = { sound = 3, breath = 3, knock = 3, soundboard = 3, voice = 3, bang = 3, flicker = 4, flashlight_flicker = 4,
    figure = 8, ghost = 8, stalker = 10, mimic_steps = 8, hunt = 25, chase = 25, lockdown = 25, fog_hunt = 25,
    long_night = 25, lurker_finale = 25, false_hunt = 15 }
-- Second pieces: small, uncharged, no cooldown (run straight from the scare table, never through run_effect).
local PIECES = { { "sound", { "whisper" } }, { "sound", { "footsteps" } }, { "knock", {} }, { "breath", {} }, { "door", {} } }
local BAND = { "quiet", "uneasy", "hot" }

local H, S = nil, nil
local V = { heat = 0, gen = 0, piece_at = 0, band = 1, sig = nil, fall_t = os.clock() }
local function log(s) H.log("heat: " .. s) end

function M.value() return math.floor(V.heat + 0.5) end
-- 1 quiet, 2 uneasy, 3 hot (heat meter off = always quiet = the scares as before).
function M.band()
    if S.heat_on == 0 then return 1 end
    local h = M.value()
    if h >= math.max(S.heat_uneasy, S.heat_hot) then return 3 end
    if h >= S.heat_uneasy then return 2 end
    return 1
end
-- what: "dist" (distance factor, below 1 = closer) or "len" (length factor, above 1 = longer). Quiet = 1.
function M.k(what)
    local b = M.band()
    if b == 1 then return 1 end
    if what == "dist" then return (b == 3 and S.heat_dist_hot or S.heat_dist_uneasy) / 100 end
    if what == "len" then return (b == 3 and S.heat_len_hot or S.heat_len_uneasy) / 100 end
    return 1
end

-- 1.9.61 price factor in % for a friend's scare now: calm (quiet band) price_calm, uneasy 100, hot price_hot.
-- Heat meter or heat prices off: 100.
function M.pct()
    if S.heat_on == 0 or S.price_heat == 0 then return 100 end
    local b = M.band()
    if b == 1 then return S.price_calm elseif b == 3 then return S.price_hot end
    return 100
end
-- base price -> price now (rounded, at least 1; a free scare stays free)
function M.price(base)
    if type(base) ~= "number" or base <= 0 then return base end
    return math.max(1, math.floor(base * M.pct() / 100 + 0.5))
end

local function band_text(b)
    if b == 1 then return "quiet: scares play as set in the menu" end
    return string.format("%s: figures and sounds at %d%% of their distance, blackouts, power cuts, steps and the HUNT %d%% as long%s",
        BAND[b], b == 3 and S.heat_dist_hot or S.heat_dist_uneasy, b == 3 and S.heat_len_hot or S.heat_len_uneasy,
        b == 3 and string.format(", %d%% chance of a second piece after a scare", S.heat_extra) or "")
end

local function set(v, why)
    local old_b = M.band()
    V.heat = math.max(0, math.min(100, v))
    local b = M.band()
    if b ~= old_b then log(string.format("heat %d (%s), band changed from %s to %s", M.value(), why, BAND[old_b], band_text(b))) end
    V.band = b
end

-- Every 0.5 s from main.lua's loop. blocked: main.lua's blocked() (nil = playing).
function M.tick(blocked)
    -- effective values as one sentence, again whenever a heat setting changes
    local sig = table.concat({ S.heat_on, S.heat_gain, S.heat_fall_s, S.heat_sleep_x, S.heat_uneasy, S.heat_hot, S.heat_dist_uneasy,
        S.heat_dist_hot, S.heat_len_uneasy, S.heat_len_hot, S.heat_extra }, " ")
    if sig ~= V.sig then
        V.sig = sig
        if S.heat_on == 0 then log("heat meter is off: every scare plays as set in the menu, friends see no heat")
        else
            log(string.format("heat meter on: each scare adds its points x%d%%, heat falls 1 point every %d s (%dx faster asleep, not while paused); uneasy from %d, hot from %d. Uneasy: distance %d%%, length %d%%. Hot: distance %d%%, length %d%%, second piece %d%%",
                S.heat_gain, S.heat_fall_s, S.heat_sleep_x, S.heat_uneasy, math.max(S.heat_uneasy, S.heat_hot), S.heat_dist_uneasy,
                S.heat_len_uneasy, S.heat_dist_hot, S.heat_len_hot, S.heat_extra))
        end
    end
    local now = os.clock()
    local dt = now - V.fall_t
    V.fall_t = now
    if V.heat <= 0 or dt <= 0 or dt > 5 then return end   -- dt > 5: a hitch or a load, don't jump
    local why = blocked and blocked() or nil
    if why == "game is paused" or why == "not in a game (main menu or loading)" then return end
    local x = (why == "player is asleep" or why == "player is dreaming") and math.max(1, S.heat_sleep_x) or 1
    set(V.heat - dt * x / math.max(1, S.heat_fall_s), x > 1 and "falling faster while asleep" or "falling")
end

-- A scare happened (main.lua's run_effect, after it started fine). Adds heat, maybe a second piece when hot.
function M.on_scare(name, source, cost)
    if S.heat_on == 0 then return end
    local band = M.band()   -- the band this scare played at
    local add = (ADD[name] or math.min(25, 2 + 2 * (cost or 1))) * S.heat_gain / 100
    local before = M.value()
    set(V.heat + add, name .. " +" .. math.floor(add + 0.5))
    log(string.format("%s from %s played at %s heat, heat %d -> %d", name, source, BAND[band], before, M.value()))
    if band ~= 3 or name == "soundboard" or name == "voice" or name == "ritual" then return end
    if os.clock() < V.piece_at or math.random() * 100 >= S.heat_extra then return end
    V.piece_at = os.clock() + 45   -- at most one second piece per 45 s
    local p = PIECES[math.random(#PIECES)]
    local wait = 3 + math.random() * 6
    local gen = V.gen
    log(string.format("hot: a second piece (%s) follows %s in %.0f s, no Spook Points", p[1] .. (p[2][1] and (" " .. p[2][1]) or ""), name, wait))
    H.after(wait, function()
        if gen ~= V.gen then return end
        if S.enabled == 0 and source ~= "test" then return end
        local why = H.blocked()
        if why then log("second piece dropped: " .. why); return end
        local e = H.EFFECTS[p[1]]
        if not e then return end
        local ok, done, msg = pcall(e.run, p[2], false)
        log("second piece " .. p[1] .. ": " .. (ok and (done and tostring(msg) or ("not played, " .. tostring(msg))) or ("ERROR " .. tostring(done))))
    end)
end

-- Caught / safe (caught.lua): + or - n heat.
function M.add(n, why)
    if S.heat_on == 0 then return end
    local before = M.value()
    set(V.heat + n, why)
    log(string.format("%s: heat %d -> %d", why, before, M.value()))
end

-- Test buttons: +20 heat, or back to 0.
function M.test(what)
    if what == "heat_up" then set(V.heat + 20, "test button +20") else set(0, "test button reset") end
    log("heat set to " .. M.value() .. " by the test button, now " .. band_text(M.band()))
    return "heat " .. M.value() .. " (" .. BAND[M.band()] .. ")"
end

-- PANIC / mod off / level change: heat back to 0, a pending second piece is dropped.
function M.stop(why)
    V.gen = V.gen + 1
    if V.heat > 0 then log(string.format("heat %d -> 0 (%s)", M.value(), why)) end
    V.heat = 0; V.band = 1
end

-- haunt_status.txt: friends' view (HauntBot). heat_on=0 -> HauntBot shows nothing.
function M.status(f)
    f:write(string.format("heat_on=%d\nheat=%d\nheat_band=%s\nheat_price=%d\n", S.heat_on, M.value(), BAND[M.band()], M.pct()))
end

function M.init(helpers, defs)
    H = helpers
    S = H.S
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    log("loaded (heat.lua)")
end

return M
