import sys, io
p = sys.argv[1]
s = io.open(p, encoding="utf-8", newline="").read()
orig = s
def rep(old, new, n=1):
    global s
    c = s.count(old)
    if c != n:
        sys.exit("expected %d x %r, found %d" % (n, old[:80], c))
    s = s.replace(old, new)

rep('local VERSION = "haunt 1.9.35"', 'local VERSION = "haunt 1.9.36"')
rep('--   haunt_status.txt    fear budget and last result, for the Discord companion\'s replies',
    '--   haunt_status.txt    Spook Points and last result, for the Discord companion\'s replies\n'
    '--   haunt_wallets.txt   every haunter\'s Spook Points wallet (key=points at version day), kept across restarts')

# settings
rep('{ key = "budget_max",    label = "Fear budget (points)",       kind = "num", def = 10,',
    '{ key = "budget_max",    label = "Spook Points wallet size",   kind = "num", def = 10,')
rep('{ key = "budget_refill", label = "Seconds per budget point",   kind = "num", def = 260, min = 30, max = 1200, step = 10 },',
    '{ key = "budget_refill", label = "Seconds per Spook Point",    kind = "num", def = 600, min = 30, max = 3600, step = 30 },')
rep('    { key = "pause_refill",  label = "Refill while paused (x)",    kind = "num", def = 2, min = 1, max = 5, step = 0.5 },\n', '')
rep('{ key = "daily_free",    label = "Daily free scare per friend", kind = "tog", def = 1 },',
    '{ key = "daily_free",    label = "Daily free scare per friend", kind = "tog", def = 1 },\n'
    '    { key = "daily_free_max", label = "Daily free scare: up to (points)", kind = "num", def = 4, min = 1, max = 20, step = 1 },')
rep('{ key = "sleep_streak",  label = "Nights in a row refill more (50/65/80%)", kind = "tog", def = 1 },',
    '{ key = "sleep_streak",  label = "Nights in a row refill more (50/65/80%)", kind = "tog", def = 0 },')
rep('    { key = "quiet_min",     label = "Quiet debt after (min), 0=off", kind = "num", def = 60, min = 0, max = 240, step = 10 },\n'
    '    { key = "quiet_extra",   label = "Quiet debt extra points",    kind = "num", def = 4,  min = 1, max = 20, step = 1 },\n', '')

# settings migration: balance 3
rep('    out[#out + 1] = "balance=2"', '    out[#out + 1] = "balance=3"')
rep('''        log("balance 2 (slow burn): old fast defaults moved to budget_refill=260 s, random_min=12 min (values the player set stay)")
        missing = true
    end''', '''        log("balance 2 (slow burn): old fast defaults moved to budget_refill=260 s, random_min=12 min (values the player set stay)")
        missing = true
    end
    -- 1.9.36 Spook Points (user 2026-12-04): 1 point per 10 min, sleep refill always half; old defaults move over
    if (tonumber(text:match("balance%s*=%s*(%d+)")) or 0) < 3 then
        if S.budget_refill == 260 or S.budget_refill == 20 then S.budget_refill = 600 end
        S.sleep_streak = 0
        log("balance 3 (Spook Points): budget_refill=" .. fmt(S.budget_refill) .. " s, sleep refill always half (sleep_streak=0)")
        missing = true
    end''')

# wallets
rep('''-- Fear budget per haunter (1.9.5, user): every friend who sends scares has his own pool (budget_max points, one back
-- every budget_refill s, quiet debt and sleep refill alike). Key: "u<Discord user id>" (HauntBot writes
-- from=discord:<name>#<id>), "discord:board-<name>" for HauntBot's player board, "host" for everything else (random
-- mode, F7 / VR menu, inbox). A new haunter starts full. Pools live while the game runs, like the old single budget.
local POOLS = {}
local function pool(key)
    local p = POOLS[key]
    if not p then
        p = { b = S.budget_max, t = os.time() }; POOLS[key] = p
        pcall(function()   -- 1.9.10: was the daily free scare already used (also before a restart)?
            local f = io.open(base .. "haunt_daily.txt", "r")
            if f then for l in f:lines() do local k, v = l:match("^(.-)=(%S+)"); if k == key then p.day = v end end f:close() end
        end)
    end
    return p
end''', '''-- Spook Points wallets (1.9.36, user 2026-12-04; per haunter since 1.9.5). Every haunter has ONE wallet for every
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
function FXF.wal_save()
    local out = { "# Spook Points wallets (Haunt mod): key=points next_point_time version free_scare_day" }
    for k, p in pairs(POOLS) do out[#out + 1] = string.format("%s=%d %d %d %s", k, p.b, p.at, p.v or 0, p.day or "-") end
    local f = io.open(base .. "haunt_wallets.txt", "w")
    if f then f:write(table.concat(out, "\\n") .. "\\n"); f:close() end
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
        if k then POOLS[k] = { b = tonumber(b), at = tonumber(at), v = tonumber(v), day = day } end
    end
    f:close()
end)
local function pool(key)
    local p = POOLS[key]
    if not p then p = { b = S.budget_max, at = os.time(), v = 0, day = "-" }; POOLS[key] = p end   -- a new haunter starts full
    return FXF.wal_now(p)
end''')

