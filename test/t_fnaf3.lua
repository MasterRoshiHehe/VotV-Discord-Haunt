-- batch 3: 67 echo, 68 runner, 69 echo_once, 70 runner_past
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra)
    if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local F = HAUNT_FNAF
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local function hd(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2) end
local function d3(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2) end
local function snds(t0, sub) local l = {} for _, s in ipairs(W.sounds) do if s.t > t0 and (not sub or s.cue:find(sub)) then l[#l + 1] = s end end return l end
local function bud() return tonumber(W.status():match("budget=(%d+)")) end
-- horizontal traces: a wall halfway; vertical: floor at 0
local function wall_world(on)
    W.trace_fn = function(a, b)
        if a.X == b.X and a.Y == b.Y and b.Z < a.Z then return true, { X = a.X, Y = a.Y, Z = 0 } end
        if on then return true, { X = (a.X + b.X) / 2, Y = (a.Y + b.Y) / 2, Z = (a.Z + b.Z) / 2 } end
        return false
    end
end
local function actor(x, y, t) t = t or {}; t.at = V(x, y, 0); t.K2_GetActorLocation = function(s) return s.at end; return obj(t) end
-- level lists are cached by main (same table): fill once, change fields in place
local DOORS, ROOTS = {}, {}
W.classes.door_C, W.classes.trigger_lightRoot_C = DOORS, ROOTS
DOORS[1] = actor(9000, 9000, { isOpened = false })   -- far away, never near
local D1 = actor(300, 0, { isOpened = false }); DOORS[2] = D1
local L1 = actor(200, 200, { isActive = true }); ROOTS[1] = L1
ROOTS[2] = actor(9000, -9000, { isActive = true })
-- a ring of 24 doors 5 m out (runner tests), open = out of play
local RING = {}
for i = 0, 23 do local a = math.rad(i * 15); local d = actor(500 * math.cos(a), 500 * math.sin(a), { isOpened = true }); RING[#RING + 1] = d; DOORS[#DOORS + 1] = d end
local function ring(open) for _, d in ipairs(RING) do d.isOpened = open end end
local function reset()
    W.cam = V(0, 0, 170); W.yaw = 0; W.paused = false; W.player.grabbing_actor = nil
    W.gm.isSleep = false; W.gm.dreaming = false
    D1.isOpened = false; L1.isActive = true; ring(true); wall_world(true)
end
local function idle(name) check(name .. ": not busy", not F.busy()) end
local function start(id) W.inbox("test " .. id); W.step(3.6) end

W.settings({ enabled = 1, budget_max = 40, big_gap = 0 }); W.step(2.5)

---------------------------------------------------------------- 67 echo
reset(); local lp, t0 = logpos(), W.sim
start("fn_echo")
check("E1 listening", since(lp):find("echo of you: listening 60 s for 3 sound%(s%) %(25 door%(s%), 1 light switch%(es%)"), since(lp))
check("E1 busy", F.busy())
D1.isOpened = true; W.step(0.5)
check("E1 heard door", since(lp):find("echo: heard 'door opened', plays it back in 5 s"), since(lp))
L1.isActive = false; W.step(0.5)
check("E1 heard switch", since(lp):find("echo: heard 'light off'"), since(lp))
W.player.grabbing_actor = obj({}); W.step(0.5); W.player.grabbing_actor = nil; W.step(0.5)
check("E1 heard drop", since(lp):find("echo: heard 'item dropped'"), since(lp))
D1.isOpened = false; W.step(0.5)
check("E1 4th not heard", not since(lp):find("heard 'door closed'"), since(lp))
W.step(6)
local s1 = snds(t0, "doorSlide1"); local s2 = snds(t0, "lightswitch"); local s3 = snds(t0, "physics/impact/impact_")
check("E1 3 replays", #s1 == 1 and #s2 == 1 and #s3 == 1, #s1 .. " " .. #s2 .. " " .. #s3)
if s1[1] then local d = hd(W.cam, s1[1].at); check("E1 6-12 m away", d >= 599 and d <= 1201, d) end
check("E1 replay ~5 s after", s1[1] and s1[1].t - t0 >= 3.6 + 5 and s1[1].t - t0 <= 3.6 + 6.1, s1[1] and s1[1].t - t0)
check("E1 done", since(lp):find("echo: done %(heard 3, played back 3%)"), since(lp)); idle("E1")

-- E2 echo_once: one sound, then done
reset(); lp, t0 = logpos(), W.sim
start("fn_echo_once")
check("E2 listening 1", since(lp):find("one echo: listening 60 s for 1 sound"), since(lp))
L1.isActive = false; W.step(0.5); D1.isOpened = true; W.step(0.5)
check("E2 only one heard", select(2, since(lp):gsub("heard '", "")) == 1, since(lp))
W.step(6)
check("E2 done", since(lp):find("echo_once: done %(heard 1, played back 1%)") and #snds(t0, "lightswitch") == 1 and #snds(t0, "doorSlide1") == 0, since(lp)); idle("E2")

-- E3 nothing to copy: one quiet step behind at the end
reset(); lp, t0 = logpos(), W.sim
start("fn_echo_once"); W.step(56)
check("E3 still listening at 56 s", F.busy())
W.step(4.5)
local st = snds(t0, "Footsteps")
check("E3 nothing to copy", since(lp):find("nothing to copy") and #st == 1, since(lp))
if st[1] then check("E3 step ~3 m behind", math.abs(hd(W.cam, st[1].at) - 300) < 2 and st[1].at.X < -290, st[1].at.X) end
idle("E3")

-- E4 heard 1 of 3 just before the time is up: the pending replay still plays and ends it (bug fixed before release)
reset(); lp, t0 = logpos(), W.sim
start("fn_echo"); W.step(57.5); D1.isOpened = true; W.step(3)
check("E4 listen time over", F.RUNS().echo and F.RUNS().echo.closed)
check("E4 still busy for its replay", F.busy())
W.step(5)
check("E4 done after replay", since(lp):find("echo: done %(heard 1, played back 1%)"), since(lp)); idle("E4")

-- E5 no wall anywhere: skipped, still ends
reset(); wall_world(false); lp, t0 = logpos(), W.sim
start("fn_echo_once"); D1.isOpened = true; W.step(7)
check("E5 skipped", since(lp):find("no spot behind a wall for 'door opened', skipped") and #snds(t0, "doorSlide1") == 0, since(lp))
check("E5 done", since(lp):find("echo_once: done %(heard 1, played back 0%)"), since(lp)); idle("E5")

-- E6 second echo refused while one listens
reset(); lp = logpos()
start("fn_echo"); start("fn_echo_once")
check("E6 refused", since(lp):find("an echo is already listening"), since(lp))
-- E7 PANIC: nothing played afterwards
D1.isOpened = true; W.step(0.5); t0 = W.sim
W.inbox("panic"); W.step(0.6)
check("E7 panic stopped", since(lp):find("echo: stopped %(panic%)"), since(lp)); idle("E7")
W.step(8); check("E7 no replay after panic", #snds(t0, "doorSlide1") == 0)
W.settings({ enabled = 1 }); W.step(2.5)

-- E8 level change mid-listen
reset(); lp = logpos()
start("fn_echo")
W.gm._dead = true; local g2 = obj({ dreaming = false }); g2.isSleep = false; W.gm = g2; W.step(0.6)
check("E8 forgot", since(lp):find("echo: stopped %(another level loaded%)"), since(lp)); idle("E8")
W.step(2)

-- E9 the real path: charged 8, then a cooldown
reset(); lp = logpos(); local b0 = bud()
W.inbox("fx echo from=discord:amy#1"); W.step(1.1)
check("E9 started", F.busy(), since(lp)); W.step(2.1)
check("E9 charged 8", since(lp):find("discord:amy#1: echo of you: listening 90 s.-%[Spook Points of u1 32/40%]"), since(lp))
W.inbox("panic"); W.step(0.6); W.settings({ enabled = 1 }); W.step(2.5)

---------------------------------------------------------------- 68 runner
-- R1 no closed door: steps come in, sting at the head
reset(); lp, t0 = logpos(), W.sim
start("fn_runner")
check("R1 started, no door", since(lp):find("runner: from 1[4-9] m behind them, no closed door") or since(lp):find("runner: from 20 m behind them, no closed door"), since(lp))
W.step(12)
local fs = snds(t0, "insanityFootstepsFast")
check("R1 5+ fast steps", #fs >= 5, #fs)
local closer = true
for i = 2, #fs do if hd(W.cam, fs[i].at) > hd(W.cam, fs[i - 1].at) + 1 then closer = false end end
check("R1 steps come closer", closer)
check("R1 first step 11-20 m", fs[1] and hd(W.cam, fs[1].at) >= 1100 and hd(W.cam, fs[1].at) <= 2000, fs[1] and hd(W.cam, fs[1].at))
local last = W.sounds[#W.sounds]
check("R1 sting at the head", since(lp):find("reached them %(no closed door%)") and last and d3(W.cam, last.at) <= 45, since(lp)); idle("R1")

-- R2 closed door in the way: bangs on its far side, never reaches them
reset(); ring(false); lp, t0 = logpos(), W.sim
start("fn_runner")
check("R2 door seen", since(lp):find("a closed door 5 m away is in the way"), since(lp))
W.step(12)
check("R2 stopped at the door", since(lp):find("stopped at a closed door 5%.%d m from them: 3 bangs"), since(lp))
local bangs = snds(t0, "crematorDoorBang"); local hits = snds(t0, "doorImpact")
check("R2 2 bangs + 1 hit", #bangs == 2 and #hits == 1, #bangs .. " " .. #hits)
if bangs[1] then check("R2 bangs beyond the door", hd(W.cam, bangs[1].at) >= 555 and hd(W.cam, bangs[1].at) <= 565, hd(W.cam, bangs[1].at)) end
local minstep = 1e9; for _, s in ipairs(snds(t0, "insanityFootstepsFast")) do minstep = math.min(minstep, hd(W.cam, s.at)) end
check("R2 steps stay outside", minstep >= 230, minstep)
check("R2 no sting", not since(lp):find("reached them")); idle("R2")

-- R3 they open the door while it runs: it keeps coming
reset(); ring(false); lp, t0 = logpos(), W.sim
start("fn_runner"); ring(true); W.step(12)
check("R3 kept coming", since(lp):find("they opened the door, it keeps coming") and since(lp):find("reached them"), since(lp)); idle("R3")

-- R4 PANIC mid-run
reset(); lp = logpos()
start("fn_runner"); W.inbox("panic"); W.step(0.6); t0 = W.sim
check("R4 stopped", since(lp):find("runner: %d+ steps, stopped %(panic%)"), since(lp)); idle("R4")
W.step(5); check("R4 silent after", #snds(t0) == 0, #snds(t0))
W.settings({ enabled = 1 }); W.step(2.5)

-- R5 level change mid-run
reset(); lp = logpos()
start("fn_runner")
W.gm._dead = true; g2 = obj({ dreaming = false }); g2.isSleep = false; W.gm = g2; W.step(0.6); t0 = W.sim
check("R5 forgot", since(lp):find("runner: %d+ steps, stopped %(another level loaded%)"), since(lp)); idle("R5")
W.step(5); check("R5 silent after", #snds(t0, "insanityFootstepsFast") == 0)

---------------------------------------------------------------- 70 runner_past
reset(); lp, t0 = logpos(), W.sim
start("fn_runner_past"); W.step(4)
fs = snds(t0, "insanityFootstepsFast")
check("P1 7 steps", #fs == 7, #fs)
local near = 1e9; for _, s in ipairs(fs) do near = math.min(near, hd(W.cam, s.at)) end
check("P1 never closer than 5.9 m", near >= 590, near)
check("P1 door bump", #snds(t0, "doorImpact") == 1)
check("P1 logged", since(lp):find("runner_past: 7 steps, ran past %d m to the %a+, a door bump far away"), since(lp)); idle("P1")

---------------------------------------------------------------- prices, menus, random
check("M1 prices", __EFFECTS.echo.cost == 8 and __EFFECTS.runner.cost == 9 and __EFFECTS.echo_once.cost == 4 and __EFFECTS.runner_past.cost == 5)
st = W.status()
check("M2 status prices", st:find("cost_echo=8\n") and st:find("cost_runner=9\n") and st:find("cost_echo_once=4\n") and st:find("cost_runner_past=5\n"))
local okb, eb = pcall(__FM.build); check("M3 build", okb, eb); pcall(__FM.fill_tests)
local function on(page, fx) for _, r in ipairs(__FM.pages[page].rows) do if r.test and r.test.fx == fx then return true end end end
check("M4 test pages", on("tc5", "echo") and on("tc6", "runner") and on("tc4", "echo_once") and on("tc4", "runner_past"))
local rows = {}
for _, r in ipairs(__FM.pages.sc_e.rows) do if r.def then rows[#rows + 1] = __FM.row_text(r) end end
check("M5 surprise hides 67-70", rows[10] == "Scare 70:  ON", table.concat(rows, " | "))
check("M6 bot names", __FM.BOT_NAME.echo and __FM.BOT_NAME.runner and __FM.BOT_NAME.echo_once and __FM.BOT_NAME.runner_past)
check("M7 runner never random", F.NOT_RANDOM.runner == true)
local picked = 0
W.settings({ random = 1, random_min = 1, fx_clatter = 0, fx_cut_off = 0, fx_echo = 0, fx_echo_once = 0, fx_runner_past = 0 }); W.step(2.5)
lp = logpos(); W.step(600)
if since(lp):find("random mode: runner\n") or since(lp):find("random mode: runner ") then picked = 1 end
check("M8 random never picks the runner", picked == 0)
W.settings({ random = 0 }); W.step(2.5)
local errs = {}
for line in W.hlog():gmatch("[^\n]+") do
    if (line:find("echo") or line:find("runner") or line:find("fnaf")) and line:find("ERROR") then errs[#errs + 1] = line end end
check("G1 no ERROR", #errs == 0, table.concat(errs, "\n"))
check("G2 no UE4SS timers", W.ue_timers == 0)
P(string.format("RESULT3: %d passed, %d failed", passes, fails))
