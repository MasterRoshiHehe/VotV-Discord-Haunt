-- Haunt 1.9.40 sound audit tests (fake engine, harness.lua). Run against old code to reproduce, new code to verify.
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra)
    if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local SCRAPE = "/Game/audio/effects/physics/scrape/concrete_scrape.concrete_scrape"
-- the game's real flags (dumps/_pak: concrete_scrape.uasset carries bLooping; zombie_idle_Cue has SoundNodeLooping)
local function mark_loop(path, cue) local o = StaticFindObject(path); if cue then o.Duration = 10000 else o.bLooping = true end end
mark_loop(SCRAPE)
mark_loop("/Game/audio/newsounds/effects/zombie_idle_Cue.zombie_idle_Cue", true)
mark_loop("/Game/audio/ambience/ambience_threat.ambience_threat")
-- a loop is "audible" = a comp still playing and not destroyed, or a fire-and-forget PlaySound of a looping asset
local function audible(sub)
    local n = 0
    for _, c in ipairs(W.comps) do if c.playing and not c._dead and (not sub or tostring(c.cue):find(sub, 1, true)) then n = n + 1 end end
    for _, s in ipairs(W.sounds) do local o = StaticFindObject(s.cue); if (o.bLooping or (o.Duration or 0) >= 9999) and (not sub or s.cue:find(sub, 1, true)) then n = n + 1 end end
    for _, s in ipairs(W.sounds2d) do local o = StaticFindObject(s.cue); if (o.bLooping or (o.Duration or 0) >= 9999) and (not sub or s.cue:find(sub, 1, true)) then n = n + 1 end end
    return n
end
-- world: floor at Z 0, every line clear except straight down (floor)
local ksl = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
ksl.LineTraceSingle = function(self, p, a, b, ch, cx, ign, dbg, hit)
    if b.Z < a.Z - 100 and math.abs(a.X - b.X) < 1 and math.abs(a.Y - b.Y) < 1 then hit.Location = V(b.X, b.Y, 0); return true end
    if W.wall then hit.Location = b; return true end
    return false
end
W.player.CapsuleComponent = obj({ GetScaledCapsuleHalfHeight = function() return 90 end })
local mann = nil
W.gm.mannDest = 0
W.gm.spawnPropThroughGamemode = function(self, name, tr, n, out)
    local m = obj({ at = tr.Translation, StaticMesh = obj({ SetSimulatePhysics = function() end }) })
    m.K2_GetActorLocation = function(s) if W.loc_error then error("loc broke") end return s.at end
    m.K2_SetActorLocationAndRotation = function(s, to) s.at = to end
    m.K2_DestroyActor = function(s) s._dead = true; W.gm.mannDest = W.gm.mannDest + 0.1 end
    out[1] = m; mann = m
end
local function reset() W.cam = V(0, 0, 170); W.yaw = 0; W.wall = false; W.loc_error = false; mann = nil end
local function settle() W.step(400) end   -- past snd_max_s (300) + slack
W.settings({ enabled = 1 }); W.step(2.5)
local SND = __SND

