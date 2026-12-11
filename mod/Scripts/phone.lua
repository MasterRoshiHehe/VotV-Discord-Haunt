-- Haunt 1.9.84 (1.9.85 pickup sound + money jingles): the phone spook (user 2026-12-10, thread "Build phone ringing spook"). Loaded by main.lua after
-- camera.lua; global HAUNT_PHONE. One spook, 5 points: the red phone on the signal desk rings ph_min_s..ph_max_s
-- (30-90 s) with one outcome rolled by weight (F7 > Debug > Scare tuning > Phone spook); ph_flicker % of rings also
-- flicker the room lights with every ring. User's picks 2026-12-10: their 9 outcomes + sleep + A breath, C knock,
-- D won't stop, E flicker (add-on), F steps, G missed call.
--
-- Game facts (decompiled, build CL-18319896; files read: test/analogDScreenTest, main/mainGamemode (sleep, addPoints),
-- main/mainPlayer (lookAtComponent, sleep(None, true, true) on pass-out), objects/bed, objects/ragdoll_mattress,
-- objects/triggers/trigger_alarm, objects/door, main/lib (addPoints, setEvent)):
--  * The phone is part of the control room desk analogDScreenTest_C: audio_redphone (AudioComponent, Sound redphone,
--    att_default, x2 volume) sits on button_phone (BoxComponent, ComponentTags b/Reset) with eff_redpgoneLight (a red
--    eff_glow_red_weak glow, hidden by default) under it.
--  * The game's own call (redphoneEventTimer, 2.5 % per tick): startRinging -> lib.setEvent(true) + tryRinging, which
--    plays audio_redphone every 3.5 s until the player's camera is within 3.5 m of the desk's Sphere.
--  * The player clicks it like every desk button: playerUsedOn(player, hit, lookAtComponent) with lookAtComponent =
--    button_phone. Haunt has no hooks (docs/CRASH-AUDIT.md), so an answer = mainPlayer.lookAtComponent is
--    button_phone while the use key (E) or the left mouse button goes down (polled on the game thread, 0.1 s).
--    User 2026-12-10: answering = clicking it (walking up does not stop it).
--  * Sleep: mainGamemode:sleep(bed, dropItem, ignoreRagdoll); the mattress calls sleep(None, true, false).
--  * Money: mainGamemode:addPoints(n) (lib.addPoints: the game's points = the player's money).
--  * Base alarm: trigger_alarm_C:runTrigger(owner, 1/0) (alarm lamps + its alarm sound + lib.setEvent while on).
-- We never call lib.setEvent ourselves (saving and sleep stay allowed while it rings).
-- Every exit path (answer, time up, PANIC, mod off, level change, sleep/dream/death) runs finish(): ring sound
-- stopped, glow hidden, lamps back, alarm off, figure gone.

local M = {}
local H, S, E = nil, nil, nil
local function log(m) H.log("phone: " .. m) end
local function valid(x) return H.valid(x) end
local function rnd(a, b) return a + math.random() * (b - a) end

-- outcome id, weight setting, label (log / F7 / tests). Tier ids are run_free price groups.
M.OUT = {
    { id = "basic",   w = 13,   label = "rings, can't be answered" },
    { id = "hurt",    w = 9,    label = "answering hurts (Pain, never kills)" },
    { id = "sikke",   w = 9,    label = "Sikke says a muffled random line (hello, what, no, yes, shock it), then one of his spooks (or nothing)" },
    { id = "power",   w = 8,    label = "answering cuts the power" },
    { id = "light",   w = 8,    label = "answering switches the room light off" },
    { id = "away",    w = 8,    label = "only while they're away, stops when they open the door to it" },
    { id = "alarm",   w = 7,    label = "answering sets off the base alarm" },
    { id = "email",   w = 8,    label = "answering: a spooky email arrives" },
    { id = "sleep",   w = 6,    label = "answering: they pass out asleep" },
    { id = "breath",  w = 5,    label = "breathing on the line" },
    { id = "knock",   w = 5,    label = "callback: knocking at a door 10 s after answering" },
    { id = "nonstop", w = 4,    label = "won't stop: faster, silence, a figure behind them" },
    { id = "steps",   w = 5,    label = "footsteps come up behind them at the phone" },
    { id = "missed",  w = 5,    label = "ignored: a 'missed call' email" },
    { id = "money",   w = 2,    label = "answering: $1-100" },
    { id = "t1",      w = 1.5,  label = "answering: a random 1-2 point scare" },
    { id = "t2",      w = 1,    label = "answering: a random 3-4 point scare" },
    { id = "t3",      w = 0.6,  label = "answering: a random 5-6 point scare" },
    { id = "t4",      w = 0.3,  label = "answering: a random 7-8 point scare" },
    { id = "t5",      w = 0.15, label = "answering: a random 9-10 point scare" },
    { id = "t6",      w = 0.05, label = "answering: a random big pool scare" },
}
local TIER = { t1 = { 1, 2 }, t2 = { 3, 4 }, t3 = { 5, 6 }, t4 = { 7, 8 }, t5 = { 9, 10 }, t6 = "pool" }

