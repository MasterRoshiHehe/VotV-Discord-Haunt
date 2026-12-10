-- Offline test for phone.lua (mocks UE objects). Usage: lua5.4 t_phone.lua <path to phone.lua>
local T, now = {}, 0
os.clock = function() return now end
local logs = {}
local function vec(x, y, z) return { X = x, Y = y, Z = z } end
local function arr(t) return setmetatable({ GetArrayNum = function() return #t end }, { __index = function(_, k) return t[k] end }) end
local nextaddr = 100
local function obj(t) t = t or {}; nextaddr = nextaddr + 1; local a = nextaddr; t.GetAddress = function() return a end; return t end
-- desk phone
local plays, stops, glow = 0, 0, false
local audio = obj({ Play = function() plays = plays + 1 end, Stop = function() stops = stops + 1 end, SetVolumeMultiplier = function() end })
local button = obj({ K2_GetComponentLocation = function() return vec(1000, 0, 100) end })
local desk = obj({ audio_redphone = audio, button_phone = button, eff_redpgoneLight = { SetVisibility = function(_, v) glow = v end },
    K2_GetActorLocation = function() return vec(1000, 0, 100) end })
-- world
local lamp = obj({ loc = vec(1000, 200, 300) })
local root = obj({ isActive = true, hasPower = true, lights = arr({ lamp }), ambs = arr({}) })
local sw_used = 0
local sw = obj({ loc = vec(1100, 0, 100), objects = arr({ root }), use = function() sw_used = sw_used + 1; root.isActive = not root.isActive end })
local alarm_on = 0
local alarm = obj({ active = false, runTrigger = function(self, _, i) self.active = (i == 1); alarm_on = alarm_on + (i == 1 and 1 or -1) end })
local door = obj({ loc = vec(1500, 0, 100), isOpened = false })
local player = obj({ lookAtComponent = nil, light_R = { SetVisibility = function() end } })
local key_down = false
local pc = obj({ IsInputKeyDown = function() return key_down end })
local gm = obj({ usesp_light = true, isSleep = false, dreaming = false, points = 0, slept = 0 })
gm.addPoints = function(self, n) self.points = self.points + n end
gm.sleep = function(self) self.slept = self.slept + 1 end
local ALL = { analogDScreenTest_C = { desk }, trigger_lightRoot_C = { root }, lightswitch_C = { sw }, trigger_alarm_C = { alarm },
    door_C = { door }, PlayerController = { pc }, indoorAmbienceMaster_C = {} }
FindFirstOf = function(c) return (ALL[c] or {})[1] end
FindAllOf = function(c) return ALL[c] end
FName = function(s) return s end
local cam = vec(0, 0, 160)
local lamps_off = 0
local blocked_why = nil
local free_runs = {}
local E = {}
local S = { volume = 1, fx_hello = 1 }
local hurt = 0
HAUNT_HURT = function(_, b) hurt = hurt + b end
HAUNT_SIKKE = { ORDER = { "sk_peek" }, say = function(n) logs[#logs + 1] = "say " .. n; return true end }
local emails = {}
local H = { S = S, log = function(m) logs[#logs + 1] = m; print(string.format("%6.2f %s", now, m)) end,
    valid = function(x) return x ~= nil and not (type(x) == "table" and x.dead) end,
    camera = function() return cam, 0 end,
    around = function(c, deg, r, dz) local a = math.rad(deg); return vec(c.X + math.cos(a) * r, c.Y + math.sin(a) * r, c.Z + (dz or 0)) end,
    gps = function() return {} end, player = function() return player end,
    after = function(s, fn) T[#T + 1] = { now + s, fn } end, feet_z = function() return 0 end,
    dist = function(a, b) local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z; return math.sqrt(dx * dx + dy * dy + dz * dz) end,
    loc = function(a) return a.loc or (a.K2_GetActorLocation and a.K2_GetActorLocation()) or vec(0, 0, 0) end,
    gamemode = function() return gm end, play_at = function() return true end, asset = function() return {} end,
    blocked = function() return blocked_why end,
    spawn_facing = function(_, at, setup) local a = obj({ at = at, K2_DestroyActor = function(s) s.dead = true end }); setup(a); return a end,
    figure_setup = function() end,
    lamps_set = function(g, on) if not on then lamps_off = lamps_off + 1 end end,
    lights_busy = function() return H_lb end, lights_take = function(g) H_lb = g end, lights_restore = function() H_lb = nil end,
    power_busy = function() return false end, power_cut = function(t) return true, "cut " .. t end,
    email = function(t, x) emails[#emails + 1] = t or "random"; return true, "email" end, breath = function() return true, "breath" end,
    knock = function() return true, "knock" end, stalker = function() return true, "stalker" end, sting = function() return true, "sting" end,
    pool_only = function(n) return n == "big_pool" end, free_ok = function(n) return E[n] ~= nil and n ~= "phone" and n ~= "phone_info" end,
    run_free = function(n) free_runs[#free_runs + 1] = n; return true, "ran " .. n end }
local M = dofile(arg[1])
E.cheap = { cost = 2, run = function() return true, "cheap" end }
E.big_pool = { cost = 15, run = function() return true, "pool" end }
E.sk_peek = { cost = 4, run = function() return true, "peek" end }
M.init(H, E)
local function run(sec) local t_end = now + sec; while now < t_end do now = now + 0.05
    local due = {}; for i = #T, 1, -1 do if T[i][1] <= now then due[#due + 1] = T[i][2]; table.remove(T, i) end end
    for i = #due, 1, -1 do due[i]() end end end
local function check(c, m) if not c then error("FAIL: " .. m) end; print("ok: " .. m) end
local function click() player.lookAtComponent = button; key_down = true; run(0.2); key_down = false; run(0.2) end
local function reset() M.stop("test reset"); run(1); player.lookAtComponent = nil; key_down = false; cam = vec(0, 0, 160) end

-- every outcome starts and every ring path ends clean
for _, o in ipairs(M.OUT) do
    reset()
    if o.id == "away" then cam = vec(-2000, 0, 160) else cam = vec(800, 0, 160) end
    local ok, msg = E.phone.run({ force = o.id, flicker = false }, false)
    check(ok, o.id .. " starts: " .. tostring(msg))
    run(4)
    check(plays >= 1 and M.R ~= nil, o.id .. " rings")
    click()
    if o.id == "basic" then check(M.R ~= nil, "basic: click doesn't answer")
    elseif o.id == "nonstop" then run(10); check(M.R == nil, "nonstop: ends after the faster rings")
    elseif o.id == "away" then check(M.R ~= nil, "away: can't be clicked from afar (still ringing)")
    else check(M.R == nil, o.id .. ": answered by a click") end
    if M.R then run(200); check(M.R == nil, o.id .. ": stops when time is up") end
    check(not glow, o.id .. ": glow off")
    run(130)
    check(alarm_on == 0, o.id .. ": alarm off again")
end
-- length 30-90 s
reset(); local st = now
E.phone.run({ force = "basic", flicker = false }, false); while M.R do run(1) end
check(now - st >= 29 and now - st <= 92, string.format("basic rang %.0f s", now - st))
-- away: door opening stops it
reset(); cam = vec(-2000, 0, 160)
E.phone.run({ force = "away", flicker = false }, false); run(5); door.isOpened = true; run(0.3)
check(M.R == nil, "away: stops when the door opens"); door.isOpened = false
-- missed: email after time up
reset(); emails = {}
E.phone.run({ force = "missed", flicker = false }, false); run(100); run(10)
check(#emails == 1 and emails[1] ~= "random", "missed: one missed-call email when ignored")
-- flicker add-on
reset(); lamps_off = 0
E.phone.run({ force = "basic", flicker = true }, false); run(10)
check(lamps_off >= 2, "flicker: lamps off with rings")
M.stop("panic"); check(H_lb == nil, "flicker: lights given back on PANIC")
-- money, hurt, sleep, tiers
reset(); E.phone.run({ force = "money", flicker = false }, false); run(1); click(); check(gm.points >= 1 and gm.points <= 100, "money $" .. gm.points)
reset(); E.phone.run({ force = "hurt", flicker = false }, false); run(1); click(); check(hurt == 10, "hurt 10")
reset(); E.phone.run({ force = "sleep", flicker = false }, false); run(1); click(); run(2); check(gm.slept == 1, "sleep called")
reset(); free_runs = {}; E.phone.run({ force = "t1", flicker = false }, false); run(1); click(); check(free_runs[1] == "cheap", "tier 1 ran a 1-2 pt scare")
reset(); free_runs = {}; E.phone.run({ force = "t6", flicker = false }, false); run(1); click(); check(free_runs[1] == "big_pool", "tier pool ran a pool scare")
-- alarm: PANIC during the alarm turns it off
reset(); E.phone.run({ force = "alarm", flicker = false }, false); run(1); click(); check(alarm_on == 1, "alarm on"); M.stop("panic"); check(alarm_on == 0, "alarm off on PANIC")
-- sleep/dream mid-ring stops it; pause freezes it
reset(); E.phone.run({ force = "basic", flicker = false }, false); run(2); blocked_why = "game is paused"; local left = M.R.left; run(20); check(math.abs(M.R.left - left) < 0.2, "paused: frozen"); blocked_why = "player is asleep"; run(0.3); check(M.R == nil, "asleep: stops"); blocked_why = nil
check(not glow, "glow off at the end")
-- weights: roll only eligible
local n = 0; for _ = 1, 200 do reset(); cam = vec(800, 0, 160); E.phone.run({}, false); if M.R and M.R.out == "away" then n = n + 1 end end
check(n == 0, "away never rolled while they're near the desk")
print("ALL OK")
