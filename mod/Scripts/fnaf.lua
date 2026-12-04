-- Haunt FNAF scares (1.9.38+, SPOILERS: docs/FNAF-FEASIBILITY.md, docs/FNAF-SPECS-1.md, docs/FNAF-SPECS-2.md).
-- Loaded by main.lua right after more.lua (before SCARE_ORDER) into the global HAUNT_FNAF: main.lua's main chunk is at
-- Lua's 200-local limit, so this module adds no locals there. main.lua appends M.ORDER / M.LABEL to its scare lists,
-- M.DEFS to its settings, M.NOT_RANDOM to random mode's exclusions and, once its helpers exist, calls M.init(H, EFFECTS)
-- (then FXF.fnaf = this module), appends M.TESTS, calls M.tick() from its 0.5 s loop and M.status(f) in write_status.
-- Scare numbers continue after 60 in build order:
--  61 clatter  kitchen clatter: things fall and clatter in the kitchen while the player is elsewhere; stops dead the
--              moment they look toward it or walk in. One-shot sounds only, nothing in the world changes.
--  62 cut_off  cut-off message: three calm work emails a minute apart; the third breaks off mid-word, then a bang
--              behind a wall (scare 23) and a flicker (scare 2). Emails stay in the game's inbox (as scare 14).
-- Rules (FNAF-FEASIBILITY.md "Shared rules"): timers only through main's own list (H.after), every repeating check is
-- an H.after chain that first checks its generation number; one-shot sounds only (nothing looping in batch 1);
-- FindAllOf only once at a scare's start; every callback runs under pcall and ends its scare on an error; stop(why,
-- forget) is idempotent (main calls it once per EFFECTS entry) and runs on PANIC, mod off and (forget) a level change.

local M = {}

M.ORDER = { "clatter", "cut_off" }
M.LABEL = { clatter = "kitchen clatter", cut_off = "cut-off message" }
-- F7 Debug > Tests rows and HauntBot's Discord names (bot/HauntBot.cs Scares[] must say the same)
M.BOT_NAME = {
    clatter = "Kitchen clatter (stops when they look)",
    cut_off = "Cut-off message (3 emails, the last one stops)",
}
M.NOT_RANDOM = {}   -- both are small: random mode may pick them

-- Settings (F7 > Debug [SPOILERS] > Scare tuning > FNAF scares). Keys start with fn_ (FM.page_of -> t_fnaf).
M.DEFS = {
    { key = "fn_clatter_min_m",  label = "Scare 61 player at least (m) away", kind = "num", def = 8,  min = 3,  max = 30,  step = 1 },
    { key = "fn_clatter_max_m",  label = "Scare 61 player at most (m) away",  kind = "num", def = 40, min = 10, max = 80,  step = 5 },
    { key = "fn_clatter_min_s",  label = "Scare 61 shortest (s)",             kind = "num", def = 8,  min = 3,  max = 30,  step = 1 },
    { key = "fn_clatter_max_s",  label = "Scare 61 longest (s)",              kind = "num", def = 14, min = 3,  max = 40,  step = 1 },
    { key = "fn_clatter_vol",    label = "Scare 61 volume",                   kind = "num", def = 1,  min = 0.2, max = 2,  step = 0.1 },
    { key = "fn_cutoff_from",    label = "Scare 62 email sender (0-9)",       kind = "num", def = 2,  min = 0,  max = 9,   step = 1 },
    { key = "fn_cutoff_gap_min", label = "Scare 62 gap shortest (s)",         kind = "num", def = 40, min = 5,  max = 300, step = 5 },
    { key = "fn_cutoff_gap_max", label = "Scare 62 gap longest (s)",          kind = "num", def = 60, min = 5,  max = 300, step = 5 },
}

-- Test buttons (F7 > Debug [SPOILERS] > Tests, sorted by price): fire 3 s after the press, run(args, true).
M.TESTS = {
    { id = "fn_clatter", label = "kitchen clatter (10 s, 3 m minimum)", fx = "clatter", num = 61 },
    { id = "fn_cut_off", label = "cut-off message (10 s gaps)",        fx = "cut_off", num = 62 },
}

local H, S = nil, nil
local function log(s) H.log(s) end
local function rnd(a, b) if b < a then a, b = b, a end return a + math.random() * (b - a) end
local function off_view(c, yaw, l) return math.abs(((math.deg(math.atan(l.Y - c.Y, l.X - c.X)) - yaw + 540) % 360) - 180) end