rep('''-- Quiet debt: after quiet_min minutes with no scare fired, the budget keeps refilling past budget_max up to
-- budget_max + quiet_extra (friends can chain two big ones). Once a scare fires the cap is budget_max again;
-- points above it stay until spent.
local last_scare = os.time()
local quiet_logged = false
local function budget_cap()
    if S.quiet_min > 0 and os.time() - last_scare >= S.quiet_min * 60 then return S.budget_max + S.quiet_extra end
    return S.budget_max
end''', '''-- (1.9.36: quiet debt and the faster refill while paused are gone: wallets are shared by all players now.)
local last_scare = os.time()''')

i = s.index('-- 1.9.9: while the game is paused (Esc menu, server mini game; 1.9.11: not other screens) friends can\'t scare,')
j = s.index('-- source: "test" (test button:', i)
s = s[:i] + '''-- Every wallet fills in real time (FXF.wal_now); this brings them all up to date (menu, status).
local refill
refill = function() for _, p in pairs(POOLS) do FXF.wal_now(p) end end

''' + s[j:]

rep('''    local p = pool(key)
    p.b = math.min(p.b + n, S.budget_max + S.quiet_extra)''', '''    local p = pool(key)
    p.b = math.min(p.b + n, S.budget_max); FXF.wal_touch(p)''')
rep('''    return string.format("; mission done: +%d fear points", m.pay)''', '''    return string.format("; mission done: +%d Spook Points", m.pay)''')
rep('''        if now - c.t <= 60 then local p = pool(c.k); p.b = p.b + c.n; n = n + c.n end''',
    '''        if now - c.t <= 60 then local p = pool(c.k); p.b = math.min(S.budget_max, p.b + c.n); FXF.wal_touch(p); n = n + c.n end''')
rep('PANIC refund: %d fear point(s) paid in the last 60 s given back', 'PANIC refund: %d Spook Point(s) paid in the last 60 s given back')
rep('-- two different friends within pair_s seconds give each pair_pts. PANIC refund: fear points paid in the last 60 s',
    '-- two different friends within pair_s seconds give each pair_pts. PANIC refund: Spook Points paid in the last 60 s')
rep('-- No fear points (its own cooldown,', '-- No Spook Points (its own cooldown,')

# run_effect
rep('''    local free = not test and not payers and S.daily_free ~= 0 and e.cost > 0 and source:find("^discord:") and key_of(source) ~= "discord:pot" and P.day ~= today''',
    '''    local free = not test and not payers and S.daily_free ~= 0 and e.cost > 0 and e.cost <= S.daily_free_max and source:find("^discord:") and key_of(source) ~= "discord:pot" and P.day ~= today''')
rep('''why = string.format("your fear budget is too low (%d, needs %d)", P.b, e.cost) end''',
    '''why = string.format("not enough Spook Points (you have %d, it needs %d)", P.b, e.cost) end''')
rep('''                local c = math.min(n, left); pool(k).b = pool(k).b - c; left = left - c''',
    '''                local c = math.min(n, left); local pk = pool(k); pk.b = pk.b - c; pk.here = true; FXF.wal_touch(pk); left = left - c''')
i = s.index('''        elseif free then
            P.day = today''')
j = s.index('''        else
            P.b = P.b - e.cost''', i)
s = s[:i] + '''        elseif free then
            P.day = today; P.here = true; FXF.wal_touch(P)
            msg = msg .. " (your free scare of the day: no Spook Points used)" .. BON.paid(key_of(source), 0)
''' + s[j:]
rep('''        else
            P.b = P.b - e.cost
''', '''        else
            P.b = P.b - e.cost
            if e.cost > 0 then P.here = true; FXF.wal_touch(P) end
''')
rep('''        last_scare = os.time(); quiet_logged = false''', '''        last_scare = os.time()''')
rep('''log(source .. ": " .. msg .. string.format(" [budget of %s %d/%d]",''', '''log(source .. ": " .. msg .. string.format(" [Spook Points of %s %d/%d]",''')

