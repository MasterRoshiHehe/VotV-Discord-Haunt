-- Haunt nightfall scares (1.9.34; docs/NIGHTFALL.md). Loaded by main.lua after its scare table.
-- Three pool-only scares (friends buy them together with /haunt-pot):
--   nightfall        15  the day turns to night over nightfall_fade s, stays dark nightfall_hold min (or until the real
--                        evening comes), then a slow sunrise (nightfall_rise s) back to the real sky.
--   nightfall_lights 18  first every lit room with a wall switch within nightfall_lights_m is switched off with the
--                        game's own switch (main.lua's scare 18 lights_out, reach set for the call), then the nightfall.
--   blackout         20  the game's own generator breakdown (generator_C.break(): stationTurnoff, isBroken, every
--                        power channel and room off via powerControl.solar(); the player repairs it at the generator
--                        the normal way), then a fast nightfall (nightfall_fade20 s). At night: only the breakdown.
--                        isBroken is the game's real saved state, so PANIC can't undo the breakdown (by design).
--
-- The game's clock is NEVER touched (no day/totalTime/timescale write). Only what the sky looks like:
--  * daynightCycle_C.initializeSunRotation(Time): the game's own sun-update setting. A long Time (FREEZE s) stops the
--    tick from turning the sun (tick 3926: setSunAndMoonRotation only while timeRotationDelay <= 0). Put back with the
--    value it had (or the one the game set meanwhile) at the end.
--  * light_sun / light_moon world rotation: set here from a "fake" phase with the game's own formula
--    (setSunAndMoonRotation: dir = RotateAngleAxis(Cross(sunAxis, (0,0,-1)), phase*360, sunAxis); moon = -dir).
--    newsky.upd (sky dome colours, stars, sun disc, sun intensity) reads light_sun, so the sky goes to night the
--    game's way.
--  * Arrow2 = the REAL sun direction every step (what setSunAndMoonRotation would set), so sun_height (read by
--    wisps, fireflies, antibreather, plants, birds...) stays the real one: no night creature is invited.
--  * Sky light: the game's darkness dial LC_int_amb / LC_int_amb_a (setSkyIntensity: Lerp(base, LC_int_amb,
--    LC_int_amb_a)). LC_int_amb = setSkyIntensity's own base formula at the fake sun height, LC_int_amb_a = 1.
--    Left alone while one of the game's ambientLightCurve_C areas is plugged in (daynightCycle.lightCurve valid).
--  * Fog: ExponentialHeightFogComponent.FogMaxOpacity (the tick never sets it) faded to nightfall_fog %.
-- Nothing here is in the save (the save stores daynightCycle.day/totalTime only). PANIC, mod off (EFFECTS stop),
-- level change (stop with forget), sleep, dream, Halloween sky, a missing sky actor: everything back at once.
-- One loop made at load (LoopInGameThreadWithDelay, never re-armed from inside itself); idle = returns at once.

local M = {}
local H, S = nil, nil
local FREEZE = 100000   -- s: "update the sun every 27 h" = never during the scare
local NIGHT = 0.25      -- fake phase of deep night (phase_sin = 1)

M.DEFS = {
    { key = "fx_nightfall",     label = "Nightfall (15 pts)",              kind = "tog", def = 1 },
    { key = "nightfall_fade",   label = "Nightfall: day to night (s)",     kind = "num", def = 10, min = 2, max = 15, step = 1 },
    { key = "nightfall_hold",   label = "Nightfall: stays dark (min)",     kind = "num", def = 10, min = 1, max = 60, step = 1 },
    { key = "nightfall_rise",   label = "Nightfall: sunrise back (s)",     kind = "num", def = 20, min = 5, max = 60, step = 5 },
    { key = "nightfall_bright", label = "Nightfall: night brightness (%)", kind = "num", def = 100, min = 0, max = 200, step = 10 },
    { key = "nightfall_fog",    label = "Nightfall: fog kept at night (%)", kind = "num", def = 40, min = 0, max = 100, step = 10 },
    { key = "fx_nightfall_lights", label = "Lights out + nightfall (18 pts)", kind = "tog", def = 1 },
    { key = "nightfall_lights_m",  label = "Lights + nightfall: reach (m)",   kind = "num", def = 10, min = 3, max = 30, step = 1 },
    { key = "fx_blackout",      label = "Blackout + nightfall (20 pts)",   kind = "tog", def = 1 },
    { key = "nightfall_fade20", label = "Blackout: day to night (s)",      kind = "num", def = 3, min = 2, max = 15, step = 1 },
    { key = "nightfall_gen",    label = "Blackout: generator (0 = nearest)", kind = "num", def = 0, min = 0, max = 10, step = 1 },
}
M.TESTS = {
    { id = "nightfall",       label = "nightfall (your settings)",             fx = "nightfall" },
    { id = "nightfall_quick", label = "nightfall, dark for 30 s only",         fx = "nightfall", args = { "quick" } },
    { id = "nightfall_lights", label = "lights out + nightfall, dark for 30 s", fx = "nightfall_lights", args = { "quick" } },
    { id = "blackout",        label = "blackout + nightfall, dark for 30 s (REAL breakdown)", fx = "blackout", args = { "quick" } },
    { id = "nightfall_end",   label = "end the nightfall now (sunrise)",       fx = "nightfall_end" },
}

