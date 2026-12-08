# Haunt dream guard patch (anchor based). Usage: python3 apply.py <Haunt dir> <new version e.g. 1.9.62>
import sys, re, os
root, ver = sys.argv[1], sys.argv[2]
def rw(rel, edits):
    p = os.path.join(root, rel)
    s = open(p, encoding="utf-8", newline="").read()
    for old, new, *opt in edits:
        if (opt and opt[0] == "skip_if" and opt[1] in s):
            continue
        n = s.count(old)
        if n != 1: raise SystemExit(f"{rel}: anchor found {n}x: {old[:70]!r}")
        s = s.replace(old, new)
    open(p, "w", encoding="utf-8", newline="").write(s)
    print("patched", rel)

M = "mod/Scripts/main.lua"
src = open(os.path.join(root, M), encoding="utf-8").read()
if "HAUNT_DREAM" in src: raise SystemExit("main.lua already has the dream guard")
cur = re.search(r'local VERSION = "haunt ([\d.]+)"', src).group(1)
print("main.lua VERSION was", cur, "->", ver)
rw(M, [
 (f'local VERSION = "haunt {cur}"', f'local VERSION = "haunt {ver}"'),
 # settings rows
 ('    { key = "queue_min",     label = "Waiting scares kept (min)",  kind = "num", def = 10, min = 1, max = 120, step = 1 },\n',
  '    { key = "queue_min",     label = "Waiting scares kept (min)",  kind = "num", def = 10, min = 1, max = 120, step = 1 },\n'
  '    { key = "dream_guard",   label = "Keep scares out of dreams",  kind = "tog", def = 1 },   -- 1.9.62\n'
  '    { key = "dream_wake_s",  label = "Quiet after a dream (s)",    kind = "num", def = 6, min = 0, max = 30, step = 1 },\n'),
 ('per_minute = 1, queue_on = 1, queue_max = 1, queue_min = 1,', 'per_minute = 1, queue_on = 1, queue_max = 1, queue_min = 1, dream_guard = 1, dream_wake_s = 1,'),
 # blocked(): quiet after a dream
 ('-- Why a scare can\'t happen right now (nil = OK). Commands are dropped, not queued.\nlocal function blocked()',
  '-- 1.9.62 dream guard (user 2026-12-08: spooks never touch a dream; what comes during one waits until it is over).\n'
  '-- Global table: FXF/HELD are declared further down. on = gamemode.dreaming seen by the 0.5 s loop, quiet_till =\n'
  '-- os.clock() until which the player is still getting up (leaveDream ragdolls them), parked = timers held during it.\n'
  'HAUNT_DREAM = { on = false, t = 0, quiet_till = 0, parked = nil, n = 0 }\n'
  '-- Why a scare can\'t happen right now (nil = OK). Commands are dropped, not queued.\nlocal function blocked()'),
 ('    if g.dreaming then return "player is dreaming" end\n',
  '    if g.dreaming then return "player is dreaming" end\n'
  '    if S.dream_guard ~= 0 and os.clock() < HAUNT_DREAM.quiet_till then return "player is waking from a dream" end\n'),
 # held reasons
 ('    ["player is dreaming"] = true } }', '    ["player is dreaming"] = true, ["player is waking from a dream"] = true } }'),
 ('        local wait = S.queue_on ~= 0 and from:find("^discord") and HELD.WHY[why]',
  '        -- 1.9.62: a dream always holds a friend\'s scare (dream guard on), even with "Scares wait" off\n'
  '        local wait = (S.queue_on ~= 0 or (S.dream_guard ~= 0 and (why == "player is dreaming" or why == "player is waking from a dream"))) and from:find("^discord") and HELD.WHY[why]'),
 # restore_all: keep heat + tease payoffs for a dream
 ('local function restore_all(why)\n', 'local function restore_all(why, dream)   -- dream (1.9.62): keep the heat and waiting tease payoffs\n'),
 ('    for _, e in pairs(EFFECTS) do if rawget(e, "stop") then pcall(e.stop, why) end end   -- 44-46\n    if FXF.heat then pcall(FXF.heat.stop, why) end   -- 1.9.26\n    if FXF.stakes then pcall(FXF.stakes.stop, why) end',
  '    for _, e in pairs(EFFECTS) do if rawget(e, "stop") then pcall(e.stop, why, nil, dream) end end   -- 44-46\n    if FXF.heat and not dream then pcall(FXF.heat.stop, why) end   -- 1.9.26\n    if FXF.stakes then pcall(FXF.stakes.stop, why) end'),
 # refund label
 ('    if n > 0 then log(string.format("PANIC refund: %d Spook Point(s) paid in the last 60 s given back", n)) end',
  '    if n > 0 then log(string.format("%s refund: %d Spook Point(s) paid in the last 60 s given back", label or "PANIC", n)) end'),
 ('function BON.refund()\n', 'function BON.refund(label)\n'),
 # timers held while dreaming are parked, not run
 ('    for _, f in ipairs(due) do safe("timer", f)() end\nend))',
  '    for _, f in ipairs(due) do safe("timer", f)() end\nend))   -- 1.9.62: a dream parks the timers that were pending (FXF.dream_tick)'),
 # test row
 ('    { id = "update_notice", label = "out-of-date popup (needs game Popups on)", fx = "notice" },   -- 1.9.37\n',
  '    { id = "update_notice", label = "out-of-date popup (needs game Popups on)", fx = "notice" },   -- 1.9.37\n'
  '    { id = "dream_now", label = "start a dream now (the game\'s own, about 2 min)", fx = "dream" },   -- 1.9.62 dream guard test\n'),
 ('t.fx ~= "notice" and t.fx ~= "sikke" and not DISCORD_ONLY[t.fx]', 't.fx ~= "notice" and t.fx ~= "sikke" and t.fx ~= "dream" and not DISCORD_ONLY[t.fx]'),
 ('            if t.fx == "notice" then FXF.notice_add(',
  '            if t.fx == "dream" then   -- 1.9.62: the cheat menu\'s createDream(None), 3 s after the press\n'
  '                status = "dream in 3 s (queue a friend\'s scare during it: it waits)"\n'
  '                after(3, function()\n'
  '                    local g = gamemode()\n'
  '                    if not g or g.dreaming then log("dream test: no game or already dreaming"); return end\n'
  '                    local ok, e = pcall(function() g:createDream(nil) end)\n'
  '                    log("dream test: createDream(None) " .. (ok and "called" or ("failed: " .. tostring(e))))\n'
  '                end)\n'
  '                return\n'
  '            end\n'
  '            if t.fx == "notice" then FXF.notice_add('),
 # dream tick, before the main loop
 ('LoopInGameThreadWithDelay(500, safe("loop", function()   -- game thread only (see after())\n',
  '-- 1.9.62 dream guard. The game (mainGamemode createDream/leaveDream, dumps CL-18319896): sleep -> wakeup() + createDream\n'
  '-- in one go (isSleep false, dreaming true, player teleported to the dream far away; also the insomniac, awake);\n'
  '-- the dream ends after dreamBase.duration (120 s) or if the player is > 80 m from it or lib.getEvent() is true; then\n'
  '-- dreaming = false, teleport back, punch() ragdoll. Haunt never calls setEvent or teleports the player.\n'
  '-- Dream starts: everything running stops and cleans up (PANIC\'s path, minus the heat and tease payoffs), points paid\n'
  '-- in the last 60 s come back if a scare was running, pending timers are parked (none runs in the dream). blocked() =\n'
  '-- "player is dreaming": friends\' scares wait in Waiting scares (paid when they play), random mode waits.\n'
  '-- Dream over: timers back, then dream_wake_s quiet ("waking from a dream"), then the waiting scares play.\n'
  'function FXF.dream_tick()\n'
  '    local D, g, d = HAUNT_DREAM, gamemode(), false\n'
  '    if g then pcall(function() d = g.dreaming == true end) end\n'
  '    if d and not D.on then\n'
  '        D.on, D.t, D.n = true, os.clock(), D.n + 1\n'
  '        if S.dream_guard == 0 then log("dream started: dream guard is off (dream_guard=0), running scares not stopped"); return end\n'
  '        local busy = hunt_busy or stalker_busy or big_running() or lights_busy or power_busy or flash_busy or trip_busy\n'
  '            or (INTERF and INTERF.busy()) or (MORE and MORE.busy()) or (FXF.fnaf and FXF.fnaf.busy()) or (HAUNT_SIKKE and HAUNT_SIKKE.busy())\n'
  '        D.parked = timers; timers = {}\n'
  '        stress_gen = stress_gen + 1\n'
  '        if busy then BON.refund("dream") end\n'
  '        restore_all("player started dreaming", true)\n'
  '        next_random = nil\n'
  '        log(string.format("dream started (dream %d this session): dream guard on, %s, %d pending timer(s) parked, %d waiting scare(s) keep waiting",\n'
  '            D.n, busy and "a running scare was stopped and cleaned up" or "nothing was running", #D.parked, #HELD.list))\n'
  '    elseif not d and D.on then\n'
  '        D.on = false\n'
  '        local held = D.parked or {}\n'
  '        D.parked = nil\n'
  '        for _, t in ipairs(held) do timers[#timers + 1] = t end\n'
  '        if S.dream_guard ~= 0 then D.quiet_till = os.clock() + math.max(0, S.dream_wake_s) end\n'
  '        log(string.format("dream over after %.0f s: %d parked timer(s) back, waiting scares (%d) play after %d s quiet (dream_guard=%d)",\n'
  '            os.clock() - D.t, #held, #HELD.list, S.dream_guard ~= 0 and math.max(0, S.dream_wake_s) or 0, S.dream_guard))\n'
  '    end\n'
  'end\n'
  'LoopInGameThreadWithDelay(500, safe("loop", function()   -- game thread only (see after())\n'),
 ('            refill()\n            if FXF.heat then pcall(FXF.heat.tick, blocked) end',
  '            refill()\n            pcall(FXF.dream_tick)   -- 1.9.62 dream guard\n            if FXF.heat then pcall(FXF.heat.tick, blocked) end'),
 ('            if FXF.stakes then pcall(FXF.stakes.tick) end   -- 1.9.28',
  '            if FXF.stakes and not (HAUNT_DREAM.on and S.dream_guard ~= 0) then pcall(FXF.stakes.tick) end   -- 1.9.28 (1.9.62: not in a dream)'),
 # random mode waits for a dream instead of skipping
 ('                if now >= next_random then next_random = nil; random_scare("random mode") end',
  '                local rb = blocked()\n'
  '                if now >= next_random and S.dream_guard ~= 0 and (rb == "player is dreaming" or rb == "player is waking from a dream") then\n'
  '                    -- 1.9.62: waits for the dream to end instead of being used up\n'
  '                elseif now >= next_random then next_random = nil; random_scare("random mode") end'),
])
# timers loop: hold nothing extra (parked list handles it). tease: keep payoffs on a dream stop
rw("mod/Scripts/tease.lua", [
 ('local function stop(why, forget)\n', 'local function stop(why, forget, dream)   -- dream (1.9.62): waiting payoffs stay, they wait out the dream\n'),
 ('    V.pending, V.armed, V.disarm = {}, {}, {}\n    if np > 0',
  '    if dream then np = 0 else V.pending, V.armed, V.disarm = {}, {}, {} end\n    if np > 0'),
])