---------------------------------------------------------------- M: mannequin (scare 34), every exit path
local function mann_start(tag)
    reset()
    W.inbox("test mannequin"); W.step(3.6)
    check(tag .. " spawned", mann ~= nil and not mann._dead)
    -- player looks away (mannequin behind) -> jumps closer with a scrape every ~0.8 s
    W.step(2.0)
    check(tag .. " jumped with a scrape", #W.comps + #W.sounds > 0)
end
local function no_scrape(tag) check(tag .. ": no scrape still audible", audible("concrete_scrape") == 0, audible("concrete_scrape")) end

-- M1 scrapes are cut after snd_loop_s even while the scare keeps running
mann_start("M1")
W.step(1.6)
local playing_now = 0
for _, c in ipairs(W.comps) do if c.playing and not c._dead and tostring(c.cue):find("concrete_scrape") then playing_now = playing_now + 1 end end
check("M1 at most two scrapes overlap", audible("concrete_scrape") <= 2, audible("concrete_scrape"))
-- M1 normal end: player turns and sees it right behind
W.step(10)    -- reaches the final spot
W.yaw = 180; W.step(2.5)
check("M1 ended: seen behind", W.hlog():find("mannequin over %(seen behind%)"))
no_scrape("M1 seen")
check("M1 mannequin removed, mannDest kept", mann._dead and W.gm.mannDest == 0, W.gm.mannDest)

-- M2 PANIC mid-scare
mann_start("M2"); local lp = logpos()
W.inbox("panic"); W.step(0.6)
no_scrape("M2 panic")
check("M2 big over (panic)", since(lp):find("mannequin over %(panic%)"), since(lp))
W.settings({ enabled = 1, random = 0 }); W.step(2.5)

-- M3 mod turned off mid-scare
mann_start("M3"); lp = logpos()
W.settings({ enabled = 0 }); W.step(2.5)
no_scrape("M3 mod off")
check("M3 big over (mod off)", since(lp):find("mannequin over %(Haunt mod turned off%)"), since(lp))
W.settings({ enabled = 1 }); W.step(2.5)

-- M4 time limit (90 s, never seen)
mann_start("M4"); lp = logpos(); P("M4 big=" .. tostring(__FXF.big_t0))
W.wall = true   -- can't move (line blocked) except the final step; never looks
W.step(125)
no_scrape("M4 time")
if not since(lp):find("mannequin over") then P(W.hlog():sub(-2500)) end
check("M4 over by time", since(lp):find("mannequin over %(time%)") or since(lp):find("mannequin over"), since(lp))

-- M5 tick dies (engine error inside the tick): before 1.9.40 the big scare stayed "running" forever
mann_start("M5"); lp = logpos()
W.loc_error = true; W.step(1)
check("M5 tick error logged", since(lp):find("timer ERROR"), since(lp))
W.step(2); no_scrape("M5 tick error (2 s later)")
settle()
check("M5 watchdog ended the big scare", since(lp):find("mannequin over %(watchdog"), since(lp))
W.loc_error = false

-- M6 level change mid-scare: lists forgotten, the new level untouched
mann_start("M6"); lp = logpos()
local gm_old = W.gm
gm_old._dead = true; W.gm = obj({ dreaming = false }); W.step(1.1)
check("M6 level change seen", since(lp):find("level changed"), since(lp))
check("M6 SND list empty after forget", #SND.list == 0, #SND.list)
-- the engine destroys the old level's sound components with the level: nothing of Haunt's may keep or restart them
for _, c in ipairs(W.comps) do c._dead = true end
gm_old._dead = nil; W.gm = gm_old; W.step(5)
no_scrape("M6 level change")

---------------------------------------------------------------- G: generic loop guard (play_at / play_2d)
reset(); lp = logpos()
local n0 = #W.comps
-- a sound test fires play_at with a cue; make whisper loop to prove the guard catches any caller
mark_loop("/Game/audio/effects/insanityAudioEvents/insanityVoice_whispersGeneric_Cue.insanityVoice_whispersGeneric_Cue", true)
__FXF.sound("whisper", "behind")
check("G1 looping cue via play_at became a tracked comp", #W.comps > n0 and audible("whispersGeneric") == 1, audible("whispersGeneric"))
check("G1 logged once as looping", select(2, since(lp):gsub("loops: played as a one%-shot", "")) == 1, since(lp))
W.step(2); check("G1 cut after snd_loop_s", audible("whispersGeneric") == 0, audible("whispersGeneric"))
-- non-looping one-shots stay fire-and-forget
local s0 = #W.sounds
__FXF.sound("laugh", "right")
check("G2 one-shot still PlaySoundAtLocation", #W.sounds == s0 + 1, #W.sounds - s0)

---------------------------------------------------------------- W: watchdog for an orphaned tracked sound
if HAUNT_TRACK then
reset(); lp = logpos(); W.comps = {}
local c = W.comps; local cnt = #c
HAUNT_TRACK(StaticFindObject("/Script/Engine.Default__GameplayStatics"):SpawnSoundAtLocation(nil, StaticFindObject(SCRAPE), V(0,0,0)), "orphan")
check("W1 tracked", #SND.list >= 1)
W.step(100); check("W1 still playing before deadline", audible("concrete_scrape") == 1)
settle(); check("W1 watchdog stopped it", audible("concrete_scrape") == 0 and since(lp):find("watchdog stopped a orphan sound"), since(lp))
end

---------------------------------------------------------------- A: every test button, then PANIC / sweep: nothing left playing
-- every audio asset counts as looping here, so any untracked or never-stopped sound shows up
local real_sfo = StaticFindObject
StaticFindObject = function(path) local o = real_sfo(path); if o and path:find("/audio/") then o.Duration = 10000 end return o end
for p, o in pairs(__ASSET) do if p:find("/audio/") then o.Duration = 10000 end end
if SND.loops then SND.loops = {} end
W.settings({ enabled = 1, volume = 1 }); W.step(2.5)
local ids = {}
for _, t in ipairs(__TESTS) do ids[#ids + 1] = t.id end
local left = {}
for _, id in ipairs(ids) do
    reset(); W.comps = {}; W.sounds = {}; W.sounds2d = {}
    W.inbox("test " .. id); W.step(3.6)
    W.step(30)
    W.inbox("panic"); W.step(1); W.settings({ enabled = 1, random = 0 }); W.step(2.5)
    W.step(1)
    if audible() > 0 then left[#left + 1] = id .. "(" .. audible() .. ")" end
end
check("A1 nothing audible after any test + PANIC (" .. #ids .. " buttons)", #left == 0, table.concat(left, " "))
left = {}
for _, id in ipairs(ids) do
    reset(); W.comps = {}; W.sounds = {}; W.sounds2d = {}
    W.inbox("test " .. id); W.step(3.6)
    settle()
    if audible() > 0 then settle() end   -- long scares (59) start sounds late; every one still has a 300 s deadline
    if audible() > 0 then
        local w = {}
        for _, c in ipairs(W.comps) do if c.playing and not c._dead then w[#w + 1] = tostring(c.cue):match("[^/]+$") end end
        for _, s in ipairs(W.sounds) do w[#w + 1] = "PS:" .. s.cue:match("[^/]+$") end
        for _, s in ipairs(W.sounds2d) do w[#w + 1] = "P2:" .. s.cue:match("[^/]+$") end
        left[#left + 1] = id .. "(" .. table.concat(w, ",") .. ")"
    end
end
check("A2 nothing audible " .. 400 .. " s after any test, no PANIC (" .. #ids .. " buttons)", #left == 0, table.concat(left, " "))
StaticFindObject = real_sfo

P(string.format("RESULT: %d passed, %d failed", passes, fails))