local N = { st = "idle", gen = 0, pending = false }   -- st: idle | fall | hold | rise
local function log(s) H.log("nightfall: " .. s) end
local function valid(o) return H.valid(o) end
local function dnc() local g = H.gamemode(); if g and valid(g.daynightCycle) then return g.daynightCycle end end
local function v3(v) return { X = v.X, Y = v.Y, Z = v.Z } end
local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
local function ease(x) if x <= 0 then return 0 elseif x >= 1 then return 1 end return x * x * (3 - 2 * x) end
local function lerp(a, b, t) return a + (b - a) * t end

-- KismetMathLibrary::RotateAngleAxis (axis normalised; same as FVector::RotateAngleAxis's matrix = Rodrigues)
local function rot_axis(v, deg, k)
    local l = math.sqrt(dot(k, k)); if l < 1e-6 then return v end
    k = { X = k.X / l, Y = k.Y / l, Z = k.Z / l }
    local a = math.rad(deg)
    local c, s = math.cos(a), math.sin(a)
    local kv = dot(k, v)
    local cx = { X = k.Y * v.Z - k.Z * v.Y, Y = k.Z * v.X - k.X * v.Z, Z = k.X * v.Y - k.Y * v.X }
    return { X = v.X * c + cx.X * s + k.X * kv * (1 - c), Y = v.Y * c + cx.Y * s + k.Y * kv * (1 - c), Z = v.Z * c + cx.Z * s + k.Z * kv * (1 - c) }
end
-- setSunAndMoonRotation's sun direction for a phase
local function sun_dir(c, phase)
    local ax = v3(c.sunAxis)
    local cr = { X = -ax.Y, Y = ax.X, Z = 0 }   -- Cross(sunAxis, (0,0,-1))
    local d = rot_axis(cr, phase * 360, ax)
    local l = math.sqrt(dot(d, d)); if l < 1e-6 then return { X = 0, Y = 0, Z = -1 } end
    return { X = d.X / l, Y = d.Y / l, Z = d.Z / l }   -- unit length (a light's forward vector is)
end
local function to_rot(d)   -- Conv_VectorToRotator
    return { Pitch = math.deg(math.atan(d.Z, math.sqrt(d.X * d.X + d.Y * d.Y))), Yaw = math.deg(math.atan(d.Y, d.X)), Roll = 0 }
end
-- daynightCycle.sun_height for a sun direction (tick 37FA: (1 - dot(Arrow2.fwd, Arrow1.fwd)) / 2, Arrow2 = sun fwd)
local function height_of(c, d) return (1 - dot(d, v3(c.Arrow1:GetForwardVector()))) / 2 end
-- setSkyIntensity's base (before LC and the sunlight factor) for a sun height
local function sky_base(c, s)
    local p = s ^ c.seasonalExponent
    local col = c.amb_color:GetLinearColorValue(p)
    local A = col.A
    local hi = A * lerp(1, 2.5, p)
    local lo = A * lerp(0.5, 1, p * p)
    return lerp(lo, hi, c.thickFog) / (c.ExponentialHeightFog.FogDensity * 5 + 1)
end
local function sun_factor(c) return c.enableSunlight and 1 or 3 end   -- SelectFloat(1, 3, enableSunlight)

local function set_sky(c, fake, real)
    local d = sun_dir(c, fake)
    local nd = { X = -d.X, Y = -d.Y, Z = -d.Z }
    c.light_sun:K2_SetWorldRotation(to_rot(d), false, {}, false)
    c.light_moon:K2_SetWorldRotation(to_rot(nd), false, {}, false)
    c.Arrow2:K2_SetWorldRotation(to_rot(sun_dir(c, real)), false, {}, false)   -- sun_height stays the real one
    if valid(c.lightCurve) then
        if not N.yield then N.yield = true; log("one of the game's own light areas took over the sky light (left alone while it is plugged in)") end
        return
    end
    if N.yield then N.yield = false; log("the game's light area let go: sky light back under the nightfall") end
    local night = N.curve and sky_base(c, height_of(c, d)) or (N.base_real * lerp(1, 0.1, N.k or 0))
    c.LC_int_amb = night * S.nightfall_bright / 100
    c.LC_int_amb_a = 1
end
local function set_fog(c, k)   -- k 0 = day fog, 1 = night fog
    local v = N.fog0 * lerp(1, S.nightfall_fog / 100, k)
    if not N.fogv or math.abs(v - N.fogv) > 0.002 then c.ExponentialHeightFog:SetFogMaxOpacity(v); N.fogv = v end
end

-- Everything back. instant = no sunrise (PANIC, sleep...). forget = the level is gone: touch nothing.
local function restore(why, forget)
    if N.st == "idle" then return end
    local was = N.st
    N.st = "idle"
    if not forget then
        local c = dnc()
        if c then
            pcall(function()
                if not valid(c.lightCurve) then c.LC_int_amb, c.LC_int_amb_a, c.LC_int_amb_b = N.lc0[1], N.lc0[2], N.lc0[3] end
            end)
            pcall(function() c.ExponentialHeightFog:SetFogMaxOpacity(N.fog0) end)
            -- the game's own call: puts its sun-update setting back and turns sun, moon and Arrow2 to the real time now
            pcall(function() c:initializeSunRotation(N.delay0) end)
        end
    end
    log(string.format("ended (%s) during %s: %s", why, was, forget and "level gone, nothing touched"
        or string.format("sun update %.2f s, sky light dial %.3f/%.2f/%.2f, fog opacity %.2f back as they were", N.delay0, N.lc0[1], N.lc0[2], N.lc0[3], N.fog0)))
end
M.stop = function(why, forget) N.gen = (N.gen or 0) + 1; N.pending = false; restore(why or "stopped", forget) end

local function real_night(p) return p >= 0.08 and p <= 0.45 end   -- the real sun is well below the horizon

local function step(dt)
    if N.st == "idle" then return end
    local c = dnc()
    if not c then restore("the sky actor is gone", true); return end
    local g = H.gamemode()
    if g.isSleep or g.dreaming then restore(g.isSleep and "the player went to sleep" or "the player is dreaming"); return end
    if c.isHalloween then restore("Halloween sky turned on"); return end
    local p = H.player()
    if p and H.gps():IsGamePaused(p) then return end   -- the fade and the hold wait while the game is paused
    if math.abs(c.timeRotationDelay - FREEZE) > 1 then   -- the game's settings were applied: keep their value for the end
        N.delay0 = c.timeRotationDelay
        log(string.format("the game set its sun update to %.2f s meanwhile: kept for the end, sun held again", N.delay0))
        c:initializeSunRotation(FREEZE)
    end
    N.t = N.t + dt
    local real = c.phase
    local fake, k
    if N.st == "fall" then
        local e = ease(N.t / N.fade)
        fake, k = N.p0 + N.d * e, e
        if N.t >= N.fade then N.st, N.t = "hold", 0; log(string.format("night reached after %.1f s, stays dark %.1f min", N.fade, N.hold / 60)) end
    elseif N.st == "hold" then
        fake, k = NIGHT, 1
        if real_night(real) then
            N.st, N.t, N.rise, N.from, N.k0 = "rise", 0, 5, NIGHT, 1
            log(string.format("the real evening came (phase %.3f): handing over to the real night in 5 s", real))
        elseif N.t >= N.hold then
            N.st, N.t, N.rise, N.from, N.k0 = "rise", 0, N.rise_s, NIGHT, 1
            log(string.format("held %.1f min: sunrise back to the real sky over %d s", N.hold / 60, N.rise_s))
        end
    else   -- rise: from where the fake sun is (N.from) to the live real phase. Fake sun under the horizon and real day:
           -- forward (the sun comes up in the east, never backwards); otherwise the shortest way
        local d = (real - N.from) % 1
        if not (real >= 0.5 and N.from % 1 < 0.5) and d > 0.5 then d = d - 1 end
        local e = ease(N.t / N.rise)
        fake, k = N.from + d * e, N.k0 * (1 - e)
        if N.t >= N.rise then set_sky(c, real, real); set_fog(c, 0); restore("sunrise done"); return end
    end
    N.k, N.f = k, fake % 1
    set_sky(c, N.f, real)
    set_fog(c, k)
end

-- Can the sky be darkened now? Returns nil and the prepared values, or the reason. Changes nothing.
local function check()
    if N.st ~= "idle" or N.pending then return "a nightfall is already running" end
    local c = dnc()
    if not c then return "not usable now: no sky (not in a normal game level)" end
    if c.isHalloween then return "not usable now: the Halloween sky is on" end
    if not (valid(c.light_sun) and valid(c.light_moon) and valid(c.Arrow1) and valid(c.Arrow2) and valid(c.ExponentialHeightFog) and valid(c.SkyLight_A)) then
        return "not usable now: the sky is not complete"
    end
    if valid(c.lightCurve) then return "not usable now: the player is in one of the game's own shaded areas" end
    local real = c.phase
    if math.sin(math.rad(real * 360)) > -0.1 then return string.format("not usable now: it is already dark or dusk (sun phase %.2f)", real), "dark" end
    -- check the sun maths against the game before touching anything (fail closed)
    local lf = v3(c.light_sun:GetForwardVector())
    -- (with a slow sun update setting the sun may lag the clock a little: wider tolerance then)
    local tol = (c.timeRotationDelay > 0) and 0.95 or 0.995
    local m = dot(sun_dir(c, real), lf)
    if m < tol then return string.format("sun maths does not match the game (%.3f), nothing changed", m) end
    local sh = height_of(c, lf)
    if math.abs(sh - c.sun_height) > 0.03 then return string.format("sun height check failed (%.3f vs game %.3f), nothing changed", sh, c.sun_height) end
    local nh = height_of(c, sun_dir(c, NIGHT))
    if nh > 0.3 then return string.format("the night sun would not be below the horizon (height %.2f), nothing changed", nh) end
    return nil
end

-- Start the darkness (check() must have passed in the same frame). fade = seconds day -> night.
local function begin(quick, fade, what)
    local c = dnc()
    local real = c.phase
    local lf = v3(c.light_sun:GetForwardVector())
    -- sky light: the game's own base formula, checked against the sky light's real intensity now
    local measured = c.SkyLight_A.Intensity * 1.5 / sun_factor(c)
    local okc, calc = pcall(sky_base, c, c.sun_height)
    N.curve = okc and type(calc) == "number" and measured > 0 and math.abs(calc - measured) / measured < 0.1 and c.LC_int_amb_a < 0.001
    N.base_real = measured
    N.lc0 = { c.LC_int_amb, c.LC_int_amb_a, c.LC_int_amb_b }
    N.fog0 = c.ExponentialHeightFog.FogMaxOpacity
    N.fogv = nil
    N.delay0 = c.timeRotationDelay
    N.fade = fade
    N.hold = quick and 30 or S.nightfall_hold * 60
    N.rise_s = S.nightfall_rise
    N.p0 = real
    N.d = (NIGHT - real) % 1
    N.t, N.k, N.f, N.yield = 0, 0, real, false
    c:initializeSunRotation(FREEZE)
    N.st = "fall"
    log(string.format("start (%s): sun phase %.3f -> night %.2f over %d s (sun check %.4f), sun height %.3f, sky light %s (game %.3f, formula %s), fog opacity %.2f -> %d %%, sun update was %.2f s, bright %d %%, hold %s",
        what, real, NIGHT, N.fade, dot(sun_dir(c, real), lf), c.sun_height, N.curve and "from the game's curve" or "fallback (10 % of now)",
        measured, okc and string.format("%.3f", calc) or tostring(calc), N.fog0, S.nightfall_fog, N.delay0, S.nightfall_bright, quick and "30 s (test)" or (S.nightfall_hold .. " min")))
    return string.format("the day turns to night over %d s and stays dark %s", N.fade, quick and "30 s (test)" or (S.nightfall_hold .. " min or until the real evening"))
end

-- 15
local function run_nightfall(quick)
    local why = check()
    if why then return false, why end
    return true, "nightfall: " .. begin(quick, S.nightfall_fade, "nightfall")
end

-- 18: the room's lights first (the game's own switches), then the nightfall 1.5 s later
local function run_lights(quick)
    local why = check()
    if why then return false, why end
    local r0 = S.lightsout_radius
    S.lightsout_radius = S.nightfall_lights_m
    local ok, res, msg = pcall(H.lights_out)
    S.lightsout_radius = r0
    if not ok then return false, "lights out failed: " .. tostring(res) end
    if not res then return false, "not usable now: " .. tostring(msg) end
    N.pending = true
    local gen = N.gen
    H.after(1.5, function()
        if gen ~= N.gen then return end   -- PANIC / mod off / level change meanwhile
        N.pending = false
        local w = check()
        if w then log("lights went out, but the night could not start: " .. w); return end
        log("lights + nightfall: " .. begin(quick, S.nightfall_fade, "lights + nightfall"))
    end)
    return true, "lights out + nightfall: " .. tostring(msg) .. "; the night falls in 1.5 s"
end

-- 20: the game's own generator breakdown, then a fast nightfall (at night: only the breakdown)
local function pick_generator()
    local g = H.gamemode()
    local list = g and g.generators
    local n = 0
    if list then pcall(function() n = list:GetArrayNum() end) end
    if n == 0 then return nil, "no generator in this level" end
    local cam = H.camera()
    local best, bd, info = nil, nil, {}
    for i = 1, n do
        local gn = list[i]
        if valid(gn) then
            if gn.isBroken then return nil, "not usable now: the power is already out (a generator is broken)" end
            local d = cam and H.dist(H.loc(gn), cam) / 100 or 0
            info[#info + 1] = string.format("#%d %.0f m", i, d)
            if (S.nightfall_gen == 0 and (not bd or d < bd)) or S.nightfall_gen == i then best, bd = gn, d end
        end
    end
    if not best then return nil, string.format("generator %d does not exist (%d in this level)", S.nightfall_gen, n) end
    return best, table.concat(info, ", "), bd
end
local function run_blackout(quick)
    if N.st ~= "idle" or N.pending then return false, "a nightfall is already running" end
    if H.power_busy() then return false, "not usable now: Haunt's own power cut (scare 11) is running" end
    local gn, info, d = pick_generator()
    if not gn then return false, info end
    local why, kind = check()
    if why and kind ~= "dark" then log("blackout: the sky can't be darkened (" .. why .. "), only the breakdown") end
    gn["break"](gn)
    if not gn.isBroken then return false, "the generator did not break (nothing else changed)" end
    log(string.format("blackout: generator broken with the game's own break() at %.0f m (generators: %s)", d, info))
    if why then return true, "blackout: the base power broke down (" .. (kind == "dark" and "it is already dark" or why) .. ", so no nightfall)" end
    return true, "blackout: the base power broke down and " .. begin(quick, S.nightfall_fade20, "blackout")
end

local function end_now(test)
    if not test then return false, "test button only" end
    if N.st == "idle" then return false, "no nightfall is running" end
    if N.st == "rise" then return true, "the sunrise is already on its way" end
    N.st, N.t, N.rise, N.from, N.k0 = "rise", 0, N.rise_s or S.nightfall_rise, N.f or NIGHT, N.k or 1
    log("ended by the test button: sunrise now")
    return true, "nightfall: sunrise now"
end

function M.busy() return N.st ~= "idle" or N.pending end
function M.status(f) f:write("nightfall=" .. (N.pending and "pending" or N.st) .. "\n") end

function M.init(helpers, defs, effects)
    H = helpers
    S = H.S
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    effects.nightfall = { cost = 15, cd = 3600, stop = M.stop, run = function(args) return run_nightfall(args and args[1] == "quick") end }
    effects.nightfall_lights = { cost = 18, cd = 3600, run = function(args) return run_lights(args and args[1] == "quick") end }
    effects.blackout = { cost = 20, cd = 3600, run = function(args) return run_blackout(args and args[1] == "quick") end }
    effects.nightfall_end = { cost = 0, cd = 0, run = function(_, test) return end_now(test) end }
    local last = os.clock()
    LoopInGameThreadWithDelay(33, H.safe("nightfall", function()
        local now = os.clock()
        local dt = math.min(now - last, 0.25)
        last = now
        if N.st ~= "idle" then
            local ok, e = pcall(step, dt)
            if not ok then log("ERROR " .. tostring(e)); pcall(restore, "error") end
        end
    end))
    log("loaded (nightfall.lua): nightfall 15, nightfall_lights 18, blackout 20")
end

return M
