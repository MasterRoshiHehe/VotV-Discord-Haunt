-- Haunt: friends scare the player (Voices of the Void). UE4SS Lua mod, works with and without VR.
-- This game mod has NO network code. Scares come from:
--   * the flat menu (F7) or the VR debug menu (Haunt page: it writes the inbox file),
--   * the offline random mode,
--   * the optional Discord companion (HauntBot), which also only writes lines into the inbox file.
-- Every game call follows the game's own code (docs/DESIGN.md, docs/SCARES.md has the full list, with spoilers).
-- Files, all in %LOCALAPPDATA%\VotV\ (the game's own save folder):
--   haunt_settings.txt  key=value, autosaved on every change (flat menu, VR menu)
--   haunt_inbox.txt     one command per line: "test <id>", "panic", "fx <scare> [args] from=<who>"; read + emptied every 0.5 s
--   haunt_status.txt    Spook Points and last result, for the Discord companion's replies
--   haunt_wallets.txt   every haunter's Spook Points wallet (key=points at version day), kept across restarts
--   haunt.log           what happened and why

local VERSION = "haunt 1.9.93"

-------------------------------------------------------------------------------- files
local base = (os.getenv("LOCALAPPDATA") or ".") .. "\\VotV\\"
local SETTINGS = base .. "haunt_settings.txt"
local INBOX = base .. "haunt_inbox.txt"
local STATUSF = base .. "haunt_status.txt"
local LOGF = base .. "haunt.log"

local function log(s)
    print("[Haunt] " .. s .. "\n")
    local f = io.open(LOGF, "a")
    if f then f:write(os.date("%H:%M:%S ") .. s .. "\n"); f:close() end
end

-- Every callback the loader calls goes through safe(): an error there must never reach the loader (it would close the game).
local function safe(where, fn)
    return function(...)
        local ok, e = pcall(fn, ...)
        if not ok then pcall(log, where .. " ERROR: " .. tostring(e)) end
        return false
    end
end

-------------------------------------------------------------------------------- settings
-- One table drives the file, the flat menu and the checks. kind: tog | num | choice. The VR menu uses the same keys
-- (prefixed "haunt." in votv_controls' settings_rows.hpp).
local DEFS = {
    { key = "enabled",       label = "Haunt mod",                  kind = "tog", def = 0 },
    { key = "allow_discord", label = "Allow Discord friends",      kind = "tog", def = 1 },
    { key = "random",        label = "Random scares (no Discord)", kind = "tog", def = 0 },
    { key = "random_min",    label = "Random scares: shortest gap (min)", kind = "num", def = 12, min = 1, max = 60, step = 1 },
    { key = "random_max",    label = "Random scares: longest gap (min)",  kind = "num", def = 25, min = 1, max = 120, step = 1 },   -- 1.9.50
    { key = "surprise",      label = "Surprise mode (hide names)", kind = "tog", def = 1 },
    { key = "menu_rows",     label = "F7 menu rows shown",         kind = "num", def = 10, min = 4, max = 30, step = 1 },
    { key = "volume",        label = "Scare volume",               kind = "num", def = 1,  min = 0, max = 2, step = 0.1 },
    { key = "snd_near",      label = "Sounds nearest (m)",         kind = "num", def = 2,  min = 1, max = 20, step = 1 },
    { key = "snd_far",       label = "Sounds farthest (m)",        kind = "num", def = 25, min = 2, max = 60, step = 1 },
    -- 1.9.40 sound safety net (docs/SOUND-AUDIT.md)
    { key = "snd_loop_s",    label = "Looping sound cut after (s)",  kind = "num", def = 1.2, min = 0.3, max = 5, step = 0.1 },
    { key = "snd_max_s",     label = "Any scare sound stops after (s)", kind = "num", def = 300, min = 60, max = 900, step = 30 },
    -- 1.9.50 cupboards (user 2026-12-05: open a little louder, slam a lot louder)
    { key = "cup_open_vol",  label = "Cupboard scare: open volume (x)", kind = "num", def = 1.8, min = 1, max = 4, step = 0.1 },
    { key = "cup_slam_vol",  label = "Cupboard scare: slam volume (x)", kind = "num", def = 4, min = 1, max = 4, step = 0.1 },
    { key = "cup_slam_hit",  label = "Cupboard scare: extra bang on slam", kind = "tog", def = 1 },
    -- 1.9.42 Asmongold roach sizes (user 2026-12-05): fewer roaches = more likely bigger; huge one only when 1 is rolled
    { key = "asm_big_pct",   label = "Asmongold: big roach chance with 1 roach (%)", kind = "num", def = 60, min = 0, max = 100, step = 5 },
    { key = "asm_giant_pct", label = "Asmongold: giant share of big roaches (%)", kind = "num", def = 25, min = 0, max = 100, step = 5 },
    { key = "asm_huge_pct",  label = "Asmongold: huge roach chance with 1 roach (%)", kind = "num", def = 5, min = 0, max = 100, step = 1 },
    { key = "asm_huge_m",    label = "Asmongold: huge roach length (m)", kind = "num", def = 2, min = 0.5, max = 3, step = 0.1 },
    { key = "asm_force_huge", label = "Asmongold: always one huge roach (test)", kind = "tog", def = 0 },
    { key = "budget_max",    label = "Spook Points wallet size",   kind = "num", def = 10, min = 2, max = 40, step = 1 },
    { key = "overflow_max",  label = "Bonus points can fill the wallet up to", kind = "num", def = 20, min = 10, max = 40, step = 1 },   -- 1.9.65
    { key = "budget_refill", label = "Seconds per Spook Point",    kind = "num", def = 600, min = 30, max = 3600, step = 30 },
    { key = "big_gap",       label = "Gap between big scares (s)", kind = "num", def = 600, min = 0, max = 3600, step = 60 },
    { key = "cd_max",        label = "Longest scare cooldown (s)", kind = "num", def = 600, min = 60, max = 3600, step = 60 },   -- 1.9.65
    { key = "skip_max",      label = "Skip the wait: at most (points)", kind = "num", def = 5, min = 1, max = 20, step = 1 },   -- 1.9.65
    { key = "daily_free",    label = "Daily free scare per friend", kind = "tog", def = 1 },
    { key = "daily_free_max", label = "Daily free scare: up to (points)", kind = "num", def = 4, min = 1, max = 20, step = 1 },
    { key = "pause_x",       label = "Points come faster while paused / main menu (x)", kind = "num", def = 3, min = 1, max = 5, step = 0.5 },
    { key = "closed_x",      label = "Points come faster while the game is closed (x)", kind = "num", def = 4, min = 1, max = 8, step = 0.5 },
    { key = "price_big_from", label = "Scares above this price are cheaper", kind = "num", def = 4, min = 1, max = 20, step = 1 },
    { key = "price_big_off", label = "Scares above that: off (%)",  kind = "num", def = 50, min = 0, max = 90, step = 10 },
    { key = "streak_on",     label = "Streak bonus (3 days)",      kind = "tog", def = 1 },
    { key = "streak_pts",    label = "Streak bonus points",        kind = "num", def = 3, min = 1, max = 10, step = 1 },
    { key = "pair_on",       label = "Pair bonus",                 kind = "tog", def = 1 },
    { key = "pair_s",        label = "Pair bonus window (s)",      kind = "num", def = 30, min = 5, max = 120, step = 5 },
    { key = "pair_pts",      label = "Pair bonus points",          kind = "num", def = 1, min = 1, max = 5, step = 1 },
    { key = "panic_refund",  label = "PANIC gives points back",    kind = "tog", def = 1 },
    { key = "mission_on",    label = "Missions",                   kind = "tog", def = 1 },
    { key = "mission_min",   label = "New mission after (min)",    kind = "num", def = 20, min = 5, max = 120, step = 5 },
    { key = "mission_pay",   label = "Mission pay (x)",            kind = "num", def = 1.5, min = 0.5, max = 3, step = 0.5 },
    { key = "mission_free",  label = "Mission scare free up to (points)", kind = "num", def = 4, min = 0, max = 10, step = 1 },
    { key = "sleep_refill",  label = "Sleeping through the night refills half", kind = "tog", def = 1 },
    { key = "sleep_streak",  label = "Nights in a row refill more (50/65/80%)", kind = "tog", def = 0 },
    { key = "per_minute",    label = "Max scares per minute",      kind = "num", def = 6,  min = 1, max = 20, step = 1 },
    { key = "queue_on",      label = "Scares wait while asleep/paused", kind = "tog", def = 1 },
    { key = "queue_max",     label = "Waiting scares at most",     kind = "num", def = 5,  min = 1, max = 20, step = 1 },
    { key = "ritual_min",    label = "Ritual: friends needed",     kind = "num", def = 2, min = 2, max = 10, step = 1 },
    { key = "ritual_cd",     label = "Ritual: cooldown (min)",     kind = "num", def = 30, min = 5, max = 240, step = 5 },
    { key = "pot_discount",  label = "Pots: teamwork discount (%)", kind = "num", def = 0, min = 0, max = 50, step = 5 },
    { key = "pot_min",       label = "Pots: open for (min)",       kind = "num", def = 3, min = 1, max = 10, step = 1 },
    { key = "queue_min",     label = "Waiting scares kept (min)",  kind = "num", def = 10, min = 1, max = 120, step = 1 },
    { key = "dream_guard",   label = "Keep scares out of dreams",  kind = "tog", def = 1 },   -- 1.9.62
    { key = "dream_wake_s",  label = "Quiet after a dream (s)",    kind = "num", def = 6, min = 0, max = 30, step = 1 },
    { key = "blur_reset_s",  label = "Clear stuck screen blur after (s), 0=off", kind = "num", def = 8, min = 0, max = 60, step = 1 },   -- 1.9.76
    { key = "email_from",    label = "Email sender (0-9)",         kind = "num", def = 8, min = 0, max = 9, step = 1 },
    { key = "spawn_max",     label = "Max items placed at once",   kind = "num", def = 20, min = 1, max = 50, step = 1 },
    { key = "eyes_power_snd", label = "Scare 36 power-off sound", kind = "tog", def = 1 },
    { key = "items_gone_min", label = "Items vanish after (min) from", kind = "num", def = 5, min = 1, max = 120, step = 1 },
    { key = "items_gone_max", label = "Items vanish after (min) to, 0=stay", kind = "num", def = 60, min = 0, max = 240, step = 5 },
    -- 1.9.78 (user 2026-12-09): placed items leave in the shadow figure's smoke, with a whisper
    { key = "items_poof",     label = "Items vanish in shadow smoke", kind = "tog", def = 1 },
    { key = "items_poof_vol", label = "Item vanish whisper volume", kind = "num", def = 0.8, min = 0, max = 2, step = 0.1 },
    { key = "items_poof_s",   label = "Item vanish: fade time (s)", kind = "num", def = 1.5, min = 0.3, max = 5, step = 0.1 },
    { key = "items_poof_max", label = "Item vanish: most at once", kind = "num", def = 4, min = 1, max = 20, step = 1 },
    { key = "items_poof_puffs", label = "Item vanish: most smoke puffs per item", kind = "num", def = 8, min = 1, max = 16, step = 1 },
    { key = "flicker_mode",  label = "Flicker style",              kind = "choice", def = 0, names = { "Random", "Blinks", "Blackout", "Dying light" } },
    { key = "flicker_off_min", label = "Blackout shortest (s)",    kind = "num", def = 2,  min = 1, max = 20, step = 1 },
    { key = "flicker_off_max", label = "Blackout longest (s)",     kind = "num", def = 10, min = 1, max = 30, step = 1 },
    { key = "flicker_blinks", label = "Most blinks in a row",      kind = "num", def = 6,  min = 1, max = 12, step = 1 },
    { key = "flicker_radius", label = "Flicker reach (m)",         kind = "num", def = 25, min = 5, max = 80, step = 5 },
    { key = "figure_near",   label = "Scares 5-6 nearest (m)",     kind = "num", def = 8,  min = 3, max = 40, step = 1 },
    { key = "figure_far",    label = "Scares 5-6 farthest (m)",    kind = "num", def = 22, min = 4, max = 60, step = 1 },
    { key = "power_min",     label = "Power cut shortest (s)",     kind = "num", def = 5,  min = 2, max = 60, step = 1, hidden = "Scare 11 shortest (s)" },
    { key = "remote_volume", label = "Discord sounds volume",      kind = "num", def = 0.8, min = 0, max = 2, step = 0.1 },
    { key = "mute_discord",  label = "Mute Discord during soundboard", kind = "tog", def = 1 },
    { key = "update_notice", label = "Out-of-date notice in game", kind = "tog", def = 1 },
    { key = "voice_seconds", label = "Discord voice clip max (s)", kind = "num", def = 10, min = 3, max = 30, step = 1 },
    { key = "power_max",     label = "Power cut longest (s)",      kind = "num", def = 20, min = 2, max = 120, step = 1, hidden = "Scare 11 longest (s)" },
    { key = "lightsout_radius", label = "Lights out reach (m)",    kind = "num", def = 30, min = 5, max = 100, step = 5, hidden = "Scare 18 reach (m)" },
}
-- Scare 42 "interference" lives in interference.lua (docs/TALL-FIGURE.md, spoilers); its settings join DEFS here.
local INTERF = nil
do
    local ok, m = pcall(require, "interference")
    if not ok then
        local dir = (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "")
        ok, m = pcall(dofile, dir .. "interference.lua")
    end
    if ok and type(m) == "table" then
        INTERF = m
        for _, d in ipairs(m.DEFS) do DEFS[#DEFS + 1] = d end
    else
        print("[Haunt] interference.lua not loaded: " .. tostring(m) .. "\n")
    end
end
-- Scares 47-52 live in more.lua (1.9.14); their settings join DEFS here.
local MORE = nil
do
    local dir = (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "")
    local ok, m = pcall(dofile, dir .. "more.lua")
    if ok and type(m) == "table" then
        MORE = m
        for _, d in ipairs(m.DEFS) do DEFS[#DEFS + 1] = d end
    else
        print("[Haunt] more.lua not loaded: " .. tostring(m) .. "\n")
    end
end
-- 1.9.38 FNAF scares 61+ (fnaf.lua, docs/FNAF-FEASIBILITY.md): loaded here, before SCARE_ORDER, into a global
-- (main chunk at Lua's 200-local limit). Its scares join EFFECTS after the tease/nightfall modules (M.init).
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "fnaf.lua")
    if ok and type(m) == "table" then
        HAUNT_FNAF = m
        for _, d in ipairs(m.DEFS) do DEFS[#DEFS + 1] = d end
    else
        HAUNT_FNAF = nil
        print("[Haunt] fnaf.lua not loaded: " .. tostring(m) .. "\n")
    end
end
-- Sikke (sikke.lua, docs/SIKKE-SPOOKS.md): voice player, body, spooks, global like fnaf.lua.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "sikke.lua")
    if ok and type(m) == "table" then
        HAUNT_SIKKE = m
        for _, d in ipairs(m.DEFS) do DEFS[#DEFS + 1] = d end
    else
        HAUNT_SIKKE = nil
        print("[Haunt] sikke.lua not loaded: " .. tostring(m) .. "\n")
    end
end
-- 1.9.74 camera spooks (camera.lua, docs/CAMERA-SPOOKS.md): spooks on the player's security cameras.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "camera.lua")
    if ok and type(m) == "table" then
        HAUNT_CAM = m
        for _, d in ipairs(m.DEFS) do DEFS[#DEFS + 1] = d end
    else
        HAUNT_CAM = nil
        print("[Haunt] camera.lua not loaded: " .. tostring(m) .. "\n")
    end
end
-- 1.9.84 the phone spook (phone.lua, docs/PHONE.md): the control room desk phone rings, outcomes when they answer.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "phone.lua")
    if ok and type(m) == "table" then
        HAUNT_PHONE = m
        for _, d in ipairs(m.DEFS) do DEFS[#DEFS + 1] = d end
    else
        HAUNT_PHONE = nil
        print("[Haunt] phone.lua not loaded: " .. tostring(m) .. "\n")
    end
end
-- One on/off per scare type (fx_<name>), all on by default. Order = scare numbers in surprise mode.
local SCARE_ORDER = { "sound", "flicker", "door", "spawn", "figure", "ghost", "sting", "breath", "stalker", "switch",
                      "power", "throw", "knock", "email", "hunt", "soundboard", "voice", "lights_out", "trip", "flashlight_flicker",
                      "tip", "moved", "bang", "cupboard", "cupboards", "water", "light_on", "doorside",
                      "chase", "false_hunt", "lockdown", "storm", "dont_look", "mannequin", "ceiling", "eyes", "presence", "fog_hunt",
                      "atv_light", "atv_moved", "atv_engine", "interference", "asmongold", "rearrange", "quiet", "ritual",
                      "watcher", "vent_doll", "mimic_steps", "fake_safe", "lights_toward", "dont_move",
                      "infrasound", "red_light", "shadow_corner", "jerky", "lurker", "fake_out", "long_night", "lurker_finale" }
-- Scares 16-17 come only from Discord: the companion plays the friend's soundboard sound / voice clip at a spot
-- this mod picks. Never picked by random mode, no test button (they need a sound file from Discord).
local DISCORD_ONLY = { soundboard = true, voice = true, ritual = true }   -- 46 ritual: HauntBot's Join button
local SCARE_LABEL = { sound = "sounds", flicker = "flicker lights", door = "doors", spawn = "items appear",
    figure = "shadow figure", ghost = "ghost", sting = "jump sting", breath = "breath", stalker = "stalker",
    switch = "light switch", power = "power cut", throw = "thrown item", knock = "knocking", email = "email", hunt = "HUNT",
    soundboard = "Discord soundboard", voice = "Discord voice clips", lights_out = "lights out", trip = "trip",
    flashlight_flicker = "flashlight flicker", tip = "falling item", moved = "moved item", bang = "bang",
    cupboard = "cupboard", cupboards = "cupboards", water = "water", light_on = "light on", doorside = "door side",
    chase = "the chase", false_hunt = "false hunt", lockdown = "lockdown", storm = "storm reveal", dont_look = "don't look", mannequin = "mannequin", ceiling = "in the ceiling", eyes = "eyes in the dark", presence = "presence", fog_hunt = "fog hunt",
    atv_light = "ATV 1", atv_moved = "ATV 2", atv_engine = "ATV 3",
    interference = "interference", asmongold = "Asmongold", rearrange = "moved things", quiet = "dead quiet", ritual = "ritual",
    watcher = "watcher", vent_doll = "vent doll", mimic_steps = "copied steps", fake_safe = "fake safe",
    lights_toward = "lights toward you", dont_move = "don't move",
    infrasound = "infrasound", red_light = "red light", shadow_corner = "shadow in the corner", jerky = "jerky figure",
    lurker = "lurker", fake_out = "fake-out", long_night = "the long night", lurker_finale = "lurker finale" }
-- Scare numbers whose names surprise mode hides (16-17 are Discord's own, 24-25 cupboards were the player's idea).
local function hidden_no(i) return (i >= 5 and i <= 15) or (i >= 18 and i <= 23) or (i >= 26 and i <= 42) or (i >= 47 and i <= 120) end
-- Never picked by random mode (big ones); friends and test buttons only.
local NOT_RANDOM = { hunt = true, trip = true, chase = true, false_hunt = true, lockdown = true, storm = true, dont_look = true, mannequin = true, ceiling = true, eyes = true, presence = true, fog_hunt = true, interference = true, lurker = true, fake_out = true, long_night = true, lurker_finale = true }
if HAUNT_FNAF then   -- 1.9.38: scares 61+ continue the numbering
    for _, n in ipairs(HAUNT_FNAF.ORDER) do SCARE_ORDER[#SCARE_ORDER + 1] = n; SCARE_LABEL[n] = HAUNT_FNAF.LABEL[n] end
    for n, v in pairs(HAUNT_FNAF.NOT_RANDOM) do NOT_RANDOM[n] = v end
end
if HAUNT_SIKKE and HAUNT_SIKKE.ORDER then   -- Sikke spooks continue the numbering after fnaf.lua
    for _, n in ipairs(HAUNT_SIKKE.ORDER) do SCARE_ORDER[#SCARE_ORDER + 1] = n; SCARE_LABEL[n] = HAUNT_SIKKE.LABEL[n] end
    for n, v in pairs(HAUNT_SIKKE.NOT_RANDOM) do NOT_RANDOM[n] = v end
end
if HAUNT_CAM and HAUNT_CAM.ORDER then   -- 1.9.74 camera spooks continue the numbering after Sikke's
    for _, n in ipairs(HAUNT_CAM.ORDER) do SCARE_ORDER[#SCARE_ORDER + 1] = n; SCARE_LABEL[n] = HAUNT_CAM.LABEL[n] end
    for n, v in pairs(HAUNT_CAM.NOT_RANDOM) do NOT_RANDOM[n] = v end
end
if HAUNT_SIKKE and HAUNT_SIKKE.ORDER2 then   -- 1.9.82 later Sikke spooks, after the camera ones (numbers stay put)
    for _, n in ipairs(HAUNT_SIKKE.ORDER2) do SCARE_ORDER[#SCARE_ORDER + 1] = n; SCARE_LABEL[n] = HAUNT_SIKKE.LABEL[n] end
end
if HAUNT_PHONE then   -- 1.9.84 the phone, after every earlier number
    for _, n in ipairs(HAUNT_PHONE.ORDER) do SCARE_ORDER[#SCARE_ORDER + 1] = n; SCARE_LABEL[n] = HAUNT_PHONE.LABEL[n] end
end
if HAUNT_SIKKE and HAUNT_SIKKE.ORDER3 then   -- 1.9.87 Sikke in a chair, after the phone (numbers stay put)
    for _, n in ipairs(HAUNT_SIKKE.ORDER3) do SCARE_ORDER[#SCARE_ORDER + 1] = n; SCARE_LABEL[n] = HAUNT_SIKKE.LABEL[n] end
end
for i, n in ipairs(SCARE_ORDER) do
    DEFS[#DEFS + 1] = { key = "fx_" .. n, label = "Scare " .. i .. ": " .. SCARE_LABEL[n], kind = "tog", def = 1, scare = i }
end
local S = {}
for _, d in ipairs(DEFS) do S[d.key] = d.def end
local settings_text = nil

local function fmt(v) if v == math.floor(v) then return string.format("%d", v) end return string.format("%.2f", v) end

local function save_settings()
    local out = { "# Haunt settings (autosaved by the Haunt menu: F7 in game, or VR menu > Haunt)" }
    for _, d in ipairs(DEFS) do out[#out + 1] = d.key .. "=" .. fmt(S[d.key]) end
    out[#out + 1] = "balance=6"
    local text = table.concat(out, "\n") .. "\n"
    local f = io.open(SETTINGS, "w")
    if f then f:write(text); f:close(); settings_text = text else log("could not write " .. SETTINGS) end
end

local function load_settings(force)
    local f = io.open(SETTINGS, "r")
    if not f then if force then save_settings(); log("no settings file yet, wrote defaults to " .. SETTINGS) end return end
    local text = f:read("*a"); f:close()
    if text == settings_text then return end
    settings_text = text
    local missing = false
    local seen = {}
    for line in text:gmatch("[^\r\n]+") do
        local k, v = line:match("^%s*([%w_]+)%s*=%s*([%-%d%.]+)")
        if k and S[k] ~= nil and tonumber(v) then S[k] = tonumber(v); seen[k] = true end
    end
    for _, d in ipairs(DEFS) do if not seen[d.key] then missing = true end end
    -- 1.8.1 slow-burn balance: files from before it (no "balance=2" line) still hold the old fast defaults
    if (tonumber(text:match("balance%s*=%s*(%d+)")) or 0) < 2 then
        if S.budget_refill == 20 then S.budget_refill = 260 end
        if S.random_min == 4 then S.random_min = 12 end
        log("balance 2 (slow burn): old fast defaults moved to budget_refill=260 s, random_min=12 min (values the player set stay)")
        missing = true
    end
    -- 1.9.36 Spook Points (user 2026-12-04): 1 point per 10 min, sleep refill always half; old defaults move over
    if (tonumber(text:match("balance%s*=%s*(%d+)")) or 0) < 3 then
        if S.budget_refill == 260 or S.budget_refill == 20 then S.budget_refill = 600 end
        S.sleep_streak = 0
        log("balance 3 (Spook Points): budget_refill=" .. fmt(S.budget_refill) .. " s, sleep refill always half (sleep_streak=0)")
        missing = true
    end
    -- 1.9.61 missions pay off (user 2026-12-08): rewards 1/2/3 -> 2/3/5 (mission_pay 1 -> 1.5); a set value stays
    if (tonumber(text:match("balance%s*=%s*(%d+)")) or 0) < 4 then
        if S.mission_pay == 1 then S.mission_pay = 1.5 end
        log("balance 4 (missions pay off): mission_pay=" .. fmt(S.mission_pay) .. "x, mission scare free up to " .. fmt(S.mission_free) .. " points")
        missing = true
    end
    -- 1.9.65 (user 2026-12-08): cooldowns at most 10 min (ritual keeps its 30); pool-only cooldown 20 -> 10 min
    if (tonumber(text:match("balance%s*=%s*(%d+)")) or 0) < 5 then
        if S.pooled_cd == 20 then S.pooled_cd = 10 end
        log("balance 5 (short cooldowns): pooled_cd=" .. fmt(S.pooled_cd or 0) .. " min, scare cooldowns at most " .. fmt(S.cd_max) .. " s")
        missing = true
    end
    -- 1.9.82 (user 2026-12-10): Pain (spook damage, never kills) is on by default; files from before hold the old off
    if (tonumber(text:match("balance%s*=%s*(%d+)")) or 0) < 6 then
        if S.pain_on ~= nil then S.pain_on = 1 end
        log("balance 6 (pain on by default): pain_on=" .. fmt(S.pain_on or 0) .. ", health never below " .. fmt(S.pain_floor or 40))
        missing = true
    end
    local eff = {}
    for _, d in ipairs(DEFS) do eff[#eff + 1] = d.key .. "=" .. fmt(S[d.key]) end
    log("settings in effect: " .. table.concat(eff, " "))
    if missing then save_settings() end   -- new keys from a newer version: write them so both menus show them
end

-------------------------------------------------------------------------------- game objects
local function valid(o) return o ~= nil and type(o) == "userdata" and o.IsValid ~= nil and o:IsValid() end
-- Level-placed classes (never spawned while playing): the scan result is kept until a level change (forget_world
-- empties SCAN) or 10 min. 1.9.19: each scan costs 8-12 ms whatever the count (haunt.log 2026-12-03: door_C 57 objects
-- 12 ms, d_window_C 1 object 8 ms; one loud knock = 3 scans = 28 ms in one frame). Callers check valid() per object.
local SCAN, SCAN_KEEP = {}, { trigger_lightRoot_C = true, door_C = true, baseWindow_C = true, d_window_C = true,
    lightswitch_C = true, alarmLamp_C = true }
do  -- hitch hunt (1.9.1): every engine-wide object scan over 4 ms is logged with its time and count (also interference.lua)
    local engine_find_all = FindAllOf
    FindAllOf = function(cls)
        local c = SCAN[cls]
        if c and os.clock() - c.t < 600 then return c.r end
        local t0 = os.clock()
        local r = engine_find_all(cls)
        local ms = (os.clock() - t0) * 1000
        if ms > 4 then log(string.format("slow scan: %s, %d objects, %.0f ms%s", tostring(cls), r and #r or 0, ms, SCAN_KEEP[cls] and " (kept until level change)" or "")) end
        if SCAN_KEEP[cls] and r then SCAN[cls] = { t = os.clock(), r = r } end
        return r
    end
end
local CDO = {}
local function cdo(path) if not valid(CDO[path]) then CDO[path] = StaticFindObject(path) end return CDO[path] end
local function gps() return cdo("/Script/Engine.Default__GameplayStatics") end
local function ksl() return cdo("/Script/Engine.Default__KismetSystemLibrary") end

local ASSETS = {}
local function asset(full)   -- "/Game/x/y.y"
    local o = ASSETS[full]
    if valid(o) then return o end
    o = StaticFindObject(full)
    if not valid(o) then pcall(LoadAsset, full); o = StaticFindObject(full) end
    if valid(o) then ASSETS[full] = o return o end
    return nil
end

-- FindFirstOf walks the engine's whole object list; these are asked for many times a second, so keep each one while
-- it is still valid (a level change destroys it, then it is looked up again). 1.9.1, haunt-start hitches.
local ONE = {}
local function first(cls)
    local o = ONE[cls]
    if valid(o) then return o end
    o = FindFirstOf(cls)
    if valid(o) then ONE[cls] = o; return o end
end
local function player() return first("mainPlayer_C") end
local function gamemode() return first("mainGamemode_C") end
local function sanity() return first("ticker_lightsanity_C") end

-- Head/camera position and yaw: the PlayerCameraManager (the same point the game's own aim ray starts from).
local function camera()
    local pc = first("PlayerController")
    if not valid(pc) then return nil end
    local cm = pc.PlayerCameraManager
    if not valid(cm) then return nil end
    local l = cm:GetCameraLocation()
    local r = cm:GetCameraRotation()
    return { X = l.X, Y = l.Y, Z = l.Z }, r.Yaw
end

local function dist(a, b) local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z; return math.sqrt(dx * dx + dy * dy + dz * dz) end
local function loc(actor) local l = actor:K2_GetActorLocation(); return { X = l.X, Y = l.Y, Z = l.Z } end
local function rnd(a, b) return a + math.random() * (b - a) end
local function around(c, deg, r, dz) local a = math.rad(deg); return { X = c.X + math.cos(a) * r, Y = c.Y + math.sin(a) * r, Z = c.Z + (dz or 0) } end
local ROT0 = { Pitch = 0, Yaw = 0, Roll = 0 }

-- Run fn after sec seconds on the game thread; errors are logged, never thrown. Haunt keeps its own timer list, run by
-- one game-thread loop made at load. No UE4SS timer is made while playing:
--  * ExecuteWithDelay + ExecuteInGameThread ran Lua on UE4SS's async thread too -> Lua registry broke (friend's PANIC);
--  * ExecuteInGameThreadWithDelay re-armed from inside its own callback (eyes scare, every 0.1 s) -> heap corruption
--    crash on the user's PC 2026-12-03 00:52 (UE4SS 3.0.1).
local timers = {}
local function after(sec, fn) timers[#timers + 1] = { os.clock() + sec, fn } end
LoopInGameThreadWithDelay(50, safe("timers", function()
    if #timers == 0 then return end
    local now, due, keep = os.clock(), {}, {}
    for _, t in ipairs(timers) do if t[1] <= now then due[#due + 1] = t[2] else keep[#keep + 1] = t end end
    timers = keep   -- callbacks below add to the new list
    for _, f in ipairs(due) do safe("timer", f)() end
end))   -- 1.9.62: a dream parks the timers that were pending (FXF.dream_tick)

-- 1.9.62 dream guard (user 2026-12-08: spooks never touch a dream; what comes during one waits until it is over).
-- Global table: FXF/HELD are declared further down. on = gamemode.dreaming seen by the 0.5 s loop, quiet_till =
-- os.clock() until which the player is still getting up (leaveDream ragdolls them), parked = timers held during it.
HAUNT_DREAM = { on = false, t = 0, quiet_till = 0, parked = nil, n = 0 }
-- Why a scare can't happen right now (nil = OK). Commands are dropped, not queued.
local function blocked()
    local p, g = player(), gamemode()
    if not p or not g then return "not in a game (main menu or loading)" end
    if gps():IsGamePaused(p) then return "game is paused" end
    if HAUNT_PAUSE_MENU and HAUNT_PAUSE_MENU() then return "game is paused" end   -- 1.9.63: pause menu open while a hunt holds the game's event (not paused)
    if p.dead then return "player is dead" end
    if g.isSleep then return "player is asleep" end
    if g.dreaming then return "player is dreaming" end
    if S.dream_guard ~= 0 and os.clock() < HAUNT_DREAM.quiet_till then return "player is waking from a dream" end
    -- 1.9.11 (user): terminals, keypads, the computer, ATM, safe and other mini games no longer block or hold scares;
    -- only the game's own pause does (Esc menu and the server mini game call SetGamePaused(true)).
    return nil
end

-------------------------------------------------------------------------------- sounds
local FX = "/Game/audio/effects/"
local INS = FX .. "insanityAudioEvents/"
local SOUNDS = {
    whisper   = INS .. "insanityVoice_whispersGeneric_Cue.insanityVoice_whispersGeneric_Cue",
    footsteps = INS .. "insanityFootstepsSlow_Cue.insanityFootstepsSlow_Cue",
    scream    = INS .. "insanityVoice_screamWoman_Cue.insanityVoice_screamWoman_Cue",
    screamman = INS .. "insanityVoice_screamMan_Cue.insanityVoice_screamMan_Cue",
    sob       = INS .. "insanityVoice_sobbingWoman_Cue.insanityVoice_sobbingWoman_Cue",
    sobman    = INS .. "insanityVoice_sobbingMan_Cue.insanityVoice_sobbingMan_Cue",
    laugh     = FX .. "g_laugh_Cue.g_laugh_Cue",
    metal     = INS .. "insanitySfx_metalClings_Cue.insanitySfx_metalClings_Cue",
    snap      = INS .. "insanitySfx_snapping_Cue.insanitySfx_snapping_Cue",
    shuffle   = INS .. "insanitySfx_audioShuffle_medium_Cue.insanitySfx_audioShuffle_medium_Cue",
    crackle   = INS .. "insanitySfx_crackling_Cue.insanitySfx_crackling_Cue",
    bang      = FX .. "crematorDoorBang_cue.crematorDoorBang_cue",
}
local SOUND_NAMES = { "whisper", "footsteps", "scream", "screamman", "sob", "sobman", "laugh", "metal", "snap", "shuffle", "crackle", "bang" }
local STEP_FAST = INS .. "insanityFootstepsFast_Cue.insanityFootstepsFast_Cue"
local STEP_MED = INS .. "insanityFootstepsMedium_Cue.insanityFootstepsMedium_Cue"
local STING = INS .. "scare2_Cue.scare2_Cue"
local HEART = FX .. "heartbeat1.heartbeat1"
local KNOCK = FX .. "metalDoorKnock_Cue.metalDoorKnock_Cue"
local DOORHIT = FX .. "physics/impact/doorImpact_Cue.doorImpact_Cue"
local SPARK = FX .. "sparkSh_Cue.sparkSh_Cue"
local ATT_NEAR = "/Game/audio/misc/att_default_noAO.att_default_noAO"
local ATT_FAR = "/Game/audio/misc/att_far_noAO.att_far_noAO"
-- Test buttons only: fixed direction (deg from where the player looks, + = right) and distance (m).
local DIRS = { behind = { 180, 4 }, left = { -90, 5 }, right = { 90, 5 }, front = { 0, 6 }, far = { nil, 20 } }

-- Sounds Haunt can stop (SND.list): tracked components, stopped + destroyed when their scare ends, on PANIC, mod off
-- and by the sweep below. Chase's zombie_idle_Cue (SoundNodeLooping) once got stuck in the room (1.9.1).
-- 1.9.40 (friend's report 2026-12-04: the mannequin's concrete scrape kept playing where it stood): a looping game
-- sound (SoundWave bLooping, or a cue whose Duration is UE's INDEFINITELY_LOOPING_DURATION 10000) never ends by itself,
-- and PlaySoundAtLocation / PlaySound2D give nothing to stop. play_at / play_2d check each sound once: a looping one
-- is played as a tracked component and cut after S.snd_loop_s. Every tracked component also gets a deadline
-- (S.snd_max_s unless the caller gives one): SND.sweep (main loop) stops it then, whatever became of its scare.
local SND = { list = {}, loops = {} }
function SND.is_loop(cue)
    local k = tostring(cue:GetAddress())
    local v = SND.loops[k]
    if v == nil then
        v = false
        pcall(function() if cue.bLooping == true then v = true end end)
        pcall(function() local d = cue.Duration; if type(d) == "number" and d >= 9999 then v = true end end)
        SND.loops[k] = v
        if v then local n = "?"; pcall(function() n = cue:GetFullName() end); log("sounds: " .. n .. " loops: played as a one-shot it is cut after " .. S.snd_loop_s .. " s") end
    end
    return v
end
-- fade > 0: fade out first, then stop and destroy.
function SND.cut(comp, fade)
    if not valid(comp) then return end
    if fade and fade > 0 then
        pcall(function() comp:FadeOut(fade, 0) end)
        after(fade + 0.05, function() SND.cut(comp) end)
        return
    end
    pcall(function() comp:Stop() end)
    if valid(comp) then pcall(function() comp:K2_DestroyComponent(comp) end) end
end
-- life (s): cut then (short fade); nil = only the sweep's deadline (S.snd_max_s).
function SND.track(comp, tag, life, what)
    if not valid(comp) then return nil end
    local now = os.clock()
    SND.list[#SND.list + 1] = { comp, tag, now + (life or S.snd_max_s), what or "?", now }
    if life then after(life, function() SND.cut(comp, 0.25) end) end
    return comp
end
function SND.spawn(cue, at, vol, tag, life, pitch)
    local what = type(cue) == "string" and cue:match("([^/]+)$") or "sound"
    if type(cue) == "string" then cue = asset(cue) end
    if not valid(cue) then return nil end
    local cam = camera()
    local far = cam and dist(cam, at) > 1200
    local comp = nil
    pcall(function() comp = gps():SpawnSoundAtLocation(player(), cue, at, ROT0, S.volume * (vol or 1), pitch or 1, 0, asset(far and ATT_FAR or ATT_NEAR), nil, true) end)
    return SND.track(comp, tag, life, what)
end
function SND.spawn2d(cue, vol, tag, life, what)
    local comp = nil
    pcall(function() comp = gps():SpawnSound2D(player(), cue, S.volume * (vol or 1), 1, 0, nil, false, true) end)
    return SND.track(comp, tag, life, what or "2d sound")
end
-- tag nil = all. Logs how many were still playing.
function SND.stop(why, tag)
    local keep, n = {}, 0
    for _, e in ipairs(SND.list) do
        if tag and e[2] ~= tag then keep[#keep + 1] = e
        elseif valid(e[1]) then n = n + 1; SND.cut(e[1]) end
    end
    SND.list = keep
    log(string.format("sounds: %d stopped (%s)", n, why))
end
-- Main loop, every 0.5 s: forget finished components, stop any past its deadline (+0.5 s so its own cut goes first).
function SND.sweep()
    local now, keep = os.clock(), {}
    for _, e in ipairs(SND.list) do
        if valid(e[1]) then
            if now >= e[3] + 0.5 then
                log(string.format("sounds: watchdog stopped a %s sound still playing after %.0f s (%s)", tostring(e[2] or "?"), now - e[5], tostring(e[4])))
                SND.cut(e[1])
            else keep[#keep + 1] = e end
        end
    end
    SND.list = keep
end
-- for the modules (more.lua, reactive.lua, tease.lua): their own components join the same list (main chunk is at
-- Lua's 200-local limit, hence a global)
HAUNT_TRACK = function(comp, tag, life) return SND.track(comp, tag, life, tag) end

-- Play a sound at a world point the way the game's hallucinations do. Pitch and volume vary a little each time.
local function play_at(path, at, vol, fixed)
    local cue = asset(path)
    if not cue then return false, "sound asset not found: " .. path end
    local p = player()
    local d = 0
    local cam = camera()
    if cam then d = dist(cam, at) end
    local v = S.volume * (vol or 1) * (fixed and 1 or rnd(0.85, 1.15))
    local pitch = fixed and 1 or rnd(0.92, 1.08)
    if SND.is_loop(cue) then   -- 1.9.40: a looping sound would never end here
        local comp = nil
        pcall(function() comp = gps():SpawnSoundAtLocation(p, cue, at, ROT0, v, pitch, 0, asset(d > 1200 and ATT_FAR or ATT_NEAR), nil, true) end)
        SND.track(comp, "loop", S.snd_loop_s, path:match("([^/]+)$"))
        return true
    end
    gps():PlaySoundAtLocation(p, cue, at, ROT0, v, pitch, 0, asset(d > 1200 and ATT_FAR or ATT_NEAR), nil, nil)
    return true
end
local function play_2d(path, vol)
    local cue = asset(path)
    if not cue then return false end
    if SND.is_loop(cue) then SND.spawn2d(cue, vol, "loop", S.snd_loop_s, path:match("([^/]+)$")); return true end   -- 1.9.40
    gps():PlaySound2D(player(), cue, S.volume * (vol or 1), 1, 0, nil, nil, true)
    return true
end
local FXF = {}   -- scare functions used once (by EFFECTS): fields, not main-chunk locals (Lua's 200 limit)
-- 1.9.26 heat meter (heat.lua): "dist" / "len" factor for the current heat band, 1 without heat.lua or when quiet.
function FXF.hk(w) local h = FXF.heat; if type(h) == "table" then return h.k(w) end return 1 end
-- name: sound kind (nil = random). dir: test direction (nil = random angle all round, random distance).
FXF.sound = function(name, dir)
    name = name or SOUND_NAMES[math.random(#SOUND_NAMES)]
    local path = SOUNDS[name]
    if not path then return false, "unknown sound '" .. tostring(name) .. "'" end
    local cam, yaw = camera()
    if not cam then return false, "no camera" end
    local d = DIRS[dir]
    local ang, r
    if d then
        ang = yaw + (d[1] or math.random(0, 359))
        r = d[2] * 100
    else
        ang = math.random(0, 359)
        local lo, hi = math.min(S.snd_near, S.snd_far), math.max(S.snd_near, S.snd_far)
        r = math.max(1, rnd(lo, hi) * FXF.hk("dist")) * 100   -- 1.9.26 heat: closer when uneasy/hot
    end
    local at = around(cam, ang, r, math.random(-60, 40))
    local ok, e = play_at(path, at, 1, d ~= nil)
    if not ok then return false, e end
    return true, string.format("played %s %.1f m away, %.0f deg from where the player looks%s", name, r / 100,
        ((ang - yaw + 540) % 360) - 180, d and " (test, fixed)" or "")
end

-- Breath / whisper right at the head: 0.4-0.7 m behind, a bit to one side.
local function fx_breath(fixed)
    local cam, yaw = camera()
    if not cam then return false, "no camera" end
    local side = fixed and 160 or (math.random() < 0.5 and rnd(130, 170) or rnd(190, 230))
    local r = fixed and 50 or rnd(40, 70)
    local ok, e = play_at(SOUNDS.whisper, around(cam, yaw + side, r, rnd(-10, 10)), 0.7, fixed)
    if not ok then return false, e end
    return true, string.format("breathed %.0f cm from the head (%.0f deg)", r, ((side + 540) % 360) - 180)
end

-------------------------------------------------------------------------------- lights
-- The game's own flick() is one 0.02-0.1 s off (trigger_lightRoot 0427-06AD), too short to scare. We drive the
-- lamps the same way flick() does, for longer: every ceilingLamp_C / ambientLight_C of a light group
-- (trigger_lightRoot_C.lights / .ambs) gets setActive(false) (ceilingLamp setVis: PointLight + hum off), and at the
-- end the group's own updLig() puts every lamp back to the group's switch state (isActive). Only groups that are
-- switched on and powered are touched, so a switched-off room stays off.
local lights_busy = nil   -- groups while a pattern runs (panic puts them back)

local function lamps_set(groups, on)
    for _, lr in ipairs(groups) do
        if valid(lr) then
            if on then lr:updLig()
            else
                for i = 1, lr.lights:GetArrayNum() do local l = lr.lights[i]; if valid(l) then l:setActive(false) end end
                for i = 1, lr.ambs:GetArrayNum() do local a = lr.ambs[i]; if valid(a) then a:setActive(false) end end
            end
        end
    end
end

local function lights_restore(why)
    if not lights_busy then return end
    local g = lights_busy
    lights_busy = nil
    pcall(lamps_set, g, true)
    log("lights back on (" .. why .. ")")
end

local function lit_groups(radius_m)
    local cam = camera()
    if not cam then return {}, 0, 99999 end
    local roots = FindAllOf("trigger_lightRoot_C") or {}
    local groups, near = {}, 99999
    for _, lr in ipairs(roots) do
        if valid(lr) then
            local dd = dist(loc(lr), cam)
            near = math.min(near, dd)
            if dd < radius_m * 100 and lr.isActive and lr.hasPower then groups[#groups + 1] = lr end
        end
    end
    return groups, #roots, near
end

-- steps = { {on?, seconds}, ... }; lights come back at the end whatever happens.
local function run_lights(groups, steps, label)
    lights_busy = groups
    local k = 0
    local function step()
        if lights_busy ~= groups then return end   -- panic / another restore already ran
        k = k + 1
        local st = steps[k]
        if not st then lights_restore(label .. " done"); return end
        local ok, e = pcall(lamps_set, groups, st[1])
        if not ok then log("lights ERROR: " .. tostring(e)); lights_restore("error"); return end
        if st[2] <= 0 then step(); return end
        after(st[2], step)
    end
    step()
end

local function blinks(steps, n, weak)
    for _ = 1, n do
        steps[#steps + 1] = { false, rnd(0.05, weak and 0.25 or 0.7) }
        steps[#steps + 1] = { true, rnd(0.08, weak and 0.35 or 0.9) }
    end
end

local function nearest_lamp(groups, cam)
    local best, bd = nil, 1e9
    for _, lr in ipairs(groups) do
        for i = 1, lr.lights:GetArrayNum() do
            local l = lr.lights[i]
            if valid(l) then local d = dist(loc(l), cam); if d < bd then best, bd = l, d end end
        end
    end
    return best
end

-- Steps for one flicker in the style the Flicker page sets (also used by the flashlight flicker).
local function flicker_steps()
    local mode = S.flicker_mode
    if mode == 0 then mode = math.random(1, 3) end
    local lo, hi = math.min(S.flicker_off_min, S.flicker_off_max), math.max(S.flicker_off_min, S.flicker_off_max)
    do local hk = FXF.hk("len"); lo, hi = lo * hk, hi * hk end   -- 1.9.26 heat: longer blackouts
    local maxb = math.max(1, S.flicker_blinks)
    local steps, name, spark = {}, "", false
    if mode == 1 then
        name = "blinks"; blinks(steps, math.random(math.min(2, maxb), maxb), false)
    elseif mode == 2 then
        name = "blackout"; spark = math.random() < 0.4
        steps[#steps + 1] = { false, rnd(lo, hi) }; steps[#steps + 1] = { true, 0 }
    else
        name = "dying light"; blinks(steps, math.random(1, math.min(3, maxb)), false)
        steps[#steps + 1] = { false, rnd(lo, hi) }; blinks(steps, math.random(1, math.min(3, maxb)), true)
    end
    local total = 0
    for _, st in ipairs(steps) do total = total + st[2] end
    return steps, name, spark, total
end

FXF.flicker = function()
    if lights_busy then return false, "lights are already busy" end
    local groups, total_roots, near = lit_groups(S.flicker_radius)
    if #groups == 0 then return false, string.format("no lit light group within %d m (%d in level, nearest %.0f m)", S.flicker_radius, total_roots, near / 100) end
    local steps, name, spark, total = flicker_steps()
    local cam = camera()
    if spark then local l = nearest_lamp(groups, cam); if l then play_at(SPARK, loc(l), 1) end end
    run_lights(groups, steps, "flicker")
    return true, string.format("flicker '%s': %d light group(s) within %d m, %d steps, %.1f s%s", name, #groups,
        S.flicker_radius, #steps, total, spark and ", bulb spark" or "")
end

-- Light switch: the nearest lit group within 12 m gets the same call its wall switch makes
-- (lightswitch -> trigger.runTrigger(self, 0) -> lightRoot toggles isActive + updLig). Stays off until switched back.
FXF.switch = function()
    local groups = lit_groups(12)
    local cam = camera()
    if #groups == 0 or not cam then return false, "no lit room within 12 m" end
    table.sort(groups, function(a, b) return dist(loc(a), cam) < dist(loc(b), cam) end)
    groups[1]:runTrigger(player(), 0)
    return true, "a light switch flipped off (stays off until switched back on)"
end

-- Power cut: mainGamemode.setPower(calc, downl, coords, play, light) is the base power panel. Only the light
-- channel goes off, the others keep their state; the old light state comes back after power_min..power_max s.
-- trigger_lightRoot.powerChanged sets hasPower and, on power LOSS, isActive = false (switches off every room,
-- 0720-073A) but never switches them back on when power returns. So we save every group's isActive before the cut
-- and put it back (isActive + updLig, the group's own refresh) after power is on again. Without this the 1.2-1.4
-- power cut left all base lights off with the panel on (haunt-lights-1 log, 2026-12-02 19:12:56).
local power_busy = nil   -- { light = old light channel, rooms = { {lightRoot, isActive}, ... } }
-- 1.9.56 Sikke test (2026-12-07): setPower alone left the basement panel (powerControl_C) green with its lever up.
-- The panel's own path: press_light, then buttonsVisibility() (bulbs, lever move, lighRoots.setActive, base sockets,
-- gamemode.setPower) and playSND (its clunk), exactly what flipping the lever does (powerControl ubergraph 0C46-0C76).
-- No panel (or it throws): plain setPower as before.
FXF.panel_light = function(g, on)
    local box = first("powerControl_C")
    local ok = valid(box) and pcall(function()
        box.press_light = on
        box:playSND(on)
        box:buttonsVisibility()
    end)
    if not ok and g then g:setPower(g.usesp_calc, g.usesp_downl, g.usesp_coords, g.usesp_play, on) end
    log(string.format("power panel: light lever %s (%s)", on and "up" or "down", ok and "the panel's own switch" or "setPower only, no panel"))
end
local function power_restore(why)
    if power_busy == nil then return end
    local g = gamemode()
    local was = power_busy
    power_busy = nil
    if g and not (was.light and g.usesp_light) then FXF.panel_light(g, was.light) end
    local n = 0
    for _, r in ipairs(was.rooms) do
        if valid(r[1]) and r[2] then pcall(function() r[1].isActive = true; r[1]:updLig() end); n = n + 1 end
    end
    log(string.format("power back (%s): light channel %s, %d of %d room(s) switched back on as they were", why,
        tostring(was.light), n, #was.rooms))
end
FXF.power = function()
    local g = gamemode()
    if not g then return false, "no gamemode" end
    if power_busy ~= nil then return false, "power is already cut" end
    if not g.usesp_light then return false, "base lights are already switched off on the power panel" end
    local lo, hi = math.min(S.power_min, S.power_max), math.max(S.power_min, S.power_max)
    local t = rnd(lo, hi) * FXF.hk("len")   -- 1.9.26 heat: longer when uneasy/hot
    local rooms = {}
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if valid(lr) then rooms[#rooms + 1] = { lr, lr.isActive } end
    end
    power_busy = { light = true, rooms = rooms }
    FXF.panel_light(g, false)
    after(t, function() power_restore("timer") end)
    return true, string.format("base lights power cut for %.0f s (%d rooms saved)", t, #rooms)
end

-- Lights out: every wall switch (lightswitch_C) within lightsout_radius whose room is lit gets the game's own
-- lightswitch.use() (click sound, switch mesh flips, objects[0].runTrigger(self, 0) toggles the room). Like a real
-- flip: stays off until the player switches it back. One switch per room (two-way switches share a lightRoot).
FXF.lights_out = function()
    local cam = camera()
    if not cam then return false, "no camera" end
    local r = S.lightsout_radius * 100
    local seen, n, near = {}, 0, 0
    for _, sw in ipairs(FindAllOf("lightswitch_C") or {}) do
        if valid(sw) and dist(loc(sw), cam) <= r then
            near = near + 1
            local ok, root = pcall(function() return sw.objects[1] end)
            if ok and valid(root) and root:GetClass():GetFName():ToString() == "trigger_lightRoot_C"
                and root.isActive and root.hasPower and root.active then
                local key = root:GetAddress()
                if not seen[key] then seen[key] = true; sw:use(); n = n + 1 end
            end
        end
    end
    if n == 0 then return false, string.format("no lit room with a switch within %d m (%d switches near)", S.lightsout_radius, near) end
    return true, string.format("lights out: %d room switch(es) flipped off within %d m (stay off until switched back)", n, S.lightsout_radius)
end

-- Flashlight flicker: the player's flashlight is mainPlayer.light_R (SpotLight); the game's only writer of its
-- visibility is "Flashlight Update" (SetVisibility(flashlight)). We blink light_R the flicker page's way and end with
-- SetVisibility(player.flashlight), i.e. exactly the state the game wants now. No click sound, no battery change.
local flash_busy = nil
local function flash_restore(why)
    if not flash_busy then return end
    flash_busy = nil
    local p = player()
    if p and valid(p.light_R) then pcall(function() p.light_R:SetVisibility(p.flashlight, false) end) end
    log("flashlight back (" .. why .. "): " .. ((p and p.flashlight) and "on" or "off"))
end
local function fx_flashlight()
    local p = player()
    if flash_busy then return false, "flashlight is already flickering" end
    if not valid(p.light_R) then return false, "no flashlight light on the player" end
    if not (p.flashlight and p.light_R:IsVisible()) then return false, "flashlight off" end
    local steps, name, _, total = flicker_steps()
    local token = {}
    flash_busy = token
    local k = 0
    local function step()
        if flash_busy ~= token then return end
        k = k + 1
        local st = steps[k]
        if not st then flash_restore("pattern done"); return end
        local pl = player()
        if not pl or not pl.flashlight then flash_restore("player switched it off"); return end
        pcall(function() pl.light_R:SetVisibility(st[1], false) end)
        if st[2] <= 0 then step(); return end
        after(st[2], step)
    end
    step()
    return true, string.format("flashlight flicker '%s': %d steps, %.1f s", name, #steps, total)
end

-- Trip: the game's ragdoll key (InpActEvt_ragdoll: no activeInterface, no sittingOn, not held, not already ragdoll ->
-- ragdollMode(true, false, false)). Same checks plus: ATV, ladder, climbing, water, and ground all around
-- (8 traces down 2 m in a 0.8 m ring). Gets up with ragdollMode(false, ...) after 4-7 s, on PANIC or mod off.
local trip_busy = false
local function trip_end(why)
    if not trip_busy then return end
    trip_busy = false
    local p = player()
    if p and p.isRagdoll then pcall(function() p:ragdollMode(false, false, false) end) end
    local cam = camera()
    log("trip: up again (" .. why .. ")" .. (cam and string.format(", camera at %.0f %.0f %.0f", cam.X, cam.Y, cam.Z) or ""))
end
FXF.trip = function(fixed)
    local p = player()
    if trip_busy or p.isRagdoll then return false, "player is already lying down" end
    if not p.canRagdoll then return false, "the game does not allow falling over right now" end
    if valid(p.sittingOn) or valid(p.atv) then return false, "player is sitting or in a vehicle" end
    if valid(p.ladder) or p.isClimbing then return false, "player is on a ladder or climbing" end
    if p.inWater or p.onWater or p.underwaterPlayer then return false, "player is in water" end
    if p.held then return false, "player is being held" end
    local c = loc(p)
    local half = 90
    pcall(function() half = p.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
    for i = 0, 7 do
        local s = around(c, i * 45, 80, 0)
        local ok, blk = pcall(function()
            return ksl():LineTraceSingle(p, s, { X = s.X, Y = s.Y, Z = c.Z - half - 200 }, 0, false, {}, 0, {}, true,
                { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        end)
        if not ok or not blk then return false, string.format("no ground %d deg around the player (drop edge?)", i * 45) end
    end
    local cam = camera()
    trip_busy = true
    p:ragdollMode(true, false, false)
    log("trip: down" .. (cam and string.format(", camera was at %.0f %.0f %.0f", cam.X, cam.Y, cam.Z) or ""))
    after(1, function() local c2 = camera(); if c2 then log(string.format("trip: camera 1 s later at %.0f %.0f %.0f", c2.X, c2.Y, c2.Z)) end end)
    local t = fixed and 5 or rnd(4, 7)
    after(0.8, function() if trip_busy and HAUNT_HURT then HAUNT_HURT("trip", "trip") end end)   -- 1.9.75 pain (off by default)
    after(t, function() trip_end("timer") end)
    return true, string.format("trip: fell over, up again in %.0f s", t)
end

-------------------------------------------------------------------------------- doors, knocks, items, throw
-- Doors: only plain base doors (no story trigger, keypad, jam or superClosed), never within 3 m of the player.
local function plain_doors(cam, min_cm, max_cm)
    local list = {}
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        if valid(d) and d.active and not d.isMoving and not d.jammed and not d.superClosed
            and not valid(d.trigger_opened) and not valid(d.trigger_closed) and d.passlocks:GetArrayNum() == 0 then
            local dd = dist(loc(d), cam)
            if dd >= min_cm and dd <= max_cm then list[#list + 1] = { d, dd } end
        end
    end
    return list
end

local function fx_door()
    local cam = camera()
    if not cam then return false, "no camera" end
    local list = plain_doors(cam, 300, 2000)
    if #list == 0 then return false, "no plain door between 3 and 20 m" end
    local pick = list[math.random(#list)]
    local d, dd = pick[1], pick[2]
    if d.isOpened then d:doorClose(false); return true, string.format("slammed a door shut %.0f m away", dd / 100) end
    d:doorOpen(false); return true, string.format("opened a door %.0f m away", dd / 100)
end

-- Knocking at a door (any door_C within 30 m, it only plays sounds there). 1.9.84: no doorbell any more (user 2026-12-10).
FXF.knock = function(fixed)
    local cam = camera()
    if not cam then return false, "no camera" end
    local best, bd = nil, 3001
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        if valid(d) then local dd = dist(loc(d), cam); if dd >= 150 and dd < bd then best, bd = d, dd end end
    end
    if not best then return false, "no door within 30 m" end
    local at = loc(best)
    local kind = fixed and 1 or math.random(1, 2)
    local n = fixed and 3 or math.random(2, 4)
    local path = kind == 1 and KNOCK or DOORHIT
    for i = 0, n - 1 do after(0.05 + i * rnd(0.3, 0.55), function() play_at(path, at, 1, fixed) end) end
    return true, string.format("%d knocks at a door %.0f m away", n, bd / 100)
end

-- Items from the game's prop table (list_props rows), via the spawn menu path. Only player-sized ones (1.9.5, user:
-- small items were tame): the ghost prop and the two store mannequins (prop_mannequin_C / _1, "mokujin").
local ITEMS = { "ghostprop_0", "mann1", "mann2" }
local spawned = {}
local last_item = nil
-- 1.9.41 (user 2026-12-04: items placed behind the player could not be moved or used). Cause: they come from the game's
-- spawnPropThroughGamemode (a real prop_C), then Haunt called StaticMesh:SetSimulatePhysics(false). prop_C.lookAt only
-- answers for a prop that simulates physics or is frozen/sleeping (dumps objects/prop.txt), so the player could never
-- look at, grab or use it. Now the game's own setPropProps(static=false, frozen=false, active=true, sleeping): a sleeping
-- prop stands still like the game's placed props and wakes into a normal physics prop when grabbed (playerGrabbed_pre ->
-- awakeUnfreeze -> init -> SetSimulatePhysics(true)) or bumped (hit). setIgnoreSave(true): mainGamemode.saveObjects
-- skips it (never in the save) and mainPlayer "Add Object To Free Hotbar Slot" refuses it (can't be pocketed, where it
-- would outlive its vanish timer). A field, not a main-chunk local (200-local limit).
FXF.scare_prop = function(v, sleeping)
    local how = "setPropProps"
    if not pcall(function() v:setPropProps(false, false, true, sleeping and true or false) end) then
        how = "SetSimulatePhysics"; pcall(function() v.StaticMesh:SetSimulatePhysics(not sleeping) end)
    end
    if not pcall(function() v:setIgnoreSave(true) end) then pcall(function() v.ignoreSav = true end) end
    local nm, ig, sl = "?", nil, nil
    pcall(function() nm = v.name:ToString() end)
    pcall(function() ig = v.ignoreSav end); pcall(function() sl = v.sleep end)
    log(string.format("scare item %s is a normal game prop now (%s): sleeping=%s until touched, ignoreSave=%s (not saved, not pocketable)",
        tostring(nm), how, tostring(sl), tostring(ig)))
end
-- Is the player holding / carrying it with the game's grab (or, should the game ever allow it, in a hand)?
FXF.prop_held = function(a)
    local p = player()
    if not p then return false end
    local adr = a:GetAddress()
    for _, k in ipairs({ "grabbing_actor", "holdingActor_main", "holdingActor_offHand" }) do
        local ok, h = pcall(function() return p[k] end)
        if ok and valid(h) and h:GetAddress() == adr then return true, k end
    end
    return false
end
-- 1.9.78 (user 2026-12-09: "when the items spawned despawn after a while, make sure they use that shadowman fog effect
-- and a spooky shadow sound"). Game facts (dumps CL-18319896):
--  * npc_insanity_genericFigure.dissolve() (the shadow man): Activate() on 11 eff_dissolveDustSmoke particle components
--    on its body + TL_dissolve fading its material, then K2_DestroyActor. It has no vanish sound of its own; its only
--    sound is insanityVoice_whispersGeneric_Cue at its eyes (timer_whisper), so that whisper is the vanish sound.
--  * insanityProp_C.dissolve() (the game's own vanishing prop, a prop_C like ours): per StaticMesh material slot it reads
--    the "tex" texture (CreateDynamicMaterialInstance of the slot's material, K2_GetTextureParameterValue), swaps the
--    slot to a dynamic mat_object_dissolve with that "tex", then TL_dissolve drives
--    SetScalarParameterValueOnMaterials("opacity") and K2_DestroyActor when it ends.
-- Haunt: the same material fade (opacity 1 -> 0 over items_poof_s, 0.05 s steps on Haunt's timer loop), the figure's
-- smoke spawned as one-shot emitters across the item's bounds (SpawnEmitterAtLocation, auto-destroy; Deactivate()d
-- after the fade so nothing lingers), the whisper through play_at (sound safety net). The item is frozen, without
-- collision, and let go first if held. At most items_poof_max at once (more = removed plainly). kill = how the caller
-- removes it (mannequins keep gamemode.mannDest). Every path ends in kill(a) exactly once.
FXF.POOF_DUST = "/Game/particles/eff_dissolveDustSmoke.eff_dissolveDustSmoke"
FXF.POOF_MAT = "/Game/materials/basic/mat_object_dissolve.mat_object_dissolve"
FXF.poofs = 0
FXF.poof = function(a, why, kill)
    kill = kill or function(x) x:K2_DestroyActor() end
    why = tostring(why or "item")
    if not valid(a) then return false end
    if S.items_poof == 0 then pcall(kill, a); log(why .. ": removed (shadow smoke is off)"); return false end
    if FXF.poofs >= S.items_poof_max then
        pcall(kill, a); log(string.format("%s: removed plainly, %d items already vanishing (max %d)", why, FXF.poofs, S.items_poof_max))
        return false
    end
    FXF.poofs = FXF.poofs + 1
    local done, fx_list, mats, puffs = false, {}, 0, 0
    local function finish(how)
        if done then return end
        done = true
        FXF.poofs = math.max(0, FXF.poofs - 1)
        for _, c in ipairs(fx_list) do if valid(c) then pcall(function() c:Deactivate() end) end end
        if valid(a) then pcall(kill, a) end
        log(string.format("%s: vanished in shadow smoke (%s; %d puffs, %d material(s) faded)", why, how, puffs, mats))
    end
    local ok, err = pcall(function()
        if FXF.prop_held(a) then pcall(function() player():dropGrabObject() end) end
        local sm = nil
        pcall(function() sm = a.StaticMesh end)
        if valid(sm) then pcall(function() sm:SetSimulatePhysics(false) end) end
        pcall(function() a:SetActorEnableCollision(false) end)
        -- where: the item's bounds (fallback: its location, 20 cm box)
        local o, e = {}, {}
        pcall(function() a:GetActorBounds(false, o, e, false) end)
        if not (o.X and e.X and e.Y and e.Z) then
            local l = loc(a); o = { X = l.X, Y = l.Y, Z = l.Z }; e = { X = 20, Y = 20, Z = 20 }
        end
        -- fade the item's own look (insanityProp_C.dissolve)
        local base = asset(FXF.POOF_MAT)
        if valid(sm) and base then
            local kml = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary")
            local n = 0
            pcall(function() n = sm:GetNumMaterials() end)
            for i = 0, math.min(n, 8) - 1 do
                pcall(function()
                    local src = sm:GetMaterial(i)
                    local tex = nil
                    if valid(src) and valid(kml) then
                        pcall(function() local tmp = kml:CreateDynamicMaterialInstance(a, src, FName("None"), 0); tex = tmp:K2_GetTextureParameterValue(FName("tex")) end)
                    end
                    local mid = sm:CreateDynamicMaterialInstance(i, base, FName("None"))
                    if valid(mid) then
                        if valid(tex) then mid:SetTextureParameterValue(FName("tex"), tex) end
                        mats = mats + 1
                    end
                end)
            end
            if mats > 0 then pcall(function() sm:SetScalarParameterValueOnMaterials(FName("opacity"), 1) end) end
        end
        -- the shadow man's smoke across the item (one puff per ~30 cm of size, 3..items_poof_puffs)
        local fx = asset(FXF.POOF_DUST)
        if fx then
            local size = math.max(e.X, e.Y, e.Z) * 2
            local k = math.max(1, math.min(S.items_poof_puffs, math.max(3, math.floor(size / 30 + 0.5))))
            for i = 1, k do
                local p = i == 1 and { X = o.X, Y = o.Y, Z = o.Z } or
                    { X = o.X + rnd(-0.8, 0.8) * e.X, Y = o.Y + rnd(-0.8, 0.8) * e.Y, Z = o.Z + rnd(-0.8, 0.8) * e.Z }
                local okc, c = pcall(function() return gps():SpawnEmitterAtLocation(player(), fx, p, ROT0, { X = 1, Y = 1, Z = 1 }, true, 0, true) end)
                if okc then puffs = puffs + 1; if valid(c) then fx_list[#fx_list + 1] = c end end
            end
        end
        -- the shadow man's whisper
        if S.items_poof_vol > 0 then play_at(SOUNDS.whisper, { X = o.X, Y = o.Y, Z = o.Z + math.min(e.Z, 60) }, S.items_poof_vol) end
        if mats == 0 then after(0.15, function() if valid(a) then pcall(function() a:SetActorHiddenInGame(true) end) end end) end
        local t0, life = os.clock(), math.max(0.3, S.items_poof_s)
        local function step()
            if done then return end
            if not valid(a) then finish("gone early"); return end
            local f = (os.clock() - t0) / life
            if f >= 1 then finish(string.format("%.1f s fade", life)); return end
            if mats > 0 and valid(sm) then pcall(function() sm:SetScalarParameterValueOnMaterials(FName("opacity"), 1 - f) end) end
            after(0.05, step)
        end
        after(0.05, step)
    end)
    if not ok then log(why .. ": shadow smoke failed (" .. tostring(err) .. "), removed plainly"); finish("error") end
    return true
end
-- A placed item vanishes again after a random 5-60 min (menu). Not while the player holds it (checked every 5 s).
-- 1.9.78: in the shadow figure's smoke (FXF.poof), not a plain K2_DestroyActor.
-- shortcut: the timer lives only in this game session; an item saved and loaded again stays. Track it in a file if that matters.
local function vanish_later(a)
    if S.items_gone_max <= 0 then return end
    local lo, hi = math.min(S.items_gone_min, S.items_gone_max), math.max(S.items_gone_min, S.items_gone_max)
    local mins = rnd(lo, hi)
    local told = false
    local function go()
        if not valid(a) then return end
        -- 1.9.41: never pulled out of the player's hands: wait (every 5 s) until they let go, then vanish
        local held, how = FXF.prop_held(a)
        if held then
            if not told then told = true; log("a placed item's time is up but the player is carrying it (" .. how .. "): it vanishes once let go") end
            after(5, go); return
        end
        -- a mannequin's ReceiveDestroyed adds 0.1 to gamemode.mannDest (the game's own mannequin event): put it back
        FXF.poof(a, "a placed item's time is up", function(x)
            local g = gamemode()
            local before = g and g.mannDest
            x:K2_DestroyActor()
            if g and before then g.mannDest = before end
        end)
    end
    after(mins * 60, go)
end
-- Player-sized items stand upright on the floor under `to`, turned to face_at, as the game's sleeping props: still
-- until the player grabs or bumps them, then normal physics props (1.9.41). Floor = first hit tracing down from 0.5 m above `to`.
local function stand_item(item, to, face_at)
    local hit, C = {}, { R = 0, G = 0, B = 0, A = 0 }
    local ok, blk = pcall(function()
        return ksl():LineTraceSingle(player(), { X = to.X, Y = to.Y, Z = to.Z + 50 }, { X = to.X, Y = to.Y, Z = to.Z - 400 }, 0, false, {}, 0, hit, true, C, C, 0)
    end)
    if ok and blk and hit.Location then to = { X = to.X, Y = to.Y, Z = hit.Location.Z + 1 } end
    local h = math.atan(face_at.Y - to.Y, face_at.X - to.X) / 2
    local out = {}
    gamemode():spawnPropThroughGamemode(FName(item), { Rotation = { X = 0, Y = 0, Z = math.sin(h), W = math.cos(h) }, Translation = to, Scale3D = { X = 1, Y = 1, Z = 1 } }, 1, out)
    local n = 0
    for _, v in pairs(out) do
        if valid(v) then
            FXF.scare_prop(v, true)   -- 1.9.41: was SetSimulatePhysics(false) = could not be grabbed or used
            spawned[#spawned + 1] = v; vanish_later(v); n = n + 1
        end
    end
    return n > 0, ok and blk
end
FXF.spawn = function(fixed)
    local alive = {}
    for _, a in ipairs(spawned) do if valid(a) then alive[#alive + 1] = a end end
    spawned = alive
    if #spawned >= S.spawn_max then return false, string.format("%d placed items still around (max %d)", #spawned, S.spawn_max) end
    local item
    repeat item = ITEMS[math.random(#ITEMS)] until item ~= last_item or #ITEMS == 1
    last_item = item
    local cam, yaw = camera()
    local p, g = player(), gamemode()
    if not cam then return false, "no camera" end
    local ang = yaw + 180 + (fixed and 0 or rnd(-70, 70))
    local r = fixed and 200 or rnd(150, 350)
    local to = around(cam, ang, r, -60)
    -- not inside a wall: trace from the eyes, stop 40 cm before anything in the way
    local hit = {}
    local ok, blk = pcall(function()
        return ksl():LineTraceSingle(p, cam, to, 0, false, {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
    end)
    if ok and blk and hit.Location then
        local hd = dist(cam, hit.Location)
        if hd < 110 then return false, "a wall is right behind the player" end
        r = hd - 60   -- room for a player-sized item
        to = around(cam, ang, r, -60)
    end
    local placed, floor = stand_item(item, to, cam)
    if not placed then return false, item .. " could not be spawned" end
    return true, string.format("placed %s %.1f m behind-ish, facing the player (floor %s)", item, r / 100, floor and "found" or "not found")
end

-- Scare 28 (docs/SCARES.md): an item from the same list appears on the far side of a closed door near the player.
-- The side is plain geometry: door_C's root sits in the middle of the doorway; of its forward/right axes, the one the
-- player is furthest along is the doorway's normal, and the item goes 1.5 m along it on the other side. It must be
-- hidden (the line from the eyes is blocked) and the spot must be free (trace from the doorway). Vanishes like scare 4.
FXF.doorside = function()
    local alive = {}
    for _, a in ipairs(spawned) do if valid(a) then alive[#alive + 1] = a end end
    spawned = alive
    if #spawned >= S.spawn_max then return false, string.format("%d placed items still around (max %d)", #spawned, S.spawn_max) end
    local cam = camera()
    local p, g = player(), gamemode()
    if not cam then return false, "no camera" end
    local function blocked_between(a, b)
        local hit = {}
        local ok, blk = pcall(function()
            return ksl():LineTraceSingle(p, a, b, 0, false, {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        end)
        return ok and blk
    end
    local doors = {}
    for _, e in ipairs(plain_doors(cam, 150, 1200)) do if not e[1].isOpened then doors[#doors + 1] = e end end
    if #doors == 0 then return false, "no closed plain door between 1.5 and 12 m" end
    for i = #doors, 2, -1 do local j = math.random(i); doors[i], doors[j] = doors[j], doors[i] end
    for _, e in ipairs(doors) do
        local d = e[1]
        local c = loc(d)
        local best, side = nil, 0
        for _, ax in ipairs({ d:GetActorForwardVector(), d:GetActorRightVector() }) do
            local s2 = (cam.X - c.X) * ax.X + (cam.Y - c.Y) * ax.Y
            if math.abs(s2) > math.abs(side) then best, side = { X = ax.X, Y = ax.Y }, s2 end
        end
        if best and math.abs(side) >= 60 then
            local k = side > 0 and -1 or 1
            local inner = { X = c.X + best.X * k * 30, Y = c.Y + best.Y * k * 30, Z = c.Z + 60 }
            local to = { X = c.X + best.X * k * 150, Y = c.Y + best.Y * k * 150, Z = c.Z + 60 }
            if blocked_between(cam, to) and not blocked_between(inner, to) then
                local item
                repeat item = ITEMS[math.random(#ITEMS)] until item ~= last_item or #ITEMS == 1
                last_item = item
                if not stand_item(item, to, c) then return false, item .. " could not be spawned" end   -- faces the door
                return true, string.format("placed %s behind a closed door %.0f m away (player %.1f m on the other side)", item, e[2] / 100, math.abs(side) / 100)
            end
        end
    end
    return false, string.format("%d closed door(s) near, none with a hidden free spot behind it", #doors)
end

-- Thrown item: a loose physics prop 1.5-6 m away gets a push sideways and up (never at the player).
FXF.throw = function()
    local cam = camera()
    if not cam then return false, "no camera" end
    local cands = {}
    for _, pr in ipairs(FindAllOf("prop_C") or {}) do
        if valid(pr) then
            local ok, l = pcall(loc, pr)
            if ok then
                local dd = dist(l, cam)
                if dd > 150 and dd < 600 then
                    local m = pr.StaticMesh
                    if valid(m) and m:IsSimulatingPhysics(FName("None")) then cands[#cands + 1] = { pr, m, l, dd } end
                end
            end
        end
    end
    if #cands == 0 then return false, "no loose item 1.5-6 m away" end
    local c = cands[math.random(#cands)]
    -- direction: away from the line to the player (sideways), random side, plus up
    local dx, dy = c[3].X - cam.X, c[3].Y - cam.Y
    local len = math.max(1, math.sqrt(dx * dx + dy * dy))
    local side = math.random() < 0.5 and 1 or -1
    local sx, sy = -dy / len * side, dx / len * side
    local speed = rnd(350, 650)
    c[2]:AddImpulse({ X = (sx * 0.8 + dx / len * 0.2) * speed, Y = (sy * 0.8 + dy / len * 0.2) * speed, Z = rnd(150, 300) }, FName("None"), true)
    return true, string.format("threw an item %.1f m away (%.0f cm/s)", c[4] / 100, speed)
end

-------------------------------------------------------------------------------- cupboards and lockers (1.6.0)
-- Two kinds of openable furniture, each moved only through the game's own functions:
--  * locker_C (+ locker_personal_C): open(opened) is the game's own toggle (sound, door timeline; the close sound
--    plays when the closing timeline ends). Skipped: locker_death_C, crowbar-locked (closed), planked (blockedBy),
--    story lockers (head spawns lockerguy, triggerOnOpen/triggerKey run a story trigger), a door still moving.
--  * prop_swinger_C hinged doors (kitchen cupboards in kitchen_C/breakroomCounter, fridge, microwave): open(false)
--    is what the game does when the player grabs one (frees the hinge, open sound); the player then swings it with
--    torque. We swing it with an angular impulse along getAxis() (as the game's damage path does). When it swings
--    back shut, the game's own tick latches it with close() and its close sound (dot of mirrorAxis/forward >= 0.999).
--    Only isLockable, unlocked, sounding swingers of the classes below; never the one the player holds.
-- 1.9.50: opening plays the door's own open sound x cup_open_vol, a slam its close sound x cup_slam_vol (both for 4 s,
-- then back, also on PANIC / mod off) plus, if cup_slam_hit, the game's door impact sound at the door as it shuts
-- (UE caps one sound's volume at 4x, so the extra bang is what makes a slam really loud).
-- Nothing is locked or left stuck: a door is only ever opened or pushed shut.
local SWING_OK = { prop_swinger_C = true, prop_fridgeDoor_C = true, prop_fridgeDoor2_C = true, prop_microwaveDoor_C = true }
local cup_gen = 0          -- bumped by PANIC / mod off: pending slams then do nothing
local cup_loud = {}        -- { AudioComponent, original volume }
local swing_sign = {}      -- per door address: impulse sign that opens it (learned on the first push)
local function cname(a) return a:GetClass():GetFName():ToString() end
local function held_addr() local a = nil; pcall(function() a = player().grabbing_actor; a = valid(a) and a:GetAddress() or nil end); return a end

local function cup_restore(why)
    cup_gen = cup_gen + 1
    if #cup_loud == 0 then return end
    for _, l in ipairs(cup_loud) do if valid(l[1]) then pcall(function() l[1]:SetVolumeMultiplier(l[2]) end) end end
    log(string.format("cupboards: %d slam volume(s) put back (%s)", #cup_loud, why))
    cup_loud = {}
end
local function louder(comp, k)
    if not valid(comp) or not k or k <= 1 then return end
    for _, l in ipairs(cup_loud) do
        if valid(l[1]) and l[1]:GetAddress() == comp:GetAddress() then   -- already louder (locker: one sound for both)
            if k > l[3] then l[3] = k; comp:SetVolumeMultiplier(l[2] * k) end
            return
        end
    end
    local v = comp.VolumeMultiplier
    local e = { comp, v, k }
    cup_loud[#cup_loud + 1] = e
    comp:SetVolumeMultiplier(v * k)
    after(4, function()
        for i, l in ipairs(cup_loud) do if l == e then table.remove(cup_loud, i); if valid(comp) then comp:SetVolumeMultiplier(v) end; return end end
    end)
end

-- 1 = shut (the game's own latch test), lower = further open.
local function swing_closed(sw)
    local ax = sw.axis
    local f = (ax == 0 and "GetUpVector") or (ax == 1 and "GetRightVector") or "GetForwardVector"
    local a, b = sw.mirrorAxis, sw.forward
    local u, v = a[f](a), b[f](b)
    return u.X * v.X + u.Y * v.Y + u.Z * v.Z
end
-- Push a hinged door open or shut. Which sign opens it isn't stored anywhere, so the first push is checked 0.15 s
-- later and pushed the other way (twice as hard) if the door didn't move the right way; the sign is remembered.
local function swing(sw, to_closed, speed)
    local m, key = sw.StaticMesh, sw:GetAddress()
    local s = swing_sign[key] or 1
    if to_closed then s = -s end
    local ax = sw:getAxis()
    local function push(k) if not valid(m) then return end m:AddAngularImpulseInDegrees({ X = ax.X * speed * k, Y = ax.Y * speed * k, Z = ax.Z * speed * k }, FName("None"), true) end
    local c0 = swing_closed(sw)
    push(s)
    after(0.15, function()
        if not valid(sw) then return end
        local c1 = swing_closed(sw)
        local good = (to_closed and c1 > c0 + 0.002) or (not to_closed and c1 < c0 - 0.002)
        if good then swing_sign[key] = to_closed and -s or s
        else push(-2 * s); swing_sign[key] = to_closed and s or -s end
        log(string.format("cupboard %s %s: shut-ness %.3f -> %.3f after 0.15 s, %s", cname(sw), to_closed and "slam" or "open",
            c0, c1, good and "first push went the right way" or "pushed the other way"))
        after(1.5, function()
            if valid(sw) then log(string.format("cupboard %s 1.6 s later: shut-ness %.3f, latched %s", cname(sw), swing_closed(sw), tostring(not sw.opened))) end
        end)
    end)
end

local function cupboards_near(cam, max_cm)
    local list, held = {}, held_addr()
    for _, lk in ipairs(FindAllOf("locker_C") or {}) do
        if valid(lk) then
            local ok, good = pcall(function()
                return cname(lk) ~= "locker_death_C" and not lk.closed and lk.blockedBy == 0 and not lk.head
                    and not valid(lk.triggerOnOpen) and lk.triggerKey:ToString() == "None" and not lk.a:IsPlaying()
            end)
            if ok and good then
                local dd = dist(loc(lk), cam)
                if dd > 100 and dd <= max_cm then list[#list + 1] = { kind = "locker", a = lk, d = dd } end
            end
        end
    end
    for _, sw in ipairs(FindAllOf("prop_swinger_C") or {}) do
        if valid(sw) then
            local ok, good = pcall(function()
                return SWING_OK[cname(sw)] and sw.isLockable and not sw.locked and sw.hasSound and valid(sw.StaticMesh)
                    and sw:GetAddress() ~= held
            end)
            if ok and good then
                local dd = dist(loc(sw), cam)
                if dd > 100 and dd <= max_cm then list[#list + 1] = { kind = "swing", a = sw, d = dd } end
            end
        end
    end
    return list
end

local function slam(it)
    local a = it.a
    if it.kind == "locker" then
        if not a.opened then return end
        louder(a.audio, S.cup_slam_vol); a:open(false)
    else
        if not a.opened or swing_closed(a) > 0.99 then return end
        louder(a.audio_close, S.cup_slam_vol); swing(a, true, 450)
    end
    if S.cup_slam_hit ~= 0 then   -- one-shot (play_at), at the door when it hits the frame
        local gen = cup_gen
        after(it.kind == "locker" and 0.4 or 0.15, function()
            if gen == cup_gen and valid(a) then pcall(function() play_at(DOORHIT, loc(a), 2, true) end) end
        end)
    end
end
-- Closed: opens it (and slams it again slam_after s later, if given). Open: slams it. Returns "opened"/"slammed".
local function cup_act(it, slam_after)
    local a, gen = it.a, cup_gen
    local is_open = (it.kind == "locker" and a.opened) or (it.kind == "swing" and a.opened and swing_closed(a) <= 0.99)
    if is_open then slam(it); return "slammed" end
    if it.kind == "locker" then louder(a.audio, S.cup_open_vol); a:open(true)
    else louder(a.audio_open, S.cup_open_vol); a:open(false); swing(a, false, 220) end
    if slam_after then after(slam_after, function() if gen == cup_gen and valid(a) then slam(it) end end) end
    return "opened"
end

local function fx_cupboards(many, fixed)
    local cam = camera()
    if not cam then return false, "no camera" end
    local list = cupboards_near(cam, 1500)
    if #list == 0 then return false, "no cupboard or locker within 15 m that may move" end
    table.sort(list, function(x, y) return x.d < y.d end)   -- closest first (user: always the closest one)
    if not many then
        local it = list[1]
        local what = cup_act(it, (fixed or math.random() < 0.5) and rnd(1.5, 3.5) or nil)
        return true, string.format("%s a %s %.1f m away (%d movable within 15 m)", what, cname(it.a), it.d / 100, #list)
    end
    if #list < 2 then return false, "only 1 cupboard or locker within 15 m (the single one still works)" end
    local n = math.min(#list, fixed and 4 or math.random(3, 6))
    local t, gen = 0, cup_gen
    for i = 1, n do
        local it = list[i]
        after(t + 0.05, function() if gen == cup_gen and valid(it.a) then cup_act(it, rnd(1.2, 2.5)) end end)
        t = t + rnd(0.5, 1.4)
    end
    return true, string.format("%d cupboards/lockers within 15 m go off over %.1f s (%d movable)", n, t, #list)
end

-------------------------------------------------------------------------------- scares 21-23 (1.6.0, docs/SCARES.md)
local function feet_z()
    local p = player(); local half = 90
    pcall(function() half = p.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
    return loc(p).Z - half
end
-- Loose physics props (not held, not attached to anything such as a fridge door or a cupboard door).
local function loose_props(cam, min_cm, max_cm)
    local out, held = {}, held_addr()
    for _, pr in ipairs(FindAllOf("prop_C") or {}) do
        if valid(pr) then
            local ok, l = pcall(loc, pr)
            if ok then
                local dd = dist(l, cam)
                if dd > min_cm and dd < max_cm then
                    local ok2, good = pcall(function()
                        local m = pr.StaticMesh
                        return valid(m) and m:IsSimulatingPhysics(FName("None")) and pr:GetAddress() ~= held
                            and not valid(pr:GetAttachParentActor())
                    end)
                    if ok2 and good then out[#out + 1] = { pr, pr.StaticMesh, l, dd } end
                end
            end
        end
    end
    return out
end

-- 21: an item resting 0.6-2.3 m above the floor, 1.5-7 m away, gets a gentle push toward the player's side.
FXF.tip = function()
    local cam = camera()
    if not cam then return false, "no camera" end
    local fz = feet_z()
    local c = {}
    for _, x in ipairs(loose_props(cam, 150, 700)) do
        local h = x[3].Z - fz
        if h >= 60 and h <= 230 then x[5] = h; c[#c + 1] = x end
    end
    if #c == 0 then return false, "no loose item on a shelf or table 1.5-7 m away" end
    local x = c[math.random(#c)]
    local ang = math.atan(cam.Y - x[3].Y, cam.X - x[3].X) + math.rad(rnd(-35, 35))
    local sp = rnd(110, 170)
    x[2]:AddImpulse({ X = math.cos(ang) * sp, Y = math.sin(ang) * sp, Z = 40 }, FName("None"), true)
    return true, string.format("pushed %s off something %.1f m up, %.1f m away (%.0f cm/s)", cname(x[1]), x[5] / 100, x[4] / 100, sp)
end

-- 22: an item behind the player that isn't on screen is turned (and slid a little if nothing is in the way).
FXF.moved = function()
    local cam, yaw = camera()
    if not cam then return false, "no camera" end
    local c = {}
    for _, x in ipairs(loose_props(cam, 150, 800)) do
        local a = math.deg(math.atan(x[3].Y - cam.Y, x[3].X - cam.X))
        local off = math.abs(((a - yaw + 540) % 360) - 180)
        local seen = false
        pcall(function() seen = x[1]:WasRecentlyRendered(0.2) end)
        if off > 110 and not seen then c[#c + 1] = x end
    end
    if #c == 0 then return false, "no loose item behind the player, out of view, 1.5-8 m away" end
    local x = c[math.random(#c)]
    local pr, l = x[1], x[3]
    local r = pr:K2_GetActorRotation()
    local turn = (math.random() < 0.5 and -1 or 1) * rnd(70, 160)
    local da = math.random() * 2 * math.pi
    local slide = rnd(25, 50)
    local to = { X = l.X + math.cos(da) * (slide + 30), Y = l.Y + math.sin(da) * (slide + 30), Z = l.Z }
    local blk = true
    pcall(function()
        blk = ksl():LineTraceSingle(player(), l, to, 0, false, { pr }, 0, {}, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
    end)
    if blk then slide = 0 end
    local nl = { X = l.X + math.cos(da) * slide, Y = l.Y + math.sin(da) * slide, Z = l.Z + 3 }
    pr:K2_SetActorLocationAndRotation(nl, { Pitch = r.Pitch, Yaw = r.Yaw + turn, Roll = r.Roll }, false, {}, true)
    pcall(function()
        x[2]:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None"))
        x[2]:SetPhysicsAngularVelocityInDegrees({ X = 0, Y = 0, Z = 0 }, false, FName("None"))
    end)
    return true, string.format("moved %s %.1f m behind: turned %.0f deg, slid %.0f cm%s", cname(pr), x[4] / 100, turn, slide,
        blk and " (no room to slide)" or "")
end

-- 23: 1-3 bangs 8-18 m away at a spot with a wall between it and the player (line trace blocked).
local BANGS = { SOUNDS.bang, DOORHIT, SOUNDS.metal }
FXF.bang = function(fixed)
    local cam = camera()
    if not cam then return false, "no camera" end
    local p = player()
    for _ = 1, 12 do
        local r = rnd(800, 1800)
        local at = around(cam, math.random(0, 359), r, rnd(0, 50))
        local hit = {}
        local ok, blk = pcall(function()
            return ksl():LineTraceSingle(p, cam, at, 0, false, {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        end)
        if ok and blk and hit.Location and dist(cam, hit.Location) >= 200 then
            local snd = BANGS[math.random(#BANGS)]
            local n = fixed and 2 or math.random(1, 3)
            local t = 0
            for _ = 1, n do after(t + 0.05, function() play_at(snd, at, 1.4, fixed) end); t = t + rnd(0.35, 0.7) end
            return true, string.format("%d bang(s) %.0f m away behind a wall (wall at %.1f m)", n, r / 100, dist(cam, hit.Location) / 100)
        end
    end
    return false, "no spot 8-18 m away with a wall in between"
end

-------------------------------------------------------------------------------- scares 26-27 (1.7.0, docs/SCARES.md)
-- Things Haunt switched on, so PANIC / mod off can switch them back off (only if they are still on).
local turned_on = {}   -- { kind = "water"|"light", a = actor, off = function }
local function on_restore(why)
    local n = 0
    for _, t in ipairs(turned_on) do if valid(t.a) then local ok, did = pcall(t.off); if ok and did then n = n + 1 end end end
    if #turned_on > 0 then log(string.format("%d thing(s) Haunt switched on put back off of %d (%s)", n, #turned_on, why)) end
    turned_on = {}
end

-- 26: a tap that is off, up to 20 m away (also right next to the player: friend at a shower got "0 in range" with the old 3 m minimum, 1.9.2), turns on with the game's own toggle (the same state + refresh the player's
-- use action sets, without its 2D click): sink_C.isOn + updIsOn(), prop_shower_C.running_cold + updWater() (only
-- useType 0, like the game), faucet_C.active + upd(). Stays on until the player turns it off.
local WATER = {
    { cls = "sink_C", is_on = function(a) return a.isOn end, set = function(a, v) a.isOn = v; a:updIsOn() end },
    { cls = "prop_shower_C", ok = function(a) return a.useType == 0 end, is_on = function(a) return a.running_cold end,
      set = function(a, v) a.running_cold = v; a:updWater() end },
    { cls = "faucet_C", is_on = function(a) return a.active end, set = function(a, v) a.active = v; a:upd() end },
}
FXF.water = function()
    local cam = camera()
    if not cam then return false, "no camera" end
    local c, seen = {}, 0
    for _, w in ipairs(WATER) do
        for _, a in ipairs(FindAllOf(w.cls) or {}) do
            if valid(a) and cname(a) == w.cls then
                local okd, d = pcall(function() return dist(loc(a), cam) end)
                if okd and d <= 2000 then
                    seen = seen + 1
                    local ok, good = pcall(function() return (not w.ok or w.ok(a)) and not w.is_on(a) end)
                    if ok and good then c[#c + 1] = { w, a, d } end
                end
            end
        end
    end
    if #c == 0 then return false, string.format("no tap that is off within 20 m (%d taps in range, all on)", seen) end
    local x = c[math.random(#c)]
    local w, a = x[1], x[2]
    w.set(a, true)
    turned_on[#turned_on + 1] = { kind = "water", a = a, off = function() if w.is_on(a) then w.set(a, false); return true end end }
    return true, string.format("%s %.1f m away turned on (stays on until switched off; %d candidates)", w.cls, x[3] / 100, #c)
end

-- 27: a dark room's wall switch 8-25 m away gets the game's own lightswitch.use() (click, switch flips, the room's
-- lightRoot toggles on), i.e. scare 18 the other way round. Only rooms with power. Stays on like a real flip.
FXF.light_on = function()
    local cam = camera()
    if not cam then return false, "no camera" end
    local c, seen = {}, {}
    for _, sw in ipairs(FindAllOf("lightswitch_C") or {}) do
        if valid(sw) then
            local okd, d = pcall(function() return dist(loc(sw), cam) end)
            if okd and d >= 800 and d <= 2500 then
                local ok, root = pcall(function() return sw.objects[1] end)
                if ok and valid(root) and cname(root) == "trigger_lightRoot_C" then
                    local key = root:GetAddress()
                    local ok2, dark = pcall(function() return not root.isActive and root.hasPower and root.active end)
                    if ok2 and dark and not seen[key] then seen[key] = true; c[#c + 1] = { sw, root, d } end
                end
            end
        end
    end
    if #c == 0 then return false, "no dark room with power and a switch 8-25 m away" end
    local x = c[math.random(#c)]
    local sw, root = x[1], x[2]
    sw:use()
    turned_on[#turned_on + 1] = { kind = "light", a = sw, off = function() if valid(root) and root.isActive then sw:use(); return true end end }
    return true, string.format("a dark room's light switched on %.1f m away (%d dark rooms in range)", x[3] / 100, #c)
end

-------------------------------------------------------------------------------- the game's hallucinations
-- ticker_lightsanity_C is the game's sanity system. Its figures / ghost (npc_insanity_*) appear, whisper, move and
-- dissolve on their own (they never hurt). The game spawns them with BeginDeferredActorSpawnFromClass(self, Class,
-- Transform, AdjustIfPossibleButAlwaysSpawn) about 100 m away; we use the same call closer so they get seen.
local FIGURE = "/Game/objects/npc/npc_insanity_genericFigure.npc_insanity_genericFigure_C"
local KEL = "/Game/objects/npc/npc_insanity_genericKel.npc_insanity_genericKel_C"
local GHOST = "/Game/objects/npc/npc_insanity_ghost.npc_insanity_ghost_C"

-- Follows a spawned figure / ghost every 0.5 s for up to 60 s. Figure: when it dissolves (seen up close), the game's
-- jump sting without sanity loss. Ghost: fades (disappear()) after the player looked at it for about 1.5 s.
local function watch_npc(a, ghost, quiet)
    local t, looked = 0, 0
    local function tick()
        if not valid(a) then return end
        t = t + 0.5
        if ghost then
            if a.disappeared then return end
            local cam, yaw = camera()
            if cam then
                local l = loc(a)
                local d = dist(cam, l)
                local off = math.abs(((math.deg(math.atan(l.Y - cam.Y, l.X - cam.X)) - yaw + 540) % 360) - 180)
                if d < 2000 and off < 35 then looked = looked + 0.5 end
            end
            if looked >= 1.5 or t >= 60 then pcall(function() a:disappear() end); log("ghost faded (" .. (t >= 60 and "time" or "seen") .. ")"); return end
        else
            if a.dissolved then
                if not quiet then pcall(HAUNT_BLUR.pulse, "figure dissolved") end
                log("figure dissolved after " .. t .. " s")
                return
            end
            if t >= 60 then pcall(function() a:dissolve() end); log("figure dissolved (time)"); return end
        end
        after(0.5, tick)
    end
    after(0.5, tick)
end

local function spawn_npc(path, near_m, far_m, ang_fixed, quiet)
    local ls = sanity()
    if ls and not ls.rule_entities then return false, "the game's 'entities' rule is off in this save" end
    local cls = asset(path)
    if not cls then return false, "class not found: " .. path end
    local cam, yaw = camera()
    local p = player()
    if not cam or not p then return false, "no camera" end
    local feet = loc(p)
    local ang, r, at, seen_spot
    -- Random spot (any angle, random distance in range). Up to 12 tries for one the player could see from here
    -- (clear line from the eyes to the figure's head height), so it isn't hidden behind a wall.
    for try = 1, (ang_fixed and 1 or 12) do
        ang = ang_fixed and (yaw + ang_fixed) or math.random(0, 359)
        r = rnd(near_m, far_m) * 100
        at = around({ X = cam.X, Y = cam.Y, Z = feet.Z + 20 }, ang, r, 0)
        local ok, blk = pcall(function()
            return ksl():LineTraceSingle(p, cam, { X = at.X, Y = at.Y, Z = feet.Z + 150 }, 0, false, {}, 0, {}, true,
                { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        end)
        seen_spot = ok and not blk
        if seen_spot then break end
    end
    local face = math.deg(math.atan(cam.Y - at.Y, cam.X - at.X))
    local half = math.rad(face) / 2
    local tr = { Rotation = { X = 0, Y = 0, Z = math.sin(half), W = math.cos(half) }, Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a = gps():BeginDeferredActorSpawnFromClass(p, cls, tr, 2, nil)
    if valid(a) and path ~= GHOST then
        -- npc_insanity_genericFigure.timer_dissolve (every 0.5 s) dissolves the figure at once while the game's
        -- insanity eventTier < disappearBelowTier (2): a sane player never saw it (proved 2026-12-02). 0 = stays until
        -- seen within dissolveDistance (10 m) or it walks up to the player. No camera yank (spawnPlayerFocusOnDissolve,
        -- bad in VR) and no sanity loss on dissolve (scarePlayerOnDissolve): Haunt plays its own sting instead.
        pcall(function() a.disappearBelowTier = 0; a.spawnPlayerFocusOnDissolve = false; a.scarePlayerOnDissolve = false end)
        -- 1.9.19: genericFigure defaults randomMove = True: BeginPlay MoveTo(player, 200) and its OnFail / OnSuccess
        -- call dissolve() (0275/029F). No path = gone at once (haunt.log 03:39:54: 14 m away, behind the player,
        -- "figure dissolved after 0.5 s"). Scare 5 is a figure that stands and watches (SCARES.md), like Kel (False).
        pcall(function() a.randomMove = false end)
    end
    if valid(a) then gps():FinishSpawningActor(a, tr) end
    if valid(a) and path == GHOST then
        -- npc_insanity_ghost.timer_disappear (1 s) makes it vanish at once while eventTier < 2 (hard-coded); stop that
        -- timer and fade it the game's way (disappear()) once the player has looked at it for a moment.
        pcall(function() ksl():K2_ClearTimer(a, "timer_disappear") end)
    end
    if valid(a) then watch_npc(a, path == GHOST, quiet) end
    if not valid(a) then
        if ls and path ~= GHOST then ls:trySpawnFigure(1.0, cls); return true, "figure placed by the game's own spawner (far)" end
        if ls then ls:trySpawnGhost(1.0); return true, "ghost placed by the game's own spawner (far)" end
        return false, "spawn failed"
    end
    return true, string.format("%s at %.0f m, %.0f deg from view%s", path:match("([%w_]+)_C$") or "npc", r / 100, ((ang - yaw + 540) % 360) - 180,
        seen_spot and ", in sight" or ", behind cover")
end

local function npc_range()
    local k = FXF.hk("dist")   -- 1.9.26 heat: closer when uneasy/hot, never under 3 m
    return math.max(3, math.min(S.figure_near, S.figure_far) * k), math.max(3, math.max(S.figure_near, S.figure_far) * k)
end
FXF.figure = function(fixed)
    local lo, hi = npc_range()
    return spawn_npc((not fixed and math.random() < 0.35) and KEL or FIGURE, fixed and math.max(3, 12 * FXF.hk("dist")) or lo, fixed and math.max(3, 12 * FXF.hk("dist")) or hi, fixed and 0 or nil)
end
FXF.ghost = function(fixed)
    local lo, hi = npc_range()
    return spawn_npc(GHOST, fixed and math.max(3, 8 * FXF.hk("dist")) or lo, fixed and math.max(3, 8 * FXF.hk("dist")) or hi, fixed and 30 or nil)
end

-- Jump sting: the game's scare(Sub) = sanity -= Sub, scare2_Cue 2D, screen pulse. Sub 0 = no sanity lost.
-- 1.9.76 blur watchdog (docs/BLUR-AUDIT.md). scare() plays TL_scareAnim; only its Update writes the pp_sanity "scare"
-- parameter (dynmat, the blurry dark screen edges), its Finished writes nothing and nothing else in the game resets it.
-- A pulse whose timeline stops early stays on until a load makes a new ticker. Every Haunt pulse goes through pulse();
-- tick() puts "scare" back to its value from before Haunt's pulse once blur_reset_s passed and the timeline is done.
-- Global table, not main-chunk locals (Lua's 200 limit).
HAUNT_BLUR = { last = nil, base = 0, why = nil }
function HAUNT_BLUR.ticker()   -- the game's own one (gamemode.obj_tickerInsanity), like its figures use
    local g = gamemode()
    local ls = g and g.obj_tickerInsanity
    if valid(ls) then return ls end
    return sanity()
end
function HAUNT_BLUR.pulse(why)
    local B, ls = HAUNT_BLUR, HAUNT_BLUR.ticker()
    if not ls then return false end
    if not B.last then   -- resting value, read only while no pulse is playing
        local ok, v = pcall(function() if not ls.TL_scareAnim:IsPlaying() then return ls.dynmat:K2_GetScalarParameterValue(FName("scare")) end end)
        if ok and type(v) == "number" then B.base = v end
    end
    ls:scare(0)
    B.last, B.why = os.clock(), why
    return true
end
function HAUNT_BLUR.tick()
    local B = HAUNT_BLUR
    if not B.last then return end
    local wait, lim = os.clock() - B.last, S.blur_reset_s or 8
    if lim <= 0 then B.last = nil; return end
    if wait < lim then return end
    local p = player()
    if p and gps():IsGamePaused(p) then return end   -- a paused timeline is not stuck
    local ls = B.ticker()
    if not ls then B.last = nil; return end
    local ok, playing, v = pcall(function() return ls.TL_scareAnim:IsPlaying(), ls.dynmat:K2_GetScalarParameterValue(FName("scare")) end)
    if not ok or type(v) ~= "number" then log("blur watchdog: could not read the screen pulse (" .. tostring(playing) .. ")"); B.last = nil; return end
    if playing and wait < 3 * lim then return end   -- still running: give it time
    if math.abs(v - B.base) > 0.01 then
        pcall(function() if playing then ls.TL_scareAnim:Stop() end; ls.dynmat:SetScalarParameterValue(FName("scare"), B.base) end)
        log(string.format("blur watchdog: screen pulse still at %.2f %.0f s after Haunt's last pulse (%s), timeline %s, limit %g s: put back to %.2f (its value before the pulse)",
            v, wait, tostring(B.why), playing and "still playing" or "stopped", lim, B.base))
    end
    B.last = nil
end

local function fx_sting()
    if HAUNT_BLUR.pulse("jump sting") then return true, "jump sting (game's scare, no sanity lost)" end
    play_2d(STING, 1)
    return true, "jump sting (sound only, sanity system not running)"
end

-- Stalker: footsteps start far away and walk up to right behind the player, then silence.
local stalker_busy = false
local function stalk(steps_n, from_m, to_m, total_s, on_done)
    local cam, yaw = camera()
    if not cam then return false end
    stalker_busy = true
    local ang = yaw + 180 + rnd(-50, 50)
    for i = 0, steps_n - 1 do
        local f = i / math.max(1, steps_n - 1)
        local r = (from_m + (to_m - from_m) * f) * 100
        local path = f < 0.4 and STEP_MED or STEP_FAST
        after(0.1 + total_s * f, function()
            local c, y = camera()
            if not c or not stalker_busy then return end
            ang = ang + rnd(-8, 8)   -- follows the player as they turn a little
            play_at(path, around(c, ang, r, -120), 0.6 + 0.6 * f)
            if i == steps_n - 1 then stalker_busy = false; if on_done then on_done() end end
        end)
    end
    return true
end
FXF.stalker = function(fixed)
    if stalker_busy then return false, "already stalking" end
    local hl, hd = FXF.hk("len"), FXF.hk("dist")   -- 1.9.26 heat: longer, more steps, ends closer
    local n = math.floor((fixed and 6 or math.random(5, 8)) * hl + 0.5)
    local t = (fixed and 7 or rnd(6, 11)) * hl
    stalk(n, fixed and 15 or rnd(12, 22), math.max(0.5, (fixed and 1.2 or rnd(0.8, 1.6)) * hd), t,
        function() if math.random() < 0.5 or fixed then after(rnd(0.8, 2), function() fx_breath(fixed) end) end end)
    return true, string.format("stalker: %d steps over %.0f s, ends right behind", n, t)
end

-- Email from "nobody" (lib_C.addEmail(pfp, enum_emailChars, topic, text, ctx); the game passes None + 8 for a blank sender).
local EMAILS = {
    { "i see you", "you left the light on." }, { "behind", "don't turn around." }, { "...", "who are you talking to?" },
    { "re: signal", "it heard you." }, { "night shift", "you are not alone in the base tonight." },
    { "hello?", "can you open the door? it's cold out here." }, { "?", "why did you lock it" },
    { "fw: fw: fw:", "it was here before you." },
}
local last_email = nil
-- Sender (1.9.8): the game's email sender is enum_emailChars, 10 fixed names (DisplayNameMap of the enum asset):
-- 0 Dr_Bao, 1 Prof_Lea, 2 Auto, 3 Dr_Max, 4 Dr_Ken, 5 Dr_Ena, 6 Dr_Ula, 7 Dr_Ler, 8 user, 9 Dr_Noa. Avatars as the game
-- uses them: Bao = textures/ui/pfp (daynightCycle, drone), Max/Ken/Ena = list_emailCharacters; the rest none.
-- topic/text given = a friend's own email (HauntBot's /haunt-email); from = sender 0-9 (nil = the menu's default).
local function fx_email(topic, text, from)
    local lib = StaticFindObject("/Game/main/lib.Default__lib_C")
    if not valid(lib) then return false, "game library not loaded" end
    from = math.floor(tonumber(from) or S.email_from)
    if from < 0 or from > 9 then from = 8 end
    local pfp = ({ [0] = "/Game/textures/ui/pfp.pfp", [3] = "/Game/textures/ui/tex_avaMax.tex_avaMax",   -- no new chunk local (200 limit)
        [4] = "/Game/textures/ui/tex_avaKen.tex_avaKen", [5] = "/Game/textures/ui/tex_avaEna.tex_avaEna" })[from]
    pfp = pfp and asset(pfp) or nil
    if topic then
        lib:addEmail(pfp, from, FText(topic), FText(text or ""), player())
        return true, "email '" .. topic .. "' (a friend's own words)"
    end
    local i
    repeat i = math.random(#EMAILS) until i ~= last_email or #EMAILS == 1
    last_email = i
    lib:addEmail(pfp, from, FText(EMAILS[i][1]), FText(EMAILS[i][2]), player())
    return true, "email '" .. EMAILS[i][1] .. "'"
end

-------------------------------------------------------------------------------- HUNT
-- About 20-30 s: lights stutter, a heartbeat that speeds up, footsteps closing in, a blackout, then the lights
-- come back with a figure standing close in front, the jump sting, and silence. Never hurts the player.
local hunt_busy = false
local loud_knock   -- set in the big scares block below
-- fake = False hunt (scare 30): the same build-up, no figure, no sting; later loud knocks at a real door or window.
local function hunt_run(fixed, fake, follow)   -- follow: fake only, runs instead of the knocks (58 fake-out)
    if hunt_busy then return false, "a hunt is already running" end
    if lights_busy then return false, "lights are busy" end
    hunt_busy = true
    local T = (fixed and 20 or rnd(18, 28)) * (1 + (FXF.hk("len") - 1) * 0.5)   -- 1.9.26 heat: longer build-up
    local groups = lit_groups(S.flicker_radius)
    local steps, t = {}, 0
    while t < T - 3 do
        local off, on = rnd(0.05, 0.5), rnd(0.15, 1.6)
        steps[#steps + 1] = { false, off }; steps[#steps + 1] = { true, on }
        t = t + off + on
    end
    steps[#steps + 1] = { false, 2.5 }                  -- blackout before the reveal
    steps[#steps + 1] = { true, 0 }
    if #groups > 0 then run_lights(groups, steps, "hunt") end
    local beat, bt = 1.1, 0.3
    while bt < T do
        local v = 0.5 + 0.5 * bt / T
        after(bt, function() if hunt_busy then play_2d(HEART, v) end end)
        beat = math.max(0.45, beat * 0.93); bt = bt + beat
    end
    -- 1.9.31 caught/safe (caught.lua): the steps come from a hunter that walks in and can be hidden from
    if fake or not (FXF.caught and FXF.caught.hunt_start(t + 2.4, fixed, function(v, why) FXF.hunt_verdict(v, why) end)) then
        stalk(math.floor(T / 2.2), 25, 2.5, T - 4, nil)
    end
    after(t + 2.4, function()   -- just before the lights come back
        if not hunt_busy or fake then return end
        local v, why = nil, nil
        if FXF.caught then v, why = FXF.caught.hunt_end() end   -- 1.9.31: hidden at the end = no figure, no sting
        if v == "safe" then hunt_busy = false; FXF.hunt_end_v(v, why); return end
        if v == "caught" then FXF.hunt_end_v(v, why) end
        spawn_npc(math.random() < 0.5 and FIGURE or KEL, math.max(2, 3 * FXF.hk("dist")), math.max(2.5, 4.5 * FXF.hk("dist")), 0, true)
    end)
    after(t + 2.6, function()
        if not hunt_busy then return end
        hunt_busy = false
        if fake then
            local wait = fixed and 8 or rnd(20, 40)
            log(string.format("false hunt over, knocks in %.0f s", wait))
            after(wait, function()
                if S.enabled == 0 and not fixed then return end
                if follow then pcall(follow); return end
                local ok, m = loud_knock(fixed); log("false hunt: " .. tostring(m))
            end)
            return
        end
        fx_sting()
        log("hunt over")
    end)
    return true, string.format("%s started: %.0f s, %d light group(s)", fake and "false hunt" or "HUNT", t + 2.6, #groups), t + 2.6
end
local function fx_hunt(fixed) local ok, m = hunt_run(fixed, false); return ok, m end
FXF.false_hunt = function(fixed) local ok, m = hunt_run(fixed, true); return ok, m end

-------------------------------------------------------------------------------- big scares 29-38 (1.8.0, docs/HUNT-RESEARCH.md, spoilers)
-- One big scare at a time (`big`). Everything they spawn, jam or switch is listed and put back by big_end()
-- (normal end, PANIC, mod off). None of them damages the player or moves the camera.
-- 1.9.24: also exported for more.lua (scares 47-60 got nil for these four since 1.9.14: "error" on every try)
local trace, indoors, spawn_facing, figure_setup
local big_end, big_running, fx_chase, fx_lockdown, fx_storm, fx_dont_look, fx_mannequin, fx_ceiling, fx_eyes, fx_presence, fx_fog_hunt   -- exported from the block below (Lua allows only 200 locals in the main chunk)
do
local CORPSE = "/Game/objects/npc/npc_insanity_corpse.npc_insanity_corpse_C"
local EYER = "/Game/objects/eyer.eyer_C"
local VENT_STEP = FX .. "physics/footsteps/footstepVent_Cue.footstepVent_Cue"
local METAL_BREAK = FX .. "physics/break/break_metal_1.break_metal_1"
local SCRAPE = FX .. "physics/scrape/concrete_scrape.concrete_scrape"
local MOAN = "/Game/audio/newsounds/effects/zombie_idle_Cue.zombie_idle_Cue"
local PARANORMAL = "/Game/objects/components/comp_paranormal.comp_paranormal_C"
local METAL_FX = "/Game/particles/eff_metalBreak.eff_metalBreak"
local C0 = { R = 0, G = 0, B = 0, A = 0 }

local big = nil          -- name of the big scare running
local big_token = nil    -- changes on every start/end, so old timers of an ended scare do nothing
local big_actors = {}    -- { a = actor, kill = function or nil }
local jammed_doors = {}  -- doors this mod jammed
local alarm_lamps = {}   -- { lamp, was_active }

local function dnc() local g = gamemode(); if g and valid(g.daynightCycle) then return g.daynightCycle end end
local function view_off(cam, yaw, l) return math.abs(((math.deg(math.atan(l.Y - cam.Y, l.X - cam.X)) - yaw + 540) % 360) - 180) end
local function hdist(a, b) local dx, dy = a.X - b.X, a.Y - b.Y; return math.sqrt(dx * dx + dy * dy) end
trace = function(a, b)
    local hit = {}
    local ok, blk = pcall(function() return ksl():LineTraceSingle(player(), a, b, 0, false, {}, 0, hit, true, C0, C0, 0) end)
    return ok and blk, hit.Location
end
local function yaw_quat(deg) local h = math.rad(deg) / 2; return { X = 0, Y = 0, Z = math.sin(h), W = math.cos(h) } end
local function face_yaw(from, to) return math.deg(math.atan(to.Y - from.Y, to.X - from.X)) end

local function big_kill(e)
    if not valid(e.a) then return end
    if e.kill then pcall(e.kill, e.a) else pcall(function() e.a:K2_DestroyActor() end) end
end
-- forget = the level is gone (main menu / another save): drop the lists, touch nothing in the world.
big_end = function(why, forget)
    if forget then
        local had = big
        big = nil; big_token = {}; big_actors = {}; jammed_doors = {}; alarm_lamps = {}; SND.list = {}
        return had
    end
    if not big and #big_actors == 0 and #jammed_doors == 0 and #alarm_lamps == 0 then return end
    local name = big or "?"
    big = nil; big_token = {}
    for _, e in ipairs(big_actors) do big_kill(e) end
    big_actors = {}
    SND.stop(name .. " " .. why, "big")
    local n = 0
    for _, d in ipairs(jammed_doors) do if valid(d) and d.jammed then pcall(function() d.jammed = false end); n = n + 1 end end
    jammed_doors = {}
    for _, l in ipairs(alarm_lamps) do if valid(l[1]) then pcall(function() l[1]:setActive(l[2]) end) end end
    alarm_lamps = {}
    lights_restore(name .. " " .. why)
    log(string.format("%s over (%s), %d door(s) unjammed by Haunt", name, why, n))
end
big_running = function() return big end
local function big_start(name)
    if big then return false, big .. " is still running" end
    if hunt_busy then return false, "a hunt is already running" end
    if lights_busy then return false, "lights are busy" end
    big = name; big_token = {}; FXF.big_t0 = os.clock()
    return true
end
-- 1.9.54: for fnaf.lua's 94 shut yourself in (these locals live only in this block)
FXF.big_start = big_start
FXF.jam_add = function(d) jammed_doors[#jammed_doors + 1] = d end
-- 1.9.40: a big scare whose tick died (error) would stay "running" with its sounds; ended after S.snd_max_s.
FXF.big_watch = function()
    if big and FXF.big_t0 and os.clock() - FXF.big_t0 > S.snd_max_s then big_end(string.format("watchdog: still running after %d s", S.snd_max_s)) end
end
-- run fn after sec only while the same big scare is still running
local function big_after(sec, fn)
    local tk = big_token
    after(sec, function() if big and big_token == tk then fn() end end)
end
local function heartbeat(T, from_beat, to_beat)
    local beat, bt = from_beat or 1.1, 0.3
    while bt < T do
        local v = 0.5 + 0.5 * bt / T
        big_after(bt, function() play_2d(HEART, v) end)
        beat = math.max(to_beat or 0.45, beat * 0.93); bt = bt + beat
    end
end
figure_setup = function(a, stay_when_seen)
    a.disappearBelowTier = 0; a.spawnPlayerFocusOnDissolve = false; a.scarePlayerOnDissolve = false
    a.randomMove = false
    if stay_when_seen then a.dissolveInView = false; a.dissolveDistance = 0 end
end
-- Spawn a class at a world point facing the player. setup(a) runs before FinishSpawning.
spawn_facing = function(path, at, setup)
    local cls = asset(path)
    if not cls then return nil, "class not found: " .. path end
    local cam = camera()
    local tr = { Rotation = yaw_quat(face_yaw(at, cam)), Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a = gps():BeginDeferredActorSpawnFromClass(player(), cls, tr, 2, nil)
    if not valid(a) then return nil, "spawn failed" end
    if setup then local ok, e = pcall(setup, a); if not ok then log("spawn setup: " .. tostring(e)) end end
    gps():FinishSpawningActor(a, tr)
    if not valid(a) then return nil, "spawn failed" end
    if FXF.radar then pcall(FXF.radar.attach_class, a, path) end   -- 1.9.73 radar dots: the game's figures (radar.lua)
    return a
end
-- A floor spot r_lo..r_hi m away at an angle from ang_lo..ang_hi deg off the view, with a clear line from the eyes
-- to chest height there. nil when 16 tries find none.
local function find_spot(r_lo, r_hi, ang_lo, ang_hi)
    local cam, yaw = camera()
    if not cam then return nil end
    local fz = feet_z()
    for _ = 1, 16 do
        local ang = yaw + rnd(ang_lo, ang_hi)
        local r = rnd(r_lo, r_hi) * 100
        local at = around({ X = cam.X, Y = cam.Y, Z = fz }, ang, r, 0)
        if not trace(cam, { X = at.X, Y = at.Y, Z = fz + 130 }) then
            local down, hl = trace({ X = at.X, Y = at.Y, Z = fz + 150 }, { X = at.X, Y = at.Y, Z = fz - 300 })
            if down and hl then at.Z = hl.Z; return at, r / 100 end
        end
    end
    return nil
end
FXF.find_spot = find_spot   -- 1.9.43: for fnaf.lua (this block's locals are out of reach there)
-- A loud knock at a real door or window, nearest within 30 m (1.5 m at least).
loud_knock = function(fixed)
    local cam = camera()
    if not cam then return false, "no camera" end
    local best, bd, kind = nil, 3001, nil
    for _, cls in ipairs({ "door_C", "baseWindow_C", "d_window_C" }) do
        for _, o in ipairs(FindAllOf(cls) or {}) do
            if valid(o) then local d = dist(loc(o), cam); if d >= 150 and d < bd then best, bd, kind = o, d, cls end end
        end
    end
    if not best then return false, "no door or window within 30 m" end
    local at = loc(best)
    local n = fixed and 3 or math.random(3, 5)
    local path = kind == "door_C" and (math.random() < 0.5 and KNOCK or DOORHIT) or DOORHIT
    for i = 0, n - 1 do after(0.05 + i * rnd(0.35, 0.6), function() play_at(path, at, 2.2, true) end) end
    return true, string.format("%d loud knocks at a %s %.0f m away", n, kind == "door_C" and "door" or "window", bd / 100)
end

-- 29 The Chase: HUNT-style build-up, then the game's hallucination corpse (npc_insanity_corpse_C) walks to the player
-- with the game's own MoveTo. It stays invisible until 5 m (its own timer_inRadius -> appear(), glowing eyes).
-- Its attack (2 m: montage + mainPlayer.punch + focusPlayer camera turn + scare 0.05) is switched off: timer_attack
-- is cleared right after spawning, and Haunt dissolves it at 2.3 m with the sting. Never touches the player.
fx_chase = function(fixed)
    local ls = sanity()
    if ls and not ls.rule_entities then return false, "the game's 'entities' rule is off in this save" end
    local at, r = find_spot(fixed and 14 or 12, fixed and 15 or 18, 120, 240)
    if not at then at, r = find_spot(8, 16, -180, 180) end
    if not at then return false, "no open floor 8-18 m from the player" end
    local ok, why = big_start("chase")
    if not ok then return false, why end
    local build = fixed and 6 or rnd(6, 9)
    local T = 50
    local groups = lit_groups(S.flicker_radius)
    local steps = {}
    blinks(steps, math.floor(build / 0.9), false)
    for _ = 1, 30 do steps[#steps + 1] = { false, rnd(1, 3) }; steps[#steps + 1] = { true, rnd(0.05, 0.2) } end
    if #groups > 0 then run_lights(groups, steps, "chase") end
    heartbeat(T, 1.0, 0.4)
    big_after(build, function()
        local a, e = spawn_facing(CORPSE, { X = at.X, Y = at.Y, Z = at.Z + 95 }, function(x) figure_setup(x, true) end)
        if not a then log("chase: " .. e); big_end("spawn failed"); return end
        pcall(function() ksl():K2_ClearTimer(a, "timer_attack") end)
        pcall(function() ksl():K2_ClearAndInvalidateTimerHandle(a, a.timerhandle_attack) end)
        big_actors[#big_actors + 1] = { a = a, kill = function(x) x:dissolve() end }
        log(string.format("chase: it spawned %.1f m away, walking in", r))
        local t, moan = 0, nil   -- one looping moan that walks with it (the cue paces itself)
        local function tick()
            if not valid(a) or a.dissolved then big_end("it dissolved by itself"); return end
            t = t + 0.1
            local cam = camera()
            if not cam then big_end("no camera"); return end
            local l = loc(a)
            local d = hdist(cam, l)
            if valid(moan) then pcall(function() moan:K2_SetWorldLocation(l, false, {}, true) end)
            elseif t >= 2 and not moan then moan = SND.spawn(MOAN, l, 1.2, "big") or false end
            local cv, cwhy = nil, nil   -- 1.9.31 caught/safe (caught.lua)
            if FXF.caught then cv, cwhy = FXF.caught.chase_tick(a, d) end
            if cv == "safe" then
                pcall(function() a:dissolve() end)
                big_actors = {}
                big_end("it lost the player")
                FXF.caught.verdict("chase", false, cwhy)
                return
            end
            if cv == "caught" or (d <= 230 and (not FXF.caught or FXF.caught.chase_can_catch(a))) then
                pcall(function() a:dissolve() end)
                fx_sting()
                log(string.format("chase: reached the player (%.1f m) after %.0f s, dissolved", d / 100, t))
                big_actors = {}
                big_end("caught up")
                if FXF.caught and FXF.caught.enabled() then FXF.caught.verdict("chase", true, cwhy or string.format("it reached the player in the open (%.1f m, clear line)", d / 100), { blackout = true, no_sting = true }) end
                return
            end
            if t >= T - build then
                big_end("time")
                if FXF.caught and FXF.caught.enabled() then FXF.caught.verdict("chase", false, "it never reached the player before it gave up") end
                return
            end
            big_after(0.1, tick)
        end
        big_after(0.1, tick)
    end)
    return true, string.format("chase: build-up %.0f s, then it walks in from %.0f m", build, r)
end

-- 30 False hunt (hunt_run(fixed, true)): see fx_hunt. Ends with loud knocks at a real door or window.

-- 31 Lockdown: every plain door 2-15 m away closes and jams with the game's own door.jam(false) (wiggles, won't open),
-- the base's alarm lamps (alarmLamp_C.setActive) turn on, then a HUNT. The game's own door.jamCancel(T) unjams them
-- at the end (its own sound); Haunt also clears `jammed` on PANIC / mod off. The door the player stands in is skipped.
fx_lockdown = function(fixed)
    local cam = camera()
    if not cam then return false, "no camera" end
    local list = plain_doors(cam, 200, 1500)
    if #list == 0 then return false, "no door 2-15 m from the player" end
    if hunt_busy or big or lights_busy then return false, "another big scare is running" end
    local ok, msg, dur = hunt_run(fixed, false)
    if not ok then return false, msg end
    big = "lockdown"; big_token = {}
    local T = dur + 4
    for _, it in ipairs(list) do
        local d = it[1]
        local ok2 = pcall(function() d:jam(false); d:jamCancel(T) end)
        if ok2 then jammed_doors[#jammed_doors + 1] = d end
    end
    for _, l in ipairs(FindAllOf("alarmLamp_C") or {}) do
        if valid(l) and dist(loc(l), cam) < 4000 then
            local was = l.active
            if pcall(function() l:setActive(true) end) then alarm_lamps[#alarm_lamps + 1] = { l, was } end
        end
    end
    big_after(T + 0.5, function()
        for _, l in ipairs(alarm_lamps) do if valid(l[1]) then pcall(function() l[1]:setActive(l[2]) end) end end
        alarm_lamps = {}
        jammed_doors = {}   -- the game's jamCancel has unjammed them
        big = nil
        log("lockdown over, the game unjammed the doors")
    end)
    return true, string.format("lockdown: %d door(s) jammed for %.0f s, %d alarm lamp(s), %s", #jammed_doors, T, #alarm_lamps, msg)
end

-- 32 Storm reveal: only in a thunderstorm. The game's lightning daynightCycle.ligh() works only while rain >= 1
-- (and not dreaming): sky light flash 0.1-0.15 s + thunder. Each flash shows the shadow figure closer (in view),
-- gone in the dark after. Last flash: nothing.
fx_storm = function(fixed)
    local c = dnc()
    if not c then return false, "no weather (not in a game)" end
    if (c.rain or 0) < 1 then return false, "not usable now: it isn't storming (needs heavy rain)" end
    local ok, why = big_start("storm")
    if not ok then return false, why end
    local dists = fixed and { 18, 11, 6 } or { rnd(17, 22), rnd(10, 13), rnd(5, 7) }
    local t = 0.5
    for i = 1, #dists + 1 do
        local d = dists[i]
        big_after(t, function()
            local fig
            if d then
                local at = find_spot(d - 1, d + 1, -35, 35)
                if at then fig = spawn_facing(FIGURE, { X = at.X, Y = at.Y, Z = at.Z + 95 }, function(x) figure_setup(x, true) end) end
            end
            pcall(function() dnc():ligh() end)
            if valid(fig) then
                big_actors[#big_actors + 1] = { a = fig }
                big_after(0.35, function() if valid(fig) then fig:K2_DestroyActor() end end)
            end
            log(string.format("storm: flash %d, figure %s", i, d and string.format("at %.0f m%s", d, valid(fig) and "" or " (no spot)") or "none"))
            if i == #dists + 1 then big_after(1, function() big_actors = {}; big = nil end) end
        end)
        t = t + (fixed and 5 or rnd(4, 8))
    end
    return true, string.format("storm reveal: %d flashes over %.0f s", #dists + 1, t)
end

-- 33 Don't look: a whisper, then the shadow figure 1.5 m behind. Looking at it 2 s (or the figure's own
-- dissolve-when-seen) = lights die, sting. Not looking for 15 s = a breath and footsteps walking away.
fx_dont_look = function(fixed)
    local cam, yaw = camera()
    if not cam then return false, "no camera" end
    local at = find_spot(1.3, 1.8, 165, 195)
    if not at then return false, "no room behind the player" end
    local ok, why = big_start("dont_look")
    if not ok then return false, why end
    fx_breath(true)
    local looked_s, t = 0, 0
    big_after(1.2, function()
        local a = spawn_facing(FIGURE, { X = at.X, Y = at.Y, Z = at.Z + 95 }, function(x) figure_setup(x, false) end)
        if not valid(a) then big_end("spawn failed"); return end
        big_actors[#big_actors + 1] = { a = a, kill = function(x) x:dissolve() end }
        local function tick()
            local c, y = camera()
            if not c then big_end("no camera"); return end
            t = t + 0.1
            local gone = not valid(a) or a.dissolved
            if gone or view_off(c, y, loc(a)) < 35 then looked_s = looked_s + 0.1 end
            if gone or looked_s >= 2 then
                pcall(function() a:dissolve() end)
                big_actors = {}
                local groups = lit_groups(S.flicker_radius)
                if #groups > 0 then run_lights(groups, { { false, 3 }, { true, 0 } }, "dont_look") end
                fx_sting()
                log(string.format("don't look: the player looked (%.1f s in)", t))
                big = nil
                return
            end
            if t >= 15 then
                pcall(function() a:K2_DestroyActor() end)
                big_actors = {}
                fx_breath(false)
                local c2, y2 = camera()
                local ang = y2 + 180
                for i = 1, 5 do big_after(1 + i * 0.6, function() local c3 = camera(); if c3 then play_at(STEP_MED, around(c3, ang, 150 + i * 250, -120), 1 - i * 0.12) end end) end
                big_after(5, function() big = nil end)
                log("don't look: the player never looked, it walked away")
                return
            end
            big_after(0.1, tick)
        end
        big_after(0.1, tick)
    end)
    return true, "don't look: it stands behind the player for up to 15 s"
end

-- 34 Mannequin: the game's store mannequin (list_props row mann1, prop_mannequin_C, can't be held), physics frozen.
-- While out of view for 0.8 s it jumps 2-3 m closer, turned to the player, with a scrape. When it's right behind
-- and the player turns: sting, gone. prop_mannequin's destroy adds 0.1 to gamemode.mannDest; Haunt puts it back.
local function mann_kill(a)
    if FXF.prop_held(a) then pcall(function() player():dropGrabObject() end) end   -- 1.9.41: let go first (game's own drop)
    local g = gamemode()
    local before = g and g.mannDest
    a:K2_DestroyActor()
    if g and before then g.mannDest = before end
end
fx_mannequin = function(fixed)
    local g = gamemode()
    local at, r = find_spot(fixed and 9 or 9, fixed and 10 or 14, 140, 220)
    if not at then return false, "no open floor 9-14 m behind the player" end
    local ok, why = big_start("mannequin")
    if not ok then return false, why end
    local cam = camera()
    local out = {}
    g:spawnPropThroughGamemode(FName("mann1"), { Rotation = yaw_quat(face_yaw(at, cam)), Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }, 1, out)
    local m
    for _, v in pairs(out) do if valid(v) then m = v end end
    if not m then big_end("spawn failed"); return false, "mannequin spawn failed" end
    pcall(function() m.StaticMesh:SetSimulatePhysics(false) end)   -- frozen while it jumps (gone when the scare ends)
    pcall(function() m:setIgnoreSave(true) end)   -- 1.9.41: a save during the scare must not keep it
    big_actors[#big_actors + 1] = { a = m, kill = mann_kill }
    local unseen, t, jumps, final = 0, 0, 0, false
    local function tick()
        if not valid(m) then big_end("mannequin gone"); return end
        local c, y = camera()
        if not c then big_end("no camera"); return end
        t = t + 0.2
        local l = loc(m)
        local off = view_off(c, y, l)
        local d = hdist(c, l)
        if final then
            if off < 60 then
                fx_sting()
                big_after(1.2, function() big_end("seen behind") end)
                log(string.format("mannequin: the player turned and saw it right behind (%.0f s, %d jumps)", t, jumps))
                return
            end
        elseif off > 65 then
            unseen = unseen + 0.2
            if unseen >= 0.8 then
                unseen = 0
                local nd = d - rnd(200, 300)
                if nd < 160 then nd = 110; final = true end
                local ang = face_yaw(c, l)
                local to = around(c, ang, nd, 0)
                to.Z = l.Z
                if final then to = around(c, y + 180, 110, 0); to.Z = l.Z end
                local blocked_line = trace(c, { X = to.X, Y = to.Y, Z = to.Z + 120 })
                if not blocked_line or final then
                    pcall(function() m:K2_SetActorLocationAndRotation(to, { Pitch = 0, Yaw = face_yaw(to, c), Roll = 0 }, false, {}, true) end)
                    jumps = jumps + 1
                    SND.spawn(SCRAPE, to, 1.4, "big", S.snd_loop_s, rnd(0.92, 1.08))   -- 1.9.40: concrete_scrape loops (bLooping): was stuck
                end
            end
        else unseen = 0 end
        if t >= 90 then big_end("time"); return end
        big_after(0.2, tick)
    end
    big_after(0.2, tick)
    return true, string.format("mannequin: placed %.0f m behind the player", r)
end

-- 35 In the ceiling: only indoors (a ceiling within 6 m above and walls on 3 of 4 sides within 12 m). Vent crawling
-- steps (the game's footstepVent_Cue, as its ventCrawler event uses; that actor itself is a story event and never
-- spawned) move along the ceiling to above the player's head, silence, metal breaks with sparks, an item drops.
indoors = function()
    local cam = camera()
    if not cam then return false end
    local up, hl = trace(cam, { X = cam.X, Y = cam.Y, Z = cam.Z + 600 })
    if not up or not hl then return false end
    local walls = 0
    for i = 0, 3 do if trace(cam, around(cam, i * 90, 1200, 0)) then walls = walls + 1 end end
    return walls >= 3, hl.Z
end
fx_ceiling = function(fixed)
    local inside, ceil_z = indoors()
    if not inside then return false, "not usable now: the player is outside" end
    local ok, why = big_start("ceiling")
    if not ok then return false, why end
    local cam, yaw = camera()
    local z = ceil_z - 10
    local ang = fixed and yaw or rnd(0, 360)
    local start = fixed and 700 or rnd(600, 900)
    local n = fixed and 12 or math.random(10, 14)
    local T = fixed and 10 or rnd(9, 12)
    for i = 0, n - 1 do
        local f = i / (n - 1)
        big_after(0.2 + T * f + rnd(-0.1, 0.1), function()
            local c = camera()
            if c then local p = around(c, ang, start * (1 - f), 0); p.Z = z; play_at(VENT_STEP, p, 1.3 + 0.5 * f) end
        end)
    end
    big_after(T + 2.8, function()
        local c, y = camera()
        if not c then big_end("no camera"); return end
        local above = { X = c.X, Y = c.Y, Z = z }
        play_at(METAL_BREAK, above, 2)
        pcall(function() gps():SpawnEmitterAtLocation(player(), asset(METAL_FX), above, ROT0, { X = 1, Y = 1, Z = 1 }, true, 0, true) end)
        local g = gamemode()
        local drop = around(c, y, 80, 0); drop.Z = math.max(z - 200, feet_z() + 20)   -- player-sized items: whole body below the ceiling
        local out = {}
        pcall(function() g:spawnPropThroughGamemode(FName(ITEMS[math.random(#ITEMS)]), { Rotation = yaw_quat(rnd(0, 360)), Translation = drop, Scale3D = { X = 1, Y = 1, Z = 1 } }, 1, out) end)
        for _, v in pairs(out) do if valid(v) then FXF.scare_prop(v, false); spawned[#spawned + 1] = v; vanish_later(v) end end   -- 1.9.41: not saved
        big = nil
        log("ceiling: metal broke above the player, item dropped")
    end)
    return true, string.format("ceiling: %d steps over %.0f s toward the player, ceiling %.1f m up", n, T, (ceil_z - cam.Z) / 100)
end

-- 36 Eyes in the dark: lights near the player go out; the game's eyer_C (two glowing eyes, a grin) watches from
-- 6-9 m in view. Its own logic is switched off: kill sphere (60 damage + 2D blackout) no collision, actor tick off,
-- its timers (del, dashTimer, despawn) cleared, no movement. Looked at 1 s: it grins, closes its eyes, reappears closer.
-- The third time: sting, lights back.
local function eyes_kill(a) a:K2_DestroyActor() end
local function eyes_spawn(d)
    local at = find_spot(d - 0.5, d + 0.5, -50, 50)
    if not at then return nil end
    -- eyer_C (blueprints/objects/eyer): BeginPlay sets blink/despawn/addAnger timers, then Delay(1) -> del every 0.5 s.
    -- del = K2_DestroyActor when closer than distance/1.5 (5000/1.5 = 33 m) or daytime without ignoreDaySpawn, so
    -- at 8 m it deleted itself 1.5 s after spawning and Haunt spawned a new one, over and over (2026-12-03 crash run).
    -- distance = 0 + ignoreDaySpawn makes del keep it; addAnger (anger -> goAngry -> tryJump at the player) is cleared too.
    local a = spawn_facing(EYER, { X = at.X, Y = at.Y, Z = at.Z + 90 }, function(x) x.ignoreDaySpawn = true; x.distance = 0 end)
    if not valid(a) then return nil end
    pcall(function() a.killsphere:SetCollisionEnabled(0) end)
    pcall(function() a:SetActorTickEnabled(false) end)
    for _, fnn in ipairs({ "del", "dashTimer", "despawn", "blink", "addAnger" }) do pcall(function() ksl():K2_ClearTimer(a, fnn) end) end
    big_after(1.3, function() if valid(a) then pcall(function() ksl():K2_ClearTimer(a, "del") end) end end)   -- del exists only now
    pcall(function() a.CharacterMovement:Deactivate() end)
    pcall(function() a.eye1:SetVisibility(true, false); a.eye2:SetVisibility(true, false) end)
    big_actors[#big_actors + 1] = { a = a, kill = eyes_kill }
    return a
end
fx_eyes = function(fixed)
    local groups = lit_groups(S.flicker_radius)
    if #groups == 0 then return false, "not usable now: no lights on near the player" end
    local ok, why = big_start("eyes")
    if not ok then return false, why end
    run_lights(groups, { { false, 45 }, { true, 0 } }, "eyes")
    -- generator.break() plays stationTurnoff 2D at volume 1 when the base power fails; one-shot wave, ends by itself
    if S.eyes_power_snd ~= 0 then play_2d(FX .. "stationTurnoff.stationTurnoff", 1) end
    local dists = { 8, 5, 3 }
    local k, looked, t = 1, 0, 0
    local a, lost = nil, 0
    local function tick()
        local c, y = camera()
        if not c then big_end("no camera"); return end
        t = t + 0.1
        if a ~= nil and not valid(a) then   -- gone without Haunt removing it: never respawn it in a loop
            lost = lost + 1
            log(string.format("eyes: the eyes were removed by the game (%d time(s))", lost))
            if lost >= 2 then big_end("the eyes kept vanishing"); return end
            a = nil
        end
        if a == nil then
            a = eyes_spawn(dists[k])
            if not a then big_end("no spot for the eyes"); return end
            log(string.format("eyes: watching from %d m", dists[k]))
        end
        if view_off(c, y, loc(a)) < 25 then looked = looked + 0.1 else looked = 0 end
        if looked >= 1 then
            looked = 0
            pcall(function() a:showTeeth() end)
            local old = a
            a = nil
            if k == #dists then
                fx_sting()
                big_after(0.6, function() big_end("seen up close") end)
                return
            end
            k = k + 1
            big_after(1.2, function() if valid(old) then old:K2_DestroyActor() end; fx_breath(false) end)
            big_after(rnd(3, 5), tick)
            return
        end
        if t >= 40 then big_end("time"); return end
        big_after(0.1, tick)
    end
    big_after(1.5, tick)
    return true, string.format("eyes in the dark: %d light group(s) out", #groups)
end

-- 37 Presence: an invisible actor with the game's comp_paranormal (what the ghost detector prop_gdetec's comp_emf
-- looks for, overlap sphere) follows 2-4 m behind the player for 60 s; breaths and flashlight blinks; ends with a door.
fx_presence = function(fixed)
    local cam, yaw = camera()
    if not cam then return false, "no camera" end
    local ok, why = big_start("presence")
    if not ok then return false, why end
    local a = spawn_facing("/Script/Engine.Actor", around(cam, yaw + 180, 300, -60), nil)
    local comp_ok = false
    if valid(a) then
        big_actors[#big_actors + 1] = { a = a }
        local T0 = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
        pcall(function()
            local sph = a:AddComponentByClass(StaticFindObject("/Script/Engine.SphereComponent"), false, T0, false)
            if valid(sph) then sph:SetSphereRadius(60, true); sph:SetCollisionProfileName(FName("OverlapAllDynamic"), true); sph:SetGenerateOverlapEvents(true) end
        end)
        comp_ok = pcall(function()
            local pc = a:AddComponentByClass(asset(PARANORMAL), false, T0, false)
            if valid(pc) then pc.strength = 2 else error("no component") end
        end)
    end
    local t = 0
    local function tick()
        t = t + 0.5
        local c, y = camera()
        if c and valid(a) then pcall(function() a:K2_SetActorLocation(around(c, y + 180 + rnd(-40, 40), rnd(200, 400), -60), false, {}, true) end) end
        if t == 8 or t == 30 or t == 47 then fx_breath(false) end
        if t == 20 or t == 40 then pcall(fx_flashlight) end
        if t >= 60 then
            big_end("time")
            pcall(fx_door)
            return
        end
        big_after(0.5, tick)
    end
    big_after(0.5, tick)
    return true, "presence: follows the player 60 s" .. (comp_ok and "" or " (detector link failed, see log)")
end

-- 38 Fog hunt: only in fog (daynightCycle.thickFog, set by the game's weatherFogController). Footsteps circle in the
-- fog, figures stand at its edge for a moment, nearer each time, then steps run up from behind and a breath.
fx_fog_hunt = function(fixed)
    local c = dnc()
    if not c then return false, "no weather (not in a game)" end
    if (c.thickFog or 0) < 0.4 then return false, "not usable now: there's no fog" end
    local ok, why = big_start("fog_hunt")
    if not ok then return false, why end
    local T = fixed and 30 or rnd(32, 42)
    heartbeat(T, 1.3, 0.5)
    local t = 1
    while t < T - 8 do
        local f = t / T
        big_after(t, function()
            local cam, yaw = camera()
            if cam then play_at(math.random() < 0.5 and STEP_MED or STEP_FAST, around(cam, rnd(0, 360), (20 - 10 * f) * 100, -120), 0.8 + 0.4 * f) end
        end)
        t = t + rnd(1.2, 2.6)
    end
    local figs = fixed and { { 6, 16 }, { 14, 11 }, { 22, 7 } } or { { rnd(5, 8), rnd(15, 18) }, { rnd(13, 16), rnd(10, 12) }, { rnd(20, 24), rnd(6, 8) } }
    for _, fg in ipairs(figs) do
        big_after(fg[1], function()
            local at = find_spot(fg[2] - 1, fg[2] + 1, -45, 45)
            if not at then return end
            local a = spawn_facing(math.random() < 0.6 and FIGURE or KEL, { X = at.X, Y = at.Y, Z = at.Z + 95 }, function(x) figure_setup(x, true) end)
            if valid(a) then
                big_actors[#big_actors + 1] = { a = a, kill = function(x) x:dissolve() end }
                big_after(rnd(2.5, 4), function() if valid(a) then pcall(function() a:dissolve() end) end end)
            end
        end)
    end
    big_after(T - 7, function() stalk(6, 16, 1.2, 5, function() fx_breath(false) end) end)
    big_after(T, function() big_end("done") end)
    return true, string.format("fog hunt: %.0f s, 3 figures in the fog", T)
end
end   -- big scares block


-------------------------------------------------------------------------------- Discord sounds (played by the companion)
-- The game can't load an mp3 at runtime, so HauntBot plays soundboard sounds and voice clips itself (Windows audio).
-- This mod picks the spot (random angle, snd_near..snd_far) and, while such a sound plays, writes the head position
-- and yaw to haunt_pose.txt 10 times a second so the companion can pan and fade it as the player turns and walks.
local POSEF = base .. "haunt_pose.txt"
local remote_until = 0
local last_place = nil
local function fx_remote(kind)
    local cam, yaw = camera()
    if not cam then return false, "no camera" end
    local lo, hi = math.min(S.snd_near, S.snd_far), math.max(S.snd_near, S.snd_far)
    local ang = math.random(0, 359)
    local r = rnd(lo, hi) * 100
    local at = around(cam, ang, r, math.random(-60, 40))
    last_place = at
    remote_until = os.clock() + (kind == "voice" and S.voice_seconds + 5 or 30)
    return true, string.format("%s plays %.1f m away, %.0f deg from where the player looks", kind == "voice" and "voice clip" or "soundboard sound",
        r / 100, ((ang - yaw + 540) % 360) - 180)
end
local function write_pose()
    if os.clock() > remote_until then return end
    local cam, yaw = camera()
    if not cam then return end
    local f = io.open(POSEF, "w")
    if f then f:write(string.format("%.0f %.0f %.0f %.1f %.2f\n", cam.X, cam.Y, cam.Z, yaw, os.clock())); f:close() end
end
LoopInGameThreadWithDelay(100, safe("pose", write_pose))   -- game thread only (see after())

-------------------------------------------------------------------------------- ATV (1.8.3, scares 39-41)
-- Checked in the dump (objects/ATV): ATV_C is a Pawn; isDriven + player = someone rides it; lights = headlights on
-- (SpotLights light_L / light_R, each with a PointLight child); mesh is the physics body (wheels hang on constraints);
-- audio_car_drive_loop is its engine loop. No mirror or scene capture on it, so no mirror scare.
local fx_atv_light, fx_atv_moved, fx_atv_engine   -- exported from the block below (main chunk: 200 locals max)
do
local function atvs()
    local list = {}
    for _, a in ipairs(FindAllOf("ATV_C") or {}) do if valid(a) and valid(a.mesh) then list[#list + 1] = a end end
    return list
end
local function ridden_atv()
    local me = player()
    for _, a in ipairs(atvs()) do
        local ok, mine = pcall(function() return a.isDriven and valid(a.player) and me and a.player:GetAddress() == me:GetAddress() end)
        if ok and mine then return a end
    end
end
local function atv_speed(a) local v = a.mesh:GetPhysicsLinearVelocity(FName("None")); return math.sqrt(v.X * v.X + v.Y * v.Y) end

-- 39: the headlights cut out for about a second while riding with them on, then come back (only visibility changes).
function fx_atv_light(fixed)
    local a = ridden_atv()
    if not a then return false, "the player is not riding an ATV" end
    if not a.lights then return false, "the ATV's headlights are off" end
    if not fixed and atv_speed(a) < 200 then return false, "the ATV is standing still" end
    local lamps = { a.light_L, a.light_R }
    local function set(on) for _, l in ipairs(lamps) do if valid(l) then l:SetVisibility(on, true) end end end
    local off = fixed and 1 or rnd(0.7, 1.3)
    set(false)
    after(0.12, function() if valid(a) and a.lights then set(true) end end)
    after(0.25, function() if valid(a) and a.lights then set(false) end end)
    after(0.25 + off, function() if valid(a) then set(a.lights) end end)
    return true, string.format("ATV headlights out for %.1f s", 0.25 + off)
end

-- 40: a parked ATV rolls 1-3 m by itself while the player is away and not looking: one push along its own forward
-- axis (the wheels roll it), then it is stopped 2.5 s later. Moved distance is logged.
function fx_atv_moved(fixed)
    local cam, yaw = camera()
    if not cam then return false, "no camera" end
    local why = "no ATV in the world"
    for _, a in ipairs(atvs()) do
        local c = loc(a)
        local d = dist(c, cam)
        local ang = math.deg(math.atan(c.Y - cam.Y, c.X - cam.X))
        local off = math.abs(((ang - yaw + 540) % 360) - 180)
        if a.isDriven then why = "the ATV is being ridden"
        elseif d < (fixed and 500 or 3000) then why = string.format("the ATV is %.0f m away (needs 30 m)", d / 100)
        elseif not fixed and off < 70 then why = "the player is looking towards the ATV"
        elseif atv_speed(a) > 20 then why = "the ATV is still moving"
        else
            local f = a:GetActorForwardVector()
            local k = (math.random() < 0.5 and -1 or 1) * (fixed and 150 or rnd(120, 220))
            a.mesh:AddImpulse({ X = f.X * k, Y = f.Y * k, Z = 0 }, FName("None"), true)
            after(2.5, function()
                if not valid(a) then return end
                pcall(function() a.mesh:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None")) end)
                log(string.format("ATV 2: rolled %.1f m", dist(loc(a), c) / 100))
            end)
            return true, string.format("pushed a parked ATV %.0f m away (%s)", d / 100, k > 0 and "forward" or "back")
        end
    end
    return false, why
end

-- 41: a faint second engine 40 m behind the player's ATV, using the ATV's own engine loop sound. It follows while
-- the player rides and stops when the player stops (or after 25 s).
function fx_atv_engine(fixed)
    local a = ridden_atv()
    if not a then return false, "the player is not riding an ATV" end
    if not fixed and atv_speed(a) < 300 then return false, "the ATV is not moving fast enough" end
    local snd = valid(a.audio_car_drive_loop) and a.audio_car_drive_loop.Sound
    if not valid(snd) then return false, "the ATV's engine sound was not found" end
    local function behind()
        local c, f = loc(a), a:GetActorForwardVector()
        return { X = c.X - f.X * 4000, Y = c.Y - f.Y * 4000, Z = c.Z + 50 }
    end
    local comp = gps():SpawnSoundAtLocation(player(), snd, behind(), ROT0, S.volume * 0.45, rnd(0.85, 0.95), 0, asset(ATT_FAR), nil, true)
    if not valid(comp) then return false, "could not start the sound" end
    SND.track(comp, "atv", 30, "ATV engine")   -- PANIC / mod off / sweep stop it too (follow() ends it by 25 s)
    local t0 = os.clock()
    local function follow()
        if not valid(comp) then return end
        local stop = not valid(a) or not a.isDriven or atv_speed(a) < 150 or os.clock() - t0 > 25
        if stop then comp:Stop(); log(string.format("ATV 3: second engine stopped after %.0f s", os.clock() - t0)); return end
        comp:K2_SetWorldLocation(behind(), false, {}, true)
        after(0.25, follow)
    end
    after(0.25, follow)
    return true, "a second engine follows 40 m behind the ATV"
end
end   -- ATV block

-------------------------------------------------------------------------------- Asmongold (scare 43, the user's own)
-- 1-5 roaches within 10 m, made the game's own way: singleRoach_C's BeginPlay calls
-- gamemode.cockroachMaster.addRoach(location, (0,0,0), false), which traces 1 m down for a non-physics floor and
-- adds one roach (only while count < maxAmount). Spots are found on the floor in the player's room (eye line clear).
-- 1.9.42 sizes: addRoach's 2nd argument is the roach's scale ((0,0,0) = the game's own roll, mostly 0.75). The game
-- itself grows roaches that eat, splits any with |scale| > 3 (10 % per 10 s: a 0.5 baby, -1 scale), and a hit or
-- step kills a roach with |scale| <= 5 (dead roach prop at its scale) or shrinks a bigger one by 1 and drops babies.
-- Roach scale is written to the save like any roach. Tiers: normal = game roll, large = 1.5-3, giant = 4-8,
-- huge = asm_huge_m long from the cockroach mesh's own bounds (no bounds = no huge roach, fail closed).
local ASM_LARGE, ASM_GIANT = { 1.5, 3 }, { 4, 8 }
local function asm_roll(n, r)   -- r = random() in [0,1); returns "normal"|"large"|"giant"|"huge" per roach
    r = r or math.random
    local out = {}
    for i = 1, n do
        local t = "normal"
        if n == 1 and (S.asm_force_huge == 1 or r() * 100 < S.asm_huge_pct) then t = "huge"
        elseif r() * 100 < S.asm_big_pct * (6 - math.min(n, 5)) / 5 then
            t = (r() * 100 < S.asm_giant_pct) and "giant" or "large"
        end
        out[i] = t
    end
    return out
end
local function asm_mesh_len()   -- cockroach mesh length in cm at scale 1, or nil
    local m = asset("/Game/meshes/cockroach/cockroach.cockroach")
    if not valid(m) then return nil end
    local ok, len = pcall(function()
        local b = m:GetBounds()
        return 2 * math.max(b.BoxExtent.X, b.BoxExtent.Y)
    end)
    if ok and type(len) == "number" and len > 0.2 and len < 100 then return len end
    return nil
end
FXF.asmongold = function(fixed)
    local cam = camera()
    local p, g = player(), gamemode()
    if not cam then return false, "no camera" end
    local cm = g.cockroachMaster
    if not valid(cm) then return false, "the game's roach system is not loaded" end
    local before = cm.count
    local want = (S.asm_force_huge == 1) and 1 or (fixed and 3 or math.random(1, 5))
    local tiers = asm_roll(want)
    local mlen = nil
    if tiers[1] == "huge" then
        mlen = asm_mesh_len()
        if not mlen then tiers[1] = "giant"; log("Asmongold: huge roach rolled but the cockroach mesh size could not be read, made it giant instead") end
    end
    local function trace(a, b)
        local hit = {}
        local ok, blk = pcall(function()
            return ksl():LineTraceSingle(p, a, b, 0, false, {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        end)
        return ok and blk, hit
    end
    local placed, made = 0, {}
    for try = 1, want * 4 + (mlen and 8 or 0) do
        if placed >= want then break end
        if tiers[1] == "huge" and try > 8 then tiers[1] = "giant"; log("Asmongold: no floor room for a huge roach in 8 tries, made it giant instead") end
        local tier = tiers[placed + 1]
        local huge = tier == "huge"
        local spot = around(cam, rnd(0, 360), huge and rnd(300, 1000) or rnd(150, 1000), 0)
        if not trace(cam, spot) then
            local blk, hit = trace(spot, { X = spot.X, Y = spot.Y, Z = spot.Z - 400 })
            local room = blk and hit.Location
            if room and huge then   -- a 2 m roach needs floor room: 4 traces at knee height, half its length + 20 cm
                local c = { X = hit.Location.X, Y = hit.Location.Y, Z = hit.Location.Z + 40 }
                for a = 0, 270, 90 do if trace(c, around(c, a, S.asm_huge_m * 50 + 20, 0)) then room = false; break end end
            end
            if room then
                local sc = 0
                if tier == "large" then sc = rnd(ASM_LARGE[1], ASM_LARGE[2])
                elseif tier == "giant" then sc = rnd(ASM_GIANT[1], ASM_GIANT[2])
                elseif huge then sc = S.asm_huge_m * 100 / mlen end
                local n0 = cm.count
                cm:addRoach({ X = hit.Location.X, Y = hit.Location.Y, Z = hit.Location.Z + 20 }, { X = sc, Y = sc, Z = sc }, false)
                placed = placed + 1
                if cm.count > n0 then made[#made + 1] = tier == "normal" and "normal" or string.format("%s x%.1f", tier, sc) end
            end
        end
    end
    local got = cm.count - before
    log(string.format("Asmongold: rolled %d roach%s, sizes [%s], made [%s]%s (big chance %.0f%% each, settings asm_big_pct=%s asm_giant_pct=%s asm_huge_pct=%s asm_huge_m=%s asm_force_huge=%s)",
        want, want == 1 and "" or "es", table.concat(tiers, ", "), table.concat(made, ", "),
        mlen and string.format(", mesh %.1f cm long at scale 1", mlen) or "", S.asm_big_pct * (6 - math.min(want, 5)) / 5,
        fmt(S.asm_big_pct), fmt(S.asm_giant_pct), fmt(S.asm_huge_pct), fmt(S.asm_huge_m), fmt(S.asm_force_huge)))
    if got <= 0 then return false, string.format("no roach could be placed (%d spots tried, game roach count %d of %d)", placed, cm.count, cm.maxAmount) end
    local big = 0
    for _, m in ipairs(made) do if m ~= "normal" then big = big + 1 end end
    return true, string.format("Asmongold: %d roach%s within 10 m%s", got, got == 1 and "" or "es",
        (made[1] or ""):find("^huge") and " (a huge one)" or (big > 0 and string.format(" (%d big)", big) or ""))
end

if INTERF then
    INTERF.init({ S = S, base = base, log = log, after = after, valid = valid, asset = asset, gps = gps, ksl = ksl, first = first,
        player = player, blocked = blocked, save = save_settings, sting = function() return fx_sting() end })
end
if MORE then
    MORE.init({ S = S, log = log, after = after, valid = valid, asset = asset, gps = gps, player = player, gamemode = gamemode,
        first = first, camera = camera, dist = dist, loc = loc, around = around, trace = trace, indoors = indoors,
        play_at = play_at, play_2d = play_2d, sanity = sanity, spawn_facing = spawn_facing, figure_setup = figure_setup,
        lit_groups = lit_groups, lamps_set = lamps_set, nearest_lamp = nearest_lamp,
        lights_busy = function() return lights_busy end, lights_take = function(g) lights_busy = g end,
        lights_restore = function(why) lights_restore(why) end, big = function() return big_running() or hunt_busy end,
        flicker = function() return FXF.flicker() end, breath = function(fx) return fx_breath(fx) end,
        hunt = function() return fx_hunt(false) end, blocked = blocked,
        hunt_run = function(fx, fake, follow) return hunt_run(fx, fake, follow) end,
        flash_busy = function() return flash_busy end, flash_take = function(t) flash_busy = t end,
        flash_restore = function(why) flash_restore(why) end })
end

-------------------------------------------------------------------------------- scare table
-- cost = Spook Points, cd = seconds before the same scare can run again (not for tests).
local EFFECTS = {
    sound   = { cost = 1, cd = 120,   run = function(a, fx) return FXF.sound(a[1], fx and a[2] or nil) end },
    flicker = { cost = 2, cd = 300,  run = function() return FXF.flicker() end },
    door    = { cost = 2, cd = 300,  run = function() return fx_door() end },
    spawn   = { cost = 2, cd = 300,  run = function(_, fx) return FXF.spawn(fx) end },
    figure  = { cost = 3, cd = 600,  run = function(_, fx) return FXF.figure(fx) end },
    ghost   = { cost = 3, cd = 600,  run = function(_, fx) return FXF.ghost(fx) end },
    sting   = { cost = 3, cd = 600,  run = function() return fx_sting() end },
    breath  = { cost = 1, cd = 300,  run = function(_, fx) return fx_breath(fx) end },
    stalker = { cost = 3, cd = 600,  run = function(_, fx) return FXF.stalker(fx) end },
    switch  = { cost = 3, cd = 600,  run = function() return FXF.switch() end },
    power   = { cost = 3, cd = 900, run = function() return FXF.power() end },
    throw   = { cost = 3, cd = 600,  run = function() return FXF.throw() end },
    knock   = { cost = 1, cd = 300,  run = function(_, fx) return FXF.knock(fx) end },
    email   = { cost = 1, cd = 600, run = function(a) return fx_email(a[1], a[2], a[3]) end },
    hunt    = { cost = 8, cd = 1800, run = function(_, fx)
        local ok, m = fx_hunt(fx)
        if ok and not fx and MORE then MORE.hunts = MORE.hunts + 1 end   -- 58 fake-out cap
        return ok, m end },
    soundboard = { cost = 1, cd = 30, run = function() return fx_remote("soundboard") end },
    voice   = { cost = 2, cd = 120,  run = function() return fx_remote("voice") end },
    lights_out = { cost = 4, cd = 900, run = function() return FXF.lights_out() end },
    trip    = { cost = 8, cd = 1800, run = function(_, fx) return FXF.trip(fx) end },
    flashlight_flicker = { cost = 2, cd = 300, run = function() return fx_flashlight() end },
    tip     = { cost = 2, cd = 600,  run = function() return FXF.tip() end },
    moved   = { cost = 2, cd = 600,  run = function() return FXF.moved() end },
    bang    = { cost = 1, cd = 300,  run = function(_, fx) return FXF.bang(fx) end },
    cupboard  = { cost = 2, cd = 300,  run = function(_, fx) return fx_cupboards(false, fx) end },
    cupboards = { cost = 5, cd = 900, run = function(_, fx) return fx_cupboards(true, fx) end },
    water   = { cost = 2, cd = 900,  run = function() return FXF.water() end },
    light_on = { cost = 2, cd = 900, run = function() return FXF.light_on() end },
    doorside = { cost = 4, cd = 900, run = function() return FXF.doorside() end },
    -- 29-38 (1.8.0): big scares, provisional prices (user: expensive, long cooldowns)
    chase = { cost = 10, cd = 2400, run = function(_, fx) return fx_chase(fx) end },
    false_hunt = { cost = 5, cd = 1200, run = function(_, fx) return FXF.false_hunt(fx) end },
    lockdown = { cost = 15, cd = 2400, run = function(_, fx) return fx_lockdown(fx) end },
    storm = { cost = 13, cd = 1800, run = function(_, fx) return fx_storm(fx) end },
    dont_look = { cost = 6, cd = 1200, run = function(_, fx) return fx_dont_look(fx) end },
    mannequin = { cost = 7, cd = 1800, run = function(_, fx) return fx_mannequin(fx) end },
    ceiling = { cost = 6, cd = 1200, run = function(_, fx) return fx_ceiling(fx) end },
    eyes = { cost = 8, cd = 1800, run = function(_, fx) return fx_eyes(fx) end },
    presence = { cost = 6, cd = 1200, run = function(_, fx) return fx_presence(fx) end },
    fog_hunt = { cost = 7, cd = 1800, run = function(_, fx) return fx_fog_hunt(fx) end },
    -- 39-41 (1.8.3): small ATV scares, provisional prices (cheap, long cooldowns; the budget thread may retune)
    atv_light = { cost = 1, cd = 900, run = function(_, fx) return fx_atv_light(fx) end },
    atv_moved = { cost = 1, cd = 1800, run = function(_, fx) return fx_atv_moved(fx) end },
    atv_engine = { cost = 1, cd = 900, run = function(_, fx) return fx_atv_engine(fx) end },
    -- 42 (1.9.0): tall figure, evolving (interference.lua). Expensive, long cooldown (user).
    interference = { cost = 9, cd = 1200, run = function(_, fx)
        if not INTERF then return false, "interference.lua missing" end
        return INTERF.run(fx) end },
    -- 43 (1.9.0): the user's own, 1 point (provisional cooldown; the budget thread may retune)
    asmongold = { cost = 5, cd = 600, run = function(_, fx) return FXF.asmongold(fx) end },
}
if MORE then for k, v in pairs(MORE.EFFECTS) do EFFECTS[k] = v end end   -- 47-52 (1.9.14)
-- 1.9.25 reactive scares (reactive.lua, docs/REACTIVE.md, spoilers): wraps scares 1, 8, 9, 13, 49 in place (their switch
-- off = the old scare). Kept in FXF fields: no new main-chunk locals (Lua's 200 limit).
FXF.react_ok, FXF.react = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "reactive.lua")
if FXF.react_ok and type(FXF.react) == "table" then
    FXF.react.init({ S = S, log = log, after = after, valid = valid, asset = asset, gps = gps, player = player, camera = camera,
        dist = dist, loc = loc, around = around, blocked = blocked, indoors = indoors, SOUNDS = SOUNDS, SOUND_NAMES = SOUND_NAMES,
        breath = function(fx) return fx_breath(fx) end, jump = MORE and MORE.jump or nil }, DEFS, EFFECTS)
else print("[Haunt] reactive.lua not loaded: " .. tostring(FXF.react) .. "\n") end
-- 1.9.26 heat meter (heat.lua, docs/STAKES.md). FXF.heat = the module or nil.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "heat.lua")
    if ok and type(m) == "table" then
        local ok2, e2 = pcall(m.init, { S = S, log = log, after = after, blocked = blocked, EFFECTS = EFFECTS }, DEFS)
        if ok2 then FXF.heat = m else print("[Haunt] heat.lua init failed: " .. tostring(e2) .. "\n") end
    else print("[Haunt] heat.lua not loaded: " .. tostring(m) .. "\n") end
end
-- 1.9.56 where the player is / what they do (where.lua) for friends: HauntBot shows it. FXF.where = module or nil.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "where.lua")
    if ok and type(m) == "table" then
        local ok2, e2 = pcall(m.init, { S = S, log = log }, DEFS)
        if ok2 then FXF.where = m else print("[Haunt] where.lua init failed: " .. tostring(e2) .. "\n") end
    else print("[Haunt] where.lua not loaded: " .. tostring(m) .. "\n") end
end
-- 1.9.31 caught / safe (caught.lua, docs/STAKES.md): HUNT, Lockdown, The Chase end caught or safe. FXF.caught = module or nil.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "caught.lua")
    if ok and type(m) == "table" then
        local ok2, e2 = pcall(m.init, { S = S, log = log, after = after, camera = camera, player = player, loc = loc, trace = trace,
            feet_z = feet_z, play_at = play_at, held = held_addr, lights_out = FXF.lights_out, sting = fx_sting, stakes = function() return FXF.stakes end,
            heat = function() return FXF.heat end, hunt_busy = function() return hunt_busy end,
            speed = function() local v = 0; pcall(function() local x = player():GetVelocity(); v = math.sqrt(x.X * x.X + x.Y * x.Y) end); return v end,
            blackout = function(sec)
                if lights_busy then return end
                local g = lit_groups(S.flicker_radius)
                if #g > 0 then run_lights(g, { { false, sec }, { true, 0 } }, "caught") end
            end }, DEFS)
        if ok2 then FXF.caught = m else print("[Haunt] caught.lua init failed: " .. tostring(e2) .. "\n") end
    else print("[Haunt] caught.lua not loaded: " .. tostring(m) .. "\n") end
    -- the hunter decided during the HUNT (hidden long enough / caught in the open): the HUNT ends now
    FXF.hunt_verdict = function(v, why)
        if not hunt_busy then return end
        hunt_busy = false
        local name = big_running() == "lockdown" and "lockdown" or "hunt"
        lights_restore(name .. " " .. v)
        if name == "lockdown" then big_end(v) end
        if FXF.caught then FXF.caught.verdict(name, v == "caught", why, { blackout = v == "caught" }) end
    end
    -- decided at the reveal (the HUNT plays its own blackout and sting when caught)
    FXF.hunt_end_v = function(v, why)
        local name = big_running() == "lockdown" and "lockdown" or "hunt"
        if FXF.caught then FXF.caught.verdict(name, v == "caught", why, { no_sting = true }) end
    end
end
-- 1.9.63 glitched "Paused" (paused.lua, docs/PAUSED-AND-DAMAGE.md): the game's event flag during hunts, glitched title
-- after spooks, grace for caught/knock-down while the menu is open. FXF.paused = module or nil.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "paused.lua")
    if ok and type(m) == "table" then
        local ok2, e2 = pcall(m.init, { S = S, log = log, safe = safe, valid = valid, gamemode = gamemode, player = player,
            hunt_busy = function() return hunt_busy end, big_running = function() return big_running() end }, DEFS, EFFECTS)
        if ok2 then FXF.paused = m else print("[Haunt] paused.lua init failed: " .. tostring(e2) .. "\n") end
    else print("[Haunt] paused.lua not loaded: " .. tostring(m) .. "\n") end
end
-- 1.9.75 pain (pain.lua, docs/PAUSED-AND-DAMAGE.md part 2): real damage that never kills, off by default. HAUNT_HURT().
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "pain.lua")
    if ok and type(m) == "table" then
        local ok2, e2 = pcall(m.init, { S = S, log = log, safe = safe, valid = valid, gamemode = gamemode, player = player,
            heat = function() return FXF.heat end }, DEFS, EFFECTS)
        if ok2 then FXF.pain = m else print("[Haunt] pain.lua init failed: " .. tostring(e2) .. "\n") end
    else print("[Haunt] pain.lua not loaded: " .. tostring(m) .. "\n") end
end
-- 1.9.73 radar dots (radar.lua, docs/RADAR-SPOOKS.md): spooks' own actors get the game's comp_radarPoint_C.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "radar.lua")
    if ok and type(m) == "table" then
        local ok2, e2 = pcall(m.init, { S = S, log = log, safe = safe, valid = valid, asset = asset, camera = camera,
            player = player, gps = gps }, DEFS, EFFECTS)
        if ok2 then FXF.radar = m else print("[Haunt] radar.lua init failed: " .. tostring(e2) .. "\n") end
    else print("[Haunt] radar.lua not loaded: " .. tostring(m) .. "\n") end
end
-- 1.9.27 stakes (stakes.lua, docs/STAKES.md Revision 2 idea 1): consequence roll after supported scares (opt-in).
-- Wraps after reactive.lua. FXF field, no new main-chunk locals. Reads the heat meter's value when it is on.
FXF.stakes_ok, FXF.stakes = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "stakes.lua")
if FXF.stakes_ok and type(FXF.stakes) == "table" then
    FXF.stakes.init({ S = S, log = log, after = after, valid = valid, player = player, camera = camera, dist = dist, loc = loc,
        blocked = blocked, play_2d = play_2d, play_at = play_at, SPARK = SPARK,
        base = base, trace = trace, feet_z = feet_z, WHISPER = SOUNDS.whisper,   -- 1.9.28 it took something
        email = function(topic, text) return fx_email(topic, text) end,
        heat = function() if FXF.heat and S.heat_on ~= 0 then return FXF.heat.value() end end,
        flash_busy = function() return flash_busy ~= nil end,
        lights_busy = function() return lights_busy ~= nil or power_busy ~= nil end }, DEFS, EFFECTS)
else print("[Haunt] stakes.lua not loaded: " .. tostring(FXF.stakes) .. "\n"); FXF.stakes = nil end

-------------------------------------------------------------------------------- budget, cooldowns, caps
-- Spook Points wallets (1.9.36, user 2026-12-04; per haunter since 1.9.5). Every haunter has ONE wallet for every
-- player they haunt: key "u<Discord user id>" (HauntBot writes from=discord:<name>#<id>), "discord:board-<name>" for a
-- player board, "host" for everything else (random mode, F7 / VR menu, inbox; never shared). A wallet is
-- { b = points, at = time the next point started, v = version (time of the last spend/bonus), day = free scare date }.
-- It fills in real time (1 point per budget_refill s up to budget_max), also while the game is closed, and is kept in
-- haunt_wallets.txt. HauntBot shares wallets between players through #haunt-bus: it writes "wallet <key> <b> <at> <v>
-- <day>" into the inbox when another player's copy is newer (higher v wins). here = paid on this PC this session.
local POOLS = {}
function FXF.wal_now(p)
    local now, per, cap = os.time(), math.max(1, S.budget_refill), S.budget_max
    if p.b >= cap then p.at = now; return p end
    local n = math.floor((now - p.at) / per)
    if n > 0 then p.b = math.min(cap, p.b + n); p.at = p.b >= cap and now or p.at + n * per end
    return p
end
-- 1.9.61 (user 2026-12-08): every scare priced above price_big_from (4) costs price_big_off (50) % less, the friend
-- paying the larger half (5 -> 3, 6 -> 3, 8 -> 4, 10 -> 5). First step of a friend's price: then night shift, then
-- heat, then the mission's free part. Pool-only events (pots, 13-20) keep their price.
function FXF.big_off(c, name)
    if type(c) ~= "number" or c <= S.price_big_from or S.price_big_off <= 0 then return c end
    if MORE and name and MORE.POOL[name] then return c end
    return math.max(1, math.ceil(c * (100 - S.price_big_off) / 100))
end
-- 1.9.65 (user 2026-12-08): a scare's cooldown, at most cd_max s (10 min); the ritual (nocap) keeps its own
function FXF.cd(e) if e.nocap then return e.cd or 0 end return math.min(e.cd or 0, S.cd_max) end
function FXF.wal_save()
    local out = { "# Spook Points wallets (Haunt mod): key=points next_point_time version free_scare_day" }
    for k, p in pairs(POOLS) do out[#out + 1] = string.format("%s=%d %d %d %s", k, p.b, p.at, p.v or 0, p.day or "-") end
    local f = io.open(base .. "haunt_wallets.txt", "w")
    if f then f:write(table.concat(out, "\n") .. "\n"); f:close() end
end
-- a spend, bonus or refill: new version, saved at once
function FXF.wal_touch(p) p.v = math.max(os.time(), (p.v or 0) + 1); pcall(FXF.wal_save) end
-- another player's copy of a wallet (HauntBot, inbox): taken when its version is newer
function FXF.wal_merge(key, b, at, v, day)
    b, at, v = tonumber(b), tonumber(at), tonumber(v)
    if not (key and b and at and v) or key == "host" then return end
    local p = POOLS[key]
    if p and (p.v or 0) >= v then return end
    POOLS[key] = { b = b, at = at, v = v, day = day or "-", here = p and p.here }
    pcall(FXF.wal_save)
    log(string.format("Spook Points of %s from another player's game: %d (was %s)", key, b, p and tostring(p.b) or "new"))
end
pcall(function()
    local f = io.open(base .. "haunt_wallets.txt", "r")
    if not f then return end
    for l in f:lines() do
        local k, b, at, v, day = l:match("^([^#=][^=]*)=(%-?%d+) (%d+) (%d+) (%S+)")
        if k then POOLS[k] = { b = tonumber(b), at = tonumber(at), v = tonumber(v), day = day, at0 = tonumber(at) } end
    end
    f:close()
    -- 1.9.61: when did this game last run? BON.tick gives the closed time its closed_x speed (at0 = next-point time as loaded)
    local g = io.open(base .. "haunt_lastrun.txt", "r")
    if g then FXF.lastrun0 = tonumber(g:read("*l") or ""); g:close() end
    FXF.load_t = os.time()
end)
local function pool(key)
    local p = POOLS[key]
    if not p then p = { b = S.budget_max, at = os.time(), v = 0, day = "-" }; POOLS[key] = p end   -- a new haunter starts full
    return FXF.wal_now(p)
end
-- 1.9.66: the Discord server a friend's scare came from (HauntBot's srv=<id>:<name>), only for haunt.log lines
local VIA = ""
local function via_of(srv) local n = srv and srv:match("^%d+:(.+)$"); return n and (" via " .. n) or "" end
local function key_of(source)
    if not tostring(source):find("^discord") then return "host" end
    local u = source:match("#(%d+)$")
    return u and ("u" .. u) or source
end
local last_fx = {}
local last_big = nil   -- last big scare (cost 6+), for big_gap
local recent = {}
local status = "ready"
local last_random = nil
if MORE then MORE.ALL = EFFECTS; MORE.last_fx = last_fx end   -- 58 fake-out: the HUNT's cooldown and small scares
-- 1.9.29 teases (tease.lua, docs/TEASES.md): scares tease_/payoff_/spook_<theme>, own settings and tests. FXF.tease = module or nil.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "tease.lua")
    if ok and type(m) == "table" then
        local ok2, e2 = pcall(m.init, { S = S, log = log, after = after, valid = valid, asset = asset, player = player, camera = camera,
            dist = dist, loc = loc, around = around, blocked = blocked, play_at = play_at, last_fx = last_fx, gps = gps, indoors = indoors }, DEFS, EFFECTS)
        if ok2 then FXF.tease = m else print("[Haunt] tease.lua init failed: " .. tostring(e2) .. "\n") end
    else print("[Haunt] tease.lua not loaded: " .. tostring(m) .. "\n") end
end
-- 1.9.34 nightfall (nightfall.lua, docs/NIGHTFALL.md): darkness without touching the clock. Pool-only, test buttons.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "nightfall.lua")
    if ok and type(m) == "table" then
        local ok2, e2 = pcall(m.init, { S = S, log = log, safe = safe, valid = valid, gamemode = gamemode, player = player, gps = gps,
            after = after, camera = camera, dist = dist, loc = loc, lights_out = FXF.lights_out,
            power_busy = function() return power_busy ~= nil end }, DEFS, EFFECTS)
        if ok2 then
            FXF.nightfall = m
            if MORE then MORE.POOL.nightfall, MORE.POOL.nightfall_lights, MORE.POOL.blackout = true, true, true end
        else print("[Haunt] nightfall.lua init failed: " .. tostring(e2) .. "\n") end
    else print("[Haunt] nightfall.lua not loaded: " .. tostring(m) .. "\n") end
end

-- 1.9.38 FNAF scares (fnaf.lua, loaded early as HAUNT_FNAF): its scares join EFFECTS here. FXF.fnaf = module or nil.
-- If it did not load or start, its scares stay in the list but refuse (write_status and F7 need an EFFECTS entry).
do
    if HAUNT_FNAF then
        local ok2, e2 = pcall(HAUNT_FNAF.init, { S = S, log = log, after = after, valid = valid, asset = asset, camera = camera,
            dist = dist, loc = loc, trace = trace, play_at = play_at, blocked = blocked, player = player, gps = gps,
            around = around, gamemode = gamemode, sanity = sanity, find_spot = function(...) return FXF.find_spot(...) end,
            spawn_facing = spawn_facing, figure_setup = figure_setup, breath = function(fixed) return fx_breath(fixed) end,
            jump = MORE and MORE.jump or nil,
            email = function(topic, text, from) return fx_email(topic, text, from) end,
            bang = function(fixed) return FXF.bang(fixed) end, flicker = function() return FXF.flicker() end,
            play_2d = play_2d, plain_doors = plain_doors, spawn = SND.spawn, snd_cut = SND.cut,   -- 1.9.45
            lit_groups = lit_groups, lamps_set = lamps_set, lights_busy = function() return lights_busy end,
            lights_take = function(g) lights_busy = g end, lights_restore = function(why) lights_restore(why) end,
            flash_busy = function() return flash_busy end, flash_take = function(t) flash_busy = t end,
            flash_restore = function(why) flash_restore(why) end,
            knock = function(fixed) return FXF.knock(fixed) end, doorside = function() return FXF.doorside() end,   -- 1.9.46
            cupboards = fx_cupboards, cup_near = cupboards_near, cup_act = cup_act, water_rows = WATER,
            sting = function() return fx_sting() end,   -- 1.9.48
            play_pitch = function(path, at, vol, pitch)   -- a one-shot at a set pitch (82 keep it ready)
                local cue = asset(path)
                if not cue then return false end
                local cam = camera()
                gps():PlaySoundAtLocation(player(), cue, at, ROT0, S.volume * (vol or 1), pitch or 1, 0, asset((cam and dist(cam, at) > 1200) and ATT_FAR or ATT_NEAR), nil, nil)
                return true
            end,
            -- 1.9.49 (85-88): a list_props item as the game's sleeping, never-saved prop; scare 36's harmless eyer; a power
            -- cut with a set length whose timer only restores its own cut (token)
            spawn_item = function(item, at, yawdeg)
                local out = {}
                gamemode():spawnPropThroughGamemode(FName(item), { Rotation = { X = 0, Y = 0, Z = math.sin(math.rad(yawdeg or 0) / 2), W = math.cos(math.rad(yawdeg or 0) / 2) }, Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }, 1, out)
                for _, v in pairs(out) do if valid(v) then FXF.scare_prop(v, true); return v end end
            end,
            prop_held = function(a) return FXF.prop_held(a) end,
            poof = function(a, why) return FXF.poof(a, why) end,   -- 1.9.78 shadow smoke vanish
            eyer_at = function(at)
                local a = spawn_facing("/Game/objects/eyer.eyer_C", at, function(x) x.ignoreDaySpawn = true; x.distance = 0 end)
                if not valid(a) then return nil end
                pcall(function() a.killsphere:SetCollisionEnabled(0) end)
                pcall(function() a:SetActorTickEnabled(false) end)
                for _, fnn in ipairs({ "del", "dashTimer", "despawn", "blink", "addAnger" }) do pcall(function() ksl():K2_ClearTimer(a, fnn) end) end
                after(1.3, function() if valid(a) then pcall(function() ksl():K2_ClearTimer(a, "del") end) end end)
                pcall(function() a.CharacterMovement:Deactivate() end)
                pcall(function() a.eye1:SetVisibility(true, false); a.eye2:SetVisibility(true, false) end)
                return a
            end,
            big_running = function() return big_running() end,
            power_busy = function() return power_busy ~= nil end,
            power_mine = function(tok) return tok ~= nil and power_busy == tok end,
            power_restore = function(why) power_restore(why) end,
            power_cut = function(t)
                local g = gamemode()
                if not g then return false, "no gamemode" end
                if power_busy ~= nil then return false, "power is already cut" end
                if not g.usesp_light then return false, "base lights are already switched off on the power panel" end
                local rooms = {}
                for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do if valid(lr) then rooms[#rooms + 1] = { lr, lr.isActive } end end
                local mine = { light = true, rooms = rooms }
                power_busy = mine
                FXF.panel_light(g, false)
                after(t, function() if power_busy == mine then power_restore("timer") end end)
                return true, string.format("base lights power cut for %.0f s (%d rooms saved)", t, #rooms), mine
            end,
            pool_only = function(n) return MORE ~= nil and MORE.POOL[n] == true end,   -- 1.9.51 night shift
            -- 1.9.54 (93-96): a HUNT unleashed from the noise meter takes the hunt's cooldown; 94 is a big scare whose
            -- rattled door goes on jammed_doors so big_end always unjams it
            mark_fx = function(n) last_fx[n] = os.time() end,
            big_start = function(n) return FXF.big_start(n) end, big_end = function(why) big_end(why) end,
            jam_add = function(d) FXF.jam_add(d) end }, EFFECTS)
        -- 1.9.51: 89/91 night shift are pool-only (more.lua's pot rules); "running" = the shift is on
        if ok2 and MORE then
            MORE.POOL.night_shift = true; MORE.POOL.night_hour = true
            local pool_running0 = MORE.pool_running
            MORE.pool_running = function(n)
                if n == "night_shift" or n == "night_hour" then return HAUNT_FNAF.ns_on() end
                return pool_running0(n)
            end
        end
        if ok2 then FXF.fnaf = HAUNT_FNAF else log("fnaf.lua init failed: " .. tostring(e2)) end
    end
    for _, n in ipairs(SCARE_ORDER) do
        if not EFFECTS[n] then EFFECTS[n] = { cost = 0, cd = 0, run = function() return false, "not usable now: fnaf.lua did not start (see haunt.log)" end } end
    end
end

-- Sikke (sikke.lua): voice player, body (flipbook), spooks sk_shock / sk_peek / sk_dont / sk_window.
if HAUNT_SIKKE then
    local okz, ez = pcall(HAUNT_SIKKE.init, { S = S, log = log, valid = valid, asset = asset, camera = camera, around = around, gps = gps, player = player,
        after = after, feet_z = feet_z, dist = dist, loc = loc, trace = trace, indoors = indoors, gamemode = gamemode, play_at = play_at,
        big_start = function(n) return FXF.big_start(n) end, big_end = function(why) big_end(why) end, big_running = function() return big_running() end,
        power_mine = function(tok) return tok ~= nil and power_busy == tok end, power_restore = function(why) power_restore(why) end,
        power_cut = function(t)   -- as fnaf.lua's: only the light channel, rooms saved; its timer restores only its own cut
            local g = gamemode()
            if not g then return false, "no gamemode" end
            if power_busy ~= nil then return false, "power is already cut" end
            if not g.usesp_light then return false, "base lights are already switched off on the power panel" end
            local rooms = {}
            for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do if valid(lr) then rooms[#rooms + 1] = { lr, lr.isActive } end end
            local mine = { light = true, rooms = rooms }
            power_busy = mine
            FXF.panel_light(g, false)
            after(t, function() if power_busy == mine then power_restore("timer") end end)
            return true, string.format("base lights power cut (%d rooms saved)", #rooms), mine
        end }, EFFECTS)
    if not okz then log("sikke.lua init failed: " .. tostring(ez)); HAUNT_SIKKE = nil end
end
-- 1.9.74 camera spooks (camera.lua): uses Sikke's body/voice when sikke.lua is loaded.
if HAUNT_CAM then
    local okc, ec = pcall(HAUNT_CAM.init, { S = S, log = log, valid = valid, camera = camera, around = around, gps = gps, player = player,
        after = after, feet_z = feet_z, dist = dist, loc = loc, trace = trace, gamemode = gamemode, play_at = play_at,
        spawn_facing = function(...) return spawn_facing(...) end, figure_setup = function(...) return figure_setup(...) end,
        -- 1.9.90 Sikke at the lens outcomes: heat band, a free Sikke spook (as the phone's run_free), a door bang
        heat_band = function() if FXF.heat and FXF.heat.band then local ok, b = pcall(FXF.heat.band); if ok then return b end end; return 1 end,
        run_free = function(n, why)
            local e = EFFECTS[n]
            if not e or (S["fx_" .. n] or 0) == 0 then return false, n .. " is off" end
            local b = blocked()
            if b then return false, b end
            local ok, done, msg = pcall(e.run, {}, false)
            if not ok then log("ERROR in " .. n .. " (" .. tostring(why) .. "): " .. tostring(done)); return false, "error" end
            if done then log(string.format("%s ran %s for free: %s", tostring(why), n, tostring(msg))) end
            return done, msg
        end,
        door = function() local ok, m = fx_door(); if ok then return ok, m end; return FXF.knock(false) end }, EFFECTS)
    if not okc then log("camera.lua init failed: " .. tostring(ec)); HAUNT_CAM = nil end
end
-- 1.9.84 the phone (phone.lua). run_free: a scare run by the phone itself (no charge, no cooldown; its own rules
-- still refuse it), as fnaf payoffs call scares.
if HAUNT_PHONE then
    local CTRL = { noise_tap = true, noise_unleash = true, noise_end = true, lurker_now = true, lurker_end = true, phone = true, phone_info = true }
    local function free_ok(n)
        local e = EFFECTS[n]
        if not e or CTRL[n] or DISCORD_ONLY[n] or (e.cost or 0) <= 0 or e.plain then return false end
        if n:find("^tease_") or n:find("^payoff_") or n:find("^spook_") or n:find("^noise_") or n:find("_t_") or n:find("^radar_") then return false end
        if S["fx_" .. n] == nil or S["fx_" .. n] == 0 then return false end
        return true
    end
    local okp, ep = pcall(HAUNT_PHONE.init, { S = S, log = log, valid = valid, asset = asset, camera = camera, around = around, gps = gps, player = player,
        after = after, feet_z = feet_z, dist = dist, loc = loc, gamemode = gamemode, play_at = play_at, blocked = blocked,
        spawn_facing = function(...) return spawn_facing(...) end, figure_setup = function(...) return figure_setup(...) end,
        lamps_set = lamps_set, lights_busy = function() return lights_busy end, lights_take = function(g) lights_busy = g end,
        lights_restore = function(why) lights_restore(why) end,
        power_busy = function() return power_busy ~= nil end,
        power_cut = function(t)   -- as fnaf.lua's: only the light channel, rooms saved; its timer restores only its own cut
            local g = gamemode()
            if not g then return false, "no gamemode" end
            if power_busy ~= nil then return false, "power is already cut" end
            if not g.usesp_light then return false, "base lights are already switched off on the power panel" end
            local rooms = {}
            for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do if valid(lr) then rooms[#rooms + 1] = { lr, lr.isActive } end end
            local mine = { light = true, rooms = rooms }
            power_busy = mine
            FXF.panel_light(g, false)
            after(t, function() if power_busy == mine then power_restore("timer") end end)
            return true, string.format("base lights power cut for %.0f s (%d rooms saved)", t, #rooms), mine
        end,
        email = function(topic, text, from) return fx_email(topic, text, from) end, breath = function() return fx_breath(false) end,
        knock = function() return FXF.knock(false) end, stalker = function() return FXF.stalker(false) end, sting = function() return fx_sting() end,
        pool_only = function(n) return MORE ~= nil and MORE.POOL[n] == true end, free_ok = free_ok,
        run_free = function(n, why)
            if not free_ok(n) then return false, n .. " is off or not a scare" end
            local b = blocked()
            if b then return false, b end
            local ok, done, msg = pcall(EFFECTS[n].run, {}, false)
            if not ok then log("ERROR in " .. n .. " (" .. tostring(why) .. "): " .. tostring(done)); return false, "error" end
            if done then log(string.format("%s ran %s for free: %s", tostring(why), n, tostring(msg))) end
            return done, msg
        end }, EFFECTS)
    if not okp then log("phone.lua init failed: " .. tostring(ep)); HAUNT_PHONE = nil end
end
if not HAUNT_PHONE and not EFFECTS.phone then
    EFFECTS.phone = { cost = 0, cd = 0, run = function() return false, "not usable now: phone.lua did not start (see haunt.log)" end }
end
if not HAUNT_CAM then
    for _, n in ipairs({ "cam_watcher", "cam_lens" }) do
        if not EFFECTS[n] then EFFECTS[n] = { cost = 0, cd = 0, run = function() return false, "not usable now: camera.lua did not start (see haunt.log)" end } end
    end
end

-------------------------------------------------------------------------------- scares 44-46 (1.9.6, the user's picks)
-- Kept in EFFECTS only (no new main-chunk locals: Lua's 200 limit). e.stop(why, forget) runs on PANIC / mod off and
-- (forget = true) on a level change.
do
local C0 = { R = 0, G = 0, B = 0, A = 0 }

-- 44 Rearranged: 1-3 loose items within 6 m are remembered. Each time the player is 9 m+ away from them and none of
-- them is on screen, each one shifts 5-15 cm (only if nothing is in the way) and turns 15-45 deg. Up to 3 times in
-- 15 min. Scare 22 moves one item once; this one waits for the player to leave and come back.
local R = { gen = 0 }
local function nudge(a)
    local ok, l = pcall(loc, a)
    if not ok or a:GetAddress() == held_addr() then return false end
    local r = a:K2_GetActorRotation()
    local da, s = math.random() * 2 * math.pi, rnd(5, 15)
    local to = { X = l.X + math.cos(da) * (s + 20), Y = l.Y + math.sin(da) * (s + 20), Z = l.Z }
    local blk = true
    pcall(function() blk = ksl():LineTraceSingle(player(), l, to, 0, false, { a }, 0, {}, true, C0, C0, 0) end)
    if blk then s = 0 end
    local turn = (math.random() < 0.5 and -1 or 1) * rnd(15, 45)
    a:K2_SetActorLocationAndRotation({ X = l.X + math.cos(da) * s, Y = l.Y + math.sin(da) * s, Z = l.Z + 1 },
        { Pitch = r.Pitch, Yaw = r.Yaw + turn, Roll = r.Roll }, false, {}, true)
    pcall(function()
        a.StaticMesh:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None"))
        a.StaticMesh:SetPhysicsAngularVelocityInDegrees({ X = 0, Y = 0, Z = 0 }, false, FName("None"))
    end)
    return true
end
EFFECTS.rearrange = { cost = 2, cd = 900, stop = function() R.gen = R.gen + 1 end, run = function(_, fixed)
    local cam = camera()
    if not cam then return false, "no camera" end
    local c = loose_props(cam, 100, 600)
    if #c == 0 then return false, "no loose item within 6 m" end
    for i = #c, 2, -1 do local j = math.random(i); c[i], c[j] = c[j], c[i] end
    local items = {}
    for i = 1, math.min(#c, fixed and 3 or math.random(1, 3)) do items[i] = c[i][1] end
    R.gen = R.gen + 1
    local gen, t0, moves, away = R.gen, os.clock(), 0, false
    local function tick()
        if R.gen ~= gen then return end
        if os.clock() - t0 > 900 or moves >= 3 then log(string.format("rearrange: done (%d time(s) moved)", moves)); return end
        local cam2 = camera()
        local sx, sy, sz, n = 0, 0, 0, 0
        for _, a in ipairs(items) do if valid(a) then local ok, l = pcall(loc, a); if ok then sx, sy, sz, n = sx + l.X, sy + l.Y, sz + l.Z, n + 1 end end end
        if n == 0 then log("rearrange: the items are gone"); return end
        if cam2 then
            local far = dist(cam2, { X = sx / n, Y = sy / n, Z = sz / n }) > 900
            local seen = false
            for _, a in ipairs(items) do if valid(a) then pcall(function() if a:WasRecentlyRendered(0.3) then seen = true end end) end end
            if far and not seen and not away then
                away = true
                moves = moves + 1
                local k = 0
                for _, a in ipairs(items) do if valid(a) then local ok, did = pcall(nudge, a); if ok and did then k = k + 1 end end end
                log(string.format("rearrange: the player left (%.0f m away), %d item(s) shifted (%d of 3)", dist(cam2, { X = sx / n, Y = sy / n, Z = sz / n }) / 100, k, moves))
            elseif not far then away = false end
        end
        after(1, tick)
    end
    after(1, tick)
    return true, string.format("%d item(s) here shift a little each time the player leaves (up to 3 times, 15 min)", #items)
end }

-- 45 Dead quiet: the game's ambience goes silent for 8-15 s, then one small noise, then it fades back. The game plays
-- its ambience (128 of 135 assets in audio/ambience) through cl_ambient, rain through cl_rain; its volume settings use
-- SoundClass_SetVolume on those classes (lib). Haunt never touches those: it pushes its own empty SoundMix with a
-- volume override on the three classes, and pops it again (also on PANIC / mod off / level change). The mix is made
-- once, rooted (RF_MarkAsRootSet | RF_Transient), so garbage collection can never free it while it is pushed.
local QCLS = { "/Game/audio/classes/cl_ambient.cl_ambient", "/Game/audio/classes/cl_rain.cl_rain", "/Game/audio/classes/cl_music_amb.cl_music_amb" }
local Q = { on = false, gen = 0, mix = nil }
-- 1.9.39: the 1.9.6 call passed the name as FName("HauntQuietMix"); a friend's game refused it ("could not make
-- Haunt's sound mix", error swallowed). Now the call shape BPML_GenericFunctions uses in this game is tried first
-- (name 0 = auto name, outer GameInstance or /Engine/Transient), each failure is logged with UE4SS's error text,
-- and the mix is rooted through the internal RootSet flag (1 << 30) as well as RF_MarkAsRootSet.
local function quiet_mix()
    if valid(Q.mix) then return Q.mix end
    -- 1.9.50: UE4SS's StaticFindObject throws on "/Engine/Transient" (a package, not Package.Object):
    -- "GetPackageNameFromLongName: Name wasn't long" (haunt.log 2026-12-05 22:07:24) ended scare 45 before any try
    local okm, m = pcall(StaticFindObject, "/Engine/Transient.HauntQuietMix")
    if okm and valid(m) then Q.mix = m; return m end
    local cls = StaticFindObject("/Script/Engine.SoundMix")
    if not valid(cls) then log("dead quiet: the engine's SoundMix class was not found"); return nil end
    local outers = {}
    local okt, tp = pcall(StaticFindObject, "/Engine/Transient"); if okt and valid(tp) then outers[#outers + 1] = { tp, "/Engine/Transient" } end
    local gi = FindFirstOf("GameInstance"); if valid(gi) then outers[#outers + 1] = { gi, "GameInstance" } end
    local tries = {}
    for _, o in ipairs(outers) do
        tries[#tries + 1] = { o[2] .. ", auto name", function() return StaticConstructObject(cls, o[1], 0, 0xC0, 0x40000000, false, false, nil, nil, nil) end }
    end
    if outers[1] then tries[#tries + 1] = { outers[1][2] .. ", named", function() return StaticConstructObject(cls, outers[1][1], FName("HauntQuietMix"), 0xC0) end } end
    local errs = {}
    for _, t in ipairs(tries) do
        local ok, r = pcall(t[2])
        if ok and valid(r) then
            Q.mix = r
            log("dead quiet: made Haunt's sound mix (" .. t[1] .. ")" .. (#errs > 0 and ("; earlier tries failed: " .. table.concat(errs, " | ")) or ""))
            return r
        end
        errs[#errs + 1] = t[1] .. ": " .. (ok and "no object" or tostring(r)):gsub("%s+", " "):sub(1, 160)
    end
    log("dead quiet: could not make Haunt's sound mix: " .. (#errs > 0 and table.concat(errs, " | ") or "no outer object found"))
    return nil
end
local function quiet_off(why, forget)
    Q.gen = Q.gen + 1
    if not Q.on then return end
    Q.on = false
    local mix = Q.mix
    if not valid(mix) then return end
    for _, c in ipairs(QCLS) do pcall(function() gps():ClearSoundMixClassOverride(player(), mix, asset(c), forget and 0 or 2) end) end
    pcall(function() gps():PopSoundMixModifier(player(), mix) end)
    log("dead quiet over (" .. tostring(why) .. "): ambience back")
end
EFFECTS.quiet = { cost = 3, cd = 900, stop = quiet_off, run = function(_, fixed)
    if Q.on then return false, "it is already quiet" end
    local mix = quiet_mix()
    if not mix then return false, "could not make Haunt's sound mix" end
    local n = 0
    for _, c in ipairs(QCLS) do
        local cl = asset(c)
        if valid(cl) and pcall(function() gps():SetSoundMixClassOverride(player(), mix, cl, 0.0, 1.0, 1.5, true) end) then n = n + 1 end
    end
    if n == 0 then return false, "the game's ambience sound class was not found" end
    gps():PushSoundMixModifier(player(), mix)
    Q.on = true
    local gen, T = Q.gen, fixed and 10 or rnd(8, 15)
    after(T, function()
        if Q.gen ~= gen then return end
        local cam, yaw = camera()
        if cam then
            local snd = ({ SOUNDS.snap, SOUNDS.metal, SOUNDS.crackle, DOORHIT })[math.random(4)]
            play_at(snd, around(cam, yaw + rnd(100, 260), rnd(400, 800), 0), 0.8)
        end
        after(2, function() if Q.gen == gen then quiet_off("time") end end)
    end)
    return true, string.format("dead quiet for %.0f s (%d sound class(es) silenced), then one small noise", T, n)
end }

-- 46 Ritual (Discord only): HauntBot posts a Join button; if enough friends join within 30 s it sends "ritual <n>".
-- No Spook Points (its own cooldown, ritual_cd min). 4+ joined = the HUNT; else one random big scare (29-38) that is
-- on and off cooldown. The big-scare gap still applies.
local RITUAL_BIG = { "chase", "false_hunt", "dont_look", "mannequin", "ceiling", "eyes", "presence", "fog_hunt" }
EFFECTS.ritual = setmetatable({ cost = 0, run = function(args, fixed)
    local n = tonumber(args and args[1]) or (fixed and 2 or 0)
    local now = os.time()
    if not fixed and last_big and now - last_big < S.big_gap then
        return false, string.format("a big scare ran %d min ago (big scares at most every %d min, next one in %d:%02d)", math.floor((now - last_big) / 60), math.floor(S.big_gap / 60), math.floor((S.big_gap - (now - last_big)) / 60), (S.big_gap - (now - last_big)) % 60)
    end
    local pool_ = {}
    local function ready(x) return S["fx_" .. x] ~= 0 and not (last_fx[x] and now - last_fx[x] < FXF.cd(EFFECTS[x])) end
    if n >= 4 and ready("hunt") then pool_ = { "hunt" }
    else for _, x in ipairs(RITUAL_BIG) do if ready(x) then pool_[#pool_ + 1] = x end end end
    for i = #pool_, 2, -1 do local j = math.random(i); pool_[i], pool_[j] = pool_[j], pool_[i] end
    for _, x in ipairs(pool_) do
        local ok, done, msg = pcall(EFFECTS[x].run, {}, fixed)
        if ok and done then
            last_fx[x] = now; last_big = now
            return true, string.format("ritual of %d: %s", n, msg)
        end
        log(string.format("ritual: %s could not run (%s)", x, tostring(ok and msg or done)))
    end
    return false, "no big scare can run right now (all off, on cooldown or not possible here)"
end, nocap = true }, { __index = function(_, k) if k == "cd" then return S.ritual_cd * 60 end end })   -- cooldown from the menu
end

-- 1.9.65 (user 2026-12-08): clear all cooldowns, 10 points, alone or with a pot. plain = no price changes, bonuses,
-- big-scare or per-minute rules (run_effect). Refused (so not charged) when nothing is on cooldown; the ritual's stays.
EFFECTS.clear_cd = { cost = 10, cd = 0, plain = true, run = function()
    local now, n = os.time(), 0
    for k, t in pairs(last_fx) do local e = EFFECTS[k]; if k ~= "ritual" and e and now - t < FXF.cd(e) then n = n + 1 end end
    local gap = last_big ~= nil and now - last_big < S.big_gap
    local pl = MORE ~= nil and MORE.pool.ready > now
    if n == 0 and not gap and not pl then return false, "nothing is on cooldown" end
    for k in pairs(last_fx) do if k ~= "ritual" then last_fx[k] = nil end end
    last_big = nil
    if MORE then MORE.pool.ready = 0 end
    return true, string.format("cooldowns cleared (%d scares%s%s)", n, gap and ", big-scare gap" or "", pl and ", pot-only cooldown" or "")
end }

-- (1.9.36: quiet debt and the faster refill while paused are gone: wallets are shared by all players now.)
local last_scare = os.time()
-- Every wallet fills in real time (FXF.wal_now); this brings them all up to date (menu, status).
local refill
refill = function() for _, p in pairs(POOLS) do FXF.wal_now(p) end end

-- source: "test" (test button: fixed placement, skips budget, cooldowns and the on/off switches), "random mode",
-- "inbox", or "discord:<name>".
-------------------------------------------------------------------------------- bonuses (1.9.12, the user's picks)
-- Streak: a friend who scares on 3 real days in a row gets streak_pts on the 3rd (6th, 9th...) day. Pair: scares from
-- two different friends within pair_s seconds give each pair_pts. PANIC refund: Spook Points paid in the last 60 s
-- come back. Missions (docs/MISSIONS.md): the mod posts one situation at a time (HauntBot DMs it to friends with
-- /haunt-notify, never to the player); a friend's scare that ARRIVES while the player is in it pays mission pay.
-- One table, no new main-chunk locals beyond BON (Lua's 200 limit).
local BON = { charges = {}, last = nil, mission = nil, next_at = os.time() + 120, done = nil, slept = false, woke = 0 }
-- over: the bonus may go past the wallet size (1.9.61: a mission or streak reward was lost when the wallet was full);
-- never above overflow_max (1.9.65, default 20). Regen just waits until the points are spent below the size again.
function BON.give(key, n, why, over)
    local p = pool(key)
    local cap = over and math.max(p.b, math.min(p.b + n, math.max(S.budget_max, S.overflow_max))) or math.max(p.b, math.min(p.b + n, S.budget_max))
    local got = cap - p.b
    p.b = cap; FXF.wal_touch(p)
    log(string.format("bonus +%d for %s (%s), now %d%s", got, key, why, p.b, got < n and string.format(" (%d lost, wallet full)", n - got) or ""))
    return got
end
function BON.hour() local h = 12; pcall(function() h = gamemode().daynightCycle.timeZ.X end); return h end
function BON.night() local h = BON.hour(); return h >= 20 or h < 5 end
function BON.speed() local v = 0; pcall(function() local x = player():GetVelocity(); v = math.sqrt(x.X * x.X + x.Y * x.Y) end); return v end
function BON.pitch()
    local p = 0
    pcall(function() p = first("PlayerController").PlayerCameraManager:GetCameraRotation().Pitch end)
    return p
end
-- { id, text (after "scare them while they"), window min, pay, check(name), when ("night"/"day"/nil) }
BON.LIST = {
    { 1, "use the computer or another screen", 30, 1, function() return valid(player().activeInterface) end },
    { 2, "are in bed or asleep", 30, 2, function() local g = gamemode(); return g.isSleep or g.dreaming end },
    { 3, "are outside at night", 20, 2, function() return BON.night() and not indoors() end, "night" },
    { 4, "are outside in the day", 20, 2, function() return not BON.night() and not indoors() end, "day" },
    { 13, "stand still", 15, 1, function() return BON.speed() < 5 end },
    { 18, "hold an object", 20, 1, function() return held_addr() ~= nil end },
    { 19, "drive the ATV", 25, 3, function() return valid(player().atv) end },
    { 25, "have their flashlight on", 20, 1, function() return player().flashlight == true end },
    { 29, "sit on a chair", 25, 1, function() local p = player(); return valid(p.sittingOn) and not valid(p.atv) end },
    { 32, "look up at the sky", 20, 2, function() return BON.pitch() > 50 and not indoors() end },
    { 37, "have just woken up (2 min)", 15, 2, function() return os.time() - BON.woke <= 120 end },
    { 38, "are running", 15, 1, function() return BON.speed() > 450 end },
    { 39, "are walking slowly", 20, 1, function() local v = BON.speed(); return v > 20 and v < 200 end },
    { 40, "are crouching", 15, 2, function() return player().bIsCrouched == true end },
    -- BON.before: last_scare before this scare ran (run_effect has already set last_scare to now when this is checked)
    { 46, "have had no scare for 10 min", 30, 1, function() return os.time() - (BON.before or last_scare) >= 600 end },
    { 50, "are indoors at night", 25, 1, function() return BON.night() and indoors() end, "night" },
    { 51, "read their mail: send the email scare (/spook email or /haunt-email) while they are inside", 30, 1,
        function(name) return name == "email" and indoors() end },
}
-- every few seconds from the main loop: wake-up time, mission expiry, next mission
function BON.tick()
    local now = os.time()
    -- 1.9.61 (user 2026-12-08): while the game is paused or in the main menu, every wallet fills pause_x times as fast
    -- (only while the game runs; closed game = normal speed). Done by moving each wallet's next-point time earlier.
    -- and while the game was closed closed_x times (haunt_lastrun.txt = when this game last ran; checked once at start)
    if not BON.pt then
        pcall(function()
            local last, t0 = FXF.lastrun0, FXF.load_t or now
            if last and S.closed_x > 1 and t0 - last > 60 then
                local n = 0
                for _, p in pairs(POOLS) do
                    local from = math.max(p.at0 or t0, last)   -- only time this wallet was not yet counted when the game closed
                    if p.b < S.budget_max and t0 > from then p.at = p.at - (S.closed_x - 1) * (t0 - from); n = n + 1; FXF.wal_now(p) end
                end
                pcall(FXF.wal_save)
                log(string.format("game was closed %d min: %d wallet(s) filled %sx as fast for that time", math.floor((t0 - last) / 60), n, fmt(S.closed_x)))
            end
        end)
    end
    if not BON.lr or now - BON.lr >= 30 then
        BON.lr = now
        pcall(function() local f = io.open(base .. "haunt_lastrun.txt", "w"); if f then f:write(now .. "\n"); f:close() end end)
    end
    local dt = now - (BON.pt or now); BON.pt = now
    if S.pause_x > 1 and dt > 0 and dt <= 60 then
        local why = blocked()
        if why == "game is paused" or (why and why:find("^not in a game")) then
            for _, p in pairs(POOLS) do if p.b < S.budget_max then p.at = p.at - (S.pause_x - 1) * dt end end
        end
    end
    local g = gamemode()
    local asleep = g and (g.isSleep or g.dreaming) or false
    if BON.slept and not asleep then BON.woke = now end
    BON.slept = asleep
    local m = BON.mission
    if m and now >= m.till then
        log("mission expired: " .. m.text); BON.done = { text = m.text, who = "nobody", pay = 0, t = now }
        BON.mission = nil; BON.next_at = now + S.mission_min * 60
    end
    if not BON.mission and S.mission_on ~= 0 and S.enabled ~= 0 and S.allow_discord ~= 0 and now >= BON.next_at and player() then
        local night, pick = BON.night(), {}
        for _, x in ipairs(BON.LIST) do
            if not x[6] or (x[6] == "night") == night then pick[#pick + 1] = x end
        end
        local x = pick[math.random(#pick)]
        local pay = math.max(1, math.floor(x[4] * S.mission_pay + 0.5))
        BON.mission = { id = x[1], text = x[2], till = now + x[3] * 60, pay = pay, check = x[5], n = (BON.n or 0) + 1 }
        BON.n = BON.mission.n
        log(string.format("mission %d posted: scare them while they %s (+%d, %d min)", x[1], x[2], pay, x[3]))
    end
end
-- 1.9.61: does this scare do the mission right now? Checked BEFORE it runs (run_effect), so the mission scare can be
-- free (mission_free) and a scare that changes what the player does still counts.
function BON.match(name)
    local m = BON.mission
    if not m or S.mission_on == 0 then return nil end
    local ok, yes = pcall(m.check, name)
    if ok and yes then return m end
    return nil
end
-- a friend's scare played: did it do the mission? run_effect leaves the matched mission in BON.hit. A scare that waits
-- (asleep/paused) is paid when it plays, not when it is queued (1.9.61 fix: the asleep mission paid at queue time).
function BON.arrived(key, who)
    local m = BON.hit; BON.hit = nil
    if not m or m ~= BON.mission or S.mission_on == 0 then return nil end
    local got = BON.give(key, m.pay, "mission " .. m.id, true)
    BON.done = { text = m.text, who = who, pay = m.pay, t = os.time() }
    BON.mission = nil; BON.next_at = os.time() + S.mission_min * 60
    return string.format("; mission done: +%d Spook Points%s", got, got < m.pay and string.format(" (%d lost, wallet very full)", m.pay - got) or "")
end
-- a friend's scare happened and was paid: streak and pair bonus; remember the charge for a PANIC refund
function BON.paid(key, cost, free)
    local now = os.time()
    if cost > 0 then BON.charges[#BON.charges + 1] = { k = key, n = cost, t = now } end
    while #BON.charges > 0 and now - BON.charges[1].t > 60 do table.remove(BON.charges, 1) end
    local extra = ""
    if S.pair_on ~= 0 and cost > 0 then   -- 1.9.61: only paid scares (not the free scare of the day / a free mission scare)
        local l = BON.last
        if l and l.k ~= key and now - l.t <= S.pair_s and not l.paired then
            BON.give(l.k, S.pair_pts, "pair", true); BON.give(key, S.pair_pts, "pair", true)
            extra = string.format("; teamwork with another friend: +%d each", S.pair_pts)
            BON.last = { k = key, t = now, paired = true }
        else BON.last = { k = key, t = now } end
    end
    if S.streak_on ~= 0 then
        pcall(function()   -- haunt_streak.txt: <key>=<last day> <days in a row>
            local today, m, out = os.date("%Y-%m-%d"), {}, {}
            local yday = os.date("%Y-%m-%d", now - 86400)
            local f = io.open(base .. "haunt_streak.txt", "r")
            if f then for l in f:lines() do local k, d, c = l:match("^(.-)=(%S+) (%d+)"); if k then m[k] = { d, tonumber(c) } end end f:close() end
            local e = m[key]
            if not e or e[1] ~= today then
                local c = (e and e[1] == yday) and e[2] + 1 or 1
                m[key] = { today, c }
                if c % 3 == 0 then BON.give(key, S.streak_pts, c .. " days in a row", true); extra = extra .. string.format("; %d days in a row: +%d", c, S.streak_pts) end
            end
            for k, v in pairs(m) do if v[1] == today or v[1] == yday then out[#out + 1] = k .. "=" .. v[1] .. " " .. v[2] end end
            f = io.open(base .. "haunt_streak.txt", "w")
            if f then f:write(table.concat(out, "\n") .. "\n"); f:close() end
        end)
    end
    return extra
end
function BON.refund(label)
    if S.panic_refund == 0 then BON.charges = {}; return end
    local now, n = os.time(), 0
    for _, c in ipairs(BON.charges) do
        if now - c.t <= 60 then local p = pool(c.k); p.b = math.max(p.b, math.min(math.max(S.budget_max, S.overflow_max), p.b + c.n)); FXF.wal_touch(p); n = n + c.n end
    end
    BON.charges = {}
    if n > 0 then log(string.format("%s refund: %d Spook Point(s) paid in the last 60 s given back", label or "PANIC", n)) end
end
function BON.status(f)
    local m = BON.mission
    if m then f:write(string.format("mission=%d|%d|%d|%d|%s\n", m.n, m.till, m.pay, m.id, m.text)) end
    f:write("mission_free=" .. fmt(S.mission_free) .. "\n")   -- 1.9.61 HauntBot: "that scare is free up to N"
    if BON.done then f:write(string.format("mission_last=%d|%d|%s|%s\n", BON.done.t, BON.done.pay, (BON.done.who:gsub("[|\r\n]", " ")), BON.done.text)) end
    f:write(string.format("bonus=%d %d %d %d %d %d\n", S.streak_on, S.streak_pts, S.pair_on, S.pair_s, S.pair_pts, S.panic_refund))
    pcall(function()
        local df = io.open(base .. "haunt_streak.txt", "r")
        if df then for l in df:lines() do if l:find("=") then f:write("streak_" .. l .. "\n") end end df:close() end
    end)
end

-- payers (1.9.7, HauntBot's pots): { [pool key] = points } several friends put in; they pay the price (minus the
-- teamwork discount) together, instead of the sender's own pool.
-- skip (1.9.65): pay ceil(wait/60) points (1..skip_max, never discounted) to ignore this scare's cooldown and the big gap
local function run_effect(name, args, source, payers, skip)
    local e = EFFECTS[name]
    if not e then log("ignored unknown scare '" .. tostring(name) .. "' from " .. source); return false, "unknown scare" end
    local why = blocked()
    local test = source == "test"
    local pl, fee = e.plain, 0   -- 1.9.65 clear_cd: fixed price, no rules or bonuses around it
    skip = skip and not payers
    -- 1.9.51 night shift (fnaf 89/91): the price charged now; e.cost stays the base for the big-scare rules and heat
    local cost = e.cost
    if not test and not pl then cost = FXF.big_off(cost, name) end   -- 1.9.61 big scares half price
    local sale = cost
    if FXF.fnaf and FXF.fnaf.price and not test and not pl then local okp, c = pcall(FXF.fnaf.price, name, cost, source); if okp and type(c) == "number" then cost = c end end
    local ns_cost = cost
    -- 1.9.61 (user 2026-12-08): a friend's price follows the heat: calm player cheaper (price_calm %), very scared player
    -- dearer (price_hot %). Not for pots (their price is collected before) or the player's own scares.
    if FXF.heat and FXF.heat.price and not test and not pl and not payers and source:find("^discord:") then
        local okh, c = pcall(FXF.heat.price, cost); if okh and type(c) == "number" then cost = c end
    end
    -- 1.9.61 missions: the scare that does the mission is free up to mission_free points (bigger ones get that much off)
    local mm = nil
    BON.hit = nil
    if not test and not pl and not payers and source:find("^discord:") and source ~= "discord:ritual" then
        if BON.forced and BON.forced == BON.mission then mm = BON.forced else mm = BON.match(name) end
    end
    local mfree = mm and math.min(cost, math.max(0, S.mission_free)) or 0
    local pay = cost - mfree
    local P = pool(key_of(source))
    -- 1.9.10 daily bonus: a friend's first scare of each real day (this PC's date) costs nothing; rules still apply
    -- (1.9.61: not used up by a mission scare that is free anyway)
    local today = os.date("%Y-%m-%d")
    local free = not test and not pl and not payers and pay > 0 and S.daily_free ~= 0 and e.cost > 0 and e.cost <= S.daily_free_max and source:find("^discord:") and key_of(source) ~= "discord:pot" and P.day ~= today
    if not why and not test then
        local now = os.time()
        local cdl = last_fx[name] and FXF.cd(e) - (now - last_fx[name]) or 0
        local gl = (e.cost >= 6 and not pl and last_big) and S.big_gap - (now - last_big) or 0
        if S.enabled == 0 then why = "Haunt mod is off"
        elseif source:find("^discord") and S.allow_discord == 0 then why = "Discord friends are not allowed right now"
        elseif S["fx_" .. name] == 0 then why = name .. " scares are turned off"
        elseif cdl > 0 and not skip then why = string.format("%s cooldown (%d s left)", name, cdl)
        elseif MORE and MORE.POOL[name] then why = MORE.pool_why(name, payers) end   -- 1.9.17 pool-only spooks
        local keep = {}
        for _, t in ipairs(recent) do if now - t < 60 then keep[#keep + 1] = t end end
        recent = keep
        if not why and not pl and #recent >= S.per_minute then why = string.format("already %d scares this minute (max %d)", #recent, S.per_minute) end
        if not why and gl > 0 and not skip then why = string.format("a big scare ran %d min ago (big scares at most every %d min, next one in %d:%02d)", math.floor((now - last_big) / 60), math.floor(S.big_gap / 60), math.floor((S.big_gap - (now - last_big)) / 60), (S.big_gap - (now - last_big)) % 60) end
        if payers then
            local have = 0
            for k, n in pairs(payers) do have = have + n; if not why and pool(k).b < n then why = "a friend in the pot no longer has the points he put in" end end
            local need = math.ceil(cost * (100 - S.pot_discount) / 100)
            if not why and have < need then why = string.format("the pot has %d points, needs %d", have, need) end
        end
        if skip and (cdl > 0 or gl > 0) then fee = math.max(1, math.min(S.skip_max, math.ceil(math.max(cdl, gl) / 60))) end
        if not why and not payers and P.b < (free and 0 or pay) + fee then why = string.format("not enough Spook Points (you have %d, it needs %d)", P.b, (free and 0 or pay) + fee) end
    end
    if why then status = name .. " skipped: " .. why; log("skipped " .. name .. " from " .. source .. VIA .. ": " .. why); return false, why end
    local t0 = os.clock()
    local ok, done, msg = pcall(e.run, args or {}, test)
    local ms = (os.clock() - t0) * 1000
    if ms > 8 then log(string.format("slow start: %s took %.0f ms in one frame (the player may notice a stutter)", name, ms)) end
    if not ok then
        status = name .. " failed (see haunt.log)"; log("ERROR in " .. name .. ": " .. tostring(done))
        if big_running() == name then pcall(big_end, "error") end
        -- the friend sees the reason (without the file path), the player's haunt.log has all of it
        return false, "a bug in the Haunt mod (" .. tostring(done):gsub("^.-:%d+: ", ""):sub(1, 120) .. "), please send haunt.log to the player"
    end
    if not done then status = name .. ": " .. msg; log("could not do " .. name .. " (" .. source .. VIA .. "): " .. msg); return false, msg end
    if not test then
        if payers then
            local left = math.ceil(cost * (100 - S.pot_discount) / 100)
            for k, n in pairs(payers) do
                local c = math.min(n, left); local pk = pool(k); pk.b = pk.b - c; pk.here = true; FXF.wal_touch(pk); left = left - c
                if c > 0 then BON.charges[#BON.charges + 1] = { k = k, n = c, t = os.time() } end   -- PANIC refund
            end
        elseif free then
            P.day = today; P.b = P.b - fee; P.here = true; FXF.wal_touch(P)
            msg = msg .. " (your free scare of the day: no Spook Points used)" .. BON.paid(key_of(source), fee)
        else
            P.b = P.b - pay - fee
            if pay + fee > 0 then P.here = true; FXF.wal_touch(P) end
            if source:find("^discord:") and pay + fee > 0 and not pl then msg = msg .. BON.paid(key_of(source), pay + fee) end
            if sale < e.cost then msg = msg .. string.format(" (big scare half price: %d instead of %d)", sale, e.cost) end
            if ns_cost < sale then msg = msg .. string.format(" (night shift: %d instead of %d)", ns_cost, sale) end
            if cost ~= ns_cost then msg = msg .. string.format(" (player is %s: %d instead of %d)", cost < ns_cost and "calm" or "very scared", cost, ns_cost) end
            if mfree > 0 then msg = msg .. (pay > 0 and string.format(" (mission scare: %d of %d points free)", mfree, cost) or " (mission scare: free)") end
        end
        if fee > 0 then msg = msg .. string.format(" (skipped the wait: +%d)", fee) end
        if mm then BON.hit = mm end
        if not pl then
            last_fx[name] = os.time()
            if MORE and MORE.POOL[name] then MORE.pool_started(name) end
            if e.cost >= 6 then last_big = os.time() end
            last_scare = os.time()
            recent[#recent + 1] = os.time()
        end
    end
    if FXF.heat and not pl then pcall(FXF.heat.on_scare, name, source, e.cost) end   -- 1.9.26 heat meter
    if FXF.paused and not pl then pcall(FXF.paused.on_scare, name, e.cost) end   -- 1.9.63 glitched pause window
    status = msg
    log(source .. VIA .. ": " .. msg .. string.format(" [Spook Points of %s %d/%d]", key_of(source), P.b, S.budget_max))
    return true, msg
end

-- Everything that is running stops and the world goes back (PANIC and turning the mod off).
local function restore_all(why, dream)   -- dream (1.9.62): keep the heat and waiting tease payoffs
    if INTERF then INTERF.stop(why) end
    if HAUNT_SIKKE then pcall(HAUNT_SIKKE.stop, why) end
    if HAUNT_CAM then pcall(HAUNT_CAM.stop, why) end   -- 1.9.74
    if HAUNT_PHONE then pcall(HAUNT_PHONE.stop, why) end   -- 1.9.84
    hunt_busy = false
    stalker_busy = false
    remote_until = 0
    lights_restore(why)
    power_restore(why)
    flash_restore(why)
    trip_end(why)
    cup_restore(why)
    on_restore(why)
    big_end(why)
    SND.stop(why)
    for _, e in pairs(EFFECTS) do if rawget(e, "stop") then pcall(e.stop, why, nil, dream) end end   -- 44-46
    if FXF.heat and not dream then pcall(FXF.heat.stop, why) end   -- 1.9.26
    if FXF.stakes then pcall(FXF.stakes.stop, why) end   -- 1.9.27 consequence costs back
    if FXF.caught then pcall(FXF.caught.stop, why) end   -- 1.9.31
    if FXF.paused then pcall(FXF.paused.stop, why) end   -- 1.9.63 event flag down
end

local stress_gen = 0   -- bumped by PANIC / level change: a running stress test stops
local function panic(held)
    held = held or 0
    stress_gen = stress_gen + 1
    BON.refund()
    restore_all("panic")
    -- 1.9.89 (user 2026-12-10): PANIC stops what is running and waiting, it no longer turns Haunt or random scares off
    status = "PANIC: everything stopped"
    log(string.format("panic: every running scare and sound stopped, %d waiting scare(s) dropped; Haunt mod stays on (enabled=%d random=%d)", held, S.enabled, S.random))
end

-- Random scare: any scare type that is on, never the same type twice in a row (sounds pick their own kind).
local function random_scare(source)
    local pool = {}
    for _, n in ipairs(SCARE_ORDER) do
        if S["fx_" .. n] ~= 0 and n ~= last_random and (not NOT_RANDOM[n] or source == "test") and not DISCORD_ONLY[n] then pool[#pool + 1] = n end
    end
    if #pool == 0 then log("random scare: no scare type is on"); return false, "no scare type is on" end
    local n = pool[math.random(#pool)]
    last_random = n
    return run_effect(n, {}, source)
end

-- Test buttons (flat menu, VR menu). Fire 3 s after the press so the menu can be closed first. Fixed placement.
local TESTS = {
    { id = "whisper_behind", label = "whisper behind you",  fx = "sound", args = { "whisper", "behind" } },
    { id = "footsteps_left", label = "footsteps on your left", fx = "sound", args = { "footsteps", "left" } },
    { id = "laugh_right",    label = "laugh on your right", fx = "sound", args = { "laugh", "right" } },
    { id = "scream_far",     label = "far-away scream",     fx = "sound", args = { "scream", "far" } },
    { id = "flicker",        label = "flicker lights",      fx = "flicker" },
    { id = "door",           label = "slam / open a door",  fx = "door" },
    { id = "spawn",          label = "item behind you",     fx = "spawn" },
    { id = "figure",         label = "shadow figure",       fx = "figure" },
    { id = "ghost",          label = "ghost",               fx = "ghost" },
    { id = "sting",          label = "jump sting",          fx = "sting" },
    { id = "breath",         label = "breath",              fx = "breath" },
    { id = "stalker",        label = "stalker",             fx = "stalker" },
    { id = "switch",         label = "light switch",        fx = "switch" },
    { id = "power",          label = "power cut",           fx = "power" },
    { id = "throw",          label = "thrown item",         fx = "throw" },
    { id = "knock",          label = "knocking",            fx = "knock" },
    { id = "email",          label = "email",               fx = "email" },
    { id = "hunt",           label = "HUNT",                fx = "hunt" },
    { id = "random",         label = "random scare",        fx = "random" },
    { id = "lights_out",     label = "lights out",          fx = "lights_out", num = 18 },
    { id = "trip",           label = "trip",                fx = "trip", num = 19 },
    { id = "flashlight_flicker", label = "flashlight flicker", fx = "flashlight_flicker", num = 20 },
    { id = "tip",            label = "falling item",        fx = "tip", num = 21 },
    { id = "moved",          label = "moved item",          fx = "moved", num = 22 },
    { id = "bang",           label = "bang",                fx = "bang", num = 23 },
    { id = "cupboard",       label = "cupboard",            fx = "cupboard", num = 24 },
    { id = "cupboards",      label = "cupboards",           fx = "cupboards", num = 25 },
    { id = "water",          label = "water",               fx = "water", num = 26 },
    { id = "light_on",       label = "light on",            fx = "light_on", num = 27 },
    { id = "doorside",       label = "door side",           fx = "doorside", num = 28 },
    { id = "chase", label = "the chase", fx = "chase", num = 29 },
    { id = "false_hunt", label = "false hunt", fx = "false_hunt", num = 30 },
    { id = "lockdown", label = "lockdown", fx = "lockdown", num = 31 },
    { id = "storm", label = "storm reveal", fx = "storm", num = 32 },
    { id = "dont_look", label = "don't look", fx = "dont_look", num = 33 },
    { id = "mannequin", label = "mannequin", fx = "mannequin", num = 34 },
    { id = "ceiling", label = "in the ceiling", fx = "ceiling", num = 35 },
    { id = "eyes", label = "eyes in the dark", fx = "eyes", num = 36 },
    { id = "presence", label = "presence", fx = "presence", num = 37 },
    { id = "fog_hunt", label = "fog hunt", fx = "fog_hunt", num = 38 },
    { id = "atv_light", label = "ATV 1", fx = "atv_light", num = 39 },
    { id = "atv_moved", label = "ATV 2", fx = "atv_moved", num = 40 },
    { id = "atv_engine", label = "ATV 3", fx = "atv_engine", num = 41 },
    { id = "interference", label = "interference", fx = "interference", num = 42 },
    { id = "interf_reset", label = "scare 42: reset progress", fx = "interf_reset", num = 42 },
    { id = "asmongold", label = "Asmongold", fx = "asmongold", num = 43 },
    { id = "rearrange", label = "moved things", fx = "rearrange", num = 44 },
    { id = "quiet", label = "dead quiet", fx = "quiet", num = 45 },
    { id = "ritual", label = "ritual (as if 2 joined)", fx = "ritual", num = 46 },
    { id = "watcher", label = "watcher", fx = "watcher", num = 47 },
    { id = "vent_doll", label = "vent doll", fx = "vent_doll", num = 48 },
    { id = "mimic_steps", label = "copied steps", fx = "mimic_steps", num = 49 },
    { id = "fake_safe", label = "fake safe", fx = "fake_safe", num = 50 },
    { id = "lights_toward", label = "lights toward you", fx = "lights_toward", num = 51 },
    { id = "dont_move", label = "don't move", fx = "dont_move", num = 52 },
    { id = "infrasound", label = "infrasound", fx = "infrasound", num = 53 },
    { id = "red_light", label = "red light", fx = "red_light", num = 54 },
    { id = "shadow_corner", label = "shadow in the corner", fx = "shadow_corner", num = 55 },
    { id = "jerky", label = "jerky figure", fx = "jerky", num = 56 },
    { id = "lurker", label = "lurker (first one in 2 s)", fx = "lurker", num = 57 },
    { id = "fake_out", label = "fake-out", fx = "fake_out", num = 58 },
    { id = "long_night", label = "the long night (about 5 min)", fx = "long_night", num = 59 },
    { id = "lurker_finale", label = "lurker finale (first one in 2 s)", fx = "lurker_finale", num = 60 },
    { id = "heat_up", label = "heat meter +20", fx = "heat" },   -- 1.9.26
    { id = "heat_reset", label = "heat meter back to 0", fx = "heat" },
    { id = "update_notice", label = "out-of-date popup (needs game Popups on)", fx = "notice" },   -- 1.9.37
    { id = "dream_now", label = "start a dream now (the game's own, about 2 min)", fx = "dream" },   -- 1.9.62 dream guard test
}

if FXF.tease then for _, t in ipairs(FXF.tease.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.29 tease test buttons
if FXF.paused then for _, t in ipairs(FXF.paused.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.63 glitched pause tests
if FXF.pain then for _, t in ipairs(FXF.pain.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.75 pain tests
if FXF.radar then for _, t in ipairs(FXF.radar.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.73 radar dot test
if FXF.nightfall then for _, t in ipairs(FXF.nightfall.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.34 nightfall test buttons
if FXF.fnaf then for _, t in ipairs(FXF.fnaf.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.38 FNAF test buttons
if HAUNT_SIKKE then for _, t in ipairs(HAUNT_SIKKE.TESTS) do TESTS[#TESTS + 1] = t end end   -- Sikke voice test
if HAUNT_CAM then for _, t in ipairs(HAUNT_CAM.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.74 camera spooks
if HAUNT_PHONE then for _, t in ipairs(HAUNT_PHONE.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.84 the phone

-- Stress test (crash audit 1.9.1): test scares back to back, 1 s apart once the one before is done (big scares and
-- hunts finish first, at most 120 s each). PANIC stops it. Results go to haunt.log as "stress k/n: ...".
function stress(what, times)
    local ids = {}
    for _, t in ipairs(TESTS) do
        local big = t.num and t.num >= 29 and t.num <= 38
        if t.fx ~= "random" and t.fx ~= "interf_reset" and t.fx ~= "heat" and t.fx ~= "notice" and t.fx ~= "sikke" and t.fx ~= "dream" and not DISCORD_ONLY[t.fx]
            and (what == "all" or (what == "big" and big) or what == t.id) then ids[#ids + 1] = t end
    end
    local n = math.max(1, math.floor(tonumber(times) or (what == "big" and 2 or 1)))
    local list = {}
    for _ = 1, n do for _, t in ipairs(ids) do list[#list + 1] = t end end
    if #list == 0 then log("stress: nothing matches '" .. tostring(what) .. "'"); return end
    stress_gen = stress_gen + 1
    local gen, i, waited = stress_gen, 0, 0
    log(string.format("stress: %d scare run(s) start in 3 s (%s x%d)", #list, tostring(what), n))
    status = "stress test running"
    local function nxt()
        if gen ~= stress_gen then return end
        local busy = hunt_busy or stalker_busy or big_running() or lights_busy or (INTERF and INTERF.busy()) or (MORE and MORE.busy()) or (FXF.fnaf and FXF.fnaf.busy())
        if busy and waited < 120 then waited = waited + 1; after(1, nxt); return end
        waited = 0
        i = i + 1
        local t = list[i]
        if not t then log("stress: done, " .. #list .. " run(s), game still running"); status = "stress test done"; return end
        local ok, msg = run_effect(t.fx, t.args, "test")
        log(string.format("stress %d/%d %s: %s", i, #list, t.id, ok and "ok" or ("refused: " .. tostring(msg))))
        after(1, nxt)
    end
    after(3, nxt)
end

local function run_test(id)
    for i, t in ipairs(TESTS) do
        if t.id == id then
            if t.fx == "heat" then status = FXF.heat and FXF.heat.test(t.id) or "heat.lua is missing"; return end   -- 1.9.26
            if t.fx == "sikke" then
                status = "Sikke test in 3 s..."
                after(3, function() status = HAUNT_SIKKE and HAUNT_SIKKE.test(t.id) or "sikke.lua is missing" end)
                return
            end
            if t.fx == "dream" then   -- 1.9.62: the cheat menu's createDream(None), 3 s after the press
                status = "dream in 3 s (queue a friend's scare during it: it waits)"
                after(3, function()
                    local g = gamemode()
                    if not g or g.dreaming then log("dream test: no game or already dreaming"); return end
                    local ok, e = pcall(function() g:createDream(nil) end)
                    log("dream test: createDream(None) " .. (ok and "called" or ("failed: " .. tostring(e))))
                end)
                return
            end
            if t.fx == "notice" then FXF.notice_add({ "notice", "update", VERSION:match("[%d%.]+") or "0" }, true); status = "out-of-date popup shows when you are back in the game"; return end   -- 1.9.37
            if t.fx == "interf_reset" then
                if INTERF then INTERF.reset("reset button") end
                status = "scare 42 progress reset"
                return
            end
            status = "test " .. i .. " in 3 s..."
            log("test " .. id .. " requested, fires in 3 s")
            after(3, function() if t.fx == "random" then random_scare("test") else run_effect(t.fx, t.args, "test") end end)
            return
        end
    end
    log("unknown test '" .. tostring(id) .. "'")
end

-- Game popups for update alerts: the game's own hint (lib_C.addHint(text, enum_notifyType, debug, duration, ctx),
-- type 1 as the game's own "Not yet!" hints; the game only shows it when its Popups setting is on). HauntBot writes
-- "notice update <ver>" or "notice mismatch <mod ver> <bot ver>" into the inbox; fixed texts only, never a friend's
-- words. Kept until the player is in a level and not paused/asleep, max 3, no repeats. Relay (Thunderstore) has no
-- notification API, so this needs nothing extra installed.
FXF.notices = {}
-- 1.9.37 (user 2026-12-04): the popup starts with the player's name from HauntBot ("name=<hex>", its player name)
-- and then a spooky line; one popup per game session (the Test row always shows one); off with update_notice=0.
FXF.NOTICE_LINES = {
    "%s, something newer is crawling out of the dark. Your Haunt is old: %s is out. Open HauntBot and press Update now.",
    "%s, the haunting grew stronger while you were away. Haunt %s is waiting for you. Open HauntBot and press Update now.",
    "%s, your ghosts are getting old and tired. Haunt %s is out. Open HauntBot and press Update now.",
    "%s, they learned new tricks without you. Haunt %s is out. Open HauntBot and press Update now.",
}
FXF.notice_name, FXF.notice_done = nil, false
function FXF.notice_add(w, test)
    local function v(x) return x and x:match("^[%d%.]+$") and x:sub(1, 12) or nil end
    for k = #w, 3, -1 do
        local h = w[k]:match("^name=(%x+)$")
        if h then
            local n = h:gsub("%x%x", function(x) return string.char(tonumber(x, 16)) end):gsub("[%c,]", ""):sub(1, 24)
            if n:match("%S") then FXF.notice_name = n end
            table.remove(w, k)
        end
    end
    local who = FXF.notice_name or "You"
    local t
    if w[2] == "update" and v(w[3]) then t = string.format(FXF.NOTICE_LINES[math.random(#FXF.NOTICE_LINES)], who, v(w[3]))
    elseif w[2] == "mismatch" and v(w[3]) and v(w[4]) then
        t = string.format("%s, the mod and the app no longer speak the same tongue. Haunt mod %s, HauntBot %s. Update the older one (HauntBot says which).", who, v(w[3]), v(w[4]))
    end
    if not t then log("ignored notice: " .. table.concat(w, " ")); return end
    if not test then
        if S.update_notice == 0 then log("out-of-date popup not shown: update_notice=0 (" .. w[2] .. ")"); return end
        if FXF.notice_done then log("out-of-date popup not shown: one per session already shown (" .. w[2] .. ")"); return end
        FXF.notice_done = true
    end
    if #FXF.notices < 3 then FXF.notices[#FXF.notices + 1] = t; log("game popup waiting: " .. t) end
end
function FXF.notice_tick()
    if #FXF.notices == 0 or blocked() or not valid(player()) then return end
    local lib = StaticFindObject("/Game/main/lib.Default__lib_C")
    if not valid(lib) then return end
    local t = table.remove(FXF.notices, 1)
    lib:addHint(FText(t), 1, false, 12, player())
    log("showed game popup (shown only if the game's Popups setting is on): " .. t)
end

-- Inbox commands: "test <id>", "panic", "reload", "fx <scare> [args...] [from=<who>] [id=<n>]"
-- (from=discord:<name> for Discord; id = the companion's request number, its result goes into haunt_status.txt)
local results = {}   -- last 20 "result=id ok message" / "place=id X Y Z" lines for the companion (ok 2 = waiting)
-- Friends' scares that came while the player slept, paused or used a screen (blocked() reasons); played by the loop.
local HELD = { list = {}, next_at = 0, WHY = { ["game is paused"] = true, ["player is asleep"] = true,
    ["player is dreaming"] = true, ["player is waking from a dream"] = true } }
local function command(line)
    local w = {}
    for x in line:gmatch("%S+") do w[#w + 1] = x end
    if #w == 0 or w[1]:sub(1, 1) == "#" then return end
    local from, rid, payers, skip, srv = "inbox", nil, nil, nil, nil
    for i = #w, 1, -1 do
        local f = w[i]:match("^from=(.+)$"); if f then from = f; table.remove(w, i) end
        local sv = w[i] and w[i]:match("^srv=(.+)$"); if sv then srv = sv; table.remove(w, i) end   -- 1.9.66 Discord server
        local pt = w[i] and w[i]:match("^pot=(.+)$")
        if pt then
            payers = {}
            for k, n in pt:gmatch("([^,~]+)~(%d+)") do payers[k] = (payers[k] or 0) + tonumber(n) end   -- key~points (board keys contain ":")
            table.remove(w, i)
        end
        local r = w[i] and w[i]:match("^id=(%d+)$"); if r then rid = r; table.remove(w, i) end
        if w[i] == "skip=1" then skip = true; table.remove(w, i) end   -- 1.9.65 skip the wait
    end
    if w[1] == "test" then run_test(w[2])
    elseif w[1] == "panic" and (from:match("^discord:") or from:match("^board:")) then   -- 1.9.89 only the player presses PANIC
        log("PANIC from " .. from .. via_of(srv) .. " ignored: only the player can press PANIC")
    elseif w[1] == "panic" then if from ~= "inbox" then log("PANIC from " .. from .. via_of(srv)) end; local n = #HELD.list; HELD.list = {}; panic(n)
    elseif w[1] == "stress" then stress(w[2] or "all", w[3])
    elseif w[1] == "reload" then settings_text = nil; load_settings(true)
    elseif w[1] == "drop" and w[2] then   -- 1.9.67 HauntBot blocked a friend (u<id>) or a server (g<id>): drop their held scares
        local kind, id, n = w[2]:sub(1, 1), w[2]:sub(2), 0
        for i = #HELD.list, 1, -1 do
            local h = HELD.list[i]
            if (kind == "u" and not h.payers and key_of(h.from) == w[2]) or (kind == "g" and h.srv and h.srv:match("^(%d+):") == id) then
                table.remove(HELD.list, i); n = n + 1
            end
        end
        log(string.format("blocked %s %s: dropped %d waiting scare(s)", kind == "u" and "friend" or "server", id, n))
    elseif w[1] == "notice" then FXF.notice_add(w)   -- HauntBot update alerts as a game popup
    elseif w[1] == "wallet" then FXF.wal_merge(w[2], w[3], w[4], w[5], w[6])   -- 1.9.36: HauntBot, another player's copy
    elseif w[1] == "fx" then
        local name = w[2]
        local args = {}
        if name == "sound" and w[3] and SOUNDS[w[3]] then args = { w[3] } end   -- kind only; place stays random
        if name == "ritual" and tonumber(w[3]) then args = { tonumber(w[3]) } end   -- how many friends joined
        if name == "email" and w[3] then   -- a friend's own email: topic and text come hex-encoded (UTF-8); a typed \n = new line
            local function unhex(h)
                local t = (h or ""):gsub("[^%x]", ""):gsub("%x%x", function(x) return string.char(tonumber(x, 16)) end)
                return (t:gsub("%c", " "):gsub("\\n", "\n"))
            end
            args = { unhex(w[3]):sub(1, 80), unhex(w[4]):sub(1, 1500), tonumber(w[5]) }   -- w[5]: sender 0-9 (1.9.8)
        end
        local ok, msg, code
        BON.before = last_scare   -- mission 46
        -- Asleep, paused or on a screen: a friend's scare waits (user) and plays once that is over. Not sounds a friend
        -- plays live (soundboard, voice: HauntBot plays those right away).
        local why = blocked()
        -- 1.9.62: a dream always holds a friend's scare (dream guard on), even with "Scares wait" off
        local wait = (S.queue_on ~= 0 or (S.dream_guard ~= 0 and (why == "player is dreaming" or why == "player is waking from a dream"))) and from:find("^discord") and HELD.WHY[why] and name ~= "soundboard" and name ~= "voice"
        if wait and #HELD.list < S.queue_max then
            HELD.list[#HELD.list + 1] = { name = name, args = args, from = from, srv = srv, t = os.time(), payers = payers, rid = rid, skip = skip,   -- 1.9.55: rid = tell the friend later
                mission = (not payers and name ~= "random") and BON.match(name) or nil }   -- 1.9.61: done now, paid when it plays
            ok, code = true, 2
            msg = string.format("waiting: %s, it plays when that is over (%d waiting, kept %d min, Spook Points are used then and you get a message)", why, #HELD.list, S.queue_min)
            log("queued " .. name .. " from " .. from .. via_of(srv) .. ": " .. why .. " (" .. #HELD.list .. " waiting)")
        elseif wait then ok, msg = false, why .. ", and already " .. #HELD.list .. " scares are waiting (max " .. S.queue_max .. ")"
        else
            VIA = via_of(srv)
            if name == "random" then ok, msg = random_scare(from) else ok, msg = run_effect(name, args, from, payers, skip) end
            VIA = ""
        end
        if rid and ok and last_place and (name == "soundboard" or name == "voice") then
            results[#results + 1] = string.format("place=%s %.0f %.0f %.0f", rid, last_place.X, last_place.Y, last_place.Z)
        end
        if ok and from:find("^discord:") and not payers and from ~= "discord:ritual" then   -- 1.9.12 missions
            local who = from:match("^discord:(.-)#%d+$") or from:match("^discord:board%-(.+)$") or from
            local x = code ~= 2 and BON.arrived(key_of(from), who) or nil   -- a queued scare: paid when it plays
            if x then msg = tostring(msg or "") .. x end
        end
        if rid then
            if not ok then msg = tostring(msg or "") .. "; no Spook Points used" end   -- run_effect only charges after a scare happened
            results[#results + 1] = string.format("rpool=%s %d %d", rid, pool(key_of(from)).b, S.budget_max)   -- the asker's own budget
            results[#results + 1] = string.format("result=%s %d %s", rid, code or (ok and 1 or 0), (tostring(msg or ""):gsub("[\r\n]", " ")))
            while #results > 40 do table.remove(results, 1) end
        end
    else log("ignored inbox line: " .. line) end
end

local function write_status()
    local f = io.open(STATUSF, "w")
    if not f then return end
    f:write(string.format("budget=%d\nbudget_max=%d\nenabled=%d\nallow_discord=%d\nvolume=%s\nmute_discord=%d\nvoice_seconds=%d\ntime=%d\nlast=%s\n", pool("host").b, S.budget_max,
        S.enabled, S.allow_discord, fmt(S.volume * S.remote_volume), S.mute_discord, S.voice_seconds, os.time(), (status:gsub("\n", " "))))
    f:write("version=" .. (VERSION:match("[%d%.]+") or "?") .. "\n")   -- HauntBot says when the mod is older than itself
    local okb, why = pcall(blocked)   -- HauntBot's player board (1.9.4): asleep/paused/..., and scares waiting for that
    f:write("ritual_min=" .. S.ritual_min .. "\n")   -- HauntBot's ritual needs this many friends
    f:write("state=" .. ((okb and why) or (okb and "playing") or "?") .. "\nheld=" .. #HELD.list .. "\n")
    f:write("today=" .. os.date("%Y-%m-%d") .. "\ndaily_free=" .. S.daily_free .. "\n")
    for k, P in pairs(POOLS) do if P.day and P.day ~= "-" then f:write("day_" .. k .. "=" .. P.day .. "\n") end end   -- free scare used
    BON.status(f)
    if FXF.heat then pcall(FXF.heat.status, f) end   -- 1.9.26: friends see the heat
    if FXF.caught then pcall(FXF.caught.status, f) end   -- 1.9.31: and the last caught/safe verdict
    if FXF.paused then pcall(FXF.paused.status, f) end   -- 1.9.63
    if FXF.pain then pcall(FXF.pain.status, f) end   -- 1.9.75
    if FXF.stakes then pcall(FXF.stakes.status, f) end   -- 1.9.27 stakes=on pct big_pct, stakes_last=time|text
    if MORE then pcall(MORE.status, f) end
    if FXF.tease then pcall(FXF.tease.status, f) end   -- 1.9.29 tease prices, armed themes
    if FXF.nightfall then pcall(FXF.nightfall.status, f) end   -- 1.9.34 nightfall=idle|fall|hold|rise
    if FXF.fnaf then pcall(FXF.fnaf.status, f) end   -- 1.9.38 FNAF scares
    if HAUNT_SIKKE then pcall(HAUNT_SIKKE.status, f) end
    if HAUNT_CAM then pcall(HAUNT_CAM.status, f) end   -- 1.9.74 cameras=<n> <on>, feed=, armed_cam=
    if HAUNT_PHONE then pcall(HAUNT_PHONE.status, f) end   -- 1.9.84 phone=<outcome> <s left>
    if FXF.where then pcall(FXF.where.update, player, gamemode, gps); pcall(FXF.where.status, f) end   -- 1.9.56 time, place, activity
    f:write("pot_discount=" .. S.pot_discount .. "\npot_min=" .. S.pot_min .. "\nqueue_min=" .. S.queue_min .. "\n")   -- HauntBot's pots (1.9.7)
    for i, h in ipairs(HELD.list) do   -- held_<n>=<scare> <seconds waited> <who>
        local who = h.payers and "a pot" or h.from:match("^discord:(.-)#%d+$") or h.from:match("^discord:board%-(.+)$") or h.from:gsub("^discord:", "")
        local sn = h.srv and h.srv:match("^%d+:(.+)$")   -- 1.9.66: and from which Discord server
        if sn and not h.payers then who = who .. " (" .. sn:gsub("_", " ") .. ")" end
        f:write(string.format("held_%d=%s %d %s\n", i, h.name, os.time() - h.t, (who:gsub("[\r\n]", " "))))
    end
    for k, P in pairs(POOLS) do if k ~= "host" then f:write("pool_" .. k .. "=" .. FXF.wal_now(P).b .. "\n") end end   -- each haunter's points
    local now = os.time()
    -- 1.9.64: the big-scare gap (6+ points) for the board's cooldown list, and the price rule so HauntBot can send
    -- other players only the prices that differ from it (all prices changed with 1.9.61 and overflowed the status message)
    if last_big and S.big_gap - (now - last_big) > 0 then f:write("big_left=" .. (S.big_gap - (now - last_big)) .. "\n") end
    f:write(string.format("price_rule=%s %s %s\n", fmt(S.price_big_from), fmt(S.price_big_off), fmt(FXF.heat and FXF.heat.pct and FXF.heat.pct() or 100)))
    for _, n in ipairs(SCARE_ORDER) do
        local c = FXF.big_off(EFFECTS[n].cost, n)
        if FXF.heat and FXF.heat.price and not (MORE and MORE.POOL[n]) then local okh, hc = pcall(FXF.heat.price, c); if okh and hc then c = hc end end
        f:write("cost_" .. n .. "=" .. c .. "\n")   -- HauntBot shows these prices (1.9.61: with the heat price; pots pay base)
        f:write("base_" .. n .. "=" .. EFFECTS[n].cost .. "\n")   -- 1.9.69 and the base price (Pick a scare: Show discounts off)
        local left = last_fx[n] and FXF.cd(EFFECTS[n]) - (now - last_fx[n]) or 0
        if left > 0 then f:write("cd_" .. n .. "=" .. left .. "\n") end   -- and these cooldowns (/haunt-status)
    end
    f:write("cost_clear_cd=" .. EFFECTS.clear_cd.cost .. "\nskip_rule=60 " .. S.skip_max .. "\n")   -- 1.9.65
    if FXF.tease and FXF.heat and FXF.heat.pct and S.tease_on ~= 0 then   -- 1.9.61 tease prices with big-scare sale + heat
        for _, th in ipairs(FXF.tease.ORDER or {}) do   -- (tease.lua wrote the base prices; HauntBot keeps the later line)
            for _, k in ipairs({ "tease_", "payoff_", "spook_" }) do
                local e = EFFECTS[k .. th]
                if e and S["tease_on_" .. th] ~= 0 then pcall(function() f:write("cost_" .. k .. th .. "=" .. FXF.heat.price(FXF.big_off(e.cost, k .. th)) .. "\n") end) end
            end
        end
    end
    for _, r in ipairs(results) do f:write(r .. "\n") end
    f:close()
end

-------------------------------------------------------------------------------- flat menu (F7)
-- Drawn with the game's own small text widget (uicomp_helpText_C: one TextBlock + setText), added to the
-- viewport. 1.9.36: pages instead of one long list (docs/MENU.md has the row-to-page table).
-- Keys while open: Up/Down pick, Right = open a page / raise a value, Left = back / lower a value,
-- Enter = press (opens pages, fires buttons), Backspace = back, F7 = close (the place is kept).
-- Spoilers (per-scare switches, scare tuning, test buttons) live only under Debug. Surprise mode (default on) still
-- shows "Scare N" instead of what the hidden scares are.
-- All menu state sits in one table (FM): the main chunk is near Lua's 200-local limit.
local FM = { open = false, widget = nil, stack = nil, pages = nil }

-- Which page a setting goes on (user 2026-12-04: Spook Points and Audio on the top page, heat/stakes/house/caught
-- switches under Debug [SPOILERS], reopen on the last page, no confirm step). Unknown keys from a new module land on Debug > Scare tuning > Other, never lost.
function FM.page_of(d)
    local k = d.key
    if d.scare then return d.scare <= 20 and "sc_a" or d.scare <= 40 and "sc_b" or d.scare <= 60 and "sc_c" or "sc_e" end
    if k:find("^fx_") then return "sc_d" end
    local MAIN = { enabled = 1, random = 1, random_min = 1, random_max = 1, surprise = 1, menu_rows = 1,
        per_minute = 1, queue_on = 1, queue_max = 1, queue_min = 1, dream_guard = 1, dream_wake_s = 1, blur_reset_s = 1, items_poof = 1, react_on = 1, tease_on = 1, update_notice = 1 }
    local AUDIO = { volume = 1, snd_near = 1, snd_far = 1, snd_loop_s = 1, snd_max_s = 1, remote_volume = 1, mute_discord = 1, items_poof_vol = 1 }
    local BUDGET = { budget_max = 1, overflow_max = 1, budget_refill = 1, big_gap = 1, sleep_refill = 1, sleep_streak = 1, daily_free = 1, daily_free_max = 1,
        price_heat = 1, price_calm = 1, price_hot = 1, price_big_from = 1, price_big_off = 1, pause_x = 1, closed_x = 1 }   -- 1.9.61 heat prices (heat.lua)
    local DISCORD = { allow_discord = 1, voice_seconds = 1, panic_refund = 1, where_on = 1 }
    local FRIENDS = { streak_on = 1, streak_pts = 1, pair_on = 1, pair_s = 1, pair_pts = 1,
        mission_on = 1, mission_min = 1, mission_pay = 1, mission_free = 1, ritual_min = 1, ritual_cd = 1, cd_max = 1, skip_max = 1, pot_discount = 1, pot_min = 1, pooled_cd = 1 }
    if MAIN[k] then return "main" elseif BUDGET[k] then return "budget" elseif AUDIO[k] then return "audio"
    elseif DISCORD[k] then return "discord" elseif FRIENDS[k] then return "friends"
    elseif k == "stakes_always" then return "debug"
    elseif k:find("^flicker_") or k:find("^power_") or k == "lightsout_radius" or k == "eyes_power_snd" then return "t_lights"
    elseif k:find("^interf_") then return "t_42"
    elseif k:find("^react_") then return "t_react"
    elseif k:find("^heat_") then return "c_heat"
    elseif k:find("^stakes_") then return "c_stakes"
    elseif k:find("^house_") then return "c_house"
    elseif k:find("^caught_") or k == "safe_heat" then return "c_caught"
    elseif k:find("^pause_") then return "c_pause"   -- 1.9.63
    elseif k:find("^pain_") then return "c_pain"   -- 1.9.75
    elseif k:find("^radar_") then return "t_radar"   -- 1.9.73
    elseif k:find("^ph_") then return "t_phone"   -- 1.9.84
    elseif k:find("^sk_ch_") then return "t_chair"   -- 1.9.87
    elseif k:find("^tease_") then return "t_tease"
    elseif k:find("^nightfall") then return "t_night"
    elseif k:find("^fn_") then return "t_fnaf"   -- 1.9.38 FNAF scares
    elseif k:find("^figure_") or k:find("^items_gone_") or k:find("^items_poof_") or k == "spawn_max" or k == "email_from" or k == "reveal_light"
        or k:find("^dontmove_") or k:find("^fakesafe_") or k:find("^asm_") or k:find("^cup_") or k:find("^vd_") then return "t_details" end
    return "t_other"
end

-- Test buttons: the first 19 (sounds 1-4, scares 2-15, HUNT, random) and numbered ones by scare number; the rest
-- (heat, teases, nightfall) on "Other tests".
-- Scare names exactly as HauntBot shows them in Discord (bot/HauntBot.cs Scares + Teases), for the F7 test rows.
FM.BOT_NAME = {
    sound = "Sound from a random direction",
    flicker = "Flicker the lights",
    door = "Slam or open a door",
    spawn = "Creepy item behind them",
    figure = "Shadow figure watching",
    ghost = "Ghost walks past",
    sting = "Jump sting",
    breath = "Breath in their ear",
    stalker = "Footsteps walk up behind them",
    switch = "Light switch flips off",
    power = "Power cut",
    throw = "Throw a nearby item",
    knock = "Knocking at a door",
    email = "Creepy email",
    hunt = "HUNT (the big one)",
    lights_out = "Lights out (whole base)",
    trip = "Trip them over",
    flashlight_flicker = "Flicker their flashlight",
    tip = "Knock an item off a shelf",
    moved = "Move an item while they look away",
    bang = "Loud bang from another room",
    cupboard = "Open or slam a cupboard",
    cupboards = "Cupboards and lockers go crazy",
    water = "Turn on a tap or the shower",
    light_on = "Switch on a light in a dark room",
    doorside = "Leave something behind a closed door",
    chase = "BIG: it comes for them (chase)",
    false_hunt = "BIG: false hunt, then loud knocks",
    lockdown = "POOL: Lockdown: doors jam, alarms, HUNT",
    storm = "POOL: Storm reveal (only in a storm)",
    dont_look = "BIG: it stands behind them, don't look",
    mannequin = "BIG: mannequin moves when unseen",
    ceiling = "BIG: something in the ceiling (indoors only)",
    eyes = "BIG: eyes in the dark",
    presence = "BIG: invisible presence follows them",
    fog_hunt = "BIG: fog hunt (fog only)",
    atv_light = "ATV: headlights cut out (while riding)",
    atv_moved = "ATV: parked ATV rolls a bit (far away)",
    atv_engine = "ATV: a second engine behind them (while riding)",
    interference = "BIG: something tall watches them (gets closer each time)",
    asmongold = "Asmongold (roaches)",
    rearrange = "Moved things (shift while they're away)",
    quiet = "Dead quiet, then one noise",
    watcher = "Watcher outside a window (night, indoors)",
    vent_doll = "Doll head in a vent above them",
    mimic_steps = "Footsteps that copy theirs",
    fake_safe = "Fake safe: scare, long quiet, small scare",
    lights_toward = "Lights go out room by room toward them",
    dont_move = "Don't move: heartbeat, moving is punished",
    infrasound = "Infrasound: a low rumble",
    red_light = "Red light with uneasy music",
    shadow_corner = "Shadow in the corner (seen only in flickers)",
    jerky = "Jerky figure: closer each blink",
    lurker = "Lurker: a far figure comes and goes (10-15 min)",
    lurker_now = "Lurker: show it now (lurker running)",
    lurker_end = "Lurker: end it now",
    fake_out = "Fake-out: a HUNT build-up, then nothing",
    long_night = "POOL: The Long Night (about 5 min, ends with a HUNT)",
    lurker_finale = "POOL: Lurker Finale (it comes for them)",
    nightfall = "POOL: Nightfall (the day turns to night for a while)",
    nightfall_lights = "POOL: Lights out + nightfall",
    blackout = "POOL: Blackout (base power breaks down + nightfall)",
    random = "Random scare",
    tease_servers = "Tease: the server hum dips",
    payoff_servers = "Payoff (servers): power cut",
    spook_servers = "Tease + payoff (servers): the server hum dips, later power cut",
    tease_terminal = "Tease: clicks at an empty computer",
    payoff_terminal = "Payoff (terminal): power cut",
    spook_terminal = "Tease + payoff (terminal): clicks at an empty computer, later power cut",
    tease_clock = "Tease: a clock ticks where there is none",
    payoff_clock = "Payoff (clock): a bang",
    spook_clock = "Tease + payoff (clock): a clock ticks where there is none, later a bang",
    tease_kitchen = "Tease: a fridge door slams",
    payoff_kitchen = "Payoff (kitchen): a tap turns on",
    spook_kitchen = "Tease + payoff (kitchen): a fridge door slams, later a tap turns on",
    tease_door = "Tease: a knock, then the door tries to open",
    payoff_door = "Payoff (door): something left behind a door",
    spook_door = "Tease + payoff (door): a knock, then the door tries to open, later something left behind a door",
    tease_atv = "Tease: a second ATV engine far behind",
    payoff_atv = "Payoff (atv): ATV scare",
    spook_atv = "Tease + payoff (atv): a second ATV engine far behind, later ATV scare",
    tease_insanity = "Tease: a hallucination sound",
    payoff_insanity = "Payoff (insanity): footsteps walk up behind them",
    spook_insanity = "Tease + payoff (insanity): a hallucination sound, later footsteps walk up behind them",
}
if HAUNT_FNAF then for k, v in pairs(HAUNT_FNAF.BOT_NAME) do FM.BOT_NAME[k] = v end end   -- 1.9.38
if HAUNT_SIKKE and HAUNT_SIKKE.BOT_NAME then for k, v in pairs(HAUNT_SIKKE.BOT_NAME) do FM.BOT_NAME[k] = v end end
if HAUNT_CAM and HAUNT_CAM.BOT_NAME then for k, v in pairs(HAUNT_CAM.BOT_NAME) do FM.BOT_NAME[k] = v end end   -- 1.9.74
if HAUNT_PHONE and HAUNT_PHONE.BOT_NAME then for k, v in pairs(HAUNT_PHONE.BOT_NAME) do FM.BOT_NAME[k] = v end end   -- 1.9.84
-- Test pages by Spook Points price (user 2026-12-04). Price = the live EFFECTS[fx].cost (the same number
-- haunt_status.txt gives HauntBot; tease prices follow tease_cost), so the pages are filled again on every F7 open.
FM.COST_PAGES = { { 1, 1, "1 point" }, { 2, 2, "2 points" }, { 3, 3, "3 points" }, { 4, 5, "4-5 points" },
    { 6, 8, "6-8 points" }, { 9, 12, "9-12 points" }, { 13, 9999, "13+ points" } }
function FM.test_cost(t)
    local e = EFFECTS[t.fx]
    local ok, c = pcall(function() return e and e.cost end)
    return (ok and type(c) == "number" and c > 0) and c or nil
end
function FM.fill_tests()
    local P = FM.pages
    local rows = { { back = true } }
    for i, b in ipairs(FM.COST_PAGES) do P["tc" .. i].rows = { { back = true } } end
    P.tc_other.rows = { { back = true } }
    local random_row
    for n, t in ipairs(TESTS) do
        if t.fx == "random" then random_row = { test = t, n = n }
        else
            local c, id = (not t.free) and FM.test_cost(t) or nil, "tc_other"   -- t.free: debug row, always on the No price page
            if c then for i, b in ipairs(FM.COST_PAGES) do if c >= b[1] and c <= b[2] then id = "tc" .. i; break end end end
            local r = P[id].rows; r[#r + 1] = { test = t, n = n, cost = c }
        end
    end
    for i, b in ipairs(FM.COST_PAGES) do
        local pg = P["tc" .. i]
        table.sort(pg.rows, function(x, y)
            if x.back or y.back then return x.back and not y.back end
            if x.cost ~= y.cost then return x.cost < y.cost end
            return x.n < y.n
        end)
        if #pg.rows > 1 then rows[#rows + 1] = { go = "tc" .. i, label = b[3] .. "  (" .. (#pg.rows - 1) .. ")" } end
    end
    if #P.tc_other.rows > 1 then rows[#rows + 1] = { go = "tc_other", label = "No price (heat, resets, test-only)  (" .. (#P.tc_other.rows - 1) .. ")" } end
    if random_row then rows[#rows + 1] = random_row end
    P.tests.rows = rows
    for _, pg in pairs(P) do if pg.sel > #pg.rows then pg.sel = #pg.rows end end
end

-- Pages for other local mods (user 2026-12-10: JeepFix settings in F7). A mod writes <id>_menu.txt (title=..., then
-- key|label|kind|default|min|max|step per row) into %LOCALAPPDATA%\VotV\ at its start; Haunt shows the rows on a
-- top-page link and writes the values to <id>_settings.txt (key=value), which that mod re-reads by itself. No file,
-- no page, so players without the mod see nothing.
FM.EXT = { "jeepfix", "gradualseasons" }
FM.ext = {}
function FM.ext_load(id)
    local f = io.open(base .. id .. "_menu.txt", "r")
    if not f then return nil end
    local m = { id = id, title = id, rows = {}, vals = {} }
    for line in f:read("*a"):gmatch("[^\r\n]+") do
        local t = line:match("^title=(.+)$")
        if t then m.title = t
        elseif not line:find("^#") then
            local k, label, kind, def, mn, mx, st = line:match("^([%w_]+)|([^|]*)|(%a+)|([%-%d%.]+)|([%-%d%.]+)|([%-%d%.]+)|([%-%d%.]+)")
            if k then m.rows[#m.rows + 1] = { key = k, label = label, kind = kind, def = tonumber(def), min = tonumber(mn), max = tonumber(mx), step = tonumber(st) } end
        end
    end
    f:close()
    return #m.rows > 0 and m or nil
end
function FM.ext_read(m)
    for _, d in ipairs(m.rows) do m.vals[d.key] = d.def end
    local f = io.open(base .. m.id .. "_settings.txt", "r")
    if not f then return end
    for line in f:read("*a"):gmatch("[^\r\n]+") do
        local k, v = line:match("^%s*([%w_]+)%s*=%s*([%-%d%.]+)")
        if k and m.vals[k] ~= nil and tonumber(v) then m.vals[k] = tonumber(v) end
    end
    f:close()
end
function FM.ext_write(m)
    local out = { "# " .. m.title .. " settings (written by Haunt's F7 menu)" }
    for _, d in ipairs(m.rows) do if d.kind ~= "info" then out[#out + 1] = d.key .. "=" .. fmt(m.vals[d.key]) end end
    local f = io.open(base .. m.id .. "_settings.txt", "w")
    if f then f:write(table.concat(out, "\n") .. "\n"); f:close() else log("menu: could not write " .. m.id .. "_settings.txt") end
end
-- Read-only rows (kind "info", 2026-12-10 SeasonWeeks current season): text from <id>_status.txt (key=text),
-- read on every redraw so it is live while the menu is open.
function FM.ext_info(m, key)
    local f = io.open(base .. m.id .. "_status.txt", "r")
    if not f then return "-" end
    local txt = f:read("*a"); f:close()
    for line in txt:gmatch("[^\r\n]+") do
        local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if k == key then return v end
    end
    return "-"
end
function FM.ext_change(r, dirn)
    local m, d = r.ext, r.extdef
    if d.kind == "info" then return end
    local v = m.vals[d.key]
    if d.kind == "tog" then v = (v ~= 0) and 0 or 1
    else v = math.max(d.min, math.min(d.max, math.floor((v + dirn * d.step) * 100 + 0.5) / 100)) end
    m.vals[d.key] = v
    FM.ext_write(m)
    log("menu: " .. m.id .. " " .. d.key .. "=" .. fmt(v))
end

function FM.build()
    local P = {}
    local function page(id, title, parent) P[id] = { id = id, title = title, rows = {}, sel = 1 }; if parent then P[id].rows[1] = { back = true } end end
    local function add(id, row) local r = P[id].rows; r[#r + 1] = row end
    local function link(from, to, label) add(from, { go = to, label = label }) end
    page("top", "HAUNT")
    page("main", "Haunt settings", true)
    page("budget", "Spook Points", true)
    page("discord", "Discord bot", true)
    page("friends", "Friend bonuses", true)
    page("audio", "Audio", true)
    page("debug", "Debug [SPOILERS]", true)
    page("tests", "Tests", true)
    for i, b in ipairs(FM.COST_PAGES) do page("tc" .. i, "Tests: " .. b[3], true) end
    page("tc_other", "Tests: no price", true)
    page("scares", "Scares on/off", true)
    page("sc_a", "Scares 1-20 on/off", true)
    page("sc_b", "Scares 21-40 on/off", true)
    page("sc_c", "Scares 41-60 on/off", true)
    page("sc_e", "Scares 61-81 on/off", true)
    page("sc_d", "Other scares on/off", true)
    page("cons", "Heat and consequences", true)
    page("c_heat", "Heat meter", true)
    page("c_stakes", "Consequence roll (stakes)", true)
    page("c_house", "House remembers", true)
    page("c_caught", "Caught or safe", true)
    page("c_pause", "Glitched pause menu", true)   -- 1.9.63
    page("c_pain", "Pain (real damage, never kills)", true)   -- 1.9.75
    page("tune", "Scare tuning", true)
    page("t_lights", "Lights and power", true)
    page("t_details", "Scare details", true)
    page("t_42", "Scare 42", true)
    page("t_react", "Reactive scares", true)
    page("t_tease", "Teases", true)
    page("t_night", "Nightfall", true)
    page("t_fnaf", "FNAF scares", true)
    page("t_radar", "Radar dots", true)   -- 1.9.73
    page("t_phone", "Phone spook", true)   -- 1.9.84
    page("t_chair", "Sikke in a chair", true)   -- 1.9.87
    page("t_other", "Other", true)
    -- top page: PANIC first, then the three categories
    add("top", { panic = true, label = "PANIC: stop every running scare" })
    link("top", "main", "Haunt settings")
    link("top", "budget", "Spook Points")
    link("top", "discord", "Discord bot")
    link("top", "audio", "Audio")
    for _, id in ipairs(FM.EXT) do
        local ok, m = pcall(FM.ext_load, id)
        if ok and m then
            FM.ext[id] = m
            page("x_" .. id, m.title, true)
            for _, d in ipairs(m.rows) do add("x_" .. id, { ext = m, extdef = d }) end
            link("top", "x_" .. id, m.title)
        end
    end
    link("top", "debug", "Debug [SPOILERS]")
    link("discord", "friends", "Friend bonuses (free scare, streak, missions, pots)")
    link("debug", "tests", "Tests")
    link("debug", "scares", "Scares on/off")
    link("debug", "cons", "Heat and consequences")
    link("debug", "tune", "Scare tuning")
    for _, id in ipairs({ "sc_a", "sc_b", "sc_c", "sc_e", "sc_d" }) do link("scares", id, P[id].title) end
    for _, id in ipairs({ "c_heat", "c_stakes", "c_house", "c_caught", "c_pause", "c_pain" }) do link("cons", id, P[id].title) end
    for _, id in ipairs({ "t_lights", "t_details", "t_42", "t_react", "t_tease", "t_night", "t_fnaf", "t_radar", "t_phone", "t_chair", "t_other" }) do link("tune", id, P[id].title) end
    for _, d in ipairs(DEFS) do add(FM.page_of(d), { def = d }) end
    add("debug", { stress = "all", label = "Stress test: every scare once, one by one" })
    add("debug", { stress = "big", label = "Stress test: scares 29-38 twice" })
    -- drop links to empty pages (a module that did not load)
    for _, pg in pairs(P) do
        local keep = {}
        for _, r in ipairs(pg.rows) do if not r.go or r.go == "tests" or #P[r.go].rows > 1 then keep[#keep + 1] = r end end   -- Tests is filled on F7 open (FM.fill_tests), empty here
        pg.rows = keep
    end
    FM.pages = P
    FM.stack = { P.top }
    local n = 0
    for _ in pairs(P) do n = n + 1 end
    log(string.format("flat menu: %d pages, %d settings, %d tests", n, #DEFS, #TESTS))
end

function FM.cur() return FM.stack[#FM.stack] end
function FM.row() local p = FM.cur(); return p.rows[p.sel] end
function FM.back() if #FM.stack > 1 then FM.stack[#FM.stack] = nil end end
function FM.go(id)
    local p = FM.pages[id]
    if p then p.sel = (#p.rows > 1 and p.rows[1].back) and 2 or 1; FM.stack[#FM.stack + 1] = p end
end
function FM.move(dirn) local p = FM.cur(); p.sel = (p.sel - 1 + dirn) % #p.rows + 1 end

function FM.row_text(m)
    local hide = S.surprise ~= 0
    if m.def then
        local d, v = m.def, S[m.def.key]
        local shown = d.kind == "tog" and (v ~= 0 and "ON" or "off")
            or d.kind == "choice" and (d.names[math.floor(v) + 1] or fmt(v)) or fmt(v)
        local label = hide and (d.hidden or (d.scare and hidden_no(d.scare) and ("Scare " .. d.scare))) or d.label
        return label .. ":  " .. shown
    elseif m.test then
        -- Debug is the spoiler area: real names, as in the Discord bot (user 2026-12-04), plus the price.
        local t = m.test
        if t.fx == "random" then return "Test: random scare" end
        local name, same = FM.BOT_NAME[t.fx], 0
        for _, o in ipairs(TESTS) do if o.fx == t.fx then same = same + 1 end end
        if not name then name = t.label elseif same > 1 then name = name .. " (" .. t.label .. ")" end
        local c = m.cost or FM.test_cost(t)
        return "Test: " .. name .. (c and ("   - " .. c .. (c == 1 and " pt" or " pts")) or "")
    elseif m.ext then
        local d, v = m.extdef, m.ext.vals[m.extdef.key] or m.extdef.def
        if d.kind == "info" then return d.label .. ":  " .. FM.ext_info(m.ext, d.key) end
        return d.label .. ":  " .. (d.kind == "tog" and (v ~= 0 and "ON" or "off") or fmt(v))
    elseif m.back then return "<  Back"
    elseif m.go then return m.label .. "  >" end
    return m.label
end

function FM.text()
    refill()
    local p, names = FM.cur(), {}
    for _, q in ipairs(FM.stack) do names[#names + 1] = q.title end
    local out = { table.concat(names, " > ") .. string.format("      Spook Points %d/%d   %s", pool("host").b, S.budget_max, VERSION),
        "Up/Down pick   Right open/raise   Left back/lower   Enter press   F7 close" }
    -- Only menu_rows rows (Haunt settings > F7 menu rows shown) so the menu stays on screen; the window scrolls
    -- with the selection and says how many rows are above/below (user 2026-12-04: rows ran off the bottom).
    local n = math.max(4, math.floor(S.menu_rows or 10))
    local first = math.max(1, math.min(p.sel - math.floor(n / 2), #p.rows - n + 1))
    local last = math.min(#p.rows, first + n - 1)
    out[#out + 1] = first > 1 and string.format("     ^ %d more above", first - 1) or ""
    for i = first, last do out[#out + 1] = (i == p.sel and ">> " or "     ") .. FM.row_text(p.rows[i]) end
    out[#out + 1] = last < #p.rows and string.format("     v %d more below  (%d of %d)", #p.rows - last, p.sel, #p.rows) or ""
    out[#out + 1] = "Last: " .. ((S.surprise ~= 0 and status:find("^test") == nil and status ~= "ready") and "done" or status)
    return table.concat(out, "\n")
end

function FM.draw()
    if not FM.open then return end
    if not valid(FM.widget) then
        local cls = asset("/Game/umg/interfaces/uicomp_helpText.uicomp_helpText_C")
        local pc = FindFirstOf("PlayerController")
        if not cls or not valid(pc) then status = "menu: game UI not ready"; log("menu: helpText widget class or controller missing"); FM.open = false; return end
        FM.widget = cdo("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(pc, cls, pc)
        if not valid(FM.widget) then log("menu: could not create the widget"); FM.open = false; return end
        FM.widget:AddToViewport(500)
        -- Render scale grows around the pivot. The default pivot is the centre, so the 1.4x text spilled left/up
        -- by 0.2 x its size (cut off on the left, header under the hotbar). Top-left pivot: it grows right/down only.
        pcall(function() FM.widget:SetRenderTransformPivot({ X = 0, Y = 0 }) end)
        FM.widget:SetPositionInViewport({ X = 40, Y = 140 }, true)   -- below the hotbar row at the top
        FM.widget:SetRenderScale({ X = 1.4, Y = 1.4 })
        pcall(function()
            FM.widget.text_help:SetShadowOffset({ X = 2, Y = 2 })
            FM.widget.text_help:SetShadowColorAndOpacity({ R = 0, G = 0, B = 0, A = 1 })
        end)
    end
    FM.widget:SetVisibility(4)   -- SelfHitTestInvisible: never steals the mouse
    FM.widget:setText(FText(FM.text()))
end

function FM.toggle()
    if not FM.pages then FM.build() end
    FM.open = not FM.open
    if FM.open then local ok, e = pcall(FM.fill_tests); if not ok then log("menu: test pages by price failed: " .. tostring(e)) end end
    if FM.open then for _, m in pairs(FM.ext) do pcall(FM.ext_read, m) end end
    if FM.open then FM.draw(); log("flat menu opened on page " .. FM.cur().title)
    elseif valid(FM.widget) then FM.widget:SetVisibility(1); log("flat menu closed") end   -- 1 = Collapsed
end

function FM.change(d, dirn)
    if d.kind == "tog" then S[d.key] = (S[d.key] ~= 0) and 0 or 1
    elseif d.kind == "choice" then S[d.key] = (math.floor(S[d.key]) + dirn) % #d.names
    else S[d.key] = math.max(d.min, math.min(d.max, math.floor((S[d.key] + dirn * d.step) * 100 + 0.5) / 100)) end
    save_settings()
    log("menu: " .. d.key .. "=" .. fmt(S[d.key]))
end

-- Right: open a page or raise a value (never fires a button). Left: lower a value, else go back.
function FM.right()
    local m = FM.row()
    if m.go then FM.go(m.go) elseif m.back then FM.back() elseif m.def then FM.change(m.def, 1) elseif m.ext then FM.ext_change(m, 1) end
end
function FM.left()
    local m = FM.row()
    if m.def then FM.change(m.def, -1) elseif m.ext then FM.ext_change(m, -1) else FM.back() end
end
function FM.press()
    local m = FM.row()
    if m.go then FM.go(m.go)
    elseif m.back then FM.back()
    elseif m.def then FM.change(m.def, 1)
    elseif m.ext then FM.ext_change(m, 1)
    elseif m.test then run_test(m.test.id)
    elseif m.stress then stress(m.stress)
    elseif m.panic then local n = #HELD.list; HELD.list = {}; panic(n) end
end

-- Keys are read on the game thread (PlayerController.IsInputKeyDown every 50 ms, edge = press). RegisterKeyBind ran
-- its callback on UE4SS's own thread: Lua on two threads at once, the same kind of fault as the friend's PANIC (1.9.1).
do
    local KEYS = {
        { name = "F7", always = true, fn = function() FM.toggle() end },
        { name = "Up", fn = function() FM.move(-1) end },
        { name = "Down", fn = function() FM.move(1) end },
        { name = "Left", fn = function() FM.left() end },
        { name = "Right", fn = function() FM.right() end },
        { name = "Enter", fn = function() FM.press() end },
        { name = "BackSpace", fn = function() FM.back() end },
    }
    for _, k in ipairs(KEYS) do k.key = { KeyName = FName(k.name) }; k.down = false end
    local pc, failed = nil, false
    LoopInGameThreadWithDelay(50, safe("keys", function()
        if failed then return end
        if not valid(pc) then pc = FindFirstOf("PlayerController"); if not valid(pc) then return end end
        for _, k in ipairs(KEYS) do
            if k.always or FM.open then
                local ok, d = pcall(function() return pc:IsInputKeyDown(k.key) end)
                if not ok then failed = true; log("flat menu keys off: IsInputKeyDown failed: " .. tostring(d)); return end
                if d and not k.down then k.fn(); FM.draw() end
                k.down = d and true or false
            else k.down = false end
        end
    end))
end

-------------------------------------------------------------------------------- sleep refill
-- Sleeping through the night is punished: going to sleep at night (18:00-04:59) and waking in daytime (06:00-17:59)
-- gives back half of the missing Spook Points (2/10 -> 6/10) to every haunter who scared this player this session. gamemode.isSleep, hour = daynightCycle.timeZ.X
-- (daynightCycle.getNamedDaytime: Hour = timeZ.X, Minute = timeZ.Y, Day = timeZ.Z).
local sleep_hour = nil
local sleep_streak, sleep_last_day = 0, nil   -- nights slept through in a row (day = timeZ.Z)
local function sleep_check()
    local g = gamemode()
    if not g then sleep_hour = nil; return end
    local h = nil
    pcall(function() h = g.daynightCycle.timeZ.X end)
    if g.isSleep then
        if sleep_hour == nil then sleep_hour = h or -1; log("player fell asleep at hour " .. tostring(h)) end
        return
    end
    if sleep_hour == nil then return end
    local from = sleep_hour
    sleep_hour = nil
    local night = from >= 18 or (from >= 0 and from < 5)
    local day = h and h >= 6 and h < 18
    if S.sleep_refill ~= 0 and night and day then
        -- Sleep skipping: nights in a row give back more of the missing points: 50%, 65%, then 80%. A night
        -- (game day) without sleeping through it starts the count again.
        local d = nil
        pcall(function() d = g.daynightCycle.timeZ.Z end)
        if d and sleep_last_day and d == sleep_last_day + 1 then sleep_streak = sleep_streak + 1 else sleep_streak = 1 end
        sleep_last_day = d
        local n = S.sleep_streak ~= 0 and sleep_streak or 1
        local frac = ({ 0.5, 0.65, 0.8 })[math.min(n, 3)]
        local before = pool("host").b
        for k, P in pairs(POOLS) do   -- every haunter who scared this player this session (and host): same share back
            FXF.wal_now(P)
            if (P.here or k == "host") and P.b < S.budget_max then P.b = math.min(S.budget_max, P.b + math.floor((S.budget_max - P.b) * frac)); FXF.wal_touch(P) end
        end
        local budget = pool("host").b
        status = string.format("slept through the night: Spook Points refilled (host %d -> %d)", before, budget)
        log(string.format("woke at hour %d (day %s) after sleeping from hour %d: night %d in a row, %d%% of the missing points back, host Spook Points %d -> %d of %d",
            h, tostring(d), from, sleep_streak, math.floor(frac * 100 + 0.5), before, budget, S.budget_max))
    else
        log(string.format("woke at hour %s (slept from %d): no refill (%s)", tostring(h), from, S.sleep_refill == 0 and "sleep refill off" or "not night to day"))
    end
end

-------------------------------------------------------------------------------- main loop
local next_random = nil
local ticks = 0
local was_enabled = false
-- The level went away (main menu, another save loaded): everything Haunt was doing there is dropped without touching
-- the new level. Before, pending timers ran into the new level and a big scare that lost its camera stayed "running".
local world = { addr = nil, gone = 0 }
local function forget_world(why)
    local n = #timers
    timers = {}
    local b = big_end(why, true)
    if INTERF then pcall(INTERF.stop, why) end
    if HAUNT_SIKKE then pcall(HAUNT_SIKKE.stop, why) end
    if HAUNT_CAM then pcall(HAUNT_CAM.stop, why) end   -- 1.9.74
    if HAUNT_PHONE then pcall(HAUNT_PHONE.stop, why) end   -- 1.9.84
    if FXF.where then pcall(FXF.where.forget) end
    for _, e in pairs(EFFECTS) do if rawget(e, "stop") then pcall(e.stop, why, true) end end   -- 44-46
    hunt_busy, stalker_busy, remote_until = false, false, 0
    lights_busy, power_busy, flash_busy, trip_busy = nil, nil, nil, false
    cup_gen = cup_gen + 1; cup_loud = {}; turned_on = {}; spawned = {}; FXF.poofs = 0   -- 1.9.78
    stress_gen = stress_gen + 1
    SCAN = {}
    if FXF.heat then pcall(FXF.heat.stop, why) end   -- 1.9.26
    if FXF.stakes then pcall(FXF.stakes.stop, why, true) end   -- 1.9.27 level change: forget
    if FXF.caught then pcall(FXF.caught.stop, why) end   -- 1.9.31
    if FXF.paused then pcall(FXF.paused.stop, why, true) end   -- 1.9.63 old gamemode: forget
    log(string.format("level changed (%s): %d pending timer(s) dropped, big scare %s forgotten, nothing in the new level touched", why, n, tostring(b or "none")))
end
-- 1.9.62 dream guard. The game (mainGamemode createDream/leaveDream, dumps CL-18319896): sleep -> wakeup() + createDream
-- in one go (isSleep false, dreaming true, player teleported to the dream far away; also the insomniac, awake);
-- the dream ends after dreamBase.duration (120 s) or if the player is > 80 m from it or lib.getEvent() is true; then
-- dreaming = false, teleport back, punch() ragdoll. Haunt never calls setEvent or teleports the player.
-- Dream starts: everything running stops and cleans up (PANIC's path, minus the heat and tease payoffs), points paid
-- in the last 60 s come back if a scare was running, pending timers are parked (none runs in the dream). blocked() =
-- "player is dreaming": friends' scares wait in Waiting scares (paid when they play), random mode waits.
-- Dream over: timers back, then dream_wake_s quiet ("waking from a dream"), then the waiting scares play.
function FXF.dream_tick()
    local D, g, d = HAUNT_DREAM, gamemode(), false
    if g then pcall(function() d = g.dreaming == true end) end
    if d and not D.on then
        D.on, D.t, D.n = true, os.clock(), D.n + 1
        if S.dream_guard == 0 then log("dream started: dream guard is off (dream_guard=0), running scares not stopped"); return end
        local busy = hunt_busy or stalker_busy or big_running() or lights_busy or power_busy or flash_busy or trip_busy
            or (INTERF and INTERF.busy()) or (MORE and MORE.busy()) or (FXF.fnaf and FXF.fnaf.busy()) or (HAUNT_SIKKE and HAUNT_SIKKE.busy()) or (HAUNT_PHONE and HAUNT_PHONE.busy())
        D.parked = timers; timers = {}
        stress_gen = stress_gen + 1
        if busy then BON.refund("dream") end
        restore_all("player started dreaming", true)
        next_random = nil
        log(string.format("dream started (dream %d this session): dream guard on, %s, %d pending timer(s) parked, %d waiting scare(s) keep waiting",
            D.n, busy and "a running scare was stopped and cleaned up" or "nothing was running", #D.parked, #HELD.list))
    elseif not d and D.on then
        D.on = false
        local held = D.parked or {}
        D.parked = nil
        for _, t in ipairs(held) do timers[#timers + 1] = t end
        if S.dream_guard ~= 0 then D.quiet_till = os.clock() + math.max(0, S.dream_wake_s) end
        log(string.format("dream over after %.0f s: %d parked timer(s) back, waiting scares (%d) play after %d s quiet (dream_guard=%d)",
            os.clock() - D.t, #held, #HELD.list, S.dream_guard ~= 0 and math.max(0, S.dream_wake_s) or 0, S.dream_guard))
    end
end
LoopInGameThreadWithDelay(500, safe("loop", function()   -- game thread only (see after())
    do
        local ok, e = pcall(function()
            local g = gamemode()
            local ga = g and g:GetAddress() or nil
            if ga then
                if world.addr and ga ~= world.addr then forget_world("another level loaded") end
                if ga ~= world.addr then world.warm = -40 end   -- level scans warmed 20 s after it loads, one per tick
                world.addr, world.gone = ga, 0
                world.warm = world.warm + 1
                local wc = ({ "trigger_lightRoot_C", "door_C", "lightswitch_C", "baseWindow_C", "d_window_C", "alarmLamp_C" })[world.warm]
                if wc and world.warm >= 1 then FindAllOf(wc) end
            elseif world.addr then
                world.gone = world.gone + 1
                if world.gone >= 2 then forget_world("left the level"); world.addr = nil end
            end
            ticks = ticks + 1
            if ticks % 4 == 0 then load_settings(false); write_status() end
            refill()
            pcall(FXF.dream_tick)   -- 1.9.62 dream guard
            if FXF.heat then pcall(FXF.heat.tick, blocked) end   -- 1.9.26 heat falls
            if FXF.caught then pcall(FXF.caught.tick) end   -- 1.9.31 logs its settings when they change
            if FXF.stakes and not (HAUNT_DREAM.on and S.dream_guard ~= 0) then pcall(FXF.stakes.tick) end   -- 1.9.28 (1.9.62: not in a dream) taken item: found / back / after a load
            if ticks % 4 == 0 then pcall(BON.tick) end
            if FXF.tease then pcall(FXF.tease.tick) end   -- 1.9.29 pending tease payoffs
            if FXF.fnaf then pcall(FXF.fnaf.tick) end   -- 1.9.38 FNAF scares
            if HAUNT_SIKKE then pcall(HAUNT_SIKKE.tick) end
            sleep_check()
            pcall(SND.sweep)   -- 1.9.40 sound watchdog
            pcall(HAUNT_BLUR.tick)   -- 1.9.76 stuck screen pulse watchdog
            if FXF.big_watch then pcall(FXF.big_watch) end
            if FXF.notices[1] then pcall(FXF.notice_tick) end   -- update alert popup, once the player is in
            -- take the inbox by renaming it first, so a line the companion or VR menu appends meanwhile is never lost
            local work = INBOX .. ".work"
            if os.rename(INBOX, work) then
                local f = io.open(work, "r")
                local text = f and f:read("*a") or ""
                if f then f:close() end
                os.remove(work)
                for line in text:gmatch("[^\r\n]+") do command(line) end
                write_status()   -- right away, so the companion can answer its friend
            end
            if S.enabled == 0 and was_enabled then restore_all("Haunt mod turned off") end
            was_enabled = S.enabled ~= 0
            -- waiting scares: oldest first, one at a time, 5-10 s apart once the player is back (awake, unpaused)
            if S.enabled == 0 and #HELD.list > 0 then log("Haunt is off: " .. #HELD.list .. " waiting scare(s) dropped"); HELD.list = {} end
            if #HELD.list > 0 and os.time() >= HELD.next_at and not blocked() then
                -- 1.9.43: a held wake-up scare (fnaf 63/65) goes first, it only works right after waking
                if FXF.fnaf then for i, x in ipairs(HELD.list) do if FXF.fnaf.WAKE[x.name] then table.insert(HELD.list, 1, table.remove(HELD.list, i)); break end end end
                local h = table.remove(HELD.list, 1)
                local age = os.time() - h.t
                local ok, msg
                if age > S.queue_min * 60 then
                    ok, msg = false, string.format("it waited %d min (kept %d min), so it was dropped", math.floor(age / 60), S.queue_min)
                    log(string.format("dropped waiting %s from %s%s: it waited %d min (keep for %d min)", h.name, h.from, via_of(h.srv), math.floor(age / 60), S.queue_min))
                else
                    BON.before = last_scare; BON.forced = h.mission   -- 1.9.61: the mission it did while waiting (asleep) counts
                    VIA = via_of(h.srv)
                    if h.name == "random" then ok, msg = random_scare(h.from) else ok, msg = run_effect(h.name, h.args, h.from, h.payers, h.skip) end
                    VIA = ""
                    BON.forced = nil
                    if ok and h.from:find("^discord:") and not h.payers and h.from ~= "discord:ritual" then
                        local who = h.from:match("^discord:(.-)#%d+$") or h.from:match("^discord:board%-(.+)$") or h.from
                        local x = BON.arrived(key_of(h.from), who)
                        if x then msg = tostring(msg or "") .. x end
                    end
                    log(string.format("waited %d s, then %s: %s", age, ok and "played" or "not played", tostring(msg)))
                    HELD.next_at = os.time() + math.random(5, 10)
                end
                -- 1.9.55 (friend 2026-12-06): a waiting scare's points are taken when it plays; tell the friend (HauntBot
                -- posts later_<rid>) so a later refusal does not look like it ate points
                if h.rid then
                    if not ok then msg = tostring(msg or "") .. "; no Spook Points used" end
                    results[#results + 1] = string.format("rpool=%s %d %d", h.rid, pool(key_of(h.from)).b, S.budget_max)
                    results[#results + 1] = string.format("later=%s %d %s %s", h.rid, ok and 1 or 0, h.name, (tostring(msg or ""):gsub("[\r\n]", " ")))
                    while #results > 40 do table.remove(results, 1) end
                    write_status()
                end
            end
            if S.random ~= 0 and S.enabled ~= 0 then
                local now = os.time()
                -- 1.9.50 (user 2026-12-05): a random gap between the shortest and longest gap (F7 top page), paced out
                if not next_random then
                    local lo, hi = math.min(S.random_min, S.random_max), math.max(S.random_min, S.random_max)
                    local gap = rnd(lo, hi)
                    next_random = now + math.floor(gap * 60)
                    log(string.format("random mode: next scare in %.1f min (random gap %d-%d min)", gap, lo, hi))
                end
                local rb = blocked()
                if now >= next_random and S.dream_guard ~= 0 and (rb == "player is dreaming" or rb == "player is waking from a dream") then
                    -- 1.9.62: waits for the dream to end instead of being used up
                elseif now >= next_random then next_random = nil; random_scare("random mode") end
            else next_random = nil end
            if FM.open and ticks % 2 == 0 then FM.draw() end
        end)
        if not ok then log("loop ERROR: " .. tostring(e)) end
    end
end))

math.randomseed(os.time())
load_settings(true)
log(VERSION .. " loaded. Settings: " .. SETTINGS .. "  Inbox: " .. INBOX .. "  Flat menu: F7")