M.DEFS = {
    { key = "ph_min_s",    label = "Phone: rings at least (s)", kind = "num", def = 30, min = 10, max = 120, step = 5 },
    { key = "ph_max_s",    label = "Phone: rings at most (s)", kind = "num", def = 90, min = 10, max = 180, step = 5 },
    { key = "ph_gap_s",    label = "Phone: time between rings (s, game: 3.5)", kind = "num", def = 3.5, min = 1, max = 8, step = 0.5 },
    { key = "ph_vol",      label = "Phone: ring volume", kind = "num", def = 1, min = 0.1, max = 3, step = 0.1 },
    { key = "ph_hurt",     label = "Phone: damage when answered (hurt outcome)", kind = "num", def = 10, min = 1, max = 20, step = 1 },
    { key = "ph_power_s",  label = "Phone: power cut length (s)", kind = "num", def = 20, min = 5, max = 120, step = 5 },
    { key = "ph_alarm_s",  label = "Phone: base alarm length (s)", kind = "num", def = 15, min = 3, max = 60, step = 1 },
    { key = "ph_away_m",   label = "Phone (away): they must be at least this far from the desk (m)", kind = "num", def = 10, min = 4, max = 40, step = 1 },
    { key = "ph_sk_none",  label = "Phone (Sikke): chance it's only the hello (%)", kind = "num", def = 30, min = 0, max = 100, step = 5 },
    { key = "ph_sk_vol",   label = "Phone (Sikke): hello volume", kind = "num", def = 0.5, min = 0.1, max = 2, step = 0.1 },
    { key = "ph_flicker",  label = "Phone: chance the room lights flicker with every ring (%, any outcome)", kind = "num", def = 30, min = 0, max = 100, step = 5 },
    { key = "ph_money_max", label = "Phone (money): most dollars", kind = "num", def = 100, min = 1, max = 1000, step = 10 },
    { key = "ph_money_tune", label = "Phone (money): play a happy jingle when the money comes", kind = "tog", def = 1 },
    { key = "ph_tune_vol", label = "Phone (money): jingle volume", kind = "num", def = 1, min = 0.1, max = 3, step = 0.1 },
    { key = "ph_pickup_vol", label = "Phone: pickup sound volume when answered (0 = off)", kind = "num", def = 1, min = 0, max = 3, step = 0.1 },
}
for _, o in ipairs(M.OUT) do
    M.DEFS[#M.DEFS + 1] = { key = "ph_w_" .. o.id, label = "Phone outcome weight: " .. o.label, kind = "num", def = o.w, min = 0, max = 50,
        step = o.w < 1 and 0.05 or 1 }
end

M.ORDER = { "phone" }
M.LABEL = { phone = "the phone" }
M.BOT_NAME = { phone = "The phone: the desk phone rings, anything can happen when they answer" }
M.NOT_RANDOM = {}
M.TESTS = { { id = "ph_t_info", label = "phone: find the desk phone (log)", fx = "phone_info", free = true },
            { id = "ph_t_roll", label = "phone: ring, random outcome", fx = "phone", args = { test = true } },
            { id = "ph_t_flicker", label = "phone: ring, random outcome, lights flicker with each ring", fx = "phone", args = { test = true, flicker = true } } }