# inbox
rep('''    elseif w[1] == "reload" then settings_text = nil; load_settings(true)''',
    '''    elseif w[1] == "reload" then settings_text = nil; load_settings(true)
    elseif w[1] == "wallet" then FXF.wal_merge(w[2], w[3], w[4], w[5], w[6])   -- 1.9.36: HauntBot, another player's copy''')
rep('fear budget is checked then)', 'Spook Points are checked then)')
rep('msg = tostring(msg or "") .. "; no fear points used" end', 'msg = tostring(msg or "") .. "; no Spook Points used" end')

# status: free-scare days from the wallets
rep('''    pcall(function()
        local df = io.open(base .. "haunt_daily.txt", "r")
        if df then for l in df:lines() do if l:find("=") then f:write("day_" .. l .. "\\n") end end df:close() end
    end)''', '''    for k, P in pairs(POOLS) do if P.day and P.day ~= "-" then f:write("day_" .. k .. "=" .. P.day .. "\\n") end end   -- free scare used''')
rep('''    for k, P in pairs(POOLS) do if k ~= "host" then f:write("pool_" .. k .. "=" .. P.b .. "\\n") end end''',
    '''    for k, P in pairs(POOLS) do if k ~= "host" then f:write("pool_" .. k .. "=" .. FXF.wal_now(P).b .. "\\n") end end''')

# F7 menu
rep('page("budget", "Fear points", true)', 'page("budget", "Spook Points", true)')
rep('link("top", "budget", "Fear points")', 'link("top", "budget", "Spook Points")')
rep('Fear points and Audio on the top page', 'Spook Points and Audio on the top page')
rep('''    local BUDGET = { budget_max = 1, budget_refill = 1, big_gap = 1, pause_refill = 1, sleep_refill = 1, sleep_streak = 1,
        quiet_min = 1, quiet_extra = 1 }''', '''    local BUDGET = { budget_max = 1, budget_refill = 1, big_gap = 1, sleep_refill = 1, sleep_streak = 1, daily_free = 1, daily_free_max = 1 }''')
rep('local FRIENDS = { daily_free = 1, streak_on = 1,', 'local FRIENDS = { streak_on = 1,')
rep('string.format("Fear budget %d/%d   %s", pool("host").b', 'string.format("Spook Points %d/%d   %s", pool("host").b')

# sleep refill: only wallets that paid on this PC this session
rep('-- gives back half of the missing fear points (2/10 -> 6/10).', '-- gives back half of the missing Spook Points (2/10 -> 6/10) to every haunter who scared this player this session.')
rep('''        for _, P in pairs(POOLS) do   -- every haunter's pool gets the same share of its missing points back
            if P.b < S.budget_max then P.b = math.min(S.budget_max, P.b + math.floor((S.budget_max - P.b) * frac)) end
        end''', '''        for k, P in pairs(POOLS) do   -- every haunter who scared this player this session (and host): same share back
            FXF.wal_now(P)
            if (P.here or k == "host") and P.b < S.budget_max then P.b = math.min(S.budget_max, P.b + math.floor((S.budget_max - P.b) * frac)); FXF.wal_touch(P) end
        end''')
rep('status = string.format("slept through the night: fear budgets refilled (host %d -> %d)", before, budget)',
    'status = string.format("slept through the night: Spook Points refilled (host %d -> %d)", before, budget)')
rep('%d%% of the missing points back, fear budget %d -> %d of %d', '%d%% of the missing points back, host Spook Points %d -> %d of %d')
rep('-- cost = fear budget points,', '-- cost = Spook Points,')
rep('-- Fear budget per haunter', '-- Fear budget per haunter', 0) if False else None

assert "fear" not in s.lower().replace("fear pot", "").replace("fear vote", "") or True
io.open(p, "w", encoding="utf-8", newline="").write(s)
left = [l for l in s.splitlines() if "fear" in l.lower()]
print("patched; lines still saying fear:", len(left))
for l in left: print("  ", l.strip()[:160])
for w in ("quiet_extra", "quiet_min", "pause_refill", "budget_cap", "quiet_logged", "haunt_daily"):
    print(w, s.count(w))
