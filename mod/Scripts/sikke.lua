-- Haunt: Sikke (docs/SIKKE-SPOOKS.md, docs/SIKKE-RIG.md). Loaded by main.lua into the global HAUNT_SIKKE.
-- Build 1 (2026-12-05): the voice player only, plus one F7 test row. No scare yet.
-- Sikke's lines are our own sound files, which the game can't load as sound assets. The game's own radios and TVs
-- (prop_radio_internet, prop_tv2) play files from disk: MediaPlayer.OpenFile into a MediaSoundComponent with the
-- game's 3D attenuation (bAllowSpatialization, att_default / att_far, SoundClass cl_effects*). We do the same: a
-- hidden actor at the spot holds a MediaSoundComponent fed by one of our own MediaPlayers.
-- Files: mod\assets\sikke\<line>.wav or .mp3 (Windows media: no .ogg), also <line>1..9 for variants (one at random).
local M = {}
M.BUILD = "sikke 2 (voice, body, spooks 3/1/6, big SHOCK)"

M.DEFS = {
    { key = "sk_vol",    label = "Sikke voice volume",           kind = "num", def = 1,  min = 0.1, max = 4,  step = 0.1 },
    { key = "sk_max_s",  label = "Sikke voice longest line (s)", kind = "num", def = 15, min = 3,   max = 60, step = 1 },
    { key = "sk_shock_vol", label = "Sikke SHOCK volume",        kind = "num", def = 4, min = 0.5, max = 4, step = 0.1 },
    { key = "sk_shock_gap", label = "Sikke: silence between 'Get a' and SHOCK (s)", kind = "num", def = 0.05, min = 0, max = 1, step = 0.05 },
    { key = "sk_dont_s", label = "Sikke 'don't' waits for a pickup (s)", kind = "num", def = 90, min = 10, max = 300, step = 10 },
    { key = "sk_pk_back", label = "Sikke peek: body behind the door wall (cm)", kind = "num", def = 25, min = 0, max = 100, step = 5 },
    { key = "sk_pk_edge", label = "Sikke peek: body past the door edge (cm)", kind = "num", def = 30, min = -60, max = 120, step = 5 },
    { key = "sk_pk_yaw", label = "Sikke peek: turn (deg, 0 = back to the wall)", kind = "num", def = 0, min = -180, max = 180, step = 15 },
    { key = "sk_window_s", label = "Sikke window: stays up to (s) while not looked at", kind = "num", def = 120, min = 10, max = 300, step = 10 },
    { key = "sk_window_look", label = "Sikke window: gone after being looked at for (s)", kind = "num", def = 0.4, min = 0.1, max = 3, step = 0.1 },
    { key = "sk_poof", label = "Sikke vanishes in the shadow man's smoke", kind = "tog", def = 1 },
    { key = "sk_layers", label = "Sikke: game scare sounds under his (0 = off)", kind = "num", def = 1, min = 0, max = 1, step = 1 },
    { key = "sk_win_gap", label = "Sikke window: face out from the glass (cm)", kind = "num", def = 20, min = 5, max = 150, step = 5 },
    { key = "sk_win_arm", label = "Sikke window: arms/body clear of the wall (cm)", kind = "num", def = 45, min = 0, max = 120, step = 5 },
    { key = "sk_win_edge", label = "Sikke window: face in from the pane edge (cm)", kind = "num", def = 22, min = 0, max = 80, step = 2 },
    { key = "sk_window_light", label = "Sikke window: light on him (0 = none)", kind = "num", def = 600, min = 0, max = 5000, step = 100 },
    { key = "sk_charge_s", label = "Sikke big: charge time (s)", kind = "num", def = 0.35, min = 0.1, max = 2, step = 0.05 },
    { key = "sk_run_x", label = "Sikke big: sprint animation speed (x)", kind = "num", def = 2.2, min = 1, max = 4, step = 0.1 },
    { key = "sk_glue_up", label = "Sikke big: face height at SHOCK (cm up)", kind = "num", def = 25, min = -40, max = 80, step = 5 },
    { key = "sk_knock", label = "Sikke big: knock the player down before the face (1 = on)", kind = "num", def = 1, min = 0, max = 1, step = 1 },
    { key = "sk_knock_s", label = "Sikke big: face comes after falling (s)", kind = "num", def = 0.7, min = 0.2, max = 2, step = 0.1 },
    { key = "sk_hallu", label = "Sikke: blurry hallucination pulse when you spot him (1 = on)", kind = "num", def = 1, min = 0, max = 1, step = 1 },
    { key = "sk_charge_wait", label = "Sikke big: stands before sprinting (s)", kind = "num", def = 0.5, min = 0, max = 3, step = 0.1 },
    { key = "sk_glue_cm", label = "Sikke big: face distance at SHOCK (cm)", kind = "num", def = 40, min = 15, max = 120, step = 5 },
    { key = "sk_bh_m", label = "Sikke behind you: distance behind (m)", kind = "num", def = 2.5, min = 1, max = 6, step = 0.5 },
    { key = "sk_be_wait", label = "Sikke behind you: never noticed, ends after (s)", kind = "num", def = 25, min = 5, max = 120, step = 5 },
    { key = "sk_be_poof", label = "Sikke behind you ending: shadow poof + sound", kind = "tog", def = 1 },
    { key = "sk_be_charge", label = "Sikke behind you ending: charges you, knock-down, SHOCK", kind = "tog", def = 1 },
    { key = "sk_be_run", label = "Sikke behind you ending: runs away", kind = "tog", def = 1 },
    { key = "sk_be_run_back", label = "Sikke behind you ending: runs away, then behind you again", kind = "tog", def = 1 },
    { key = "sk_be_crawl", label = "Sikke behind you ending: crawls away on all fours", kind = "tog", def = 1 },
    { key = "sk_be_follow", label = "Sikke behind you ending: follows you (behind you at every look-away)", kind = "tog", def = 1 },
    { key = "sk_be_talk", label = "Sikke behind you ending: says something, then gone", kind = "tog", def = 1 },
    { key = "sk_be_charge_ms", label = "Sikke behind you charge: speed (m/s)", kind = "num", def = 7, min = 2, max = 15, step = 0.5 },
    { key = "sk_be_run_m", label = "Sikke behind you run away: distance (m)", kind = "num", def = 10, min = 4, max = 25, step = 1 },
    { key = "sk_be_run_ms", label = "Sikke behind you run away: speed (m/s)", kind = "num", def = 5.5, min = 2, max = 12, step = 0.5 },
    { key = "sk_be_back_min", label = "Sikke behind you run + back: back after at least (s)", kind = "num", def = 8, min = 2, max = 60, step = 1 },
    { key = "sk_be_back_max", label = "Sikke behind you run + back: back after at most (s)", kind = "num", def = 20, min = 2, max = 120, step = 1 },
    { key = "sk_be_crawl_s", label = "Sikke behind you crawl: crawls for up to (s)", kind = "num", def = 8, min = 2, max = 20, step = 1 },
    { key = "sk_be_follow_s", label = "Sikke behind you follow: follows for up to (s)", kind = "num", def = 25, min = 5, max = 90, step = 5 },
    { key = "sk_cr_idle", label = "Sikke closer: ends if not looked at for (s)", kind = "num", def = 20, min = 5, max = 120, step = 5 },
    { key = "sk_cr_far_m", label = "Sikke closer: ends if you walk this far away (m)", kind = "num", def = 10, min = 4, max = 30, step = 1 },
    { key = "sk_cr_start", label = "Sikke closer: starts this far behind (m)", kind = "num", def = 6, min = 2, max = 12, step = 0.5 },
    { key = "sk_cr_step", label = "Sikke closer: step per look-away (m)", kind = "num", def = 1.2, min = 0.3, max = 3, step = 0.1 },
    { key = "sk_cr_end", label = "Sikke closer: SHOCK when looked at within (m)", kind = "num", def = 1.2, min = 0.6, max = 3, step = 0.1 },
    { key = "sk_cr_max_s", label = "Sikke closer: gives up after (s)", kind = "num", def = 120, min = 30, max = 300, step = 10 },
    { key = "sk_scr_m", label = "Sikke at a screen: behind the player (m)", kind = "num", def = 1.0, min = 0.5, max = 3, step = 0.1 },
    { key = "sk_scr_blink", label = "Sikke at a screen: stays (s) after the player sees him", kind = "num", def = 0.6, min = 0.3, max = 3, step = 0.1 },
    { key = "sk_hs_s", label = "Hide and Sikke: time to find him (s)", kind = "num", def = 240, min = 60, max = 280, step = 10 },   -- 1.9.79: was 90; under the 300 s big-scare watchdog
    { key = "sk_hs_move_min", label = "Hide and Sikke: crawls to a new spot every (s) from", kind = "num", def = 30, min = 10, max = 120, step = 5 },
    { key = "sk_hs_move_max", label = "Hide and Sikke: crawls to a new spot every (s) up to", kind = "num", def = 60, min = 10, max = 180, step = 5 },
    { key = "sk_hs_crawl", label = "Hide and Sikke: crawl speed (m/s)", kind = "num", def = 1.2, min = 0.4, max = 3, step = 0.1 },
    { key = "sk_hs_gap", label = "Hide and Sikke: 'Heeere' every (s)", kind = "num", def = 20, min = 5, max = 60, step = 5 },
    { key = "sk_hs_no_m", label = "Hide and Sikke: one 'No' when the player is within (m)", kind = "num", def = 10, min = 3, max = 20, step = 1 },
    { key = "sk_hs_amb_m", label = "Hide and Sikke: ambush ('virgin') when the player is within (m)", kind = "num", def = 2, min = 1, max = 4, step = 0.5 },
    { key = "sk_hs_late", label = "Hide and Sikke: bike / not good lines after (s unfound)", kind = "num", def = 40, min = 10, max = 120, step = 5 },
    { key = "sk_hs_bike_m", label = "Hide and Sikke: 'Is this your bike' if he hides within (m) of the ATV", kind = "num", def = 10, min = 3, max = 30, step = 1 },
    { key = "sk_hs_far_m", label = "Hide and Sikke: 'That's not good' if the player is farther than (m)", kind = "num", def = 12, min = 5, max = 25, step = 1 },
    { key = "sk_cc_n", label = "Sikke copycat: copies before the ending", kind = "num", def = 5, min = 1, max = 10, step = 1 },
    { key = "sk_cc_s", label = "Sikke copycat: gives up after (s)", kind = "num", def = 300, min = 60, max = 900, step = 30 },
    { key = "sk_mn_m", label = "Sikke mannequin: takes its place when it is within (m) behind you", kind = "num", def = 3, min = 1, max = 6, step = 0.5 },
    { key = "sk_mn_wait", label = "Sikke mannequin: waits for that up to (s)", kind = "num", def = 600, min = 60, max = 1800, step = 60 },
    { key = "sk_mn_stay", label = "Sikke mannequin: back to a mannequin if not noticed in (s)", kind = "num", def = 90, min = 10, max = 300, step = 10 },
    { key = "sk_mn_vol", label = "Sikke mannequin: 'Shock it' volume", kind = "num", def = 2.2, min = 0.5, max = 4, step = 0.1 },
    -- 1.9.87 Sikke in a chair (F7 > Debug > Scare tuning > Sikke in a chair)
    { key = "sk_ch_pose", label = "Sikke chair: pose (0 = random, 1-3 = that one)", kind = "num", def = 0, min = 0, max = 3, step = 1 },
    { key = "sk_ch_fwd", label = "Sikke chair: forward/back on the seat (cm)", kind = "num", def = 0, min = -60, max = 60, step = 1 },
    { key = "sk_ch_side", label = "Sikke chair: right/left on the seat (cm)", kind = "num", def = 0, min = -60, max = 60, step = 1 },
    { key = "sk_ch_up", label = "Sikke chair: up/down on the seat (cm)", kind = "num", def = 0, min = -60, max = 60, step = 1 },
    { key = "sk_ch_tilt", label = "Sikke chair: tilt (deg)", kind = "num", def = 0, min = -45, max = 45, step = 1 },
    { key = "sk_ch_yaw", label = "Sikke chair: rotation (deg)", kind = "num", def = 0, min = -180, max = 180, step = 5 },
    { key = "sk_ch_spin", label = "Sikke chair: spin (deg)", kind = "num", def = 0, min = -45, max = 45, step = 1 },
    { key = "sk_ch_fov", label = "Sikke chair: only chairs more than this far off your view (deg)", kind = "num", def = 70, min = 40, max = 120, step = 5 },
    { key = "sk_ch_look", label = "Sikke chair: looked at within (deg of view centre)", kind = "num", def = 30, min = 10, max = 60, step = 5 },
    { key = "sk_ch_look_s", label = "Sikke chair: looked at for (s) before he goes", kind = "num", def = 0.25, min = 0, max = 2, step = 0.05 },
    { key = "sk_ch_min_m", label = "Sikke chair: nearest chair (m)", kind = "num", def = 1.5, min = 0.5, max = 10, step = 0.5 },
    { key = "sk_ch_max_m", label = "Sikke chair: farthest chair (m)", kind = "num", def = 40, min = 5, max = 200, step = 5 },
    { key = "sk_ch_wait", label = "Sikke chair: stays up to (s) if never looked at", kind = "num", def = 600, min = 60, max = 1800, step = 60 },
    { key = "sk_ch_find_s", label = "Sikke chair: waits up to (s) for you to look away from every chair", kind = "num", def = 60, min = 5, max = 300, step = 5 },
    { key = "sk_ch_flick_s", label = "Sikke chair: lights flicker for (s)", kind = "num", def = 0.8, min = 0.2, max = 3, step = 0.1 },
    { key = "sk_ch_dark_s", label = "Sikke chair: dark for (s) before the lights come back", kind = "num", def = 1.5, min = 0.5, max = 5, step = 0.1 },
    { key = "sk_ch_vol", label = "Sikke chair: 'no' volume", kind = "num", def = 1.3, min = 0.3, max = 4, step = 0.1 },
    { key = "sk_box_m",  label = "Sikke big: 'don't' at power box within (m)", kind = "num", def = 5, min = 1, max = 10, step = 0.5 },
}
-- Scares (numbers continue after fnaf.lua's). sk_shock is a big scare, never random.
M.ORDER = { "sk_shock", "sk_peek", "sk_dont", "sk_window", "sk_behind", "sk_closer", "sk_screen", "sk_creep", "sk_hide", "sk_field", "sk_copy" }
-- 1.9.82: numbered after the camera spooks (main.lua), so scares 108/109 keep their numbers
M.ORDER2 = { "sk_mann" }
-- 1.9.87: numbered after the phone (main.lua), so scare 111 keeps its number
M.ORDER3 = { "sk_chair" }
M.LABEL = { sk_shock = "Sikke: get a SHOCK", sk_peek = "Sikke: peek", sk_dont = "Sikke: don't do it", sk_window = "Sikke: window",
    sk_behind = "Sikke: behind you", sk_closer = "Sikke: closer every time", sk_screen = "Sikke: behind you at a screen", sk_creep = "Sikke: behind you, then closer",
    sk_hide = "Hide and Sikke", sk_field = "Sikke: field trip", sk_copy = "Sikke: copycat", sk_mann = "Sikke: the mannequin behind you",
    sk_chair = "Sikke: sits in a chair" }
M.BOT_NAME = { sk_shock = "Sikke: Get a SHOCK (big)", sk_peek = "Sikke peeks: What?", sk_dont = "Sikke: no don't do it", sk_window = "Sikke at the window",
    sk_behind = "Sikke behind you: Heeere", sk_closer = "Sikke: closer every time you look away", sk_screen = "Sikke behind you at the computer",
    sk_creep = "Sikke behind you, then closer and closer",
    sk_hide = "Hide and Sikke (big)", sk_field = "Sikke: field trip (big, outside)", sk_copy = "Sikke: copycat", sk_mann = "Sikke: takes a mannequin's place behind you",
    sk_chair = "Sikke sits in a chair (gone when they look)" }
M.NOT_RANDOM = { sk_shock = true, sk_hide = true, sk_field = true }
M.TESTS = {
    { id = "sk_voice_right", label = "Sikke voice: 'What?' 6 m to your right", fx = "sikke" },
    { id = "sk_body", label = "Sikke body: stands 3 m in front, idles, screams, gone", fx = "sikke" },
    { id = "sk_t_dont", label = "Sikke: don't do it (pick something up within 30 s)", fx = "sk_dont" },
    { id = "sk_t_peek", label = "Sikke: peek from a doorway 3-20 m away", fx = "sk_peek" },
    { id = "sk_t_peek_hold", label = "Sikke: peek, STAYS 60 s looping (for screenshots)", fx = "sk_peek", args = { hold = true }, free = true },
    { id = "sk_t_window", label = "Sikke: face in the nearest window", fx = "sk_window" },
    { id = "sk_t_behind", label = "Sikke: behind you (turn around), random ending", fx = "sk_behind" },
    { id = "sk_t_behind_poof", label = "Sikke: behind you, ending: shadow poof", fx = "sk_behind", args = { ending = "poof" } },
    { id = "sk_t_behind_charge", label = "Sikke: behind you, ending: charges you", fx = "sk_behind", args = { ending = "charge" } },
    { id = "sk_t_behind_run", label = "Sikke: behind you, ending: runs away", fx = "sk_behind", args = { ending = "run" } },
    { id = "sk_t_behind_run_back", label = "Sikke: behind you, ending: runs away, comes back", fx = "sk_behind", args = { ending = "run_back" } },
    { id = "sk_t_behind_crawl", label = "Sikke: behind you, ending: crawls away", fx = "sk_behind", args = { ending = "crawl" } },
    { id = "sk_t_behind_follow", label = "Sikke: behind you, ending: follows you", fx = "sk_behind", args = { ending = "follow" } },
    { id = "sk_t_behind_talk", label = "Sikke: behind you, ending: says something", fx = "sk_behind", args = { ending = "talk" } },
    { id = "sk_t_closer", label = "Sikke: closer every time you look away (ends in SHOCK)", fx = "sk_closer" },
    { id = "sk_t_screen", label = "Sikke: behind you at a screen (sit at a computer first)", fx = "sk_screen" },
    { id = "sk_t_creep", label = "Sikke: behind you, then closer (ends in SHOCK)", fx = "sk_creep" },
    { id = "sk_t_hide", label = "Hide and Sikke (big, base; 90 s, he crawls to a new spot every 20-30 s)", fx = "sk_hide" },
    { id = "sk_t_field", label = "Sikke: field trip (big, stand OUTSIDE)", fx = "sk_field" },
    { id = "sk_t_copy", label = "Sikke: copycat (switch lights on / open doors)", fx = "sk_copy" },
    { id = "sk_t_mann", label = "Sikke: mannequin behind you (needs a mannequin; stand with it 1-3 m behind you)", fx = "sk_mann" },
    { id = "sk_t_chair", label = "Sikke: sits in a chair you aren't looking at (look at him: gone)", fx = "sk_chair" },
    { id = "sk_t_shock", label = "Sikke: get a SHOCK (big, needs base power on)", fx = "sk_shock" },
}

local H, S
local function log(m) H.log("sikke: " .. m) end
local ATT_NEAR = "/Game/audio/misc/att_default.att_default"   -- as prop_tv2: occlusion muffles through walls
local ATT_FAR = "/Game/audio/misc/att_far.att_far"   -- as prop_radio_internet
local SOUNDCLASS = "/Game/audio/classes/cl_effects.cl_effects"
-- absolute, without "..": the media player gets a clean Windows path (...\Local-VotV_Haunt\assets\sikke\)
local DIR = (((debug.getinfo(1, "S").source or ""):match("^@(.*[\\/])") or ""):gsub("[\\/]Scripts[\\/]$", "\\")) .. "assets\\sikke\\"

-- line lengths (s) measured with ffprobe into assets\sikke\sikke_durations.lua; MediaPlayer:GetDuration() gave 0
local DUR = {}
do local ok, t = pcall(dofile, DIR .. "sikke_durations.lua"); if ok and type(t) == "table" then DUR = t end end
function M.len(name) return DUR[name] end
local function exists(p) local f = io.open(p, "rb"); if f then f:close(); return true end return false end
-- First match: <name>.wav/.mp3, else a random one of <name>1..9, else <name>_placeholder.wav.
function M.file(name)
    if name:find("[\\/]") then if exists(name) then return name end return nil end   -- 1.9.85: a full path (phone jingles)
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
    -- 2026-12-07: StaticFindObject("/Engine/Transient") throws "GetPackageNameFromLongName: Name wasn't long" in
    -- this game (haunt.log 19:50:09), so the GameInstance is the outer; the transient package only as a fallback
    local outer = FindFirstOf("GameInstance")
    if not H.valid(outer) then local okt, t = pcall(StaticFindObject, "/Engine/Transient"); if okt then outer = t end end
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
    if #POOL >= 6 then return nil, "6 voices already playing" end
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
    if not mp and VO[1] then finish(VO[1], "made room for '" .. name .. "'"); mp, e = get_player() end
    if not mp then return false, e end
    local mcls = StaticFindObject("/Script/MediaAssets.MediaSoundComponent")
    if not H.valid(mcls) then return false, "MediaSoundComponent class not found" end
    local tr = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), StaticFindObject("/Script/Engine.StaticMeshActor"), tr, 2, nil)
    if not H.valid(a) then return false, "spawn failed" end
    pcall(function() a.StaticMeshComponent:SetMobility(2) end)
    H.gps():FinishSpawningActor(a, tr)
    local c
    local rel = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    -- deferred: MediaSoundComponent auto-activates on register, and SynthComponent.Start copies spatialization,
    -- attenuation and sound class into its inner AudioComponent only then. Set before register, like the radio's
    -- component template does (sikke 3 set them after: the line played 2D at the player, quiet and muffled).
    local ok = pcall(function() c = a:AddComponentByClass(mcls, false, rel, true) end)
    if not ok or not H.valid(c) then pcall(function() a:K2_DestroyActor() end); return false, "AddComponentByClass(MediaSoundComponent) failed" end
    -- as prop_tv2 / prop_radio_internet set it up: 3D, the game's attenuation and sound class; mono so it pans
    local att = H.asset(far and ATT_FAR or ATT_NEAR)
    pcall(function() c.bAllowSpatialization = true end)
    pcall(function() c.AttenuationSettings = att end)
    pcall(function() c.SoundClass = H.asset(SOUNDCLASS) end)
    pcall(function() c.Channels = 0 end)
    pcall(function() c.MediaPlayer = mp end)
    local okfin = pcall(function() a:FinishAddComponent(c, false, rel) end)
    pcall(function() c:SetMediaPlayer(mp) end)
    local v = math.max(0.01, (S.volume or 1) * S.sk_vol * (vol or 1))
    pcall(function() c:SetVolumeMultiplier(v) end)
    local okst = pcall(function() c:Start() end)
    local inner = "?"
    pcall(function()
        local ac = c.AudioComponent
        local l = ac:K2_GetComponentLocation()
        local p = H.player():K2_GetActorLocation()
        inner = string.format("inner audio spatial %s, attenuation %s, %.0f m from player (finish %s)", tostring(ac.bAllowSpatialization),
            H.valid(ac.AttenuationSettings) and "set" or "none", math.sqrt((l.X - p.X) ^ 2 + (l.Y - p.Y) ^ 2 + (l.Z - p.Z) ^ 2) / 100, tostring(okfin))
    end)
    log(string.format("'%s' %s", name, inner))
    local opened = false
    pcall(function() opened = mp:OpenFile(path) end)
    local rec = { a = a, c = c, mp = mp, key = mp:GetAddress(), tag = name, t0 = os.clock(), started = false, file = (path:match("([^\\/]+)%.%w+$")) }
    busy[rec.key] = true
    VO[#VO + 1] = rec
    if not opened then finish(rec, "OpenFile refused " .. path); return false, "the game's media player refused " .. path end
    log(string.format("'%s' opened %s, volume %.2f, %s attenuation, synth start %s", name, path:match("[^\\/]+$"), v, far and "far" or "near", tostring(okst)))
    return true, string.format("Sikke says '%s'", name)
end
-- 1.9.60 (friend's log 2026-12-08: SHOCK talked over "Get a"): "Get a" took 0.67 s to start there (the charge body
-- was built in the same frame), but SHOCK was timed from the moment "Get a" was ASKED for. Now SHOCK waits for the
-- real start of "Get a": its words end at start + length - 0.8 s tail; a line needs ~0.3 s to open + 0.15 s lead.
local SAY_LAG = 0.45
local function find_vo(tag) for i = #VO, 1, -1 do local v = VO[i]; if v.tag == tag and not v.done then return v end end end
local function words_end(rec)
    if not (rec and rec.started and rec.t_play) then return nil end
    return rec.t_play + math.max(0.3, ((rec.dur and rec.dur > 0) and rec.dur or 1.8) - 0.8)
end
-- fn(why) so the next line's first word comes S.sk_shock_gap s after rec's last word
local function after_words(rec, fn)
    local t0 = os.clock()
    local function chk()
        local we = words_end(rec)
        if we then
            if os.clock() >= we - SAY_LAG + S.sk_shock_gap then fn("after 'Get a' was heard"); return end
        elseif not rec or rec.done or os.clock() - t0 > 2.5 then fn("'Get a' never started"); return end
        H.after(0.02, chk)
    end
    chk()
end


-------------------------------------------------------------------------------- body (flipbook)
-- His animations are baked in Blender (bake.py) into poses: assets\sikke\sikke_model.lua (UVs + triangles, shared)
-- and sikke_anim_<clip>.lua (positions mm, normals x100, UE space: +X forward, pivot at the feet). In game: one
-- ProceduralMeshComponent (like the game's 3D-printer, printedObject_C), one mesh section per pose; playing a clip
-- = showing one section at a time (SetMeshSectionVisible) on Haunt's own timer list. Colour map: the game's
-- mat_printedObjectPBR "tex" <- sikke_color.png (KismetRenderingLibrary.ImportFileAsTexture2D), as Interference.
local PRINT_MAT = "/Game/materials/basic/mat_printedObjectPBR.mat_printedObjectPBR"
local MODEL, CLIP = nil, {}
local function model()
    if MODEL == nil then
        local ok, m = pcall(dofile, DIR .. "sikke_model.lua")
        if ok and type(m) == "table" then
            local U = {}
            for i = 0, #m.u // 2 - 1 do U[i + 1] = { X = m.u[2 * i + 1], Y = m.u[2 * i + 2] } end
            MODEL = { U = U, T = m.t, n = m.verts }
        else MODEL = false; log("model data not loaded: " .. tostring(m)) end
    end
    return MODEL or nil
end
local function clip(name)
    if CLIP[name] == nil then
        local t0 = os.clock()
        local ok, c = pcall(dofile, DIR .. "sikke_anim_" .. name .. ".lua")
        if ok and type(c) == "table" and c.poses then
            for _, p in ipairs(c.poses) do
                local V, N = {}, {}
                for i = 0, #p.v // 3 - 1 do
                    V[i + 1] = { X = p.v[3 * i + 1] / 10, Y = p.v[3 * i + 2] / 10, Z = p.v[3 * i + 3] / 10 }
                    N[i + 1] = { X = p.n[3 * i + 1] / 100, Y = p.n[3 * i + 2] / 100, Z = p.n[3 * i + 3] / 100 }
                end
                p.V, p.N, p.v, p.n = V, N, nil, nil
            end
            CLIP[name] = c
            log(string.format("clip %s loaded: %d poses at %d fps in %.0f ms", name, #c.poses, c.fps, (os.clock() - t0) * 1000))
        else CLIP[name] = false; log("clip " .. name .. " not loaded: " .. tostring(c)) end
    end
    return CLIP[name] or nil
end

local BODIES = {}   -- { a, comp, first = {clip = first section}, shown, gen, tag }
local function body_kill(b, why)
    if b.dead then return end
    b.dead = true; b.gen = (b.gen or 0) + 1
    if H.valid(b.a) then pcall(function() b.a:K2_DestroyActor() end) end
    for i, x in ipairs(BODIES) do if x == b then table.remove(BODIES, i); break end end
    log("body '" .. tostring(b.tag) .. "' removed (" .. tostring(why) .. ")")
end
M.body_kill = body_kill

-- Spawn him at feet position <at>, facing yaw (deg), with the listed clips built in. Returns body or nil, why.
function M.body_spawn(at, yaw, clips, tag, maxp)
    local md = model()
    if not md then return nil, "no model data" end
    local pmc_cls = StaticFindObject("/Script/ProceduralMeshComponent.ProceduralMeshComponent")
    if not H.valid(pmc_cls) then return nil, "ProceduralMeshComponent class missing" end
    local tr = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = at, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), StaticFindObject("/Script/Engine.StaticMeshActor"), tr, 2, nil)
    if not H.valid(a) then return nil, "spawn failed" end
    pcall(function() a.StaticMeshComponent:SetMobility(2) end)
    H.gps():FinishSpawningActor(a, tr)
    pcall(function() a:K2_SetActorRotation({ Pitch = 0, Yaw = yaw, Roll = 0 }, false) end)
    local comp
    local ok = pcall(function() comp = a:AddComponentByClass(pmc_cls, false, { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }, false) end)
    if not ok or not H.valid(comp) then pcall(function() a:K2_DestroyActor() end); return nil, "AddComponentByClass failed" end
    if HAUNT_RADAR then pcall(HAUNT_RADAR.attach, a, "Sikke (" .. tostring(tag or "?") .. ")") end   -- 1.9.73 radar dot, gone with the body
    pcall(function() comp:SetCollisionEnabled(0) end)
    -- One mesh section; a pose change rewrites its vertices (UpdateMeshSection, same vertex count = buffer update
    -- only). sikke 3 built one hidden section per pose: every SetMeshSectionVisible rebuilt the whole 75-section
    -- render proxy, 12 times a second (lag while he screamed), and the build itself was a 330-430 ms hitch.
    local b = { a = a, comp = comp, first = {}, count = {}, fps = {}, loop = {}, poses = {}, shown = nil, gen = 0, tag = tag or "?", md = md }
    local sec, t0, fails = 0, os.clock(), 0
    for _, name in ipairs(clips) do
        local c = clip(name)
        if c then
            local np = maxp and math.min(maxp, #c.poses) or #c.poses
            b.first[name], b.count[name], b.fps[name], b.loop[name] = sec, np, c.fps, c.loop
            for pi, p in ipairs(c.poses) do
                if pi > np then break end
                b.poses[sec] = p
                sec = sec + 1
            end
        end
    end
    if sec > 0 then
        local p = b.poses[0]
        local ok2 = pcall(function() comp:CreateMeshSection_LinearColor(0, p.V, md.T, p.N, md.U, {}, {}, {}, {}, {}, false) end)
        if not ok2 then fails = 1 end
        pcall(function() comp:SetMeshSectionVisible(0, false) end)
    end
    if sec == 0 then pcall(function() a:K2_DestroyActor() end); return nil, "no clip could be built" end
    local ms = (os.clock() - t0) * 1000
    -- colour map, one material for every pose section
    local ok3 = false
    pcall(function()
        local krl = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
        local mid = comp:CreateDynamicMaterialInstance(0, H.asset(PRINT_MAT), FName("None"))
        local tex = krl:ImportFileAsTexture2D(H.player(), DIR .. "sikke_color.png")
        if H.valid(mid) and H.valid(tex) then
            mid:SetTextureParameterValue(FName("tex"), tex)
            ok3 = true
        end
    end)
    b.sections = sec
    BODIES[#BODIES + 1] = b
    local size = "?"
    pcall(function() local bx = comp.Bounds.BoxExtent; size = string.format("%.0f x %.0f x %.0f cm", bx.X * 2, bx.Y * 2, bx.Z * 2) end)
    log(string.format("body '%s' spawned: %d poses, 1 mesh section (%d failed) in %.0f ms, colour %s, bounds %s", b.tag, sec, fails, ms, ok3 and "set" or "FAILED", size))
    return b
end

local function show(b, s)
    if b.shown == s then return end
    local p = b.poses[s]
    if not p then return end
    local t0 = os.clock()
    local ok = pcall(function() b.comp:UpdateMeshSection_LinearColor(0, p.V, p.N, {}, {}, {}, {}, {}, {}) end)
    if b.shown == nil then
        pcall(function() b.comp:SetMeshSectionVisible(0, true) end)
        log(string.format("body '%s' first pose update %s in %.1f ms", b.tag, ok and "ok" or "FAILED", (os.clock() - t0) * 1000))
    end
    b.shown = s
end
-- Play clip <name> on body b; loop or hold the last pose; on_done() when a non-looping clip ends.
function M.body_play(b, name, loop, on_done, speed)
    if b.dead or not b.first[name] then return false end
    b.gen = b.gen + 1
    local gen, k, n, dt = b.gen, 0, b.count[name], 1 / (b.fps[name] * (speed or 1))
    if loop == nil then loop = b.loop[name] end
    local function step()
        if b.dead or b.gen ~= gen or not H.valid(b.comp) then return end
        if k >= n then
            if loop then k = 0 else if on_done then on_done() end; return end
        end
        show(b, b.first[name] + k)
        k = k + 1
        H.after(dt, step)
    end
    step()
    return true
end


-------------------------------------------------------------------------------- shared bits for the spooks
local FX = "/Game/audio/effects/"
local STEP_IN = FX .. "physics/footsteps/foot_def_Cue.foot_def_Cue"
local VENT_STEP = FX .. "physics/footsteps/footstepVent_Cue.footstepVent_Cue"
local SPARK = FX .. "sparkSh_Cue.sparkSh_Cue"
local BREAKER = FX .. "leverOff.leverOff"
local LEVER_ON = FX .. "leverOn.leverOn"
local DOOR_BANG = FX .. "physics/impact/doorImpact_Cue.doorImpact_Cue"
local LAMP_BUZZ = FX .. "lightBuzzclick.lightBuzzclick"
local function rnd(a, b) return a + math.random() * (b - a) end
-- the game's own scare sounds layered under his (user 2026-12-07): scare2_Cue = the vanilla jump sting (what
-- lib scare() plays), scare-01..07 = insanity-event stingers, hisserScreech = the hisser's screech. Sound only,
-- no sanity loss. F7 setting sk_layers turns them off.
local INSA = "/Game/audio/effects/insanityAudioEvents/"
local JUMP = INSA .. "scare2_Cue.scare2_Cue"
local SCREECH = FX .. "hisserScreech_Cue.hisserScreech_Cue"
local function sting_at(at, vol)
    if S.sk_layers == 0 or not at then return end
    local k = math.random(1, 7)
    H.play_at(INSA .. "scare-0" .. k .. ".scare-0" .. k, at, vol or 1, true)
end
-- the big scares' trademark heartbeat (main.lua heartbeat(): heartbeat1, gap x0.93 per beat down to a floor,
-- volume rising); here it beats at the camera and runs until the spook ends
local HEART = FX .. "heartbeat1.heartbeat1"
local function heartbeat(alive, from_beat, to_beat, T)
    local beat, t0 = from_beat or 1.1, os.clock()
    local function one()
        if not alive() then return end
        local c = H.camera()
        local f = math.min(1, (os.clock() - t0) / (T or 60))
        if c then H.play_at(HEART, c, 0.5 + 0.6 * f, true) end
        beat = math.max(to_beat or 0.45, beat * 0.93)
        H.after(beat, one)
    end
    one()
end
-- the game's own "you saw something" hit: ticker_lightsanity_C.scare(Sub) = blurry screen pulse (TL_scareAnim) +
-- scare2_Cue 2D, Sub = sanity lost (0 here). User 2026-12-07: when the player spots Sikke.
local hallu_t = -10
local function hallu(why)
    if S.sk_hallu == 0 or os.clock() - hallu_t < 3 then return end
    hallu_t = os.clock()
    local ok = HAUNT_BLUR ~= nil and select(2, pcall(HAUNT_BLUR.pulse, "Sikke: " .. tostring(why))) == true   -- 1.9.76 through main's blur watchdog
    log("hallucination pulse (" .. tostring(why) .. "): " .. (ok and "played" or "no lightsanity ticker"))
end
local function layer(path, at, vol) if S.sk_layers ~= 0 and at then H.play_at(path, at, vol or 1, true) end end
local PC = nil
local function cam_rot()
    if not H.valid(PC) then PC = FindFirstOf("PlayerController") end
    local ok, l, r = pcall(function() local cm = PC.PlayerCameraManager; return cm:GetCameraLocation(), cm:GetCameraRotation() end)
    if not ok or not l then return nil end
    return { X = l.X, Y = l.Y, Z = l.Z }, r.Yaw, r.Pitch
end
-- angle (deg) between where the camera looks and the point p
local function aim_off(p)
    local c, yaw, pitch = cam_rot()
    if not c then return 180, 1e9 end
    local cp, sp, cy, sy = math.cos(math.rad(pitch)), math.sin(math.rad(pitch)), math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
    local f = { cp * cy, cp * sy, sp }
    local d = { p.X - c.X, p.Y - c.Y, p.Z - c.Z }
    local n = math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
    if n < 1 then return 0, 0 end
    local dot = (f[1] * d[1] + f[2] * d[2] + f[3] * d[3]) / n
    return math.deg(math.acos(math.max(-1, math.min(1, dot)))), n
end
local function clear(a, b) local blk = H.trace(a, b); return not blk end
-- the trace may stop on the thing itself (door leaf, frame, glass): count a hit within r cm of the target as seen
local function clear_to(a, b, r)
    local blk, hit = H.trace(a, b)
    return not blk or (hit ~= nil and H.dist(hit, b) <= (r or 150))
end
local function seen(p, deg) local off = aim_off(p); local c = cam_rot(); return c ~= nil and off <= deg and clear(c, p) end
-- room for a body at p (feet): nothing within 35 cm around at hip and head height, nothing straight above to 1.8 m
-- (sikke 11 test: the "What?" crouch stood half inside a wall)
local function body_room(p)
    for _, z in ipairs({ 60, 140 }) do
        local c0 = { X = p.X, Y = p.Y, Z = p.Z + z }
        if H.trace(c0, { X = p.X, Y = p.Y, Z = p.Z + 180 }) then return false end
        for i = 0, 7 do if H.trace(c0, H.around(c0, i * 45, 35, 0)) then return false end end
    end
    return true
end
-- hidden from a: the line is blocked by something well before p (not by the wall p stands in)
local function hidden_from(a, p)
    local blk, hit = H.trace(a, p)
    return blk and hit and H.dist(a, hit) < H.dist(a, p) - 60
end
local function behind(m, dz) local c, yaw = cam_rot(); if not c then return nil end; return H.around(c, yaw + 180, m * 100, dz or -10) end
local function flashlight_on() local p = H.player(); local ok, on = pcall(function() return p.flashlight and p.light_R:IsVisible() end); return ok and on end
local function floor_trace(p)
    local blk, hit = H.trace({ X = p.X, Y = p.Y, Z = p.Z + 50 }, { X = p.X, Y = p.Y, Z = p.Z - 400 })
    if blk and hit then return hit.Z end
end
-- user 2026-12-07 (hide and seek screenshot: crouched body sunk into the corridor floor, earlier ones in walls):
-- traces alone can start inside a wall or miss one-sided floors. The game's AI walks the navmesh
-- (antibreather/halloweenZombieAttack: NavigationSystemV1 K2_ProjectPointToNavigation), so a body spot must be ON
-- the navmesh: within 50 cm of the walkable floor point below p, else nil (not a place a body can stand).
local NAV = nil
local function nav_proj(p)
    if NAV == nil then
        local ok, o = pcall(StaticFindObject, "/Script/NavigationSystem.Default__NavigationSystemV1")
        NAV = (ok and H.valid(o)) and o or false
        log("navmesh check for body spots: " .. (NAV and "on" or "NavigationSystemV1 missing, traces only"))
    end
    if not NAV then return nil, "nonav" end
    local out = {}
    -- box only below p (p.Z-400..p.Z): a lamp right under the roof must not snap onto the roof
    local ok, r = pcall(function() return NAV:K2_ProjectPointToNavigation(H.player(), { X = p.X, Y = p.Y, Z = p.Z - 200 }, out, nil, nil, { X = 60, Y = 60, Z = 200 }) end)
    if not ok then NAV = false; log("navmesh projection failed (" .. tostring(r) .. "): body spots use traces only"); return nil, "nonav" end
    if r and out.X then return { X = out.X, Y = out.Y, Z = out.Z } end
    return nil
end
local function floor_at(p)
    local q, why = nav_proj(p)
    if why == "nonav" then return floor_trace(p) end
    if not q then return nil end
    local dx, dy = q.X - p.X, q.Y - p.Y
    if dx * dx + dy * dy > 50 * 50 then return nil end
    -- navmesh floats a few cm: settle on the real floor right there (only if the hit is within 30 cm of it)
    local blk, hit = H.trace({ X = p.X, Y = p.Y, Z = q.Z + 60 }, { X = p.X, Y = p.Y, Z = q.Z - 60 })
    if blk and hit and math.abs(hit.Z - q.Z) < 30 then return hit.Z end
    return q.Z
end
local function face(from, to) return math.deg(math.atan(to.Y - from.Y, to.X - from.X)) end
-- every lamp (light component) of every light group, with its position
local function lamps()
    local out = {}
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) then
            pcall(function()
                for i = 1, lr.lights:GetArrayNum() do
                    local l = lr.lights[i]
                    -- lights = TArray<AceilingLamp_C*> (actors; K2_GetComponentLocation failed silently -> no lamps ever)
                    if H.valid(l) then local w = l:K2_GetActorLocation(); out[#out + 1] = { X = w.X, Y = w.Y, Z = w.Z, obj = l } end
                end
            end)
        end
    end
    return out
end
-- our own lights (power is cut, so the game's lamps can't light): an Engine PointLight actor at a lamp
local OUR_LIGHTS = {}
local function light_at(p, on, inten, radius, col)
    local tr = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = p.X, Y = p.Y, Z = p.Z - 15 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a = H.gps():BeginDeferredActorSpawnFromClass(H.player(), StaticFindObject("/Script/Engine.PointLight"), tr, 2, nil)
    if not H.valid(a) then return nil end
    H.gps():FinishSpawningActor(a, tr)
    pcall(function()
        local lc = a.PointLightComponent
        lc:SetMobility(2); lc:SetIntensity(inten or 4000); lc:SetAttenuationRadius(radius or 900); lc:SetLightColor(col or { R = 1, G = 0.85, B = 0.65, A = 1 }, true)
        lc:SetVisibility(on ~= false, false)
    end)
    OUR_LIGHTS[#OUR_LIGHTS + 1] = a
    return a
end
local function light_set(a, on) if H.valid(a) then pcall(function() a.PointLightComponent:SetVisibility(on, false) end) end end
-- user 2026-12-08: every non-attack vanish = the game's shadow-man poof. npc_insanity_genericFigure.dissolve():
-- eff_dissolveDustSmoke particles on 11 body parts (arms, forearms, thighs, calves...) + TL_dissolve fading its
-- material (CustomPrimitiveData 0) + gamemode.obj_tickerInsanity.scare() when seen. Sikke's body uses the printer
-- material (no dissolve parameter), so the fade can't be copied: same smoke on the same body parts, the game's scare
-- pulse if the player sees it, body gone 0.15 s into the smoke. at = burst centre for a face-only spot (window).
local DUST = "/Game/particles/eff_dissolveDustSmoke.eff_dissolveDustSmoke"
local function body_poof(b, why, at, was_seen)
    if not b or b.dead then return end
    if S.sk_poof == 0 then body_kill(b, why); return end
    local okl, l = pcall(function() return H.loc(b.a) end)
    if okl and l then
        local yaw = 0
        pcall(function() yaw = b.a:K2_GetActorRotation().Yaw end)
        local rx, ry = -math.sin(math.rad(yaw)), math.cos(math.rad(yaw))
        local pts = b.poof_pts or at and { { 0, 0 }, { -18, 10 }, { 18, 10 }, { -12, -15 }, { 12, -15 }, { 0, 25 } }
            or { { 0, 160 }, { 0, 130 }, { -25, 125 }, { 25, 125 }, { -32, 100 }, { 32, 100 }, { 0, 100 }, { -12, 70 }, { 12, 70 }, { -12, 30 }, { 12, 30 } }
        local base = at or l
        local fx = H.asset(DUST)
        for _, q in ipairs(pts) do
            local p = at and { X = base.X + rx * q[1], Y = base.Y + ry * q[1], Z = base.Z + q[2] }
                or { X = base.X + rx * q[1], Y = base.Y + ry * q[1], Z = base.Z + q[2] }
            pcall(function() H.gps():SpawnEmitterAtLocation(H.player(), fx, p, { Pitch = 0, Yaw = 0, Roll = 0 }, { X = 1, Y = 1, Z = 1 }, true, 0, true) end)
        end
        local head = at or { X = l.X, Y = l.Y, Z = l.Z + (b.poof_pts and 80 or 150) }
        -- the scare sound only when seen, and not twice: skipped if a pulse just played (spotted -> gone)
        if (was_seen or seen(head, 60)) and os.clock() - hallu_t > 1.5 then
            hallu_t = os.clock()
            local ok = S.sk_hallu ~= 0 and HAUNT_BLUR ~= nil and select(2, pcall(HAUNT_BLUR.pulse, "Sikke vanished")) == true
            if not ok then sting_at(head, 0.8) end
        end
    end
    H.after(0.15, function() body_kill(b, tostring(why) .. ", shadow poof") end)
end
local function light_kill(a)
    if H.valid(a) then pcall(function() a:K2_DestroyActor() end) end
    for i, x in ipairs(OUR_LIGHTS) do if x == a then table.remove(OUR_LIGHTS, i); break end end
end
local function lights_kill_all() for i = #OUR_LIGHTS, 1, -1 do light_kill(OUR_LIGHTS[i]) end end
-- flashlight: hold it dark (the game's "Flashlight Update" only sets it on a toggle, so re-hide every step)
local FL = { gen = 0, held = false }
local function flash_release(why)
    FL.gen = FL.gen + 1
    if not FL.held then return end
    FL.held = false
    local p = H.player()
    pcall(function() p.light_R:SetVisibility(p.flashlight, false) end)
    log("flashlight handed back (" .. tostring(why) .. ")")
end
local function flash_kill(secs)
    -- user 2026-12-07: only when the player HAS the flashlight on (it flickered while not equipped)
    if not flashlight_on() then log("flashlight not on: nothing to flicker"); return false end
    FL.gen = FL.gen + 1
    local gen, p = FL.gen, H.player()
    FL.held = true
    local blinks, k = math.random(3, 7), 0
    local t_end = nil
    local function step()
        if FL.gen ~= gen then return end
        if k < blinks * 2 then
            k = k + 1
            pcall(function() p.light_R:SetVisibility(k % 2 == 0, false) end)
            H.after(rnd(0.05, 0.2), step)
            return
        end
        if not t_end then t_end = os.clock() + secs; log(string.format("flashlight dead for %.0f s", secs)) end
        if os.clock() >= t_end then flash_release("dead time over"); return end
        pcall(function() p.light_R:SetVisibility(false, false) end)
        H.after(0.1, step)
    end
    step()
end
local function say_any(names, at, vol, far)
    return M.say(names[math.random(#names)], at, vol, far)
end
-- every take is its own file; a spook picks one of the whole pool (user 2026-12-07: randomise the No!/don't lines)
local NO = { "no1", "no2", "no3", "no4", "no5", "no6", "no7", "no8" }
local NO_DONT = { "no_dont1", "no_dont2", "no_dont3", "dont1", "dont2" }
local NO_ANY = { "no1", "no2", "no3", "no4", "no5", "no6", "no7", "no8", "no_dont1", "no_dont2", "no_dont3", "dont1", "dont2" }
local function pool(names)   -- only the takes that exist
    local out = {}
    for _, n in ipairs(names) do if M.file(n) then out[#out + 1] = n end end
    return #out > 0 and out or names
end

-------------------------------------------------------------------------------- 3: don't do it
local DD = { gen = 0 }
local function dont_run(fixed)
    DD.gen = DD.gen + 1
    local gen = DD.gen
    local until_t = os.clock() + (fixed and 30 or S.sk_dont_s)
    local had = nil
    pcall(function() had = H.player().grabbing_actor end)
    local function step()
        if DD.gen ~= gen then return end
        if os.clock() > until_t then log("don't do it: nothing picked up in time"); return end
        local h = nil
        pcall(function() local x = H.player().grabbing_actor; if H.valid(x) then h = x end end)
        if h and (not had or h:GetAddress() ~= had:GetAddress()) then
            -- a random direction around the player, 1-1.6 m away (user 2026-12-07; was always behind)
            local cc, yy = cam_rot()
            local ang = math.random(0, 359)
            local at = cc and H.around(cc, yy + ang, rnd(100, 160), -15)
            if at then say_any(pool(NO_ANY), at, 1.3, false) end
            log(string.format("don't do it: player picked something up, said it %d deg from where they look", ang))
            return
        end
        had = h
        H.after(0.25, step)
    end
    step()
    return true, string.format("Sikke waits up to %d s for the player to pick something up", fixed and 30 or S.sk_dont_s)
end

-------------------------------------------------------------------------------- 1: peek from a doorway
local PK = { gen = 0, b = nil }
local function peek_run(fixed, hold)
    if PK.b and not PK.b.dead then return false, "Sikke is already peeking" end
    local c, yaw = cam_rot()
    if not c then return false, "no camera" end
    local feet = H.feet_z()
    local best, bscore, bdoor = nil, 1e9, nil
    -- 1.9.62 (friend's game: "no plain door 3-20 m away that the player can see"): looser. Any working door 3-25 m
    -- away in the front half of the view with a line to it (a hit within 2 m of it counts); open doors first, then
    -- the nearest; a closed door is opened only when it is a plain one (no keycard/trigger). The refusal says why.
    local cands = {}
    local n_all, n_rng, n_front, n_seen, n_lock = 0, 0, 0, 0, 0
    for _, d in ipairs(FindAllOf("door_C") or {}) do
        local okw, works = pcall(function() return d.active and not d.jammed and not d.superClosed end)
        if H.valid(d) and okw and works then
            local ok, l = pcall(function() return H.loc(d) end)
            if ok then
                n_all = n_all + 1
                local dd = H.dist(c, l)
                local fz = floor_at(l) or l.Z
                if dd >= 300 and dd <= 2500 and math.abs(fz - feet) < 200 then
                    n_rng = n_rng + 1
                    if aim_off({ X = l.X, Y = l.Y, Z = c.Z }) <= 100 then
                        n_front = n_front + 1
                        if clear_to(c, { X = l.X, Y = l.Y, Z = feet + 150 }, 200) or clear_to(c, { X = l.X, Y = l.Y, Z = feet + 100 }, 200) then
                            n_seen = n_seen + 1
                            local okO, opened = pcall(function() return d.isOpened end)
                            opened = okO and opened
                            local okp, plain = pcall(function() return not d.isMoving and not H.valid(d.trigger_opened) and not H.valid(d.trigger_closed) and d.passlocks:GetArrayNum() == 0 end)
                            if opened or (okp and plain) then
                                cands[#cands + 1] = { l = l, d = d, s = (opened and 0 or 100000) + dd, open = opened }
                            else n_lock = n_lock + 1 end
                        end
                    end
                end
            end
        end
    end
    local where = H.indoors() and "in the base" or "outside"
    if #cands == 0 then
        return false, string.format("no door Sikke can peek from (player %s; %d working doors in the world, %d at 3-25 m on this floor, %d of those in front of the player, %d with a clear view, %d of those closed and locked)",
            where, n_all, n_rng, n_front, n_seen, n_lock)
    end
    table.sort(cands, function(x, y) return x.s < y.s end)
    -- user 2026-12-07 (screenshots): he stood in the opening, then on the PLAYER's side of a closed door facing it.
    -- Mixamo "Stand Back To Wall Peek To Left": on the far side, back flat against the door's wall, beside the
    -- opening (on his left), only the head leans out. The door root is not on the wall's far face, so the far face
    -- is measured: trace through the wall beside the opening from the player side, then back from beyond.
    local function wall_spot(l, d)
        local away = face(c, l)
        local okv, f, r = pcall(function() return d:GetActorForwardVector(), d:GetActorRightVector() end)
        if okv and f and r then
            local ax = { X = math.cos(math.rad(away)), Y = math.sin(math.rad(away)) }
            local n = (math.abs(f.X * ax.X + f.Y * ax.Y) >= math.abs(r.X * ax.X + r.Y * ax.Y)) and f or r
            if n.X * ax.X + n.Y * ax.Y < 0 then n = { X = -n.X, Y = -n.Y } end
            away = math.deg(math.atan(n.Y, n.X))
        end
        local half = 75
        pcall(function()
            local e = d.coll:GetScaledBoxExtent()
            if e and e.X then local h = math.max(e.X, e.Y); if h >= 30 and h <= 150 then half = h end end
        end)
        local lat = H.around({ X = l.X, Y = l.Y, Z = feet + 120 }, away + 90, half + S.sk_pk_edge, 0)
        local a0, a1 = H.around(lat, away, -150, 0), H.around(lat, away, 300, 0)
        local b1, h1 = H.trace(a0, a1)
        if not (b1 and h1) then return nil, "no wall beside the opening" end
        local b2, h2 = H.trace(a1, a0)
        if not (b2 and h2) then return nil, "no far wall face" end
        local ax, ay = math.cos(math.rad(away)), math.sin(math.rad(away))
        local d1 = (h1.X - a0.X) * ax + (h1.Y - a0.Y) * ay
        local d2 = (h2.X - a0.X) * ax + (h2.Y - a0.Y) * ay
        if d2 < d1 - 5 or d2 - d1 > 100 then return nil, string.format("wall faces odd (near %.0f, far %.0f cm)", d1, d2) end
        local sp = H.around({ X = h2.X, Y = h2.Y, Z = feet + 100 }, away, S.sk_pk_back, 0)
        local fz = floor_at(sp)
        if not fz or math.abs(fz - feet) > 60 then return nil, "no floor behind the wall" end
        sp.Z = fz
        -- room in front of him (he faces away from the wall) and his head can lean out into the opening
        if H.trace({ X = sp.X, Y = sp.Y, Z = fz + 100 }, H.around({ X = sp.X, Y = sp.Y, Z = fz + 100 }, away, 50, 0)) then return nil, "no room in front of him" end
        return sp, away, half, d2 - d1
    end
    local spot, away, half, thick, why0
    for k = 1, math.min(#cands, 10) do
        local cd = cands[k]
        spot, away, half, thick = wall_spot(cd.l, cd.d)
        if spot then best, bdoor = cd.l, cd.d; break end
        why0 = away
        log(string.format("peek: door %.1f m away skipped: %s", H.dist(c, cd.l) / 100, tostring(away)))
    end
    if not spot then return false, string.format("player %s: %d door(s) in view, none with a wall he can stand behind (%s)", where, #cands, tostring(why0)) end
    local okO, opened = pcall(function() return bdoor.isOpened end)
    if not (okO and opened) then pcall(function() bdoor:doorOpen(false) end) end
    local b, why = M.body_spawn(spot, away + S.sk_pk_yaw, { "peek" }, "peek")
    if not b then return false, "body: " .. tostring(why) end
    PK.b = b
    PK.gen = PK.gen + 1
    local gen, t0, looked = PK.gen, os.clock(), 0
    log(string.format("peek: door at %.0f %.0f, %.1f m away (%s), opening half width %.0f cm, wall %.0f cm thick; back %.0f cm off its far face, %.0f cm past the edge, facing away %+.0f deg%s",
        best.X, best.Y, H.dist(c, best) / 100, (okO and opened) and "was open" or "opened it", half, thick, S.sk_pk_back, S.sk_pk_edge, S.sk_pk_yaw, hold and " (HOLD test: loops 60 s)" or ""))
    if hold then M.body_play(b, "peek", true)
    else M.body_play(b, "peek", false, function() H.after(1, function() if PK.gen == gen then body_poof(b, "peek over") end end) end) end
    H.after(0.8, function() if not b.dead then M.say("what", { X = spot.X, Y = spot.Y, Z = spot.Z + 160 }, 1, false) end end)
    -- his head leans out past the door edge (on his left)
    local head = H.around({ X = spot.X, Y = spot.Y, Z = spot.Z + 150 }, away - 90, math.max(0, S.sk_pk_edge) + 15, 0)
    local function watch()
        if PK.gen ~= gen or b.dead then return end
        if seen(head, 10) then looked = looked + 0.1 else looked = 0 end
        if hold then
            if os.clock() - t0 > 60 then body_kill(b, "hold test over"); return end
            local cc = cam_rot(); if cc and H.dist(cc, { X = spot.X, Y = spot.Y, Z = cc.Z }) < 150 then body_kill(b, "hold test: player walked up"); return end
            H.after(0.1, watch); return
        end
        if looked >= 0.3 then body_poof(b, "looked at"); return end
        if os.clock() - t0 > 8 then body_poof(b, "time"); return end
        H.after(0.1, watch)
    end
    watch()
    return true, string.format("Sikke peeks from a doorway %.1f m away", H.dist(c, best) / 100)
end

-------------------------------------------------------------------------------- 6: at the window
local WN = { gen = 0, b = nil }
-- how boxed-in a point is: a ceiling within 6 m above + walls in how many of 8 directions within 20 m
-- (sikke 8: the far side of the big computer-room glass was the corridor inside, user 2026-12-07)
local function enclosed(p)
    local up = H.trace(p, { X = p.X, Y = p.Y, Z = p.Z + 600 })
    local n = 0
    for i = 0, 7 do if H.trace(p, H.around(p, i * 45, 2000, 0)) then n = n + 1 end end
    return (up and n >= 7) and true or false, n, up and true or false
end
local function window_run(fixed)
    if WN.b and not WN.b.dead then return false, "Sikke is already at a window" end
    local c = cam_rot()
    if not c then return false, "no camera" end
    local feet = H.feet_z()
    local cands = {}
    local nall, near_any = 0, 1e9
    for _, cls in ipairs({ "baseWindow_C", "d_window_C" }) do
        for _, w in ipairs(FindAllOf(cls) or {}) do
            if H.valid(w) then
                local ok, l, f, r = pcall(function() return H.loc(w), w:GetActorForwardVector(), w:GetActorRightVector() end)
                local off = ok and aim_off(l) or 180
                if ok then nall = nall + 1; near_any = math.min(near_any, H.dist(c, l)) end
                local cls_is_base = cls == "baseWindow_C"
                if ok and H.dist(c, l) >= 250 and H.dist(c, l) <= 2000 and math.abs(l.Z - c.Z) < 350 then
                    -- outside = the far side of the glass from the player (the player is inside). sikke 5 used "open
                    -- sky above" and skipped the computer room's windows 5 m away (roof overhang): 1 of 5 passed.
                    local dx, dy = l.X - c.X, l.Y - c.Y
                    local dn = math.sqrt(dx * dx + dy * dy); dx, dy = dx / dn, dy / dn
                    local n = f
                    if math.abs(f.X * dx + f.Y * dy) < math.abs(r.X * dx + r.Y * dy) then n = r end   -- the axis across the wall
                    local sg = (n.X * dx + n.Y * dy) >= 0 and 1 or -1
                    local nx, ny = n.X * sg, n.Y * sg
                    local o = { X = l.X + nx * 150, Y = l.Y + ny * 150, Z = l.Z }
                    local tz = math.max(l.Z, feet + 120)
                    local blk = H.trace({ X = l.X + nx * 40, Y = l.Y + ny * 40, Z = tz }, { X = l.X + nx * 220, Y = l.Y + ny * 220, Z = tz })
                    if not blk then cands[#cands + 1] = { o = o, w = l, off = off, obj = w, nx = nx, ny = ny, base = cls_is_base, cls = cls } end
                end
            end
        end
    end
    if #cands == 0 then return false, "no window 2.5-20 m away with outside behind it" end
    -- the nearest window (user 2026-12-07: a random one / the one most in view was 15-17 m away)
    table.sort(cands, function(a, b) return H.dist(c, a.w) < H.dist(c, b.w) end)
    -- user 2026-12-07 screenshot: his whole body floated mid-pane. Now only the FACE shows, at the pane's edge:
    -- chin just over the sill (body hidden behind the wall below) or hanging upside down from the top edge (body
    -- hidden above the lintel), straight out from the glass by sk_win_gap. Per pane: d_window_C has 3 pane meshes
    -- (newbaseWindow3_sig_002..004), baseWindow_C one (StaticMesh1); their own bounds, not the whole actor's.
    local EYE = 150
    local function panes(x)
        local list = {}
        local names = x.base and { "StaticMesh1" } or { "newbaseWindow3_sig_002", "newbaseWindow3_sig_003", "newbaseWindow3_sig_004" }
        for _, nm in ipairs(names) do
            pcall(function()
                local m = x.obj[nm]
                if H.valid(m) then
                    local bd = m.Bounds
                    local o, e = bd.Origin, bd.BoxExtent
                    if o and e and e.Z > 10 then list[#list + 1] = { org = { X = o.X, Y = o.Y, Z = o.Z }, ext = { X = e.X, Y = e.Y, Z = e.Z }, name = nm } end
                end
            end)
        end
        if #list == 0 then
            pcall(function()
                local o2, e2 = {}, {}
                x.obj:GetActorBounds(false, o2, e2, false)
                if o2.X and e2.Z and e2.Z > 10 then list[1] = { org = { X = o2.X, Y = o2.Y, Z = o2.Z }, ext = { X = e2.X, Y = e2.Y, Z = e2.Z }, name = "actor" } end
            end)
        end
        return list
    end
    local function place(x)
        local ux, uy = -x.ny, x.nx                                   -- along the pane, horizontal
        local list = panes(x)
        table.sort(list, function(p1, p2) return aim_off(p1.org) < aim_off(p2.org) end)
        local SPOTS = { { 0, -1, "bottom" }, { -1, -1, "bottom left corner" }, { 1, -1, "bottom right corner" },
            { 0, 1, "top (upside down)" }, { -1, 1, "top left corner (upside down)" }, { 1, 1, "top right corner (upside down)" } }
        for _, pn in ipairs(list) do
            local org, ext = pn.org, pn.ext
            local hw = math.abs(ext.X * ux) + math.abs(ext.Y * uy)
            local en = math.abs(ext.X * x.nx) + math.abs(ext.Y * x.ny)
            local hh = ext.Z
            local order = {}
            for i = 1, #SPOTS do order[i] = SPOTS[i] end
            for i = #order, 2, -1 do local j = math.random(i); order[i], order[j] = order[j], order[i] end
            for _, sp in ipairs(order) do
                local gu = (sp[1] == 0) and (rnd(-30, 30) / 100 * hw) or sp[1] * math.max(0, hw - 35)
                local gz = org.Z + sp[2] * (hh - S.sk_win_edge)
                local out = en + S.sk_win_gap
                -- sikke 12 test: his arm stuck through the wall above the slanted pane. Probe the wall's outer face
                -- around his shoulders/arms/body (inward traces along -n) and keep him sk_win_arm cm clear of it.
                local wall_out = -1e9
                for _, du in ipairs({ -45, 0, 45 }) do
                    for _, dz in ipairs({ 0, 30, 80 }) do
                        local zz = gz - sp[2] * dz            -- body side: below the face, or above when upside down
                        local fx, fy = org.X + ux * (gu + du), org.Y + uy * (gu + du)
                        local far = en + 150
                        local a = { X = fx + x.nx * far, Y = fy + x.ny * far, Z = zz }
                        local bb = { X = fx - x.nx * 10, Y = fy - x.ny * 10, Z = zz }
                        local blk, hit = H.trace(a, bb)
                        if blk and hit then wall_out = math.max(wall_out, far - H.dist(a, hit)) end
                    end
                end
                if wall_out > -1e8 then out = math.max(out, wall_out + S.sk_win_arm) end
                local f2 = { X = org.X + ux * gu + x.nx * out, Y = org.Y + uy * gu + x.ny * out, Z = gz }
                local dl = H.dist(c, f2)
                local blk, hit = H.trace(c, f2)
                -- only the glass/frame right at the window may stop the line (wall hits well before it = not visible)
                if dl > 150 and (not blk or not hit or H.dist(c, hit) >= dl - out - 40) then
                    local side_ok, why = true, ""
                    if x.base then
                        local okA, inv = pcall(function() return x.obj.inside:GetForwardVector() end)
                        if okA and inv and inv.X then
                            local sf = (f2.X - org.X) * inv.X + (f2.Y - org.Y) * inv.Y
                            local sc = (c.X - org.X) * inv.X + (c.Y - org.Y) * inv.Y
                            side_ok = (sf > 0) ~= (sc > 0)
                            why = string.format(" (arrow: face %.0f, camera %.0f cm on the inside)", sf, sc)
                        end
                    end
                    log(string.format("window: %s %s pane %.0f x %.0f x %.0f cm, %.1f m; %s: %s%s", x.cls, pn.name, hw * 2, en * 2, hh * 2,
                        H.dist(c, org) / 100, sp[3], side_ok and string.format("ok, face %.0f cm out from the pane middle", out) or "REJECT (same side as the player)", why))
                    if side_ok then return sp, f2, hw, hh, out end
                end
            end
        end
        return nil
    end
    local x, pick, fc, hw, hh, wout
    for _, cd in ipairs(cands) do
        pick, fc, hw, hh, wout = place(cd)
        if pick then x = cd; break end
    end
    if not pick then return false, "no window pane near with its edge in view" end
    log(string.format("window: %d windows, nearest %.1f m; %d with free space behind within 20 m, using one at %.1f m",
        nall, near_any / 100, #cands, H.dist(c, x.w) / 100))
    local upside = pick[2] > 0
    local spot = upside and { X = fc.X, Y = fc.Y, Z = fc.Z + EYE } or { X = fc.X, Y = fc.Y, Z = fc.Z - EYE }
    log(string.format("window: face at the %s, %.0f cm out from the glass", pick[3], S.sk_win_gap))
    local b, why = M.body_spawn(spot, face(spot, c), { "idle" }, "window")
    if not b then return false, "body: " .. tostring(why) end
    if upside then pcall(function() b.a:K2_SetActorRotation({ Pitch = 0, Yaw = face(spot, c), Roll = 180 }, false) end) end
    WN.b = b
    WN.gen = WN.gen + 1
    local gen, t0 = WN.gen, os.clock()
    M.body_play(b, "idle", true)
    local head = { X = fc.X, Y = fc.Y, Z = fc.Z }
    local glass_pt = { X = fc.X - x.nx * (wout or 0), Y = fc.Y - x.ny * (wout or 0), Z = fc.Z }
    -- a faint cold light above his face, just enough to make him out at night
    local lt = light_at({ X = fc.X + x.nx * 60, Y = fc.Y + x.ny * 60, Z = fc.Z + (upside and -60 or 60) }, true, S.sk_window_light, 350, { R = 0.7, G = 0.8, B = 1, A = 1 })
    local noticed = false
    local function gone(why, saw) light_kill(lt); body_poof(b, why, head, saw) end
    -- the window glass can stop the trace a few cm in front of his face: a hit within 90 cm of it counts as seen
    local function seen_win() local cc = cam_rot(); return cc ~= nil and aim_off(head) <= 25 and clear_to(cc, head, 90) end
    local looked = 0
    local function watch()
        if WN.gen ~= gen or b.dead then light_kill(lt); return end
        -- user 2026-12-08: unseen he stays (up to sk_window_s); looked at for sk_window_look s = spooky sound + poof
        if seen_win() then
            looked = looked + 0.1
            if not noticed then noticed = true; log("window: the player has him in view") end
            if looked >= S.sk_window_look then gone("looked at", true); return end
        else looked = 0 end
        local cc = cam_rot()
        if cc and flashlight_on() and seen(head, 12) and H.dist(cc, head) < 2000 then
            say_any(pool(NO), head, 1.2, false)
            H.after(0.35, function() gone("flashlight hit him: No!") end)
            return
        end
        -- he is behind the glass, so "within 1 m of him" = within 1 m of the glass where he is (user 2026-12-07:
        -- he never left except on the timer, the camera can't get within 1 m of him through the window)
        if cc and H.dist(cc, { X = glass_pt.X, Y = glass_pt.Y, Z = cc.Z }) < 100 + 20 then gone("player within 1 m of his spot at the glass"); return end
        if os.clock() - t0 > (fixed and 40 or S.sk_window_s) then gone("time"); return end
        H.after(0.1, watch)
    end
    watch()
    return true, string.format("Sikke's face in a window %.1f m away (%s)", H.dist(c, x.w) / 100, pick[3])
end

-------------------------------------------------------------------------------- big: get a SHOCK
local BG = { gen = 0 }
local function big_alive(gen) return BG.gen == gen and H.big_running() == "sk_shock" end
-- knock the player down like the game's own ragdoll key (mainPlayer_C.ragdollMode(true, false, false), same checks as
-- Haunt's trip scare); get_up undoes it. Used by the SHOCK catch (user 2026-12-07: ragdoll first, THEN the face).
local function knock_down()
    local p = H.player()
    if not p then return false, "no player" end
    local ok, why = pcall(function()
        if HAUNT_PAUSE_GRACE and HAUNT_PAUSE_GRACE() then return "the pause menu is open" end   -- 1.9.63
        if p.isRagdoll then return "already lying down" end
        if not p.canRagdoll then return "the game does not allow falling over now" end
        if H.valid(p.sittingOn) or H.valid(p.atv) then return "sitting or in a vehicle" end
        if H.valid(p.ladder) or p.isClimbing then return "on a ladder" end
        if p.held then return "being held" end
        p:ragdollMode(true, false, false)
        return nil
    end)
    if not ok then return false, tostring(why) end
    if why then return false, why end
    BG.knocked = true
    if HAUNT_HURT then H.after(0.6, function() HAUNT_HURT("Sikke " .. tostring(H.big_running() or "knock-down"), "sikke") end) end   -- 1.9.75 pain (off by default)
    return true
end
local function get_up(why)
    if not BG.knocked then return end
    BG.knocked = nil
    local p = H.player()
    if p then pcall(function() if p.isRagdoll then p:ragdollMode(false, false, false) end end) end
    log("SHOCK: player gets up (" .. tostring(why) .. ")")
end
local function big_cleanup(why)
    BG.gen = BG.gen + 1
    if BG.knocked then H.after(1.0, function() get_up(why) end) end
    if BG.b then body_kill(BG.b, why) end
    BG.b = nil
    lights_kill_all()
    if BG.real_lamp then local lo = BG.real_lamp; BG.real_lamp = nil; if H.valid(lo) then pcall(function() lo:setActive(false) end) end end
    flash_release(why)
end
local function shock_run(fixed)
    local inside = H.indoors()
    if not inside then return false, "not usable now: the player is outside (base only)" end
    local g = H.gamemode()
    if not g then return false, "no gamemode" end
    if not g.usesp_light then return false, "base lights are already off on the power panel" end
    local okb, whyb = H.big_start("sk_shock")
    if not okb then return false, whyb end
    local okp, msg, tok = H.power_cut(86400)
    if not okp then H.big_end("power cut failed"); return false, msg end
    BG.gen = BG.gen + 1
    BG.tok = tok
    BG.after_box = nil
    BG.hb_fast = nil
    BG.charging = nil
    local gen = BG.gen
    local box = FindFirstOf("powerControl_C")
    local said_box = false
    local c0 = cam_rot()
    local feet = H.feet_z()
    -- waits shrink as the player nears the power box (user 2026-12-05)
    local function k()
        if not H.valid(box) then return 1 end
        local c = cam_rot(); if not c then return 1 end
        return math.max(0.35, math.min(1, H.dist(c, H.loc(box)) / 2500))
    end
    local function abort(why) log("SHOCK aborted: " .. why); big_cleanup(why); H.big_end(why) end
    -- the guard runs every 0.25 s for the whole spook: power box line, lever flipped back = "No!" + abort
    local function guard()
        if not big_alive(gen) then return end
        local gg = H.gamemode()
        if gg and gg.usesp_light then
            local at = behind(1.5, 0)
            if at then M.say("no_long", at, 1.6, false) end
            H.power_restore("player switched the lights back on during Sikke's SHOCK")
            abort("player flipped the light lever back on")
            return
        end
        local c = cam_rot()
        if not said_box and c and H.valid(box) and H.dist(c, H.loc(box)) < S.sk_box_m * 100 then
            said_box = true
            local at = behind(1.0, -10)
            if at then say_any(pool(NO_DONT), at, 1.5, false) end
            log("SHOCK: player at the power box")
        end
        H.after(0.25, guard)
    end
    guard()
    local L = lamps()
    -- stage 2: "What?" from a hidden spot on this floor, 10-25 m away
    local function stage_what()
        if not big_alive(gen) then return end
        local c = cam_rot()
        local spots = {}
        for _, l in ipairs(L) do
            local d = H.dist(c, l)
            if d >= 1000 and d <= 2500 then
                local f = floor_at({ X = l.X, Y = l.Y, Z = l.Z - 30 })   -- from under the lamp, not its ceiling
                if f and math.abs(f - feet) < 60 then
                    local q = { X = l.X, Y = l.Y, Z = f }
                    if body_room(q) and hidden_from(c, { X = q.X, Y = q.Y, Z = f + 100 }) then spots[#spots + 1] = q end
                end
            end
        end
        local spot = spots[1] and spots[math.random(#spots)] or nil
        if not spot then
            for _ = 1, 40 do
                local p = H.around(c, rnd(0, 360), rnd(1000, 1800), 0)
                local f = floor_at({ X = p.X, Y = p.Y, Z = feet + 100 })
                if f and math.abs(f - feet) < 60 then
                    p.Z = f
                    if body_room(p) and hidden_from(c, { X = p.X, Y = p.Y, Z = p.Z + 100 }) then spot = p; break end
                end
            end
        end
        if not spot then abort("no hidden spot for 'What?'"); return end
        M.say("what", { X = spot.X, Y = spot.Y, Z = spot.Z + 120 }, 1.2, true)
        -- user 2026-12-07 screenshot: he crouched in plain view on a bush outside (the fallback spot had no floor
        -- check and "hidden" only meant a bush blocked the trace). The hiding body now needs a roof over it
        -- (inside a building) and real cover (no clear line to his head either); else only the voice.
        local roofed = H.trace({ X = spot.X, Y = spot.Y, Z = spot.Z + 100 }, { X = spot.X, Y = spot.Y, Z = spot.Z + 700 })
        local covered = hidden_from(c, { X = spot.X, Y = spot.Y, Z = spot.Z + 60 }) and hidden_from(c, { X = spot.X, Y = spot.Y, Z = spot.Z + 140 }) and body_room(spot)
        local b = nil
        if roofed and covered then
            b = M.body_spawn(spot, face(spot, c), { "crouch" }, "shock hide")
            if b then M.body_play(b, "crouch", false) end
        end
        BG.b = b
        log(string.format("SHOCK: 'What?' %.1f m away (%d hidden lamp spots), %s", H.dist(c, spot) / 100, #spots,
            b and "hiding body there" or ("voice only (roof " .. tostring(roofed and true) .. ", cover " .. tostring(covered) .. ")")))
        local start_d, said_girl, t0 = H.dist(c, spot), false, os.clock()
        local head = { X = spot.X, Y = spot.Y, Z = spot.Z + 70 }
        local function watch()
            if not big_alive(gen) then return end
            local cc = cam_rot()
            local d = cc and H.dist(cc, spot) or 1e9
            if not said_girl and (d < start_d - 400 or d < 800) then
                said_girl = true
                M.say("yes_girl", { X = spot.X, Y = spot.Y, Z = spot.Z + 80 }, 1, false)
                log("SHOCK: player follows the voice")
            end
            if flashlight_on() and d < 2000 and seen(head, 12) then
                say_any(pool(NO_DONT), head, 1.2, false)
                flash_kill(rnd(10, 20))
                if BG.b then body_poof(BG.b, "flashlight found him") ; BG.b = nil end
                log("SHOCK: flashlight on him -> 'no don't do it', flashlight dies")
                H.after(2 * k(), function() M._stage_lamp(gen) end)
                return
            end
            if os.clock() - t0 > 40 * k() then
                if BG.b then body_poof(BG.b, "moved on"); BG.b = nil end
                M._stage_lamp(gen)
                return
            end
            H.after(0.25, watch)
        end
        watch()
    end
    -- stage 4-7
    M._stage_lamp = function(g2)
        if g2 ~= gen or not big_alive(gen) then return end
        heartbeat(function() return big_alive(gen) and not BG.hb_fast end, 1.1, 0.45, 40)
        -- user 2026-12-07: a broke player (under 50 money, mainGamemode.save_slot.Points) hears "No money?" somewhere
        -- between "What?" and "Heeere" (Heeere comes 3.2 s after the steps start, so this lands before it)
        local okm, money = pcall(function() return H.gamemode().save_slot.Points end)
        if okm and type(money) == "number" and money < 50 then
            local t = rnd(3, 15) / 10   -- Heeere is at least 4.7 s after this stage starts; the line is 2.4 s
            H.after(t, function()
                if not big_alive(gen) then return end
                local c3, y3 = cam_rot()
                -- sikke 10 test: 7 m away through a wall it went unheard; now 2-3.5 m, a spot with a clear line
                if c3 then
                    local at
                    for _ = 1, 8 do
                        local q = H.around(c3, y3 + rnd(0, 359), rnd(200, 350), -20)
                        if clear(c3, q) then at = q; break end
                    end
                    M.say("no_money", at or behind(1.5, -20) or c3, 1.6, false)
                end
            end)
            log(string.format("SHOCK: player has %d money (< 50): 'No money?' in %.1f s", money, t))
        else
            -- user 2026-12-07: with money, one of his eager lines in the same slot instead
            local line = pool({ "yes", "yeah", "come_here1", "come_here2", "come", "shock_it" })
            local nm = line[1] and line[math.random(#line)] or nil
            if nm then
                local t = rnd(3, 15) / 10
                H.after(t, function()
                    if not big_alive(gen) then return end
                    local c3, y3 = cam_rot()
                    if not c3 then return end
                    local at
                    for _ = 1, 8 do
                        local q = H.around(c3, y3 + rnd(0, 359), rnd(200, 350), -20)
                        if clear(c3, q) then at = q; break end
                    end
                    M.say(nm, at or behind(1.5, -20) or c3, 1.6, false)
                end)
            end
            log(string.format("SHOCK: player money %s (>= 50): '%s' instead of 'No money?'", tostring(money), tostring(nm)))
        end
        local c = cam_rot()
        table.sort(L, function(a, b) return H.dist(c, a) < H.dist(c, b) end)
        local lamp = L[1]
        lamp = nil   -- user 2026-12-07: NO light turning on (and off) in the middle of the spook; steps come in the dark
        -- no base lamp within 12 m: no light at all (user 2026-12-07: a light out of nowhere in the basement was
        -- not asked for); the steps and "Heeere" come in the dark
        if not lamp then log("SHOCK: no base lamp within 12 m, steps come in the dark") end
        local la = lamp and light_at(lamp, true) or nil
        if lamp then log(string.format("SHOCK: only the lamp %.1f m away comes on", H.dist(c, lamp) / 100)) end
        local t0, stepped = os.clock(), false
        local function steps()
            if stepped or not big_alive(gen) then return end
            stepped = true
            local cc, yaw = cam_rot()
            local vent = false
            for _, cls in ipairs({ "prop_vent_C", "prop_ventStatic_C" }) do
                for _, v in ipairs(FindAllOf(cls) or {}) do if H.valid(v) and H.dist(cc, H.loc(v)) < 500 then vent = true end end
            end
            local cue = vent and VENT_STEP or STEP_IN
            for i = 0, 5 do
                H.after(i * 0.45, function()
                    if not big_alive(gen) then return end
                    local c2, y2 = cam_rot()
                    local r = 600 - i * 90
                    H.play_at(cue, H.around(c2, y2 + 180 + rnd(-20, 20), r, vent and 120 or -150), 1, true)
                end)
            end
            H.after(3.2, function()
                if not big_alive(gen) then return end
                local bh = behind(0.8, -5); if bh then M.say("heeere", bh, 1.2, false) end
                -- user 2026-12-07: on "Heeere" the flashlight flickers and dies (until the scare ends)
                if flash_kill(60) ~= false then log("SHOCK: 'Heeere' -> flashlight flickers out") end
                H.after(rnd(2, 3), function()
                    if not big_alive(gen) then return end
                    if la then
                        light_kill(la)
                        H.play_at(SPARK, lamp, 1.5, true); H.play_at(BREAKER, lamp, 1.6, true)
                        log("SHOCK: the lamp dies violently")
                    end
                    H.after(rnd(1, 2), function() M._stage_flicker(gen, lamp) end)
                end)
            end)
        end
        local function wait_look()
            if not big_alive(gen) or stepped then return end
            if not lamp or aim_off(lamp) < 30 or os.clock() - t0 > 8 * k() then steps(); return end
            H.after(0.2, wait_look)
        end
        H.after(1.5, wait_look)
    end
    M._stage_flicker = function(g2, skip)
        if g2 ~= gen or not big_alive(gen) then return end
        local c = cam_rot()
        local vis = {}
        for _, l in ipairs(L) do
            local d = H.dist(c, l)
            if d >= 400 and d <= 1500 and (not skip or H.dist(l, skip) > 200) and clear(c, l) then vis[#vis + 1] = l end
        end
        if #vis == 0 then for _, l in ipairs(L) do local d = H.dist(c, l); if d >= 300 and d <= 1500 and (not skip or H.dist(l, skip) > 200) then vis[#vis + 1] = l end end end
        if #vis == 0 then M._stage_end(gen); return end
        local l1 = vis[math.random(#vis)]
        local l2 = vis[math.random(#vis)]
        if #vis > 1 then while l2 == l1 do l2 = vis[math.random(#vis)] end end
        local a1 = light_at(l1, false)
        local t = 0
        for i = 1, 3 do
            H.after(t, function() light_set(a1, true) end); t = t + rnd(0.06, 0.15)
            H.after(t, function() light_set(a1, false) end); t = t + rnd(0.15, 0.4)
        end
        H.after(t + 0.1, function() light_kill(a1) end)
        t = t + rnd(1, 2)
        local a2
        H.after(t, function() if big_alive(gen) then a2 = light_at(l2, false) end end)
        local reveal = math.random(2, 3)
        for i = 1, 4 do
            local on = rnd(0.08, 0.18)
            if i == reveal then on = 0.28 end
            H.after(t + 0.05, function()
                if not big_alive(gen) then return end
                light_set(a2, true)
                if i == reveal then
                    local cc = cam_rot()
                    local f = floor_at(l2) or feet
                    local spot = H.around({ X = l2.X, Y = l2.Y, Z = f }, face(l2, cc), 60, 0)
                    local b = M.body_spawn(spot, face(spot, cc), { "idle" }, "flicker reveal", 1)
                    if b then M.body_play(b, "idle", false); H.after(on, function() body_poof(b, "flicker over") end) end
                    sting_at({ X = spot.X, Y = spot.Y, Z = spot.Z + 150 }, 1.3)
                    hallu("flicker reveal")
                    log("SHOCK: Sikke stands in the flicker")
                end
            end)
            t = t + 0.05 + on
            H.after(t, function() light_set(a2, false) end)
            t = t + rnd(0.2, 0.5)
        end
        H.after(t + 0.1, function() light_kill(a2) end)
        H.after(t + rnd(5, 15) * k(), function() M._stage_end(gen) end)
    end
    M._stage_end = function(g2)
        if g2 ~= gen or not big_alive(gen) then return end
        local c, yaw = cam_rot()
        local d = 700
        local blk, hit = H.trace(c, H.around(c, yaw, d, 0))
        if blk and hit then d = math.max(250, H.dist(c, hit) - 60) end
        local spot = H.around(c, yaw, d, 0); spot.Z = floor_at(spot) or feet
        -- user 2026-12-07: he appears under a ceiling lamp that bangs on loudly. Base lamp 3-10 m away, in view,
        -- with a clear line to where he stands; else the old spot in front of the player, in the dark.
        local lamp_on = nil
        local best_l, bs = nil, 1e9
        for _, l in ipairs(L) do
            local f = floor_at({ X = l.X, Y = l.Y, Z = l.Z - 20 })
            if f and math.abs(f - feet) < 60 then
                local fp = { X = l.X, Y = l.Y, Z = f }
                local dd = H.dist(c, fp)
                local off = aim_off({ X = l.X, Y = l.Y, Z = f + 150 })
                -- any direction (the bang makes the player look), in view preferred
                if dd >= 300 and dd <= 1200 and clear(c, { X = l.X, Y = l.Y, Z = f + 150 }) and body_room(fp) then
                    local sc = off + math.abs(dd - 600) / 50
                    if sc < bs then best_l, bs = { lamp = l, at = fp }, sc end
                end
            end
        end
        if not best_l then
            -- no base lamp with a clear line: he still appears under a light that bangs on, hung under the ceiling
            -- above his spot in front of the player (user 2026-12-07: "spawn under a lit light with a loud sound")
            local blk, hit = H.trace({ X = spot.X, Y = spot.Y, Z = spot.Z + 100 }, { X = spot.X, Y = spot.Y, Z = spot.Z + 600 })
            local lz = (blk and hit) and (hit.Z - 10) or (spot.Z + 280)
            best_l = { lamp = { X = spot.X, Y = spot.Y, Z = lz }, at = spot, own = true }
        end
        if best_l then
            spot = best_l.at
            lamp_on = light_at(best_l.lamp, true)
            BG.lamp_on = lamp_on
            -- the real ceilingLamp too (setActive = PointLight + hum, as the game's own lightRoot does)
            local lo = best_l.lamp.obj
            if H.valid(lo) then
                local okr = pcall(function() lo:setActive(true) end)
                if okr then BG.real_lamp = lo end
            end
            -- loud mechanical bang: breaker lever slam + the lamp's buzz-click, at the lamp and near the player
            H.play_at(LEVER_ON, best_l.lamp, 3.0, true)
            H.play_at(BREAKER, best_l.lamp, 2.0, true)
            H.play_at(LAMP_BUZZ, best_l.lamp, 2.5, true)
            log(string.format("SHOCK: he appears under a %s %.1f m away, the lamp bangs on", best_l.own and "light hung under the ceiling" or "base lamp",
                H.dist(c, spot) / 100))
        else
            log(string.format("SHOCK: no lamp 3-10 m in view, he appears %.1f m ahead in the dark", H.dist(c, spot) / 100))
        end
        M.say("get_a", { X = spot.X, Y = spot.Y, Z = spot.Z + 150 }, 1.2, false)
        local ga = find_vo("get_a")
        -- user 2026-12-07: SHOCK right after "Get a" (1.9.60: timed from the real start of "Get a", see after_words)
        BG.shock_rec = nil
        local function fire_shock(why)
            if BG.shock_rec or not big_alive(gen) then return end
            local c1, y1 = cam_rot()
            if not c1 then return end
            M.say("shock", H.around(c1, y1, 30, -10), S.sk_shock_vol, false)
            for _, v in ipairs(VO) do if v.tag == "shock" and not v.done then BG.shock_rec = v end end
            BG.shock_rec = BG.shock_rec or { done = true }
            layer(JUMP, c1, 1.6)
            log("SHOCK: 'SHOCK' (" .. why .. ")")
        end
        after_words(ga, fire_shock)
        -- user 2026-12-07: he stands while "Get a" plays, then sprints in fast, and his face stays glued in front
        -- of the player's view (screaming) until SHOCK has played out; no vanishing on arrival
        local b = M.body_spawn(spot, face(spot, c), { "idle", "run", "scream" }, "charge")
        BG.b = b
        if not b then abort("no body for the charge"); return end
        M.body_play(b, "idle", true)
        -- user 2026-12-07: the long whoosh (hisserScreech) plays from him when he appears, before the sprint;
        -- the hallucination pulse comes the moment the player has him in view
        layer(SCREECH, { X = spot.X, Y = spot.Y, Z = spot.Z + 150 }, 2.0)
        local function spotted()
            if b.dead or not big_alive(gen) or BG.charging then return end
            if seen({ X = spot.X, Y = spot.Y, Z = spot.Z + 150 }, 30) then hallu("charge: player sees him"); return end
            H.after(0.1, spotted)
        end
        spotted()
        -- user 2026-12-07: shorter stand before the sprint (was "Get a" played out, ~1.5 s)
        local wait = S.sk_charge_wait
        local function put(p, cc) pcall(function() b.a:K2_SetActorLocationAndRotation(p, { Pitch = 0, Yaw = face(p, cc), Roll = 0 }, false, {}, true) end) end
        local function glue()
            -- face ~40 cm in front of the camera at eye height (model eyes ~165 cm above his feet)
            local t0 = os.clock()
            M.body_play(b, "scream", false)
            log("SHOCK: he is in the player's face")
            local function step()
                if b.dead or not big_alive(gen) then return end
                local cc, yy, pp = cam_rot()
                if cc then
                    -- face sk_glue_cm along the view (pitch too: lying on the floor looking up he leans over the player),
                    -- his body hangs "down the screen" (camera up axis), facing the camera
                    local Y, P = math.rad(yy), math.rad(pp or 0)
                    local v = { X = math.cos(P) * math.cos(Y), Y = math.cos(P) * math.sin(Y), Z = math.sin(P) }
                    local u = { X = -math.sin(P) * math.cos(Y), Y = -math.sin(P) * math.sin(Y), Z = math.cos(P) }
                    local fd, hh = S.sk_glue_cm, 165 - S.sk_glue_up
                    local p = { X = cc.X + v.X * fd - u.X * hh, Y = cc.Y + v.Y * fd - u.Y * hh, Z = cc.Z + v.Z * fd - u.Z * hh }
                    pcall(function() b.a:K2_SetActorLocationAndRotation(p, { Pitch = -(pp or 0), Yaw = yy + 180, Roll = 0 }, false, {}, true) end)
                    local sr = BG.shock_rec
                    if sr and H.valid(sr.a) then pcall(function() sr.a:K2_SetActorLocation(H.around(cc, yy, 30, -10), false, {}, true) end) end
                end
                local rec = BG.shock_rec
                local now = os.clock()
                local heard = rec and rec.started and rec.t_play and now >= rec.t_play + math.max(0.3, (M.len("shock") or 1.5) - 0.8) + 0.15
                if heard or (rec and rec.done) or now - t0 > 6 then
                    big_cleanup("done")
                    H.big_end("done (power stays off until the player switches it back on)")
                    return
                end
                H.after(0.02, step)
            end
            step()
        end
        local function sprint()
            if not big_alive(gen) or b.dead then return end
            BG.charging = true
            M.body_play(b, "run", true, nil, S.sk_run_x)   -- user 2026-12-07: he must SPRINT (zombie run sped up)
            BG.hb_fast = true
            local steps, d0 = 0, H.dist(spot, cam_rot() or spot)
            heartbeat(function() return big_alive(gen) end, 0.35, 0.3, 1)
            local t0, T = os.clock(), S.sk_charge_s
            local function run()
                if b.dead or not big_alive(gen) then return end
                local cc, yy = cam_rot()
                if not cc then return end
                local f = math.min(1, (os.clock() - t0) / T)
                local goal = H.around(cc, yy, S.sk_glue_cm, 0); goal.Z = cc.Z - 165 + S.sk_glue_up
                steps = steps + 1
                -- footsteps while he sprints (user 2026-12-07)
                if steps % 2 == 1 then
                    local fx = spot.X + (goal.X - spot.X) * f
                    local fy = spot.Y + (goal.Y - spot.Y) * f
                    H.play_at(STEP_IN, { X = fx, Y = fy, Z = H.feet_z() }, 2.0, true)
                end
                put({ X = spot.X + (goal.X - spot.X) * f, Y = spot.Y + (goal.Y - spot.Y) * f, Z = spot.Z + (goal.Z - spot.Z) * f }, cc)
                if f >= 1 then
                    log(string.format("SHOCK: charge covered %.1f m in %.2f s (%d moves, setting %.2f s, sprint anim x%.1f)",
                        d0 / 100, os.clock() - t0, steps, T, S.sk_run_x))
                    if S.sk_knock == 1 then
                        local kd, kwhy = knock_down()
                        log(kd and "SHOCK: he hits the player, player knocked down" or ("SHOCK: no knock-down (" .. tostring(kwhy) .. "), face straight away"))
                        if kd then
                            M.body_play(b, "scream", false)
                            -- the camera drops with the ragdoll; he stays where he hit until it settles
                            H.after(S.sk_knock_s, function() if not b.dead and big_alive(gen) then glue() end end)
                            return
                        end
                    end
                    glue(); return
                end
                H.after(0.02, run)
            end
            run()
        end
        -- 1.9.60: he stands while "Get a" plays and starts the sprint so he arrives as SHOCK's first word comes
        local tg = os.clock()
        local function gate()
            if not big_alive(gen) or b.dead then return end
            local we = words_end(ga)
            if (we and os.clock() >= we + S.sk_shock_gap - S.sk_charge_s) or not ga or ga.done or os.clock() - tg > 3 then sprint(); return end
            H.after(0.02, gate)
        end
        H.after(wait, gate)
    end
    H.after(rnd(2, 10) * k(), stage_what)
    return true, "Sikke's SHOCK: power cut, the rest follows (" .. tostring(msg) .. ")"
end

-------------------------------------------------------------------------------- behind you (user 2026-12-07: all 4 versions)
-- Like the game's mannequins (mokujin) that turn up behind the player: spawned only where the player can't see,
-- on a real floor with room for the body and a clear line to the camera (so turning around shows him).
local BH = { gen = 0, b = nil }
local bh_end, bh_pick, bh_clips   -- 1.9.93 endings, defined after nav_path (below hide and seek)
local function bh_busy() return BH.b and not BH.b.dead end
local function bh_head(p) return { X = p.X, Y = p.Y, Z = p.Z + 150 } end
-- a spot d cm behind the player (within +-50 deg of straight behind), unseen now
local function behind_spot(d)
    local c, yaw = cam_rot()
    if not c then return nil end
    local feet = H.feet_z()
    for _, da in ipairs({ 0, 20, -20, 40, -40, 55, -55 }) do
        local p = H.around(c, yaw + 180 + da, d, 0)
        local f = floor_at({ X = p.X, Y = p.Y, Z = feet + 100 })
        if f and math.abs(f - feet) < 60 then
            p.Z = f
            if body_room(p) and clear(c, bh_head(p)) and aim_off(bh_head(p)) > 100 then return p end
        end
    end
end
local function bh_put(b, p)
    local c = cam_rot()
    pcall(function() b.a:K2_SetActorLocationAndRotation(p, { Pitch = 0, Yaw = c and face(p, c) or 0, Roll = 0 }, false, {}, true) end)
end
-- the shoulder SHOCK that ends B and the mix: he screams in the player's face, SHOCK, game sting, gone
local function bh_shock(b, gen, why)
    local c, yaw = cam_rot()
    if not c then body_kill(b, why); return end
    local p = H.around(c, yaw, 45, 0); p.Z = c.Z - 165 + S.sk_glue_up
    pcall(function() b.a:K2_SetActorLocationAndRotation(p, { Pitch = 0, Yaw = yaw + 180, Roll = 0 }, false, {}, true) end)
    M.body_play(b, "scream", false)
    M.say("shock", H.around(c, yaw, 30, -10), S.sk_shock_vol, false)
    layer(JUMP, c, 1.6)
    hallu("behind you: SHOCK")
    log("behind: SHOCK at the shoulder (" .. why .. ")")
    H.after(math.max(1.0, (M.len("shock") or 1.5) - 0.6), function() if BH.gen == gen then body_kill(b, "SHOCK done") end end)
end
-- A: turn around and he's there; "Heeere", gone a second later
local function behind_run(fixed, forced)
    if bh_busy() then return false, "Sikke is already behind someone" end
    local p = behind_spot(S.sk_bh_m * 100)
    if not p then return false, "no free floor behind the player (wall or drop behind)" end
    local ending = bh_pick(forced)
    local b, why = M.body_spawn(p, face(p, cam_rot()), bh_clips({ "idle" }, ending), "behind")
    if not b then return false, "body: " .. tostring(why) end
    BH.b = b; BH.gen = BH.gen + 1
    local gen, t0, said = BH.gen, os.clock(), false
    M.body_play(b, "idle", true)
    local function watch()
        if BH.gen ~= gen or b.dead then return end
        local c = cam_rot()
        if not said then bh_put(b, p) end
        if not said and seen(bh_head(p), 30) then
            said = true
            hallu("behind you: turned around")
            M.say("heeere", bh_head(p), 1.3, false)
            log("behind: player turned around and saw him")
            H.after(1.0, function() bh_end(b, gen, p, ending, "behind", true, "seen, after Heeere") end)
            return
        end
        if c and H.dist(c, bh_head(p)) < 100 then body_poof(b, "player within 1 m", nil, true); return end
        if os.clock() - t0 > S.sk_be_wait then bh_end(b, gen, p, ending, "behind", false, "never turned around"); return end
        H.after(0.1, watch)
    end
    watch()
    return true, string.format("Sikke stands %.1f m behind the player (ending: %s)", S.sk_bh_m, ending)
end
-- B and the mix: Weeping-Angel creep. He only moves while unseen: every look-away brings him sk_cr_step closer
-- (same bearing from the player). At sk_cr_end he waits; the next look = SHOCK. Looking away for sk_cr_wait s
-- straight = he's at the shoulder at once.
local function creep_run(fixed, start_m, first_line, tag, forced)
    if bh_busy() then return false, "Sikke is already behind someone" end
    local p = behind_spot(start_m * 100)
    if not p then return false, "no free floor behind the player (wall or drop behind)" end
    local ending = bh_pick(forced)
    local b, why = M.body_spawn(p, face(p, cam_rot()), bh_clips({ "idle", "scream" }, ending), tag)
    if not b then return false, "body: " .. tostring(why) end
    BH.b = b; BH.gen = BH.gen + 1
    local gen, t0 = BH.gen, os.clock()
    M.body_play(b, "idle", true)
    local seen_now, ever_seen, unseen_t, steps, first = false, false, nil, 0, true
    local last_evt = os.clock()   -- 1.9.93: last look or step; no stand-off forever
    local function watch()
        if BH.gen ~= gen or b.dead then return end
        local c = cam_rot()
        if not c then H.after(0.1, watch); return end
        local d = H.dist({ X = c.X, Y = c.Y, Z = p.Z }, p)
        local vis = seen(bh_head(p), 32)
        if vis then
            if first then
                first = false
                hallu(tag .. ": first look")
                if first_line then M.say(first_line, bh_head(p), 1.3, false) end
                log(string.format("%s: first look, %.1f m away", tag, d / 100))
            end
            if d <= S.sk_cr_end * 100 + 10 then bh_shock(b, gen, "looked at him at " .. string.format("%.1f m", d / 100)); return end
            ever_seen, seen_now, unseen_t = true, true, nil
            last_evt = os.clock()
        else
            if seen_now then seen_now = false; unseen_t = os.clock() end
            -- moves once per look-away, a beat after the player turns away
            if ever_seen and unseen_t and os.clock() - unseen_t > 0.35 and unseen_t ~= -1 then
                unseen_t = -1
                local nd = math.max(S.sk_cr_end * 100, d - S.sk_cr_step * 100)
                local q = H.around({ X = c.X, Y = c.Y, Z = p.Z }, face(c, p), nd, 0)
                local f = floor_at({ X = q.X, Y = q.Y, Z = p.Z + 100 })
                if f and math.abs(f - p.Z) < 60 and body_room({ X = q.X, Y = q.Y, Z = f }) and aim_off(bh_head(q)) > 60 then
                    q.Z = f; p = q; steps = steps + 1; last_evt = os.clock()
                    bh_put(b, p)
                    H.play_at(STEP_IN, p, 0.9, true)
                    log(string.format("%s: step %d, now %.1f m away", tag, steps, nd / 100))
                end
            end
            -- at sk_cr_end he stops and waits for the next look
        end
        if d < 60 then bh_shock(b, gen, "player walked into him"); return end
        -- 1.9.93 (user: he just kept standing behind them): a random ending when not looked at for a while, when
        -- they walk off, or at the time limit
        local idle = ever_seen and S.sk_cr_idle or S.sk_be_wait
        local why_end = (os.clock() - t0 > (fixed and 90 or S.sk_cr_max_s)) and "time"
            or (os.clock() - last_evt > idle and string.format("not looked at for %.0f s", idle))
            or (ever_seen and d > S.sk_cr_far_m * 100 and string.format("player walked %.1f m away", d / 100)) or nil
        if why_end then bh_end(b, gen, p, ending, tag, vis, why_end); return end
        H.after(0.1, watch)
    end
    watch()
    return true, string.format("Sikke creeps up from %.1f m behind the player (ending: %s)", start_m, ending)
end
-- C: while the player uses a computer/screen he stands right behind; leave the screen -> one blink, gone
local function screen_run(fixed)
    if bh_busy() then return false, "Sikke is already behind someone" end
    local pl = H.player()
    local at_screen = function() local ok, v = pcall(function() return H.valid(pl.activeInterface) end); return ok and v end
    if not at_screen() then return false, "the player is not using a computer or screen" end
    local p = behind_spot(S.sk_scr_m * 100)
    if not p then return false, "no free floor behind the player at the screen" end
    local b, why = M.body_spawn(p, face(p, cam_rot()), { "idle" }, "screen")
    if not b then return false, "body: " .. tostring(why) end
    BH.b = b; BH.gen = BH.gen + 1
    local gen, t0 = BH.gen, os.clock()
    M.body_play(b, "idle", true)
    log(string.format("screen: he stands %.1f m behind the player at the screen", S.sk_scr_m))
    local said_hello, hello_at = false, rnd(4, 9)
    local function watch()
        if BH.gen ~= gen or b.dead then return end
        if not at_screen() then
            -- 1.9.62 (user: "he just didn't appear"): the old 0.25 s blink was gone before the player had turned
            -- round. Now he stays until the player actually sees him (or 6 s): sting + blur pulse, gone 0.6 s later.
            local tl = os.clock()
            local function reveal()
                if BH.gen ~= gen or b.dead then return end
                if seen(bh_head(p), 35) then
                    sting_at(bh_head(p), 0.8); hallu("screen: turned round")
                    log(string.format("screen: player saw him %.1f s after leaving the screen", os.clock() - tl))
                    H.after(math.max(0.3, S.sk_scr_blink), function() if BH.gen == gen then body_poof(b, "seen after leaving the screen") end end)
                    return
                end
                if os.clock() - tl > 6 then body_poof(b, "player left the screen but never turned round"); return end
                H.after(0.05, reveal)
            end
            reveal()
            return
        end
        -- a quiet "hello" right behind them once, so they know to turn round
        if not said_hello and os.clock() - t0 > hello_at then
            said_hello = true
            M.say(M.file("hello") and "hello" or "heeere", bh_head(p), 0.9, false)
            log("screen: 'hello' behind the player at the screen")
        end
        if os.clock() - t0 > (fixed and 120 or 300) then body_poof(b, "time"); return end
        H.after(0.1, watch)
    end
    watch()
    return true, "Sikke stands behind the player at the screen"
end

-------------------------------------------------------------------------------- shared for hide and seek / field trip
-- face in the player's view (as the SHOCK glue: along the view incl. pitch, body down the screen)
local function face_put(b)
    local cc, yy, pp = cam_rot()
    if not cc then return end
    local Y, P = math.rad(yy), math.rad(pp or 0)
    local v = { X = math.cos(P) * math.cos(Y), Y = math.cos(P) * math.sin(Y), Z = math.sin(P) }
    local u = { X = -math.sin(P) * math.cos(Y), Y = -math.sin(P) * math.sin(Y), Z = math.cos(P) }
    local fd, hh = S.sk_glue_cm, 165 - S.sk_glue_up
    local p = { X = cc.X + v.X * fd - u.X * hh, Y = cc.Y + v.Y * fd - u.Y * hh, Z = cc.Z + v.Z * fd - u.Z * hh }
    pcall(function() b.a:K2_SetActorLocationAndRotation(p, { Pitch = -(pp or 0), Yaw = yy + 180, Roll = 0 }, false, {}, true) end)
end
-- "Get a" from `at`, SHOCK right after it, face glued until SHOCK is out; then done(why)
local function get_a_shock(b, alive, tag, done, at, vol)
    local c0 = cam_rot()
    M.say("get_a", at or (b and H.loc(b.a) and { X = H.loc(b.a).X, Y = H.loc(b.a).Y, Z = H.loc(b.a).Z + 150 }) or c0, vol or 1.3, false)
    local rec, t0 = nil, os.clock()
    after_words(find_vo("get_a"), function()
        if not alive() then return end
        local c1, y1 = cam_rot()
        if not c1 then return end
        M.say("shock", H.around(c1, y1, 30, -10), S.sk_shock_vol, false)
        for _, v in ipairs(VO) do if v.tag == "shock" and not v.done then rec = v end end
        rec = rec or { done = true }
        layer(JUMP, c1, 1.6); hallu(tag .. ": SHOCK")
        if b and not b.dead then M.body_play(b, "scream", false) end
        log(tag .. ": SHOCK")
        local function step()
            if not alive() then return end
            if b and not b.dead then face_put(b) end
            local now = os.clock()
            local heard = rec.started and rec.t_play and now >= rec.t_play + math.max(0.3, (M.len("shock") or 1.5) - 0.8) + 0.15
            if heard or rec.done or now - t0 > 6 then done("SHOCK out"); return end
            H.after(0.02, step)
        end
        step()
    end)
end
-- light groups near the player that are switched on and powered (main.lua lights: setActive(false) on the lamps,
-- lr:updLig() puts the group back to its own switch state)
local function lit_groups(r_m)
    local c = cam_rot()
    local out = {}
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) and c then
            local ok, on = pcall(function() return lr.isActive and lr.hasPower end)
            if ok and on and H.dist(H.loc(lr), c) < r_m * 100 then out[#out + 1] = lr end
        end
    end
    return out
end
local function groups_set(gs, on)
    for _, lr in ipairs(gs) do
        if H.valid(lr) then
            pcall(function()
                if on then lr:updLig() else
                    for i = 1, lr.lights:GetArrayNum() do local l = lr.lights[i]; if H.valid(l) then l:setActive(false) end end
                    for i = 1, lr.ambs:GetArrayNum() do local a = lr.ambs[i]; if H.valid(a) then a:setActive(false) end end
                end
            end)
        end
    end
end

-------------------------------------------------------------------------------- hide and seek (11, big)
-- Lights flicker, he hides in the base 8-25 m away (crouched, real cover, room for him). Every sk_hs_gap s
-- "Heeere" from there, louder the closer you are. Flashlight on him (or seen within 3 m): "No!", he bolts past you
-- and is gone (you win). Not found in sk_hs_s: lights die, "Get a" behind you, SHOCK in your face.
local HS = { gen = 0, b = nil, groups = nil, dark = false }
local function hs_cleanup(why)
    HS.gen = HS.gen + 1
    if HS.b then body_kill(HS.b, why) end
    HS.b = nil
    if HS.groups then groups_set(HS.groups, true); HS.groups = nil end
    get_up(why)
end
-- a hiding spot 8-25 m from the camera on the player's floor: under a base lamp first (rooms), else random; on the
-- navmesh (floor_at), room for the body, hidden from the camera, a roof; at least 5 m from `avoid` (his last spot)
local function hs_find_spot(c, feet, avoid)
    local spots = {}
    for _, l in ipairs(lamps()) do
        local f = floor_at({ X = l.X, Y = l.Y, Z = l.Z - 30 })
        if f and math.abs(f - feet) < 60 then
            local q = { X = l.X, Y = l.Y, Z = f }
            local d = H.dist(c, q)
            if d >= 800 and d <= 2500 and (not avoid or H.dist(avoid, q) >= 500) and body_room(q) and hidden_from(c, { X = q.X, Y = q.Y, Z = f + 100 }) then spots[#spots + 1] = q end
        end
    end
    if spots[1] then return spots[math.random(#spots)], #spots end
    for _ = 1, 40 do
        local p = H.around(c, rnd(0, 360), rnd(800, 2000), 0)
        local f = floor_at({ X = p.X, Y = p.Y, Z = feet + 100 })
        if f and math.abs(f - feet) < 60 then
            p.Z = f
            if (not avoid or H.dist(avoid, p) >= 500) and body_room(p) and hidden_from(c, { X = p.X, Y = p.Y, Z = p.Z + 100 })
                and H.trace({ X = p.X, Y = p.Y, Z = p.Z + 100 }, { X = p.X, Y = p.Y, Z = p.Z + 700 }) then return p, 0 end
        end
    end
end
-- the game's own walking route (navmesh, as its AI uses: NavigationSystemV1.FindPathToLocationSynchronously)
local function nav_path(a, b)
    if not NAV then return nil end
    local pts = nil
    pcall(function()
        local path = NAV:FindPathToLocationSynchronously(H.player(), a, b, nil, nil)
        if not H.valid(path) then return end
        local arr = path.PathPoints
        local n = arr:GetArrayNum()
        if n < 2 then return end
        pts = {}
        for k = 1, n do local v = arr[k]; pts[#pts + 1] = { X = v.X, Y = v.Y, Z = v.Z } end
    end)
    return pts
end
local function hide_run(fixed)
    if not H.indoors() then return false, "not usable now: the player is outside (base only)" end
    local c = cam_rot()
    if not c then return false, "no camera" end
    local feet = H.feet_z()
    local spot, nlamp = hs_find_spot(c, feet, nil)
    local spots = { n = nlamp }
    if not spot then return false, "no hiding spot 8-25 m away in the base" end
    local okb, whyb = H.big_start("sk_hide")
    if not okb then return false, whyb end
    HS.gen = HS.gen + 1
    HS.said_bike, HS.said_ng, HS.said_no = false, false, false
    local gen = HS.gen
    local function alive() return HS.gen == gen and H.big_running() == "sk_hide" end
    local function finish(why) hs_cleanup(why); H.big_end(why) end
    -- flicker the lights near the player
    HS.groups = lit_groups(25)
    local t = 0
    for i = 1, 4 do
        H.after(t, function() if alive() then groups_set(HS.groups or {}, false) end end); t = t + rnd(0.08, 0.2)
        H.after(t, function() if alive() and not HS.dark then groups_set(HS.groups or {}, true) end end); t = t + rnd(0.15, 0.45)
    end
    local b = M.body_spawn(spot, face(spot, c), { "crouch", "run", "idle", "scream", "crawl" }, "hide")
    if not b then finish("no body"); return false, "body failed" end
    HS.b = b
    M.body_play(b, "crouch", false)
    local head = { X = spot.X, Y = spot.Y, Z = spot.Z + 80 }
    log(string.format("hide: he hides %.1f m away (%d lamp spots), %d light groups flicker", H.dist(c, spot) / 100, spots.n or 0, #HS.groups))
    local t0, next_call = os.clock(), os.clock() + 3
    -- 1.9.79 (user: "Hide and Sikke"): every sk_hs_move_min-max s he sneaks to a new hiding spot, crawling along the
    -- game's navmesh route, only on a route the player can't see (else he stays and tries again a bit later)
    local mv_min, mv_max = fixed and 20 or S.sk_hs_move_min, fixed and 30 or math.max(S.sk_hs_move_min, S.sk_hs_move_max)
    local next_move, moving, moves = os.clock() + rnd(mv_min, mv_max), false, 0
    local function relocate()
        local cc = cam_rot()
        if not cc then return end
        for _ = 1, 4 do
            local to = hs_find_spot(cc, H.feet_z(), spot)
            local path = to and nav_path({ X = spot.X, Y = spot.Y, Z = spot.Z + 40 }, { X = to.X, Y = to.Y, Z = to.Z + 40 })
            if path then
                local ok = true
                for k = 2, #path do
                    local a, bb = path[k - 1], path[k]
                    for f = 0, 1, 0.25 do
                        local p = { X = a.X + (bb.X - a.X) * f, Y = a.Y + (bb.Y - a.Y) * f, Z = a.Z + (bb.Z - a.Z) * f + 50 }
                        if not hidden_from(cc, p) then ok = false; break end
                    end
                    if not ok then break end
                end
                if ok then
                    moving = true; moves = moves + 1
                    local len = 0
                    for k = 2, #path do len = len + H.dist(path[k - 1], path[k]) end
                    log(string.format("hide: crawls to a new spot %.1f m along %d route points (%.1f m from the player), move %d", len / 100, #path, H.dist(cc, to) / 100, moves))
                    M.body_play(b, "crawl", true)
                    local k, tl, st = 2, os.clock(), os.clock()
                    local speed = S.sk_hs_crawl * 100
                    local cur = { X = spot.X, Y = spot.Y, Z = spot.Z }
                    local function step()
                        if not alive() or b.dead or not moving then return end
                        local now = os.clock()
                        local dtt = math.min(0.1, now - tl); tl = now
                        local left = speed * dtt
                        while left > 0 and k <= #path do
                            local tgt = path[k]
                            local d = H.dist(cur, tgt)
                            if d <= left then cur = { X = tgt.X, Y = tgt.Y, Z = tgt.Z }; left = left - d; k = k + 1
                            else local r = left / d; cur = { X = cur.X + (tgt.X - cur.X) * r, Y = cur.Y + (tgt.Y - cur.Y) * r, Z = cur.Z + (tgt.Z - cur.Z) * r }; left = 0 end
                        end
                        local fz = floor_at({ X = cur.X, Y = cur.Y, Z = cur.Z + 60 }) or cur.Z
                        spot = { X = cur.X, Y = cur.Y, Z = fz }
                        head = { X = spot.X, Y = spot.Y, Z = spot.Z + 50 }
                        local tgt = path[math.min(k, #path)]
                        pcall(function() b.a:K2_SetActorLocationAndRotation(spot, { Pitch = 0, Yaw = face(spot, tgt), Roll = 0 }, false, {}, true) end)
                        if math.floor((now - st) / 0.7) ~= math.floor((now - st - dtt) / 0.7) then H.play_at(STEP_IN, spot, 0.5, true) end
                        if k > #path or now - st > 30 then
                            moving = false
                            head = { X = spot.X, Y = spot.Y, Z = spot.Z + 80 }
                            local c2 = cam_rot()
                            pcall(function() b.a:K2_SetActorLocationAndRotation(spot, { Pitch = 0, Yaw = c2 and face(spot, c2) or 0, Roll = 0 }, false, {}, true) end)
                            M.body_play(b, "crouch", false)
                            log(string.format("hide: in the new spot after %.1f s, %.1f m from the player", now - st, c2 and H.dist(c2, spot) / 100 or -1))
                            return
                        end
                        H.after(0.03, step)
                    end
                    step()
                    return
                end
            end
        end
        log("hide: no new spot with a route the player can't see; he stays for now")
    end
    local function bolt()
        -- "No!", then he sprints past the player and is gone
        say_any(pool(NO), head, 1.4, false)
        hallu("hide: found him")
        M.body_play(b, "run", true, nil, S.sk_run_x)
        local c1, y1 = cam_rot()
        local side = math.random() < 0.5 and 90 or -90
        local goal = H.around(c1, face(c1, spot) + side, 150, 0); goal.Z = spot.Z
        local past = H.around(c1, face(spot, c1), 600, 0)
        past = { X = past.X + (goal.X - c1.X), Y = past.Y + (goal.Y - c1.Y), Z = spot.Z }
        local from, tb = { X = spot.X, Y = spot.Y, Z = spot.Z }, os.clock()
        local n = 0
        local function run()
            if HS.gen ~= gen or b.dead then return end
            local f = math.min(1, (os.clock() - tb) / 0.9)
            local p = f < 0.5 and { X = from.X + (goal.X - from.X) * f * 2, Y = from.Y + (goal.Y - from.Y) * f * 2, Z = from.Z }
                or { X = goal.X + (past.X - goal.X) * (f - 0.5) * 2, Y = goal.Y + (past.Y - goal.Y) * (f - 0.5) * 2, Z = from.Z }
            local tgt = f < 0.5 and goal or past
            pcall(function() b.a:K2_SetActorLocationAndRotation(p, { Pitch = 0, Yaw = face(p, tgt), Roll = 0 }, false, {}, true) end)
            n = n + 1
            if n % 2 == 1 then H.play_at(STEP_IN, p, 2.0, true) end
            if f >= 1 then finish("found: he bolted past the player (player wins)"); return end
            H.after(0.02, run)
        end
        H.after(0.35, run)
    end
    local function watch()
        if not alive() then return end
        if not moving and os.clock() >= next_move and os.clock() - t0 < (fixed and 90 or S.sk_hs_s) - 10 then
            next_move = os.clock() + rnd(mv_min, mv_max)
            relocate()
            next_call = math.max(next_call, os.clock() + 6)
        end
        local cc = cam_rot()
        local d = cc and H.dist(cc, spot) or 1e9
        local hd = cc and math.sqrt((cc.X - spot.X) ^ 2 + (cc.Y - spot.Y) ^ 2) or 1e9
        -- user 2026-12-07: within 2 m he ambushes: "virgin", scream in the face, knock down, over
        if hd < S.sk_hs_amb_m * 100 then
            HS.dark = true; moving = false
            log(string.format("hide: player walked up to %.1f m without spotting him: AMBUSH ('virgin')", hd / 100))
            M.say("virgin", { X = spot.X, Y = spot.Y, Z = spot.Z + 150 }, 1.6, false)
            local vrec = nil
            for _, v in ipairs(VO) do if v.tag == "virgin" and not v.done then vrec = v end end
            M.body_play(b, "scream", false)
            layer(JUMP, cc, 1.6); hallu("hide: ambush")
            if S.sk_knock == 1 then knock_down() end
            local ta = os.clock()
            local function hold()
                if not alive() or b.dead then return end
                if os.clock() - ta >= S.sk_knock_s * (S.sk_knock == 1 and 1 or 0) then face_put(b) end
                local len = (M.len("virgin") or 2) - 0.8
                if os.clock() - ta > math.max(1.2, len) + 0.4 or os.clock() - ta > 6 then finish("ambushed the player"); return end
                H.after(0.02, hold)
            end
            hold()
            return
        end
        -- user 2026-12-07: within 10 m he gives himself away once with one of the "No" takes
        if not HS.said_no and hd < S.sk_hs_no_m * 100 then
            HS.said_no = true
            say_any(pool(NO), { X = spot.X, Y = spot.Y, Z = spot.Z + 90 }, 1.2, false)
            next_call = math.max(next_call, os.clock() + 4)
            log(string.format("hide: player within %.1f m: 'No'", hd / 100))
        end
        if (flashlight_on() and d < 1500 and seen(head, 12)) or (d < 300 and seen(head, 30)) then
            moving = false
            log(string.format("hide: player found him at %.1f m after %.0f s%s", d / 100, os.clock() - t0, moves > 0 and (" (" .. moves .. " move(s))") or "")); bolt(); return
        end
        if os.clock() >= next_call and not moving then
            next_call = os.clock() + S.sk_hs_gap
            local vol = 0.8 + 1.2 * math.max(0, 1 - d / 2500)
            local el = os.clock() - t0
            local line = nil
            if not HS.said_bike and el >= S.sk_hs_late then
                local okA, atv = pcall(FindFirstOf, "ATV_C")
                if okA and H.valid(atv) and H.dist(H.loc(atv), spot) <= S.sk_hs_bike_m * 100 then line = "bike"; HS.said_bike = true end
            end
            if not line and not HS.said_ng and el >= S.sk_hs_late and d >= S.sk_hs_far_m * 100 then line = "not_good"; HS.said_ng = true end
            if not line then local pl = pool({ "heeere", "go_on", "come", "come_here1", "come_here2", "yeah", "yes" }); line = pl[math.random(#pl)] end
            M.say(line, { X = spot.X, Y = spot.Y, Z = spot.Z + 90 }, vol, d > 1200)
            log(string.format("hide: '%s' from his spot, %.1f m away, volume %.1f, %.0f s unfound", line, d / 100, vol, el))
        end
        if os.clock() - t0 > (fixed and 90 or S.sk_hs_s) then
            -- not found: lights die, "Get a" behind, SHOCK
            moving = false
            HS.dark = true
            groups_set(HS.groups or {}, false)
            H.play_at(BREAKER, cc or spot, 1.6, true)
            heartbeat(function() return alive() end, 0.45, 0.3, 1)
            local bh = behind(1.2, 0)
            local say_at = nil
            if bh then
                local f = floor_at({ X = bh.X, Y = bh.Y, Z = H.feet_z() + 100 }) or H.feet_z()
                pcall(function() b.a:K2_SetActorLocationAndRotation({ X = bh.X, Y = bh.Y, Z = f }, { Pitch = 0, Yaw = face(bh, cc), Roll = 0 }, false, {}, true) end)
                say_at = { X = bh.X, Y = bh.Y, Z = f + 150 }
            end
            M.body_play(b, "idle", true)
            log("hide: not found in time: lights die, 'Get a' right behind the player")
            H.after(1.2, function()
                if not alive() then return end
                -- 1.9.79 (user: "he doesn't say anything when he attacks"; log 21:51: 'Get a' came from 4 m away at
                -- volume 1.3 under the breaker bang + heartbeat): now from right behind the head, louder
                get_a_shock(b, alive, "hide", function(why) finish("not found: " .. why) end, say_at, 2.2)
            end)
            return
        end
        H.after(0.1, watch)
    end
    H.after(1.5, watch)
    return true, string.format("Hide and Sikke: he hides %.1f m away and sneaks to new spots; find him with the flashlight", H.dist(c, spot) / 100)
end

-------------------------------------------------------------------------------- field trip (12, big, outside)
-- The no-power version of the big spook: "What?" from the dark field, footsteps circling the player, he sprints
-- across in front (seen for half a second), then he stands ahead under nothing, "Get a", sprint, knock down, SHOCK.
local FT = { gen = 0, b = nil }
local function ft_cleanup(why)
    FT.gen = FT.gen + 1
    if FT.b then body_kill(FT.b, why) end
    FT.b = nil
    get_up(why)
end
local function field_run(fixed)
    if H.indoors() then return false, "not usable now: the player is indoors (outside only)" end
    local okb, whyb = H.big_start("sk_field")
    if not okb then return false, whyb end
    FT.gen = FT.gen + 1
    local gen = FT.gen
    local function alive() return FT.gen == gen and H.big_running() == "sk_field" end
    local function finish(why) ft_cleanup(why); H.big_end(why) end
    local c, yaw = cam_rot()
    if not c then finish("no camera"); return false, "no camera" end
    -- 1 "What?" far out in the dark
    M.say("what", H.around(c, yaw + rnd(100, 260), rnd(1500, 2500), 0), 1.4, true)
    heartbeat(function() return alive() end, 1.1, 0.5, 40)
    log("field: 'What?' from the dark field")
    -- 2 footsteps circling (radius 6-8 m, 25 deg per step)
    local a0, r = yaw + rnd(0, 360), rnd(600, 800)
    for i = 0, 13 do
        H.after(4 + i * 0.45, function()
            if not alive() then return end
            local c2 = cam_rot()
            if c2 then H.play_at(STEP_IN, H.around(c2, a0 + i * 25, r, -150), 1.2, true) end
        end)
    end
    -- 3 he sprints across in front of the player, ~7 m out
    H.after(4 + 14 * 0.45 + rnd(1, 3), function()
        if not alive() then return end
        local c3, y3 = cam_rot()
        local mid = H.around(c3, y3, 700, 0)
        local a = H.around(mid, y3 - 90, 600, 0); local bb = H.around(mid, y3 + 90, 600, 0)
        if math.random() < 0.5 then a, bb = bb, a end
        local fz = floor_at({ X = mid.X, Y = mid.Y, Z = c3.Z }) or H.feet_z()
        a.Z, bb.Z = fz, fz
        local b = M.body_spawn(a, face(a, bb), { "run", "idle", "scream" }, "field cross")
        if not b then finish("no body"); return end
        FT.b = b
        M.body_play(b, "run", true, nil, S.sk_run_x)
        local tb, n = os.clock(), 0
        log("field: he sprints across in front of the player")
        local function cross()
            if not alive() or b.dead then return end
            local f = math.min(1, (os.clock() - tb) / 0.8)
            local p = { X = a.X + (bb.X - a.X) * f, Y = a.Y + (bb.Y - a.Y) * f, Z = fz }
            local fp = floor_at({ X = p.X, Y = p.Y, Z = fz + 100 }); if fp then p.Z = fp end
            pcall(function() b.a:K2_SetActorLocationAndRotation(p, { Pitch = 0, Yaw = face(a, bb), Roll = 0 }, false, {}, true) end)
            n = n + 1
            if n % 2 == 1 then H.play_at(STEP_IN, p, 1.8, true) end
            if seen({ X = p.X, Y = p.Y, Z = p.Z + 150 }, 30) then hallu("field: crossed the view") end
            if f >= 1 then
                body_poof(b, "crossed"); FT.b = nil
                -- 4 darkness, then he stands ahead: "Get a", sprint, knock down, SHOCK
                H.after(rnd(3, 6), function()
                    if not alive() then return end
                    local c4, y4 = cam_rot()
                    local d = 700
                    local blk, hit = H.trace(c4, H.around(c4, y4, d, 0))
                    if blk and hit then d = math.max(300, H.dist(c4, hit) - 60) end
                    local sp = H.around(c4, y4, d, 0); sp.Z = floor_at(sp) or H.feet_z()
                    local b2 = M.body_spawn(sp, face(sp, c4), { "idle", "run", "scream" }, "field charge")
                    if not b2 then finish("no body"); return end
                    FT.b = b2
                    M.body_play(b2, "idle", true)
                    layer(SCREECH, { X = sp.X, Y = sp.Y, Z = sp.Z + 150 }, 2.0)
                    get_a_shock(b2, alive, "field", function(why) finish(why) end)
                    -- sprint in while "Get a" plays, knock down on arrival (face is glued once SHOCK starts)
                    H.after(S.sk_charge_wait, function()
                        if not alive() or b2.dead then return end
                        M.body_play(b2, "run", true, nil, S.sk_run_x)
                        local t1, k = os.clock(), 0
                        local function run()
                            if not alive() or b2.dead then return end
                            local cc, yy = cam_rot()
                            local f2 = math.min(1, (os.clock() - t1) / S.sk_charge_s)
                            local g = H.around(cc, yy, S.sk_glue_cm, 0); g.Z = cc.Z - 165 + S.sk_glue_up
                            local p2 = { X = sp.X + (g.X - sp.X) * f2, Y = sp.Y + (g.Y - sp.Y) * f2, Z = sp.Z + (g.Z - sp.Z) * f2 }
                            pcall(function() b2.a:K2_SetActorLocationAndRotation(p2, { Pitch = 0, Yaw = face(p2, cc), Roll = 0 }, false, {}, true) end)
                            k = k + 1
                            if k % 2 == 1 then H.play_at(STEP_IN, { X = p2.X, Y = p2.Y, Z = H.feet_z() }, 2.0, true) end
                            if f2 >= 1 then
                                if S.sk_knock == 1 then knock_down() end
                                M.body_play(b2, "scream", false)
                                local function hold() if alive() and not b2.dead then face_put(b2); H.after(0.02, hold) end end
                                H.after(S.sk_knock == 1 and S.sk_knock_s or 0, hold)
                                return
                            end
                            H.after(0.02, run)
                        end
                        run()
                    end)
                end)
                return
            end
            H.after(0.02, cross)
        end
        cross()
    end)
    return true, "Sikke's field trip started (outside)"
end

-------------------------------------------------------------------------------- copycat (10)
-- Every room light the player switches on, he switches another lit room off with a far "No!"; every door the
-- player opens slams shut a few seconds later. After sk_cc_n copies he stops... then "Heeere" right behind.
local CC = { gen = 0 }
local function copy_run(fixed)
    CC.gen = CC.gen + 1
    local gen, t0, copies = CC.gen, os.clock(), 0
    local roots, doors = {}, {}
    local function snapshot()
        for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
            if H.valid(lr) then local ok, on = pcall(function() return lr.isActive end); roots[lr:GetAddress()] = { lr, ok and on } end
        end
        for _, d in ipairs(FindAllOf("door_C") or {}) do
            if H.valid(d) then local ok, o = pcall(function() return d.isOpened end); doors[d:GetAddress()] = { d, ok and o } end
        end
    end
    snapshot()
    local function switch_off_other(except)
        local c = cam_rot()
        local best, bd = nil, 0
        for _, sw in ipairs(FindAllOf("lightswitch_C") or {}) do
            if H.valid(sw) then
                local ok, root = pcall(function() return sw.objects[1] end)
                if ok and H.valid(root) and root ~= except and root:GetAddress() ~= except:GetAddress() then
                    local ok2, lit = pcall(function() return root.isActive and root.hasPower and root.active end)
                    local d = H.dist(H.loc(sw), c)
                    if ok2 and lit and d > 600 and d < 3000 and d > bd then best, bd = sw, d end
                end
            end
        end
        if not best then return false end
        pcall(function() best:use() end)
        say_any(pool(NO), H.loc(best), 1.3, true)
        log(string.format("copycat: switched a lit room off %.1f m away with a far 'No!'", bd / 100))
        return true
    end
    local function ending()
        log("copycat: he stops answering...")
        H.after(rnd(10, 20), function()
            if CC.gen ~= gen then return end
            local bh = behind(0.8, -5)
            if bh then M.say("heeere", bh, 1.4, false) end
            hallu("copycat: Heeere behind")
            log("copycat: 'Heeere' right behind the player")
        end)
    end
    local function watch()
        if CC.gen ~= gen then return end
        for k, e in pairs(roots) do
            local lr = e[1]
            if H.valid(lr) then
                local ok, on = pcall(function() return lr.isActive end)
                on = ok and on
                if on and not e[2] then
                    e[2] = true
                    H.after(rnd(2, 5), function()
                        if CC.gen ~= gen then return end
                        if switch_off_other(lr) then copies = copies + 1; snapshot(); if copies >= S.sk_cc_n then CC.gen = CC.gen + 1; ending() end end
                    end)
                else e[2] = on end
            end
        end
        for k, e in pairs(doors) do
            local d = e[1]
            if H.valid(d) then
                local ok, o = pcall(function() return d.isOpened end)
                o = ok and o
                if o and not e[2] then
                    e[2] = true
                    H.after(rnd(3, 6), function()
                        if CC.gen ~= gen or not H.valid(d) then return end
                        local ok3, still = pcall(function() return d.isOpened end)
                        if ok3 and still then
                            pcall(function() d:doorClose(false) end)
                            H.play_at(DOOR_BANG, H.loc(d), 2.0, true)
                            copies = copies + 1
                            log("copycat: slammed the door the player opened")
                            snapshot()
                            if copies >= S.sk_cc_n then CC.gen = CC.gen + 1; ending() end
                        end
                    end)
                else e[2] = o end
            end
        end
        if os.clock() - t0 > (fixed and 180 or S.sk_cc_s) then CC.gen = CC.gen + 1; ending(); return end
        H.after(0.25, watch)
    end
    watch()
    return true, string.format("copycat armed: the next %d lights/doors the player uses get copied", S.sk_cc_n)
end

-------------------------------------------------------------------------------- mannequin swap (user 2026-12-09, 4 pts)
-- "replace a mannequin with sikke when the player isn't looking at it and if it is within 3 meters behind the player.
-- when the player sees him, he will say SHOCK IT and then do the close to the players face knock over thing."
-- Game facts (dumps CL-18319896): store mannequins are prop_mannequin_C / prop_mannequin1_C (prop_C); each adds itself
-- to mainGamemode.allManns on BeginPlay. The game's own unseen test for moving them (mannequinTp.checkRender) is
-- Actor.WasRecentlyRendered(0.2): we use that plus "behind the player" (view angle) before the swap. The mannequin is
-- only hidden (SetActorHiddenInGame), never moved or destroyed (destroy would add to gamemode.mannDest), and shown
-- again on every exit path. Waits up to sk_mn_wait s for a mannequin to be behind; armed = points used.
local MN = { gen = 0 }
local function mann_list()
    local out, seen_a = {}, {}
    local g = H.gamemode()
    pcall(function()
        local arr = g.allManns
        for i = 1, arr:GetArrayNum() do local m = arr[i]; if H.valid(m) then out[#out + 1] = m; seen_a[m:GetAddress()] = true end end
    end)
    for _, cls in ipairs({ "prop_mannequin_C", "prop_mannequin1_C" }) do
        for _, m in ipairs(FindAllOf(cls) or {}) do
            if H.valid(m) and not seen_a[m:GetAddress()] then out[#out + 1] = m; seen_a[m:GetAddress()] = true end
        end
    end
    return out
end
local function mn_held(m)
    local p = H.player()
    if not p then return false end
    local adr = m:GetAddress()
    for _, k in ipairs({ "grabbing_actor", "holdingActor_main", "holdingActor_offHand" }) do
        local ok, h = pcall(function() return p[k] end)
        if ok and H.valid(h) and h:GetAddress() == adr then return true end
    end
    return false
end
local function mn_show(why)
    local m = MN.m
    MN.m = nil
    if m and H.valid(m) then pcall(function() m:SetActorHiddenInGame(false) end); log("mannequin: back in place (" .. tostring(why) .. ")") end
end
local function mn_cleanup(why)
    MN.gen = MN.gen + 1
    MN.armed = nil
    if MN.b then body_kill(MN.b, why) end
    MN.b = nil
    mn_show(why)
    get_up(why)
end
-- feet spot of a mannequin: floor under it (navmesh/trace), else the bottom of its bounds
local function mn_feet(m)
    local l = H.loc(m)
    if not l then return nil end
    local bot = l.Z
    pcall(function() local o, e = {}, {}; m:GetActorBounds(true, o, e, false); if o.Z and e.Z then bot = o.Z - e.Z end end)
    local f = floor_at({ X = l.X, Y = l.Y, Z = bot + 60 })
    return { X = l.X, Y = l.Y, Z = (f and math.abs(f - bot) < 60) and f or bot }
end
local function mann_run(fixed)
    if MN.b or MN.armed then return false, "Sikke already waits at a mannequin" end
    if #mann_list() == 0 then return false, "no mannequin in the world" end
    MN.gen = MN.gen + 1
    MN.armed = true
    local gen, t0 = MN.gen, os.clock()
    local wait_s = fixed and 120 or S.sk_mn_wait
    local function alive() return MN.gen == gen end
    local function over(why)
        if not alive() then return end
        MN.armed = nil
        mn_cleanup(why)
        log("mannequin: over (" .. tostring(why) .. ")")
    end
    local watch
    -- seen: "SHOCK IT", then knocked down with his face in yours until it's out, then gone (plain cut: an assault)
    local function attack(b, head)
        log("mannequin: the player saw him: SHOCK IT")
        M.say("shock_it", head, S.sk_mn_vol, false)
        local rec = find_vo("shock_it")
        M.body_play(b, "scream", false)
        hallu("mannequin: seen")
        local ta = os.clock()
        local function knock()
            if not alive() or b.dead then return end
            local we = words_end(rec)
            if not ((we and os.clock() >= we) or not rec or rec.done or os.clock() - ta > 2.5) then H.after(0.02, knock); return end
            local cc = cam_rot()
            if cc then layer(JUMP, cc, 1.6) end
            local kd, kwhy = false, "off"
            if S.sk_knock == 1 then kd, kwhy = knock_down() end
            log(kd and "mannequin: player knocked down, face follows" or ("mannequin: no knock-down (" .. tostring(kwhy) .. "), face straight away"))
            local tk = os.clock()
            local function hold()
                if not alive() or b.dead then return end
                if not kd or os.clock() - tk >= S.sk_knock_s then face_put(b) end
                if os.clock() - tk > (kd and S.sk_knock_s or 0) + 1.2 then over("SHOCK IT done"); return end
                H.after(0.02, hold)
            end
            hold()
        end
        knock()
    end
    -- swapped: stands still in the mannequin's place, turned to the player
    local function swapped(b, m, p)
        local head = { X = p.X, Y = p.Y, Z = p.Z + 150 }
        local ts = os.clock()
        local function tick()
            if not alive() or b.dead then return end
            if not H.valid(m) then over("mannequin gone"); return end
            local c = cam_rot()
            if not c then over("no camera"); return end
            local hd = math.sqrt((c.X - p.X) ^ 2 + (c.Y - p.Y) ^ 2)
            if seen(head, 35) or hd < 60 then attack(b, head); return end
            -- never noticed: swap back while unseen and wait for the next chance
            if (os.clock() - ts > S.sk_mn_stay or hd > 800) and aim_off(head) > 70 then
                body_kill(b, "not noticed, back to the mannequin"); MN.b = nil; mn_show("not noticed")
                if os.clock() - t0 < wait_s then H.after(1.0, watch) else over("time") end
                return
            end
            H.after(0.05, tick)
        end
        tick()
    end
    watch = function()
        if not alive() then return end
        if os.clock() - t0 > wait_s then over(string.format("no mannequin came within %.1f m behind the player in %.0f s", S.sk_mn_m, wait_s)); return end
        local c, yaw = cam_rot()
        if c then
            for _, m in ipairs(mann_list()) do
                local l = H.loc(m)
                local hd = l and math.sqrt((c.X - l.X) ^ 2 + (c.Y - l.Y) ^ 2) or 1e9
                if hd <= S.sk_mn_m * 100 and hd > 60 then
                    local p = mn_feet(m)
                    local head = p and { X = p.X, Y = p.Y, Z = p.Z + 150 }
                    local rendered = false
                    pcall(function() rendered = m:WasRecentlyRendered(0.2) end)
                    if p and math.abs(p.Z - H.feet_z()) < 120 and not rendered and aim_off(head) > 100 and not mn_held(m) then
                        local b, why = M.body_spawn(p, face(p, c), { "idle", "scream" }, "mannequin")
                        if not b then over("body: " .. tostring(why)); return end
                        pcall(function() m:SetActorHiddenInGame(true) end)
                        MN.m, MN.b = m, b
                        if b.first.idle then show(b, b.first.idle) end
                        log(string.format("mannequin: swapped for Sikke %.1f m behind the player (%.0f deg off view, not rendered)", hd / 100, aim_off(head)))
                        swapped(b, m, p)
                        return
                    end
                end
            end
        end
        H.after(0.2, watch)
    end
    watch()
    return true, string.format("Sikke waits to take a mannequin's place (up to %.0f min)", wait_s / 60)
end

-------------------------------------------------------------------------------- Sikke in a chair (1.9.87)
-- User 2026-12-10: Sikke sits in a chair the player isn't looking at (the player's room first, then the next room,
-- and so on), in one of 3 sitting poses (Mixamo Male Sitting Pose 1-3), until the player looks at him; then he is
-- gone in the shadow smoke with one random "no". Lit room (or flashlight on): the lights flicker and he goes in the
-- dark they leave.
-- Game (dumps): every seat is a sitBox_C (ChildActor of prop_sitChair/Couch/Bench..., prop_seat, prop_kt_chair).
-- mainPlayer.sit(actor, comp, place) -> recallSit puts the player at place transform * comp_sitting.location
-- (0,0,60) and turns him to the sitBox's rotation: sitBox location = the seat, its +X = the way a sitter faces. The
-- sit clips are baked with their pivot on the seat point under the hips (bake.py, seat_mm), so the body goes on the
-- sitBox with the sitBox's yaw. Rooms = the game's light groups (trigger_lightRoot_C, a lamp in clear sight).
local CH = { gen = 0, b = nil }
local CH_SKIP = { prop_sitSwingSeat_C = "swing", prop_FloatieRing_sit_C = "floatie", prop_FloatieRing_sit1_C = "floatie",
    prop_FloatieRing_sit2_C = "floatie", prop_sled_C = "sled", combineHarvester_C = "harvester" }
local CH_POSES = { "sit1", "sit2", "sit3" }
local function cname(o) local ok, n = pcall(function() return o:GetClass():GetFName():ToString() end); return ok and n or "?" end
local function ch_restore(why)
    if CH.groups then groups_set(CH.groups, true); CH.groups = nil end
    if CH.flash then flash_release(why); CH.flash = nil end
end
local function ch_cleanup(why)
    CH.gen = CH.gen + 1
    CH.armed = nil
    if CH.b then body_kill(CH.b, why) end
    CH.b = nil
    ch_restore(why)
end
-- every lamp with its light group (rooms)
local function room_lamps()
    local out = {}
    for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do
        if H.valid(lr) then
            pcall(function()
                for i = 1, lr.lights:GetArrayNum() do
                    local l = lr.lights[i]
                    if H.valid(l) then local w = l:K2_GetActorLocation(); out[#out + 1] = { lr = lr, p = { X = w.X, Y = w.Y, Z = w.Z } } end
                end
            end)
        end
    end
    return out
end
-- the room of point p: the light group of the nearest lamp (within 15 m) in clear sight of p
local function room_of(p, L)
    local near = {}
    for _, l in ipairs(L) do local d = H.dist(p, l.p); if d < 1500 then near[#near + 1] = { l = l, d = d } end end
    table.sort(near, function(x, y) return x.d < y.d end)
    for i = 1, math.min(5, #near) do
        local l = near[i].l
        if clear_to(p, { X = l.p.X, Y = l.p.Y, Z = l.p.Z - 25 }, 60) then return l.lr end
    end
end
local function seat_of(sb)
    local ok, l, r = pcall(function() return sb:K2_GetActorLocation(), sb:K2_GetActorRotation() end)
    if ok and l and r then return { X = l.X, Y = l.Y, Z = l.Z }, r.Yaw end
end
-- where the body goes: on the seat, plus the F7 offsets (forward/back, right/left along the seat, up/down)
local function ch_place(seat, yaw)
    local cy, sy = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
    return { X = seat.X + cy * S.sk_ch_fwd - sy * S.sk_ch_side, Y = seat.Y + sy * S.sk_ch_fwd + cy * S.sk_ch_side, Z = seat.Z + S.sk_ch_up }
end
local function ch_pts(at, yaw)   -- head, chest, knees (for "is he seen")
    local cy, sy = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
    return { { X = at.X, Y = at.Y, Z = at.Z + 80 }, { X = at.X, Y = at.Y, Z = at.Z + 50 }, { X = at.X + cy * 35, Y = at.Y + sy * 35, Z = at.Z + 15 } }
end
local function ch_visible(c, pts, deg)
    for _, q in ipairs(pts) do if aim_off(q) <= deg and clear_to(c, q, 45) then return true end end
    return false
end
-- every usable seat, sorted: the player's room first, then by walking distance (navmesh), i.e. the next room and so on
local function ch_candidates(c)
    local P = H.player()
    local mine = nil
    pcall(function() mine = P.sitPlace end)
    local L = room_lamps()
    local proom = room_of(c, L)
    local feet = { X = c.X, Y = c.Y, Z = H.feet_z() }
    local list, skipped = {}, { swing = 0, tipped = 0, near = 0, far = 0, taken = 0 }
    for _, sb in ipairs(FindAllOf("sitBox_C") or {}) do
        if H.valid(sb) then
            local par = nil
            pcall(function() par = sb:GetParentActor() end)
            local pc = par and H.valid(par) and cname(par) or "none"
            local seat, yaw = seat_of(sb)
            local up = 1
            pcall(function() up = sb:GetActorUpVector().Z end)
            if not seat then
            elseif CH_SKIP[pc] then skipped.swing = skipped.swing + 1
            elseif up < 0.8 then skipped.tipped = skipped.tipped + 1
            elseif mine and H.valid(mine) and mine:GetAddress() == sb:GetAddress() then skipped.taken = skipped.taken + 1
            else
                local hd = math.sqrt((seat.X - c.X) ^ 2 + (seat.Y - c.Y) ^ 2)
                if hd < S.sk_ch_min_m * 100 then skipped.near = skipped.near + 1
                elseif hd > S.sk_ch_max_m * 100 then skipped.far = skipped.far + 1
                else list[#list + 1] = { sb = sb, par = par, pc = pc, seat = seat, yaw = yaw, hd = hd } end
            end
        end
    end
    for _, e in ipairs(list) do
        local r = room_of({ X = e.seat.X, Y = e.seat.Y, Z = e.seat.Z + 80 }, L)
        e.room = r
        if proom and r then e.same = proom:GetAddress() == r:GetAddress()
        else e.same = e.hd < 1000 and clear_to(c, { X = e.seat.X, Y = e.seat.Y, Z = e.seat.Z + 80 }, 45) end
    end
    -- walking distance for the nearest 16 (the game's AI route: NavigationSystemV1.FindPathToLocationSynchronously)
    table.sort(list, function(x, y) return x.hd < y.hd end)
    if NAV == nil then nav_proj(feet) end
    for i, e in ipairs(list) do
        e.walk = e.hd * 1.4
        if i <= 16 and NAV then
            local cy, sy = math.cos(math.rad(e.yaw)), math.sin(math.rad(e.yaw))
            local pts = nav_path(feet, { X = e.seat.X + cy * 60, Y = e.seat.Y + sy * 60, Z = e.seat.Z - 40 })
            if pts then
                local w = 0
                for k = 2, #pts do w = w + H.dist(pts[k - 1], pts[k]) end
                e.walk, e.nav = w, true
            end
        end
    end
    table.sort(list, function(x, y)
        if x.same ~= y.same then return x.same end
        return x.walk < y.walk
    end)
    return list, skipped, proom ~= nil
end
local function ch_unseen(c, e)
    local at = ch_place(e.seat, e.yaw)
    return not ch_visible(c, ch_pts(at, e.yaw), S.sk_ch_fov)
end
-- seen: lit rooms near him / the player flicker (and the flashlight if it is on), he goes in the dark with a "no"
local function ch_vanish(b, at, why, gen)
    local head = { X = at.X, Y = at.Y, Z = at.Z + 80 }
    local c = cam_rot()
    local L = room_lamps()
    local gs, seen_g = {}, {}
    for _, l in ipairs(L) do
        local lr = l.lr
        local ok, on = pcall(function() return lr.isActive and lr.hasPower end)
        if ok and on and not seen_g[lr:GetAddress()] then
            local lp = { X = l.p.X, Y = l.p.Y, Z = l.p.Z - 25 }
            if (H.dist(head, lp) < 1200 and clear_to(head, lp, 60)) or (c and H.dist(c, lp) < 1200 and clear_to(c, lp, 60)) then
                seen_g[lr:GetAddress()] = true; gs[#gs + 1] = lr
            end
        end
    end
    local fl = flashlight_on()
    local function gone()
        if CH.gen ~= gen then return end
        M.say(NO[math.random(#NO)], head, S.sk_ch_vol, false)
        body_poof(b, "chair: " .. why, nil, true)
        CH.b = nil
    end
    if #gs == 0 and not fl then
        log("chair: seen (" .. why .. "), no light on near him or the player and no flashlight: gone in the smoke with a 'no'")
        gone()
        H.after(S.sk_ch_dark_s + 2, function() if CH.gen == gen then ch_cleanup("done") end end)
        return
    end
    log(string.format("chair: seen (%s): %d lit light group(s) near him/the player%s flicker %.1f s, he goes in the dark (%.1f s)",
        why, #gs, fl and " + the flashlight" or "", S.sk_ch_flick_s, S.sk_ch_dark_s))
    CH.groups = gs
    local P = H.player()
    if fl then FL.gen = FL.gen + 1; FL.held = true; CH.flash = true end
    local t_dark = os.clock() + S.sk_ch_flick_s
    local on = true
    local function flick()
        if CH.gen ~= gen then return end
        if os.clock() < t_dark then
            on = not on
            groups_set(gs, on)
            if fl then pcall(function() P.light_R:SetVisibility(on, false) end) end
            H.after(on and rnd(0.04, 0.12) or rnd(0.05, 0.18), flick)
            return
        end
        groups_set(gs, false)
        if fl then pcall(function() P.light_R:SetVisibility(false, false) end) end
        H.after(0.1, gone)
        local t_back = os.clock() + S.sk_ch_dark_s
        local function hold()   -- the flashlight toggle code only acts on a key press: keep it dark until the end
            if CH.gen ~= gen then return end
            if os.clock() >= t_back then ch_restore("dark time over"); log("chair: lights back, over"); ch_cleanup("done"); return end
            if fl then pcall(function() P.light_R:SetVisibility(false, false) end) end
            H.after(0.1, hold)
        end
        hold()
    end
    flick()
end
local function chair_run(fixed)
    if CH.b or CH.armed then return false, "Sikke already sits in a chair" end
    local c = cam_rot()
    if not c then return false, "no camera" end
    local list, sk, rooms_ok = ch_candidates(c)
    local why_none = string.format("no seat %.1f-%.0f m away (skipped: %d swing/floatie/sled, %d tipped over, %d too near, %d too far, %d the player's)",
        S.sk_ch_min_m, S.sk_ch_max_m, sk.swing, sk.tipped, sk.near, sk.far, sk.taken)
    if #list == 0 then log("chair: refused, " .. why_none); return false, why_none end
    CH.gen = CH.gen + 1
    CH.armed = true
    local gen, t0 = CH.gen, os.clock()
    local function alive() return CH.gen == gen end
    local nsame = 0
    for _, e in ipairs(list) do if e.same then nsame = nsame + 1 end end
    log(string.format("chair: %d seats (%d in the player's room; rooms from light groups: %s), nearest walk %.1f m", #list, nsame, rooms_ok and "yes" or "player's room unknown", list[1].walk / 100))
    local function sit(e)
        local pose = S.sk_ch_pose >= 1 and S.sk_ch_pose <= 3 and CH_POSES[math.floor(S.sk_ch_pose)] or CH_POSES[math.random(#CH_POSES)]
        local yaw = e.yaw + S.sk_ch_yaw
        local at = ch_place(e.seat, e.yaw)
        local b, bwhy = M.body_spawn(at, yaw, { pose }, "chair")
        if not b then return false, bwhy end
        b.poof_pts = { { 0, 85 }, { 0, 65 }, { -22, 60 }, { 22, 60 }, { -25, 40 }, { 25, 40 }, { 0, 40 }, { -12, 15 }, { 12, 15 }, { -12, -20 }, { 12, -20 } }
        if S.sk_ch_tilt ~= 0 or S.sk_ch_spin ~= 0 then pcall(function() b.a:K2_SetActorRotation({ Pitch = S.sk_ch_tilt, Yaw = yaw, Roll = S.sk_ch_spin }, false) end) end
        show(b, b.first[pose])
        CH.b, CH.e, CH.armed = b, e, nil
        local fz = floor_trace({ X = e.seat.X, Y = e.seat.Y, Z = e.seat.Z - 10 })
        log(string.format("chair: Sikke sits on %s (%s) at %.0f,%.0f,%.0f yaw %.0f, seat %s above the floor, %.1f m away (walk %.1f m%s), %s, pose %s, offsets fwd %d side %d up %d yaw %d tilt %d spin %d",
            e.pc, e.same and "player's room" or "other room", at.X, at.Y, at.Z, yaw, fz and string.format("%.0f cm", e.seat.Z - fz) or "?",
            e.hd / 100, e.walk / 100, e.nav and ", navmesh" or ", straight x1.4", string.format("%.0f deg off view", aim_off({ X = at.X, Y = at.Y, Z = at.Z + 80 })),
            pose, S.sk_ch_fwd, S.sk_ch_side, S.sk_ch_up, S.sk_ch_yaw, S.sk_ch_tilt, S.sk_ch_spin))
        return true
    end
    local look_t = nil
    local function watch()
        if not alive() then return end
        local b, e = CH.b, CH.e
        if not b or b.dead then return end
        local cc = cam_rot()
        if not cc then H.after(0.2, watch); return end
        if not H.valid(e.sb) then log("chair: the seat is gone"); body_poof(b, "chair: seat gone", nil, false); CH.b = nil; ch_cleanup("seat gone"); return end
        -- the chair was moved or knocked over: follow it / leave
        local seat, syaw = seat_of(e.sb)
        local up = 1
        pcall(function() up = e.sb:GetActorUpVector().Z end)
        if up < 0.8 then log("chair: the chair tipped over"); body_poof(b, "chair: tipped", nil, false); CH.b = nil; ch_cleanup("chair tipped"); return end
        if seat and (H.dist(seat, e.seat) > 5 or math.abs(((syaw - e.yaw + 540) % 360) - 180) > 3) then
            e.seat, e.yaw = seat, syaw
            local at = ch_place(seat, syaw)
            pcall(function() b.a:K2_SetActorLocationAndRotation(at, { Pitch = S.sk_ch_tilt, Yaw = syaw + S.sk_ch_yaw, Roll = S.sk_ch_spin }, false, {}, true) end)
        end
        local at = ch_place(e.seat, e.yaw)
        local hd = math.sqrt((cc.X - at.X) ^ 2 + (cc.Y - at.Y) ^ 2)
        local P, mine = H.player(), nil
        pcall(function() mine = P.sitPlace end)
        if mine and H.valid(mine) and mine:GetAddress() == e.sb:GetAddress() then ch_vanish(b, at, "the player sat in his chair", gen); return end
        if ch_visible(cc, ch_pts(at, e.yaw), S.sk_ch_look) or hd < 100 then
            look_t = look_t or os.clock()
            if os.clock() - look_t >= S.sk_ch_look_s or hd < 100 then
                ch_vanish(b, at, string.format("looked at from %.1f m, %.0f deg off view", hd / 100, aim_off({ X = at.X, Y = at.Y, Z = at.Z + 80 })), gen)
                return
            end
        else look_t = nil end
        if os.clock() - t0 > S.sk_ch_wait and aim_off({ X = at.X, Y = at.Y, Z = at.Z + 80 }) > S.sk_ch_fov then
            log(string.format("chair: never looked at in %.0f s, gone unseen", S.sk_ch_wait)); ch_cleanup("time"); return
        end
        H.after(0.05, watch)
    end
    -- wait (up to sk_ch_find_s) for a seat out of view: the first in the order that the player can't see now
    local function find()
        if not alive() then return end
        local cc = cam_rot()
        if cc then
            for _, e in ipairs(list) do
                if ch_unseen(cc, e) then
                    local ok, w = sit(e)
                    if ok then watch() else CH.armed = nil; log("chair: body failed: " .. tostring(w)) end
                    return
                end
            end
        end
        if os.clock() - t0 > S.sk_ch_find_s then CH.armed = nil; log(string.format("chair: every seat stayed in view for %.0f s, gave up", S.sk_ch_find_s)); return end
        H.after(0.5, find)
    end
    for _, e in ipairs(list) do
        if ch_unseen(c, e) then
            local ok, w = sit(e)
            if not ok then CH.armed = nil; return false, "body: " .. tostring(w) end
            watch()
            return true, "Sikke sits in a chair the player isn't looking at"
        end
    end
    log("chair: every seat is in view right now, waiting for the player to look away")
    H.after(0.5, find)
    return true, "Sikke waits for the player to look away from the chairs"
end

-------------------------------------------------------------------------------- behind you: random endings (1.9.93)
-- User 2026-12-10: "sikke behind you ... doesn't disappear ... he just keeps standing behind you until you go to him.
-- have some random outcomes like: despawning in a shadow poof with a sound, charging the player, running away,
-- running away and then appearing behind the player again ... think in stuff like this ... utilize animations and
-- sounds". One ending is picked when the spook starts (its clips are built into the body then), from the ones switched
-- on in F7 (sk_be_*). Used by sk_behind (after "Heeere", or when never noticed) and by closer / behind-then-closer
-- when he is not looked at for sk_cr_idle s, the player walks off, or sk_cr_max_s runs out. Every ending removes him
-- (poof or plain cut for the attack) and is capped in time; M.stop / PANIC kill the body and voices on every path.
local BH_ENDS = { "poof", "charge", "run", "run_back", "crawl", "follow", "talk" }
local BH_CLIPS = { poof = {}, charge = { "run", "scream" }, run = { "run" }, run_back = { "run" }, crawl = { "crawl" }, follow = {}, talk = {} }
local TALK = { "hello", "look_at_you", "help_me", "how" }
bh_pick = function(forced)
    if forced and BH_CLIPS[forced] then return forced end
    local list = {}
    for _, e in ipairs(BH_ENDS) do if (S["sk_be_" .. e] or 1) ~= 0 then list[#list + 1] = e end end
    if #list == 0 then return "poof" end
    return list[math.random(#list)]
end
bh_clips = function(base, ending)
    local out, have = {}, {}
    for _, c in ipairs(base) do out[#out + 1] = c; have[c] = true end
    for _, c in ipairs(BH_CLIPS[ending] or {}) do if not have[c] then out[#out + 1] = c; have[c] = true end end
    return out
end
-- a floor point ~m metres from p, away from the camera (+- spread), with a navmesh route (or a clear straight line)
local function away_route(p, c, m)
    local base = face(c, p)
    for _, da in ipairs({ 0, 30, -30, 60, -60, 90, -90 }) do
        local q = H.around({ X = p.X, Y = p.Y, Z = p.Z }, base + da, m * 100, 0)
        local f = floor_at({ X = q.X, Y = q.Y, Z = p.Z + 100 })
        if f and math.abs(f - p.Z) < 120 then
            q.Z = f
            local path = nav_path({ X = p.X, Y = p.Y, Z = p.Z + 40 }, { X = q.X, Y = q.Y, Z = q.Z + 40 })
            if path then return path end
            if clear({ X = p.X, Y = p.Y, Z = p.Z + 60 }, { X = q.X, Y = q.Y, Z = q.Z + 60 }) then return { { X = p.X, Y = p.Y, Z = p.Z }, q } end
        end
    end
end
-- move body b along pts at speed (cm/s), facing the way it goes; footsteps every step_s; done(at) at the end or at cap s
local function bh_move(b, alive, pts, speed, step_s, step_vol, cap, done)
    local k, tl, st = 2, os.clock(), os.clock()
    local cur = { X = pts[1].X, Y = pts[1].Y, Z = pts[1].Z }
    local last_step = st
    local function step()
        if not alive() or b.dead then return end
        local now = os.clock()
        local left = speed * math.min(0.1, now - tl); tl = now
        while left > 0 and k <= #pts do
            local tgt = pts[k]
            local d = H.dist(cur, tgt)
            if d <= left then cur = { X = tgt.X, Y = tgt.Y, Z = tgt.Z }; left = left - d; k = k + 1
            else local r = left / d; cur = { X = cur.X + (tgt.X - cur.X) * r, Y = cur.Y + (tgt.Y - cur.Y) * r, Z = cur.Z + (tgt.Z - cur.Z) * r }; left = 0 end
        end
        local fz = floor_at({ X = cur.X, Y = cur.Y, Z = cur.Z + 60 }) or cur.Z
        local at = { X = cur.X, Y = cur.Y, Z = fz }
        local tgt = pts[math.min(k, #pts)]
        pcall(function() b.a:K2_SetActorLocationAndRotation(at, { Pitch = 0, Yaw = face(at, tgt), Roll = 0 }, false, {}, true) end)
        if step_s and now - last_step >= step_s then last_step = now; H.play_at(STEP_IN, at, step_vol, true) end
        if k > #pts or now - st > cap then done(at); return end
        H.after(0.03, step)
    end
    step()
end
-- ending runner. b = body, p = his feet spot, tag = log name, was_seen = the player is looking at him now
bh_end = function(b, gen, p, ending, tag, was_seen, why)
    local function alive() return BH.gen == gen and not b.dead end
    if not alive() then return end
    local c, yaw = cam_rot()
    local head = bh_head(p)
    log(string.format("%s: ending '%s' (%s)", tag, ending, tostring(why)))
    if not c then body_poof(b, tag .. ": no camera", nil, true); return end
    local function gone(at, quiet)
        if not alive() then return end
        local h2 = at and bh_head(at) or head
        if seen(h2, 60) then body_poof(b, tag .. ": " .. ending .. " done", nil, true)
        elseif quiet then body_kill(b, tag .. ": " .. ending .. " done, out of sight")
        else body_poof(b, tag .. ": " .. ending .. " done") end
    end
    if ending == "poof" then
        -- shadow poof with the scare sound, seen or not (user: "with a sound")
        body_poof(b, tag .. ": poof", nil, true)
        if not was_seen then sting_at(head, 0.9) end
    elseif ending == "charge" then
        -- turns, sprints at the player, knocks them over, "SHOCK" in their face, gone (plain cut: an attack)
        say_any(pool({ "shock_it", "yeah", "come" }), head, 1.6, false)
        M.body_play(b, "run", true, nil, S.sk_run_x)
        local from, tc = { X = p.X, Y = p.Y, Z = p.Z }, os.clock()
        local T = math.max(0.35, H.dist(c, p) / 100 / S.sk_be_charge_ms)
        local function run()
            if not alive() then return end
            local cc, yy = cam_rot()
            if not cc then body_kill(b, tag .. ": charge, no camera"); return end
            local goal = H.around(cc, yy, S.sk_glue_cm, 0); goal.Z = cc.Z - 165 + S.sk_glue_up
            local f = math.min(1, (os.clock() - tc) / T)
            local at = { X = from.X + (goal.X - from.X) * f, Y = from.Y + (goal.Y - from.Y) * f, Z = from.Z + (goal.Z - from.Z) * f }
            pcall(function() b.a:K2_SetActorLocationAndRotation(at, { Pitch = 0, Yaw = face(at, cc), Roll = 0 }, false, {}, true) end)
            if math.floor((os.clock() - tc) / 0.25) ~= math.floor((os.clock() - tc - 0.02) / 0.25) then H.play_at(STEP_IN, at, 2.0, true) end
            if f < 1 then H.after(0.02, run); return end
            local kd = false
            if S.sk_knock == 1 then kd = knock_down() end
            M.body_play(b, "scream", false)
            M.say("shock", H.around(cc, yy, 30, -10), S.sk_shock_vol, false)
            layer(JUMP, cc, 1.6); hallu(tag .. ": charge")
            log(tag .. ": charged the player" .. (kd and ", knocked down" or ""))
            local tk = os.clock()
            local function hold()
                if not alive() then return end
                if not kd or os.clock() - tk >= S.sk_knock_s then face_put(b) end
                if os.clock() - tk > (kd and S.sk_knock_s or 0) + math.max(1.0, (M.len("shock") or 1.5) - 0.6) then
                    body_kill(b, tag .. ": charge done")
                    if kd then H.after(1.0, function() get_up(tag .. " charge") end) end
                    return
                end
                H.after(0.02, hold)
            end
            hold()
        end
        run()
    elseif ending == "run" or ending == "run_back" then
        local path = away_route(p, c, S.sk_be_run_m)
        if not path then log(tag .. ": no room to run away, poof instead"); body_poof(b, tag .. ": poof (no room to run)", nil, true); return end
        if math.random() < 0.5 then say_any(pool({ "no1", "no2", "no3", "no4", "no5", "no6", "no7", "no8" }), head, 1.2, false) end
        M.body_play(b, "run", true, nil, S.sk_run_x)
        bh_move(b, alive, path, S.sk_be_run_ms * 100, 0.28, 1.6, 5, function(at)
            if ending == "run" then gone(at, true); return end
            -- gone round the corner... then back behind the player a while later
            body_kill(b, tag .. ": ran off, comes back")
            local back = rnd(S.sk_be_back_min, math.max(S.sk_be_back_min, S.sk_be_back_max))
            log(string.format("%s: ran off %.1f m, back behind the player in %.0f s", tag, H.dist(p, at) / 100, back))
            H.after(back, function()
                if BH.gen ~= gen then return end
                local q = behind_spot(S.sk_bh_m * 100)
                if not q then log(tag .. ": no free floor behind the player to come back"); BH.b = nil; return end
                local b2 = M.body_spawn(q, face(q, cam_rot()), { "idle" }, tag .. " back")
                if not b2 then BH.b = nil; return end
                BH.b = b2
                M.body_play(b2, "idle", true)
                H.play_at(STEP_IN, q, 0.8, true)
                local t2, said = os.clock(), false
                local function w2()
                    if BH.gen ~= gen or b2.dead then return end
                    if not said then bh_put(b2, q) end
                    if not said and seen(bh_head(q), 30) then
                        said = true
                        hallu(tag .. ": back behind you")
                        say_any(pool({ "heeere", "hello", "look_at_you" }), bh_head(q), 1.3, false)
                        log(tag .. ": back behind the player, seen")
                        H.after(1.2, function() if BH.gen == gen then body_poof(b2, tag .. ": back, seen, gone", nil, true) end end)
                        return
                    end
                    local cc = cam_rot()
                    if cc and H.dist(cc, bh_head(q)) < 100 then body_poof(b2, tag .. ": back, player within 1 m", nil, true); return end
                    if os.clock() - t2 > S.sk_be_wait then
                        M.say("heeere", bh_head(q), 1.0, false)
                        H.after(1.5, function() if BH.gen == gen then body_poof(b2, tag .. ": back, never noticed", nil, true) end end)
                        return
                    end
                    H.after(0.1, w2)
                end
                w2()
            end)
        end)
    elseif ending == "crawl" then
        -- drops down and crawls off on all fours, then gone in the smoke
        local path = away_route(p, c, 5)
        if not path then body_poof(b, tag .. ": poof (no room to crawl)", nil, true); return end
        M.body_play(b, "crawl", true, nil, 1.3)
        H.play_at(STEP_IN, p, 1.2, true)
        bh_move(b, alive, path, S.sk_hs_crawl * 130, 0.6, 0.7, S.sk_be_crawl_s, function(at) gone(at, false) end)
    elseif ending == "follow" then
        -- he follows: every time the player looks away he is right behind again (footstep), for sk_be_follow_s;
        -- caught looking: "look at you" and gone
        local t0, cur, moved = os.clock(), p, 0
        local function f()
            if not alive() then return end
            local cc = cam_rot()
            if not cc then body_poof(b, tag .. ": follow, no camera", nil, true); return end
            local hh = bh_head(cur)
            if seen(hh, 30) and moved > 0 then
                say_any(pool({ "look_at_you", "heeere", "hello" }), hh, 1.2, false)
                hallu(tag .. ": follow, caught")
                log(string.format("%s: follow, caught after %d moves", tag, moved))
                H.after(1.0, function() if alive() then body_poof(b, tag .. ": follow, seen", nil, true) end end)
                return
            end
            if aim_off(hh) > 100 or H.dist(cc, hh) > S.sk_bh_m * 100 + 150 then
                local q = behind_spot(S.sk_bh_m * 100)
                if q and H.dist(q, cur) > 80 then cur = q; bh_put(b, q); moved = moved + 1; H.play_at(STEP_IN, q, 1.0, true) end
            end
            if os.clock() - t0 > S.sk_be_follow_s then gone(cur, false); return end
            H.after(0.25, f)
        end
        H.after(0.8, f)
    else   -- talk
        local line = pool(TALK)[math.random(#pool(TALK))]
        M.say(line, head, 1.1, false)
        local rec = find_vo(line)
        local ta = os.clock()
        local function t()
            if not alive() then return end
            local we = words_end(rec)
            if (we and os.clock() >= we + 0.3) or not rec or rec.done or os.clock() - ta > 6 then body_poof(b, tag .. ": talk (" .. line .. ")", nil, true); return end
            H.after(0.05, t)
        end
        t()
    end
end

local function bh_stop(why)
    BH.gen = BH.gen + 1
    if BH.b and not BH.b.dead then body_kill(BH.b, why or "stop") end
    BH.b = nil
    get_up(why or "stop")
end
M.EFFECTS = {
    sk_chair  = { cost = 4,  cd = 900,  stop = function(why) ch_cleanup(why or "stop") end, run = function(_, fixed) return chair_run(fixed) end },   -- 1.9.87
    sk_mann   = { cost = 4,  cd = 900,  stop = function(why) mn_cleanup(why or "stop") end, run = function(_, fixed) return mann_run(fixed) end },
    sk_shock  = { cost = 12, cd = 2400, stop = function(why) big_cleanup(why or "stop") end, run = function(_, fixed) return shock_run(fixed) end },
    sk_peek   = { cost = 4,  cd = 900,  stop = function() PK.gen = PK.gen + 1 end, run = function(a, fixed) return peek_run(fixed, a and a.hold) end },
    sk_dont   = { cost = 2,  cd = 600,  stop = function() DD.gen = DD.gen + 1 end, run = function(_, fixed) return dont_run(fixed) end },
    sk_behind = { cost = 3,  cd = 600,  stop = bh_stop, run = function(a, fixed) return behind_run(fixed, a and a.ending) end },
    sk_screen = { cost = 4,  cd = 900,  stop = bh_stop, run = function(_, fixed) return screen_run(fixed) end },
    sk_closer = { cost = 7,  cd = 1500, stop = bh_stop, run = function(_, fixed) return creep_run(fixed, S.sk_cr_start, nil, "closer") end },
    sk_creep  = { cost = 8,  cd = 1800, stop = bh_stop, run = function(_, fixed) return creep_run(fixed, S.sk_bh_m, "heeere", "creep") end },
    sk_hide   = { cost = 11, cd = 2400, stop = function(why) hs_cleanup(why or "stop") end, run = function(_, fixed) return hide_run(fixed) end },
    sk_field  = { cost = 12, cd = 2400, stop = function(why) ft_cleanup(why or "stop") end, run = function(_, fixed) return field_run(fixed) end },
    sk_copy   = { cost = 10, cd = 1800, stop = function() CC.gen = CC.gen + 1 end, run = function(_, fixed) return copy_run(fixed) end },
    sk_window = { cost = 5,  cd = 1200, stop = function() WN.gen = WN.gen + 1 end, run = function(_, fixed) return window_run(fixed) end },
}

function M.stop(why)
    get_up(why or "stop")
    BG.gen = BG.gen + 1; PK.gen = PK.gen + 1; DD.gen = DD.gen + 1; WN.gen = WN.gen + 1; BH.gen = BH.gen + 1; CC.gen = CC.gen + 1
    if HS.b or HS.groups then hs_cleanup(why or "stop") end
    if FT.b then ft_cleanup(why or "stop") end
    if MN.b or MN.m or MN.armed then mn_cleanup(why or "stop") end
    if CH.b or CH.armed or CH.groups or CH.flash then ch_cleanup(why or "stop") end   -- 1.9.87
    lights_kill_all()
    flash_release(why or "stop")
    for i = #BODIES, 1, -1 do body_kill(BODIES[i], why or "stop") end
    local n = #VO
    for i = #VO, 1, -1 do finish(VO[i], why or "stop") end
    if n > 0 then log(n .. " voice(s) stopped: " .. tostring(why)) end
end
function M.busy() return #VO > 0 or #BODIES > 0 end

-- 4/s from main's tick: notice start/end, cap the length.
local last = 0
function M.tick()
    -- after the spook (caught or aborted) it is over: no more lines (user 2026-12-07); only hand the power back
    if BG.tok and H.power_mine(BG.tok) and not H.big_running() then
        local g = H.gamemode()
        if g and g.usesp_light then H.power_restore("player switched the lights back on after Sikke's SHOCK"); BG.tok = nil end
    end
    if #VO == 0 then return end
    local now = os.clock()
    if now - last < 0.05 then return end
    last = now
    for i = #VO, 1, -1 do
        local v = VO[i]
        local playing = false
        pcall(function() playing = v.mp:IsPlaying() end)
        if playing and not v.started then
            v.started, v.t_play = true, now
            v.dur = DUR[v.file] or 0
            log(string.format("'%s' started playing after %.2f s (%.1f s long)", v.tag, now - v.t0, v.dur or -1))
        end
        -- the media player stops before the sound is out (its audio is buffered): wait until the clip's own length
        -- has passed (+0.5 s), or 1.5 s after it stopped when the length is unknown. sikke 4 cut the ends off.
        if v.started and not playing and not v.t_stop then v.t_stop = now end
        if v.started and not playing and ((v.dur and v.dur > 0 and now >= v.t_play + v.dur + 0.5) or now - v.t_stop >= 1.5)
            and (not v.dur or v.dur <= 0 or now >= v.t_play + v.dur + 0.5) then finish(v, "line done")
        elseif not v.started and now - v.t0 > 3 then finish(v, "never started playing within 3 s")
        elseif now - v.t0 > S.sk_max_s then finish(v, "longest line time reached") end
    end
end

function M.test(id)
    if id == "sk_voice_right" then
        local cam, yaw = H.camera()
        if not cam then return "no camera" end
        local at = H.around(cam, yaw + 90, 600, 0)
        local ok, msg = M.say("what", at, 1, false)
        log("test 6 m right: " .. tostring(msg))
        return ok and "Sikke 'What?' 6 m to your right" or ("failed: " .. tostring(msg))
    end
    if id == "sk_body" then
        local cam, yaw = H.camera()
        if not cam then return "no camera" end
        local at = H.around(cam, yaw, 300, 0); at.Z = H.feet_z()
        local b, why = M.body_spawn(at, yaw + 180, { "idle", "scream" }, "test")
        if not b then log("body test failed: " .. tostring(why)); return "failed: " .. tostring(why) end
        M.body_play(b, "idle", true)
        H.after(6, function()
            if b.dead then return end
            M.say("what", { X = at.X, Y = at.Y, Z = at.Z + 160 }, 1, false)
            M.body_play(b, "scream", false, function() H.after(1, function() body_kill(b, "test done") end) end)
        end)
        H.after(20, function() body_kill(b, "test time limit") end)
        return "Sikke stands 3 m in front of you"
    end
    return "unknown sikke test"
end

function M.status(f) f:write("sikke_voices=" .. #VO .. "\nsikke_bodies=" .. #BODIES .. "\n") end

-- H: S, log, valid, asset, camera, around, gps, player, after, feet_z, dist, loc, trace, indoors, gamemode, play_at,
-- big_start, big_end, big_running, power_cut, power_mine, power_restore (main.lua)
function M.init(helpers, effects)
    H = helpers
    S = H.S
    for _, k in ipairs({ "log", "valid", "asset", "camera", "around", "gps", "player", "after", "feet_z", "dist", "loc", "trace",
        "indoors", "gamemode", "play_at", "big_start", "big_end", "big_running", "power_cut", "power_mine", "power_restore" }) do
        assert(type(H[k]) == "function", "sikke.lua: helper '" .. k .. "' missing")
    end
    for _, d in ipairs(M.DEFS) do if S[d.key] == nil then S[d.key] = d.def end end
    if effects then for id, e in pairs(M.EFFECTS) do effects[id] = e end end
    log(M.BUILD .. " ready, sound folder " .. DIR .. ", 'what' -> " .. tostring(M.file("what")))
end

return M