for _, o in ipairs(M.OUT) do
    M.TESTS[#M.TESTS + 1] = { id = "ph_t_" .. o.id, label = "phone: " .. o.label, fx = "phone", args = { test = true, force = o.id } }
end

local FIGURE = "/Game/objects/npc/npc_insanity_genericFigure.npc_insanity_genericFigure_C"
local INS = "/Game/audio/effects/insanityAudioEvents/"
local WHISPER = INS .. "insanityVoice_whispersGeneric_Cue.insanityVoice_whispersGeneric_Cue"
local CRACKLE = INS .. "insanitySfx_crackling_Cue.insanitySfx_crackling_Cue"
-- 1.9.85 (user 2026-12-11): a receiver pickup sound on every answer, and a random one of the user's three jingles
-- (mod\assets\phone\money_*.wav, played through sikke.lua's MediaPlayer voice) when the money outcome pays.
local PICKUP = "phone_pickup.wav"   -- 1.9.94: synthesized handset lift in assets\phone (the game has no pickup sound)
local TUNES = { "money_upgrade.wav", "money_promo.wav", "money_success.wav" }
local PDIR = (((debug.getinfo(1, "S").source or ""):match("^@(.*[\\/])") or ""):gsub("[\\/]Scripts[\\/]$", "\\")) .. "assets\\phone\\"
local SPARK = "/Game/audio/effects/sparkSh_Cue.sparkSh_Cue"
local SK_LINES = { "hello", "what", "no", "no_dont", "no_long", "yes", "yeah", "yes_girl", "shock_it" }
local MISSED = {
    { "Missed call (1)", "you didn't pick up. that's fine. we'll come by instead." },
    { "Missed call (1)", "it rang for you. next time, answer." },
    { "Voicemail", "[0:41] ...breathing... [static] ...behind the door..." },
}
local SPOOKY = {
    { "re: phone", "thanks for picking up. we know where you are now." },
    { "line 2", "who else is in the base with you?" },
    { "call log", "incoming: 03:12 (no number). duration: 00:00:41. you were not alone on the line." },
    { "?", "why did you hang up" },
    { "hello", "it's me. look out the window." },
}

-------------------------------------------------------------------------------- the phone
local function desk() local d = FindFirstOf("analogDScreenTest_C"); if valid(d) then return d end end
local function phone_at(d)
    local ok, p = pcall(function() local l = d.button_phone:K2_GetComponentLocation(); return { X = l.X, Y = l.Y, Z = l.Z } end)
    if ok and p then return p end
    return H.loc(d)
end
local function addr(o) local ok, a = pcall(function() return o:GetAddress() end); return ok and a or nil end
local function glow(d, on) pcall(function() d.eff_redpgoneLight:SetVisibility(on, false) end) end
local function ring_once(d)
    pcall(function() d.audio_redphone:SetVolumeMultiplier(2 * S.ph_vol * (S.volume or 1)) end)
    pcall(function() d.audio_redphone:Play(0) end)
    glow(d, true)
    H.after(0.6, function() if M.R and valid(d) then glow(d, false) end end)
end
local function ring_stop(d) if valid(d) then pcall(function() d.audio_redphone:Stop() end); glow(d, false) end end

-- the player's room (indoorAmbienceMaster_C.currentRoom, as where.lua reads it); nil = outside / unknown
local function room()
    local r = nil
    local m = FindFirstOf("indoorAmbienceMaster_C")
    if valid(m) then pcall(function() if not m.isOutside then r = m.currentRoom:ToString() end end) end
    return r
end

-- use key / left mouse just went down while the player looks at button_phone
local KEYS = nil
local function answered(d, R)
    local p = H.player()
    if not p then return false end
    local look = false
    pcall(function() local c = p.lookAtComponent; look = valid(c) and addr(c) == addr(d.button_phone) end)
    local pc = FindFirstOf("PlayerController")
    local down = false
    if valid(pc) then
        if not KEYS then KEYS = { { KeyName = FName("E") }, { KeyName = FName("LeftMouseButton") } } end
        for _, k in ipairs(KEYS) do local ok, v = pcall(function() return pc:IsInputKeyDown(k) end); if ok and v then down = true end end
    end
    local edge = down and not R.was_down
    R.was_down = down
    local cam = H.camera()
    return look and edge and cam ~= nil and H.dist(cam, R.at) < 300   -- the game's look ray is 2 m (armLength)
end

-------------------------------------------------------------------------------- lamps near the phone (flicker)
local function groups_near(at, m)
    local out = {}
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if valid(lr) then
            local ok, hit = pcall(function()
                if not (lr.isActive and lr.hasPower) then return false end
                for i = 1, lr.lights:GetArrayNum() do local l = lr.lights[i]; if valid(l) and H.dist(H.loc(l), at) < m * 100 then return true end end
                return false
            end)
            if ok and hit then out[#out + 1] = lr end
        end
    end
    return out
end
local function switch_near(at, m)
    local best, bd = nil, m * 100
    for _, sw in ipairs(FindAllOf("lightswitch_C") or {}) do
        if valid(sw) then
            local ok, lit = pcall(function() local o = sw.objects[1]; return valid(o) and o.isActive and o.hasPower end)
            if ok and lit then local dd = H.dist(H.loc(sw), at); if dd < bd then best, bd = sw, dd end end
        end
    end
    return best, bd
end
local function doors_near(at, m)
    local out = {}
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        if valid(d) and H.dist(H.loc(d), at) < m * 100 then out[#out + 1] = { d = d, open = d.isOpened and true or false } end
    end
    return out
end
-------------------------------------------------------------------------------- run state
-- M.R = { gen, d, at, out, left, next_ring, gap, state, ... }
M.R = nil
M.gen = 0
local function finish(why)
    local R = M.R
    if not R then return end
    M.R = nil
    M.gen = M.gen + 1
    ring_stop(R.d)
    if R.groups then pcall(H.lamps_set, R.groups, true); pcall(H.lights_restore, "phone " .. why) end
    if R.alarms then for _, a in ipairs(R.alarms) do if valid(a) then pcall(function() a:runTrigger(nil, 0) end) end end; R.alarms = nil end
    log(string.format("over after %.0f s (%s; outcome %s)", os.clock() - R.t0, why, R.out))
end
-- jobs that run after the ring ended (alarm, figure) keep their own cleanup (JOBS, ended by M.stop too)
local JOBS = {}   -- { kind, a / alarms, till }
local function job_end(j)
    if j.kind == "alarm" then for _, a in ipairs(j.alarms) do if valid(a) then pcall(function() a:runTrigger(nil, 0) end) end end
    elseif j.kind == "figure" then if valid(j.a) then pcall(function() j.a:K2_DestroyActor() end) end end
    j.done = true
end
local function job(kind, t, fields)
    local j = fields or {}
    j.kind = kind; j.till = os.clock() + t
    JOBS[#JOBS + 1] = j
    H.after(t, function() if not j.done then job_end(j); log(kind .. " back to normal") end end)
    return j
end

-- the random scare of a price tier: random order, first that runs (each scare refuses itself when its night /
-- weather / place rules don't fit); none = a crackle on the line
local function tier_run(id)
    local t = TIER[id]
    local names = {}
    for n, e in pairs(E) do
        if H.free_ok(n) then
            if t == "pool" then if H.pool_only(n) then names[#names + 1] = n end
            elseif e.cost >= t[1] and e.cost <= t[2] and not H.pool_only(n) then names[#names + 1] = n end
        end
    end
    for i = #names, 2, -1 do local j = math.random(i); names[i], names[j] = names[j], names[i] end
    local tried = 0
    for _, n in ipairs(names) do
        tried = tried + 1
        local ok, msg = H.run_free(n, "phone " .. id)
        if ok then return true, string.format("random %s scare '%s' (%d tried): %s", t == "pool" and "pool" or (t[1] .. "-" .. t[2] .. " pt"), n, tried, tostring(msg)) end
        if tried >= 12 then break end
    end
    return false, string.format("no %s scare could run now (%d tried)", id, tried)
end

local function sikke_spook()
    if not HAUNT_SIKKE then return false, "sikke.lua not loaded" end
    local ids = {}
    for _, l in ipairs({ HAUNT_SIKKE.ORDER or {}, HAUNT_SIKKE.ORDER2 or {} }) do for _, n in ipairs(l) do if E[n] and H.free_ok(n) then ids[#ids + 1] = n end end end
    for i = #ids, 2, -1 do local j = math.random(i); ids[i], ids[j] = ids[j], ids[i] end
    for k, n in ipairs(ids) do
        local ok, msg = H.run_free(n, "phone sikke")
        if ok then return true, string.format("Sikke spook %s (%d tried): %s", n, k, tostring(msg)) end
        if k >= 6 then break end
    end
    return false, "no Sikke spook could run now"
end

-- what answering does, per outcome (R.at = the phone)
local PAY = {}
PAY.hurt = function(R)
    H.play_at(CRACKLE, R.at, 1, true)
    if HAUNT_HURT then HAUNT_HURT("phone", S.ph_hurt, "phone") end
    return "a shock from the receiver (Pain " .. S.ph_hurt .. ")"
end
PAY.sikke = function(R)
    local line = SK_LINES[math.random(#SK_LINES)]   -- user 2026-12-10: hello, what, no variants, yes, yeah, yes_girl, shock_it
    local ok, e = HAUNT_SIKKE.say(line, R.at, S.ph_sk_vol, false)
    if not ok then return "Sikke's '" .. line .. "' failed: " .. tostring(e) end
    if math.random(100) <= S.ph_sk_none then return "Sikke said '" .. line .. "', nothing else" end
    local g = M.gen
    H.after(rnd(3, 6), function()
        if H.blocked() then log("Sikke spook skipped: " .. tostring(H.blocked())); return end
        local ok2, m = sikke_spook(); log(m)
    end)
    return "Sikke said '" .. line .. "', a spook of his in 3-6 s"
end
PAY.power = function(R)
    local ok, m = H.power_cut(S.ph_power_s)
    H.play_at(SPARK, R.at, 1, true)
    return ok and m or ("power cut refused: " .. tostring(m))
end
PAY.light = function(R)
    local sw = switch_near(R.at, 12)
    if not sw then return "no lit room switch near the phone any more" end
    pcall(function() sw:use() end)
    return "room light switched off (the game's switch)"
end
PAY.alarm = function(R)
    local list = {}
    for _, a in ipairs(FindAllOf("trigger_alarm_C") or {}) do if valid(a) and not a.active then list[#list + 1] = a end end
    if #list == 0 then return "no base alarm to set off" end
    for _, a in ipairs(list) do pcall(function() a:runTrigger(nil, 1) end) end
    job("alarm", S.ph_alarm_s, { alarms = list })
    return string.format("base alarm on for %d s (%d trigger(s))", S.ph_alarm_s, #list)
end
PAY.email = function(R)
    H.after(rnd(2, 5), function()
        local m = SPOOKY[math.random(#SPOOKY)]
        if math.random() < 0.5 then H.email() else H.email(m[1], m[2], 8) end
    end)
    return "a spooky email in 2-5 s"
end
PAY.sleep = function(R)
    H.after(0.8, function()
        local g = H.gamemode()
        if not g or g.isSleep or g.dreaming then return end
        local ok, e = pcall(function() g:sleep(nil, true, false) end)
        log("sleep: mainGamemode:sleep(None, true, false) " .. (ok and "called" or ("failed: " .. tostring(e))))
    end)
    H.play_at(WHISPER, R.at, 0.6, true)
    return "a whisper, then they pass out asleep"
end
PAY.breath = function(R)
    H.play_at(WHISPER, R.at, 0.8, true)
    H.after(2.5, function() H.breath() end)
    return "breathing on the line"
end
PAY.knock = function(R)
    H.after(10, function() if not H.blocked() then local ok, m = H.knock(); log("callback: " .. tostring(m)) end end)
    return "silence on the line; knocking in 10 s"
end
PAY.steps = function(R)
    H.after(1, function() if not H.blocked() then local ok, m = H.stalker(); log("steps: " .. tostring(m)) end end)
    return "footsteps walk up behind them"
end
PAY.away = function(R) return "nothing on the line" end
PAY.missed = function(R) H.play_at(CRACKLE, R.at, 0.6, true); return "they answered: only static" end
PAY.money = function(R)
    local n = math.random(1, math.max(1, math.floor(S.ph_money_max)))
    local g = H.gamemode()
    local ok = g and pcall(function() g:addPoints(n) end)
    if not ok then return "addPoints failed" end
    local tune = "off"
    if S.ph_money_tune ~= 0 then
        local f = PDIR .. TUNES[math.random(#TUNES)]
        if not HAUNT_SIKKE then tune = "no jingle (sikke.lua's voice player not loaded)"
        else
            local cam = H.camera() or R.at
            H.after(0.5, function() local okt, e = HAUNT_SIKKE.say(f, cam, S.ph_tune_vol, false); if not okt then log("jingle failed: " .. tostring(e)) end end)
            tune = f:match("([^\\/]+)$")
        end
    end
    return string.format("$%d given (mainGamemode:addPoints), jingle %s", n, tune)
end
for id in pairs(TIER) do PAY[id] = function(R) local ok, m = tier_run(id); return m end end

-- outcome usable now?
local function eligible(o, d, at)
    local cam = H.camera()
    if o.id == "hurt" then return HAUNT_HURT ~= nil end
    if o.id == "sikke" then return HAUNT_SIKKE ~= nil end
    if o.id == "power" then local g = H.gamemode(); return g ~= nil and not H.power_busy() and g.usesp_light == true end
    if o.id == "light" then return switch_near(at, 12) ~= nil end
    if o.id == "away" then return cam ~= nil and H.dist(cam, at) >= S.ph_away_m * 100 end
    if o.id == "alarm" then return #(FindAllOf("trigger_alarm_C") or {}) > 0 end
    return true
end
local function roll(d, at)
    local list, sum = {}, 0
    for _, o in ipairs(M.OUT) do
        local w = tonumber(S["ph_w_" .. o.id]) or o.w
        if w > 0 and eligible(o, d, at) then list[#list + 1] = { o = o, w = w }; sum = sum + w end
    end
    if sum <= 0 then return "basic" end
    local x = math.random() * sum
    for _, e in ipairs(list) do x = x - e.w; if x <= 0 then return e.o.id end end
    return list[#list].o.id
end

-------------------------------------------------------------------------------- ticking
local function answer(R)
    local out = R.out
    if out == "basic" then log("they clicked it: it keeps ringing (can't be answered)"); return end
    if out == "nonstop" then
        if R.ns then return end
        if PICKUP and S.ph_pickup_vol > 0 and HAUNT_SIKKE then pcall(HAUNT_SIKKE.say, PDIR .. PICKUP, R.at, S.ph_pickup_vol, false) end
        R.ns = os.clock(); R.gap = 1.2; R.left = math.max(R.left, 9)
        log("won't stop: they clicked it, it rings faster")
        return
    end
    if PICKUP and S.ph_pickup_vol > 0 and HAUNT_SIKKE then pcall(HAUNT_SIKKE.say, PDIR .. PICKUP, R.at, S.ph_pickup_vol, false) end   -- the receiver lifted
    local m = "?"
    local ok, e = pcall(function() m = PAY[out](R) end)
    if not ok then m = "ERROR " .. tostring(e) end
    log("answered (" .. out .. "): " .. tostring(m))
    finish("answered")
end

local function nonstop_end(R)
    local at, cam, yaw = R.at, H.camera()
    finish("won't stop: silence")
    H.after(3, function()
        if H.blocked() then return end
        local c, y = H.camera()
        if not c then return end
        local p = H.around(c, y + 180, 150, 0)
        p.Z = H.feet_z() or (c.Z - 160)
        local a = H.spawn_facing(FIGURE, p, function(x) H.figure_setup(x, false) end)
        if valid(a) then job("figure", 15, { a = a }) end
        H.sting()
        log("won't stop: figure behind them + sting")
    end)
end

local function tick()
    local R = M.R
    if not R or R.gen ~= M.gen then return end
    local g = M.gen
    H.after(0.1, function() if M.R and M.R.gen == g then local ok, e = pcall(tick); if not ok then log("ERROR " .. tostring(e)); finish("error") end end end)
    local d = R.d
    if not valid(d) then finish("the desk is gone (level change)"); return end
    local why = H.blocked()
    if why then
        if why:find("paused") then R.last = os.clock(); return end   -- frozen while paused
        finish(why); return
    end
    local now = os.clock()
    local dt = now - (R.last or now); R.last = now
    R.left = R.left - dt
    local cam = H.camera()
    local dd = cam and H.dist(cam, R.at) or 99999
    -- outcome watchers
    if R.out == "away" then
        for _, x in ipairs(R.doors) do
            if valid(x.d) and x.d.isOpened and not x.open then finish("they opened the door to it"); return end
            if valid(x.d) then x.open = x.d.isOpened and true or false end
        end
        if dd < 400 then finish("they came back to it"); return end
    end
    if R.ns and now - R.ns > 8 then nonstop_end(R); return end
    if answered(d, R) then answer(R); return end
    if R.left <= 0 then
        local out = R.out
        finish("nobody answered")
        if out == "missed" then
            H.after(rnd(3, 8), function() local m = MISSED[math.random(#MISSED)]; H.email(m[1], m[2], 8) end)
            log("missed call email in 3-8 s")
        end
        return
    end
    if now >= R.next_ring then
        ring_once(d)
        R.next_ring = now + (R.gap or S.ph_gap_s)
        if R.groups then
            pcall(H.lamps_set, R.groups, false)
            H.after(0.35, function() if M.R == R then pcall(H.lamps_set, R.groups, true) end end)
        end
        if R.ns then R.gap = math.max(0.5, R.gap * 0.85) end
    end
end

local function start(args, fixed)
    if M.R then return false, "not usable now: the phone is already ringing" end
    local d = desk()
    if not d then return false, "not usable now: no control room desk phone in this level" end
    if not valid(d.audio_redphone) or not valid(d.button_phone) then return false, "not usable now: the desk has no phone parts" end
    local at = phone_at(d)
    local out = (args and args.force) or roll(d, at)
    if args and args.force then
        local o; for _, x in ipairs(M.OUT) do if x.id == out then o = x end end
        if not o then return false, "unknown outcome " .. tostring(out) end
        if not eligible(o, d, at) then return false, "not usable now: outcome '" .. out .. "' doesn't fit right now (see the label)" end
    end
    local len = rnd(math.min(S.ph_min_s, S.ph_max_s), math.max(S.ph_min_s, S.ph_max_s))
    M.gen = M.gen + 1
    local R = { gen = M.gen, d = d, at = at, out = out, left = len, total = len, next_ring = os.clock() + 0.2, t0 = os.clock() }
    M.R = R
    local extra = ""
    if out == "away" then R.doors = doors_near(at, 12); extra = string.format(", %d door(s) near it watched", #R.doors) end
    -- E (user 2026-12-10): a random add-on on top of any outcome, never chosen as one
    if not H.lights_busy() and math.random(100) <= ((args and args.flicker ~= nil) and (args.flicker and 100 or 0) or S.ph_flicker) then
        local gr = groups_near(at, 10)
        if #gr > 0 then R.groups = gr; H.lights_take(gr); extra = string.format(", lights flicker with each ring (%d group(s))", #gr) end
    end
    tick()
    local cam = H.camera()
    return true, string.format("the desk phone rings for %.0f s (%.0f m from them), outcome: %s%s", len, cam and H.dist(cam, at) / 100 or -1, out, extra)
end

local function info()
    local d = desk()
    if not d then return true, "no analogDScreenTest_C (control room desk) in this level" end
    local at = phone_at(d)
    local cam = H.camera()
    local can = {}
    for _, o in ipairs(M.OUT) do if eligible(o, d, at) then can[#can + 1] = o.id end end
    return true, string.format("desk phone %.1f m away, room now %s; outcomes usable now: %s", cam and H.dist(cam, at) / 100 or -1, tostring(room()), table.concat(can, " "))
end

M.EFFECTS = {
    phone      = { cost = 5, cd = 600, stop = function(why) finish(why or "stop") end, run = function(a, fixed) return start(a, fixed) end },
    phone_info = { cost = 0, cd = 0, run = function() return info() end },
}

function M.stop(why)
    finish(why or "stop")
    for _, j in ipairs(JOBS) do if not j.done then job_end(j) end end
    JOBS = {}
end
function M.busy() return M.R ~= nil end
function M.status(f) if M.R then f:write(string.format("phone=%s %d\n", M.R.out, math.max(0, math.floor(M.R.left)))) end end

local NEED = { "log", "valid", "camera", "around", "gps", "player", "after", "feet_z", "dist", "loc", "gamemode", "play_at", "asset",
    "blocked", "spawn_facing", "figure_setup", "lamps_set", "lights_busy", "lights_take", "lights_restore",
    "power_cut", "power_busy", "email", "breath", "knock", "stalker", "sting", "run_free", "free_ok", "pool_only" }
function M.init(helpers, effects)
    H = helpers
    S = H.S
    E = effects
    for _, k in ipairs(NEED) do assert(type(H[k]) == "function", "phone.lua: helper '" .. k .. "' missing") end
    for _, d in ipairs(M.DEFS) do if S[d.key] == nil then S[d.key] = d.def end end
    for id, e in pairs(M.EFFECTS) do effects[id] = e end
    log(string.format("phone spook ready (%d outcomes)", #M.OUT))
end

return M
