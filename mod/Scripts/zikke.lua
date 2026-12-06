-- Haunt: Zikke (docs/ZIKKE-SPOOKS.md, docs/ZIKKE-RIG.md). Loaded by main.lua into the global HAUNT_ZIKKE.
-- Build 1 (2026-12-05): the voice player only, plus one F7 test row. No scare yet.
-- Zikke's lines are our own sound files, which the game can't load as sound assets. The game's own radios and TVs
-- (prop_radio_internet, prop_tv2) play files from disk: MediaPlayer.OpenFile into a MediaSoundComponent with the
-- game's 3D attenuation (bAllowSpatialization, att_default / att_far, SoundClass cl_effects*). We do the same: a
-- hidden actor at the spot holds a MediaSoundComponent fed by one of our own MediaPlayers.
-- Files: mod\assets\zikke\<line>.wav or .mp3 (Windows media: no .ogg), also <line>1..9 for variants (one at random).
local M = {}
M.BUILD = "zikke voice 1"

M.DEFS = {
    { key = "zk_vol",    label = "Zikke voice volume",           kind = "num", def = 1,  min = 0.1, max = 4,  step = 0.1 },
    { key = "zk_max_s",  label = "Zikke voice longest line (s)", kind = "num", def = 15, min = 3,   max = 60, step = 1 },
}
M.TESTS = {
    { id = "zk_voice_right", label = "Zikke voice: 'What?' 6 m to your right", fx = "zikke" },
}

local H, S
local function log(m) H.log("zikke: " .. m) end
local ATT_NEAR = "/Game/audio/misc/att_default_noAO.att_default_noAO"
local ATT_FAR = "/Game/audio/misc/att_far_noAO.att_far_noAO"
local SOUNDCLASS = "/Game/audio/classes/cl_effects.cl_effects"
-- absolute, without "..": the media player gets a clean Windows path (...\Local-VotV_Haunt\assets\zikke\)
local DIR = (((debug.getinfo(1, "S").source or ""):match("^@(.*[\\/])") or ""):gsub("[\\/]Scripts[\\/]$", "\\")) .. "assets\\zikke\\"

