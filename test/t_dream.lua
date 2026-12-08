-- Haunt 1.9.62 dream guard tests (fake engine, harness.lua): nothing of Haunt reaches a dream; friends' scares wait.
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra) if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end end
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local B, PO = __BON, __POOLS
local SCRAPE = "/Game/audio/effects/physics/scrape/concrete_scrape.concrete_scrape"
StaticFindObject(SCRAPE).bLooping = true
local ksl = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
ksl.LineTraceSingle = function(self, p, a, b, ch, cx, ign, dbg, hit)
    if b.Z < a.Z - 100 and math.abs(a.X - b.X) < 1 and math.abs(a.Y - b.Y) < 1 then hit.Location = V(b.X, b.Y, 0); return true end
    return false
end
W.player.CapsuleComponent = obj({ GetScaledCapsuleHalfHeight = function() return 90 end })
local mann
W.gm.mannDest = 0
W.gm.spawnPropThroughGamemode = function(self, name, tr, n, out)
    local m = obj({ at = tr.Translation, StaticMesh = obj({ SetSimulatePhysics = function() end }) })
    m.K2_GetActorLocation = function(s) return s.at end
    m.K2_SetActorLocationAndRotation = function(s, to) s.at = to end
    m.K2_DestroyActor = function(s) s._dead = true end
    out[1] = m; mann = m
end
local dreams = 0
W.gm.createDream = function(self, c) dreams = dreams + 1; W.gm.dreaming = true end
local function bal(k) if not PO[k] then return 10 end return __FXF.wal_now(PO[k]).b end
local function nsounds() return #W.sounds + #W.sounds2d + #W.comps end
local function audible() local n = 0; for _, c in ipairs(W.comps) do if c.playing and not c._dead then n = n + 1 end end return n end
local function dream(on) W.gm.dreaming = on; W.step(1) end
W.settings({ enabled = 1, allow_discord = 1, daily_free = 0, mission_on = 0, heat_on = 0, per_minute = 20, random = 0 }); W.step(2.5)
B.next_at = os.time() + 99999; B.mission = nil
__EFFECTS.sound.cost = 2

-- D1 a friend's scare during a dream waits (no points), shows in status, plays after the dream + quiet, then paid
dream(true)
local lp = logpos()
W.inbox("fx sound from=discord:Bob#1 id=5"); W.step(1.5)
check("D1 queued", since(lp):find("queued sound from discord:Bob#1: player is dreaming"), since(lp))
check("D1 no points yet", bal("u1") == 10, bal("u1"))
check("D1 status state", W.status():find("state=player is dreaming"), nil)
check("D1 status held", W.status():find("\nheld_1=sound "), nil)
check("D1 result waiting (2)", W.status():find("result=5 2 "), nil)
local s0 = nsounds()
W.step(20)
check("D1 nothing played in the dream", nsounds() == s0, nsounds() - s0)
dream(false)
check("D1 log dream over", W.hlog():find("dream over after"), nil)
W.step(3)
check("D1 still quiet 3 s after", nsounds() == s0 and #__FXF and true, nsounds() - s0)
check("D1 state waking", W.status():find("state=player is waking from a dream"), nil)
W.step(6)
check("D1 played after the quiet", nsounds() > s0, nil)
check("D1 paid when played", bal("u1") == 8, bal("u1"))
check("D1 later result", W.status():find("later=5 1 sound"), nil)

-- D2 "Scares wait" off: a dream still holds it
W.step(130)
W.settings({ queue_on = 0 }); W.step(2.5)
dream(true)
lp = logpos(); W.inbox("fx sound from=discord:Bob#1"); W.step(1.5)
check("D2 queued with queue_on=0", since(lp):find("queued sound"), since(lp))
-- D3 asleep (not dreaming) with queue_on=0: old rule, refused
dream(false); W.step(10); W.step(130)
W.gm.isSleep = true; W.step(1)
lp = logpos(); W.inbox("fx sound from=discord:Bob#1"); W.step(1.5)
check("D3 asleep + queue off refused", since(lp):find("skipped sound from discord:Bob#1: player is asleep"), since(lp))
W.gm.isSleep = false; W.settings({ queue_on = 1 }); W.step(3)

-- D4 a running scare (mannequin) when a dream starts: removed, its sound stops, nothing more until the dream ends
W.step(400)
W.inbox("test mannequin"); W.step(3.6); W.step(2)
check("D4 mannequin running", mann and not mann._dead, nil)
lp = logpos()
dream(true)
check("D4 dream start logged", since(lp):find("dream started %(dream %d+ this session%): dream guard on, a running scare was stopped"), since(lp))
check("D4 mannequin gone", mann._dead == true, nil)
check("D4 no sound playing", audible() == 0, audible())
local s1 = nsounds()
W.step(60)
check("D4 silent in the dream", nsounds() == s1, nsounds() - s1)
dream(false); W.step(30)

-- D5 knock's later knocks are parked during the dream, not played in it
W.step(400)
W.inbox("test knock"); W.step(3.2)
dream(true)
local s2 = nsounds()
W.step(40)
check("D5 no knocks in the dream", nsounds() == s2, nsounds() - s2)
dream(false); W.step(30)

-- D6 tests and random mode wait in a dream
W.step(400)
dream(true)
lp = logpos(); W.inbox("test whisper_behind"); W.step(3.5)
check("D6 test refused in dream", since(lp):find("skipped sound from test: player is dreaming"), since(lp))
W.settings({ random = 1, random_min = 1, random_max = 1 }); W.step(2.5)
lp = logpos(); W.step(150)
check("D6 random waits in dream", not since(lp):find("random mode: "), since(lp))
W.settings({ random = 0 }); W.step(2.5)
dream(false); W.step(30)

-- D7 guard off: a running mannequin keeps running into the dream (old behaviour), and is logged
W.step(400)
W.settings({ dream_guard = 0 }); W.step(2.5)
W.inbox("test mannequin"); W.step(3.6); W.step(2)
lp = logpos(); dream(true)
check("D7 guard off logged", since(lp):find("dream guard is off"), since(lp))
check("D7 mannequin not touched", mann and not mann._dead, nil)
dream(false); W.inbox("panic"); W.step(2)
W.settings({ dream_guard = 1, enabled = 1 }); W.step(2.5)

-- D8 the dream test row calls the game's createDream 3 s later
W.inbox("test dream_now"); W.step(3.6)
check("D8 createDream called", dreams == 1 and W.gm.dreaming, dreams)
dream(false)

-- D9 heat survives a dream
W.settings({ heat_on = 1 }); W.step(2.5)
__FXF.heat.add(40, "t"); local hv = __FXF.heat.value()
dream(true); dream(false)
check("D9 heat kept", __FXF.heat.value() >= hv - 2, __FXF.heat.value() .. " vs " .. hv)

check("no errors", #W.errors == 0, W.errors[1])
P(string.format("RESULT: %d passed, %d failed", passes, fails))