-- Every timer callback goes through this: errors are logged and end that scare (no stuck "already running").
local function guard(what, fn, on_error)
    return function()
        local ok, e = pcall(fn)
        if not ok then
            log(what .. " ERROR: " .. tostring(e))
            if on_error then pcall(on_error, "error") end
        end
    end
end

-------------------------------------------------------------------------------- 61 clatter (kitchen clatter)
-- Game facts (dumps CL-18319896): kitchen_C (/Game/objects/misc/kitchen, actor_save_C) is the placed kitchen block;
-- its kitchenCounter mesh is the counter itself (the actor root can sit elsewhere). Fallbacks: prop_fridge_C,
-- prop_microwave_C (prop_corded_C). Sounds: one-shot SoundCues the game's physics impacts use
-- (/Game/audio/effects/physics/impact/*, softImpact/softImpact_woodFurniture_Cue = a cupboard knock).
local IMP = "/Game/audio/effects/physics/impact/"
local CLATTER_CUES = {
    IMP .. "impact_cup_Cue.impact_cup_Cue",
    IMP .. "impact_smallMetal_Cue.impact_smallMetal_Cue",
    IMP .. "impact_metalHollow_Cue.impact_metalHollow_Cue",
    IMP .. "impact_can_Cue.impact_can_Cue",
    IMP .. "impact_bottle_Cue.impact_bottle_Cue",
    IMP .. "glass_impact_Cue.glass_impact_Cue",
    "/Game/audio/effects/physics/softImpact/softImpact_woodFurniture_Cue.softImpact_woodFurniture_Cue",
}
local ANCHORS = { "kitchen_C", "prop_fridge_C", "prop_microwave_C" }
local CL = { gen = 0, run = nil }   -- run = { t0, n, at, cls, d, dur, last }

local function anchor_loc(a, cls)
    if cls == "kitchen_C" then
        local ok, l = pcall(function()
            local c = a.kitchenCounter
            if H.valid(c) then local v = c:K2_GetComponentLocation(); return { X = v.X, Y = v.Y, Z = v.Z } end
        end)
        if ok and l then return l end
    end
    return H.loc(a)
end

-- nearest instance of the first anchor class that has any (one scan per class, at start only)
local function find_anchor(cam)
    for _, cls in ipairs(ANCHORS) do
        local best = nil
        for _, a in ipairs(FindAllOf(cls) or {}) do
            if H.valid(a) then
                local ok, l = pcall(anchor_loc, a, cls)
                if ok and l then
                    local d = H.dist(cam, l)
                    if not best or d < best.d then best = { a = a, l = l, d = d, cls = cls } end
                end
            end
        end
        if best then return best end
    end
    return nil
end

local function clatter_end(why)
    local r = CL.run
    if not r then return end
    CL.gen = CL.gen + 1
    CL.run = nil
    log(string.format("clatter: %d sounds at the kitchen (%s %.1f m away), stopped after %.1f s: %s",
        r.n, r.cls, r.d / 100, os.clock() - r.t0, why))
end

local function clatter(fixed)
    if CL.run then return false, "not usable now: the kitchen clatter is already running" end
    local cam = H.camera()
    if not cam then return false, "no camera" end
    local x = find_anchor(cam)
    if not x then return false, "not usable now: no kitchen found" end
    local min_m = fixed and 3 or S.fn_clatter_min_m
    if x.d < min_m * 100 then return false, string.format("not usable now: the player is in the kitchen (%.1f m from it, needs %d m+)", x.d / 100, min_m) end
    if x.d > S.fn_clatter_max_m * 100 then return false, string.format("not usable now: the kitchen is too far (%.0f m, max %d m)", x.d / 100, S.fn_clatter_max_m) end
    for _, c in ipairs(CLATTER_CUES) do
        if not H.asset(c) then return false, "sound asset not found: " .. c end
    end
    CL.gen = CL.gen + 1
    local g = CL.gen
    local dur = fixed and 10 or rnd(S.fn_clatter_min_s, S.fn_clatter_max_s)
    CL.run = { t0 = os.clock(), n = 0, at = x.l, cls = x.cls, d = x.d, dur = dur, last = 0 }
    local r = CL.run
    local function next_sound()
        if CL.gen ~= g then return end
        if os.clock() - r.t0 >= r.dur then clatter_end("time"); return end
        if H.blocked() then clatter_end("paused or asleep"); return end
        local i
        repeat i = math.random(#CLATTER_CUES) until i ~= r.last
        r.last = i
        local at = { X = r.at.X + rnd(-120, 120), Y = r.at.Y + rnd(-120, 120), Z = r.at.Z + rnd(40, 110) }
        local ok = H.play_at(CLATTER_CUES[i], at, rnd(0.8, 1.3) * S.fn_clatter_vol, false)
        if ok then r.n = r.n + 1 end
        local gap, left = rnd(0.25, 0.7), r.dur - (os.clock() - r.t0)
        if gap >= left then   -- the time is up before the next one: end right on time
            H.after(math.max(0, left), guard("clatter end", function() if CL.gen == g then clatter_end("time") end end, clatter_end))
        else H.after(gap, guard("clatter sound", next_sound, clatter_end)) end
    end
    local function watch()
        if CL.gen ~= g then return end
        local c, yaw = H.camera()
        if c then
            if H.dist(c, r.at) < 600 then clatter_end("arrived"); return end
            local tgt = { X = r.at.X, Y = r.at.Y, Z = r.at.Z + 100 }
            if yaw and off_view(c, yaw, tgt) < 30 then
                local blk, hit = H.trace(c, tgt)
                -- clear line, or the trace stopped on the kitchen itself (within 1.5 m of the spot)
                if not blk or (hit and H.dist(hit, tgt) < 150) then clatter_end("looked"); return end
            end
        end
        H.after(0.2, guard("clatter watch", watch, clatter_end))
    end
    guard("clatter sound", next_sound, clatter_end)()
    if CL.gen ~= g then return false, "the first sound failed (see haunt.log)" end
    H.after(0.2, guard("clatter watch", watch, clatter_end))
    return true, string.format("kitchen clatter: %.0f s at the kitchen (%s %.0f m away), stops when they look or walk in", dur, x.cls, x.d / 100)
end

-------------------------------------------------------------------------------- 62 cut_off (cut-off message)
-- Game facts: emails go through main.lua's fx_email(topic, text, from) = lib_C.addEmail(pfp, enum_emailChars, topic,
-- text, player) (the game's own email path, as scare 14). Sender default 2 = Auto (system messages). Bang = scare 23
-- (FXF.bang), flicker = scare 2 (FXF.flicker, takes the lights lock itself and refuses when busy).
local CHAINS = {
    { { "Night maintenance 1/3", "Routine check of base doors tonight. Please keep the inner doors closed after 22:00." },
      { "Night maintenance 2/3", "If you hear knocking from the storage side, do not answer it. It is the pipes. Usually." },
      { "Night maintenance 3/3", "One more thing. If the lights go out, stay where you are and do not op" } },
    { { "Generator log 1/3", "Fuel use on the backup generator is higher than expected tonight. Please check the fuel level when you can." },
      { "Generator log 2/3", "The generator shed door was logged as opened at 02:14. Nobody was scheduled there. Please confirm it was you." },
      { "Generator log 3/3", "Correction: the door was opened from the inside. Do not go out to the shed alone tonight, and lock the inner do" } },
    { { "Signal desk notice 1/3", "The desk recorded a short signal from very close to the base. Most likely interference from your own equipment." },
      { "Signal desk notice 2/3", "We compared it with your position log. The source moves when you move, at about the same distance behind you." },
      { "Signal desk notice 3/3", "Please do not turn around until the next update. We are sending someone to check. Until then, keep your back to the wa" } },
}
local CO = { gen = 0, run = nil, last = 0 }   -- run = { chain, part, t0, waited }
local CO_MAX_WAIT = 600                      -- s a due part may wait for the player (paused / asleep), then the rest is dropped

local function cut_end(why)
    local r = CO.run
    if not r then return end
    CO.gen = CO.gen + 1
    CO.run = nil
    log(string.format("cut_off: ended after %.0f s at part %d/3: %s", os.time() - r.t0, r.part, why))
end

local function send_part(r, k)
    local m = CHAINS[r.chain][k]
    local okc, ok, msg = pcall(H.email, m[1], m[2], S.fn_cutoff_from)
    if not okc then ok, msg = false, "error: " .. tostring(ok) end
    if ok then r.part = k; log(string.format("cut_off: part %d/3 sent ('%s')", k, m[1]))
    else log(string.format("cut_off: part %d/3 not sent: %s", k, tostring(msg))) end
    return ok, msg
end

local function cut_off(fixed)
    if CO.run then return false, "not usable now: a cut-off message is already arriving" end
    local i
    repeat i = math.random(#CHAINS) until i ~= CO.last or #CHAINS == 1
    CO.gen = CO.gen + 1
    local g = CO.gen
    CO.run = { chain = i, part = 0, t0 = os.time(), waited = 0 }
    local r = CO.run
    local ok, msg = send_part(r, 1)
    if not ok then CO.run = nil; CO.gen = CO.gen + 1; return false, "email failed: " .. tostring(msg) end
    CO.last = i
    local function gap() return fixed and 10 or rnd(S.fn_cutoff_gap_min, S.fn_cutoff_gap_max) end
    local function effects()
        if CO.gen ~= g then return end
        local why = H.blocked()
        local bok, bmsg, fok, fmsg = false, "skipped: " .. tostring(why), false, "skipped: " .. tostring(why)
        if not why then bok, bmsg = H.bang(false) end
        local function flick()
            if CO.gen ~= g then return end
            local w2 = H.blocked()
            if w2 then fok, fmsg = false, "skipped: " .. w2 else fok, fmsg = H.flicker() end
            log(string.format("cut_off: cut-off email, bang %s, flicker %s", bok and "ok" or tostring(bmsg), fok and "ok" or tostring(fmsg)))
            cut_end("done")
        end
        H.after(0.8, guard("cut_off flicker", flick, cut_end))
    end
    local function due(k)
        local function try()
            if CO.gen ~= g then return end
            local why = H.blocked()
            if why then
                if r.waited >= CO_MAX_WAIT then cut_end(string.format("part %d waited %d min (%s), the rest dropped", k, CO_MAX_WAIT / 60, why)); return end
                if r.waited == 0 then log(string.format("cut_off: part %d/3 waits: %s", k, why)) end
                r.waited = r.waited + 5
                H.after(5, guard("cut_off wait", try, cut_end))
                return
            end
            r.waited = 0
            local sent = send_part(r, k)
            if not sent then cut_end("email failed"); return end
            if k < 3 then H.after(gap(), guard("cut_off part", due(k + 1), cut_end))
            else H.after(fixed and 2 or rnd(1.5, 3), guard("cut_off bang", effects, cut_end)) end
        end
        return try
    end
    H.after(gap(), guard("cut_off part", due(2), cut_end))
    return true, "cut-off message: 3 emails about a minute apart, the last one breaks off"
end

-------------------------------------------------------------------------------- module API
-- PANIC, mod off (forget = nil) and a level change (forget = true). main calls it once per EFFECTS entry: idempotent.
-- Nothing of batch 1 lives in the world (one-shot sounds, emails): stopping = no more sounds / parts.
local function stop(why, forget)
    if CL.run then clatter_end("stopped (" .. tostring(why) .. ")") end
    if CO.run then cut_end("stopped (" .. tostring(why) .. "), parts still to come dropped") end
    CL.gen, CO.gen = CL.gen + 1, CO.gen + 1
end
M.stop = stop

function M.busy() return CL.run ~= nil or CO.run ~= nil end
function M.tick() end                 -- nothing per tick yet (batch 1); later batches: armed scares
function M.status(f) end              -- no status keys yet (batch 1)
M.RUNS = function() return { clatter = CL.run, cut_off = CO.run } end   -- offline tests

M.EFFECTS = {
    clatter = { cost = 2, cd = 600,  stop = stop, run = function(_, fixed) return clatter(fixed) end },
    cut_off = { cost = 3, cd = 1200, stop = stop, run = function(_, fixed) return cut_off(fixed) end },
}

-- H: S, log, after, valid, asset, camera, dist, loc, trace, play_at, blocked, email, bang, flicker (main.lua).
function M.init(helpers, effects)
    H = helpers
    S = H.S
    for _, k in ipairs({ "log", "after", "valid", "asset", "camera", "dist", "loc", "trace", "play_at", "blocked", "email", "bang", "flicker" }) do
        assert(type(H[k]) == "function", "fnaf.lua: helper '" .. k .. "' missing")
    end
    for _, d in ipairs(M.DEFS) do if S[d.key] == nil then S[d.key] = d.def end end
    for id, e in pairs(M.EFFECTS) do effects[id] = e end
    log(string.format("fnaf: %d scares ready (%s), numbers 61-%d", #M.ORDER, table.concat(M.ORDER, ", "), 60 + #M.ORDER))
end

return M