local function exists(p) local f = io.open(p, "rb"); if f then f:close(); return true end return false end
-- First match: <name>.wav/.mp3, else a random one of <name>1..9, else <name>_placeholder.wav.
function M.file(name)
    for _, ext in ipairs({ ".wav", ".mp3" }) do if exists(DIR .. name .. ext) then return DIR .. name .. ext end end
    local v = {}
    for k = 1, 9 do for _, ext in ipairs({ ".wav", ".mp3" }) do if exists(DIR .. name .. k .. ext) then v[#v + 1] = DIR .. name .. k .. ext end end end
    if #v > 0 then return v[math.random(#v)] end
    if exists(DIR .. name .. "_placeholder.wav") then return DIR .. name .. "_placeholder.wav" end
    return nil
end

-- Our MediaPlayers: made once, rooted (a Lua reference does not stop GC), reused. Same StaticConstructObject call
-- shape as main.lua's quiet_mix (worked on a friend's game where the named form failed).
local POOL, busy = {}, {}
local function new_player()
    local cls = StaticFindObject("/Script/MediaAssets.MediaPlayer")
    if not H.valid(cls) then return nil, "MediaPlayer class not found" end
    local oko, outer = pcall(StaticFindObject, "/Engine/Transient")   -- 1.9.50: throws on a package path
    if not oko then outer = nil end
    if not H.valid(outer) then outer = FindFirstOf("GameInstance") end
    if not H.valid(outer) then return nil, "no outer" end
    local ok, mp = pcall(function() return StaticConstructObject(cls, outer, 0, 0xC0, 0x40000000, false, false, nil, nil, nil) end)
    if not ok or not H.valid(mp) then return nil, "could not make a MediaPlayer: " .. tostring(mp) end
    pcall(function() mp.PlayOnOpen = true; mp.Loop = false end)
    POOL[#POOL + 1] = mp
    return mp
end
local function get_player()
    for _, mp in ipairs(POOL) do
        local key = mp:GetAddress()
        if H.valid(mp) and not busy[key] then return mp end
    end
    if #POOL >= 4 then return nil, "4 voices already playing" end
    return new_player()
end

local VO = {}   -- playing voices: { a = actor, c = comp, mp = player, key, tag, t0, started, why }
local function finish(v, why)
    if v.done then return end
    v.done = true
    pcall(function() v.mp:Close() end)
    pcall(function() v.c:SetMediaPlayer(nil) end)
    if H.valid(v.a) then pcall(function() v.a:K2_DestroyActor() end) end
    busy[v.key] = nil
    for i, x in ipairs(VO) do if x == v then table.remove(VO, i); break end end
    log(string.format("'%s' ended after %.1f s (%s)", v.tag, os.clock() - v.t0, why))
end

-- Play line <name> at world spot <at>. far = use the game's far attenuation. Returns ok, message.
function M.say(name, at, vol, far)
    local path = M.file(name)
    if not path then return false, "no file for '" .. name .. "' in " .. DIR end
    local mp, e = get_player()
    if not mp then return false, e end
    local mcls = StaticFindObject("/Script/MediaAssets.MediaSoundComponent")
    if not H.valid(mcls) then return false, "MediaSoundComponent class not found" end
    local tr = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), StaticFindObject("/Script/Engine.StaticMeshActor"), tr, 2, nil)
    if not H.valid(a) then return false, "spawn failed" end
    pcall(function() a.StaticMeshComponent:SetMobility(2) end)
    H.gps():FinishSpawningActor(a, tr)
    local c
    local ok = pcall(function() c = a:AddComponentByClass(mcls, false, { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }, false) end)
    if not ok or not H.valid(c) then pcall(function() a:K2_DestroyActor() end); return false, "AddComponentByClass(MediaSoundComponent) failed" end
    -- as prop_tv2 / prop_radio_internet set it up: 3D, the game's attenuation and sound class; mono so it pans
    local att = H.asset(far and ATT_FAR or ATT_NEAR)
    pcall(function() c.bAllowSpatialization = true end)
    pcall(function() c.AttenuationSettings = att end)
    pcall(function() c.SoundClass = H.asset(SOUNDCLASS) end)
    pcall(function() c.Channels = 0 end)
    pcall(function() c:SetMediaPlayer(mp) end)
    local v = math.max(0.01, (S.volume or 1) * S.zk_vol * (vol or 1))
    pcall(function() c:SetVolumeMultiplier(v) end)
    local okst = pcall(function() c:Start() end)
    local opened = false
    pcall(function() opened = mp:OpenFile(path) end)
    local rec = { a = a, c = c, mp = mp, key = mp:GetAddress(), tag = name, t0 = os.clock(), started = false }
    busy[rec.key] = true
    VO[#VO + 1] = rec
    if not opened then finish(rec, "OpenFile refused " .. path); return false, "the game's media player refused " .. path end
    log(string.format("'%s' opened %s, volume %.2f, %s attenuation, synth start %s", name, path:match("[^\\/]+$"), v, far and "far" or "near", tostring(okst)))
    return true, string.format("Zikke says '%s'", name)
end

function M.stop(why)
    local n = #VO
    for i = #VO, 1, -1 do finish(VO[i], why or "stop") end
    if n > 0 then log(n .. " voice(s) stopped: " .. tostring(why)) end
end
function M.busy() return #VO > 0 end

-- 4/s from main's tick: notice start/end, cap the length.
local last = 0
function M.tick()
    if #VO == 0 then return end
    local now = os.clock()
    if now - last < 0.25 then return end
    last = now
    for i = #VO, 1, -1 do
        local v = VO[i]
        local playing = false
        pcall(function() playing = v.mp:IsPlaying() end)
        if playing and not v.started then v.started = true; log(string.format("'%s' started playing after %.2f s", v.tag, now - v.t0)) end
        if v.started and not playing then finish(v, "line done")
        elseif not v.started and now - v.t0 > 3 then finish(v, "never started playing within 3 s")
        elseif now - v.t0 > S.zk_max_s then finish(v, "longest line time reached") end
    end
end

function M.test(id)
    if id == "zk_voice_right" then
        local cam, yaw = H.camera()
        if not cam then return "no camera" end
        local at = H.around(cam, yaw + 90, 600, 0)
        local ok, msg = M.say("what", at, 1, false)
        log("test 6 m right: " .. tostring(msg))
        return ok and "Zikke 'What?' 6 m to your right" or ("failed: " .. tostring(msg))
    end
    return "unknown zikke test"
end

function M.status(f) f:write("zikke_voices=" .. #VO .. "\n") end

-- H: S, log, valid, asset, camera, around, gps, player (main.lua)
function M.init(helpers)
    H = helpers
    S = H.S
    for _, k in ipairs({ "log", "valid", "asset", "camera", "around", "gps", "player" }) do
        assert(type(H[k]) == "function", "zikke.lua: helper '" .. k .. "' missing")
    end
    for _, d in ipairs(M.DEFS) do if S[d.key] == nil then S[d.key] = d.def end end
    log(M.BUILD .. " ready, sound folder " .. DIR .. ", 'what' -> " .. tostring(M.file("what")))
end

return M
