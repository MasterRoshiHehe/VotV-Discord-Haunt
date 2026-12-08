-- Haunt 1.9.75 pain (pain.lua): real damage that never kills. Fake engine (harness.lua).
-- Usage: lua5.4 harness.lua ../mod/Scripts t_pain.lua
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra) if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end end
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local pain = __FXF.pain
check("D0 module loaded", pain ~= nil and W.hlog():find("loaded %(pain.lua%)"), nil)

-- 1) the cut alone, every combination: health never below the floor, never 0
local bad = nil
for hp = 0, 200, 0.5 do
    for _, maxhp in ipairs({ 50, 100, 150, 200 }) do
        for floor = -5, 120, 5 do
            for _, want in ipairs({ -3, 0, 0.4, 1, 5, 12, 20, 49, 99, 100, 1000, 1e9 }) do
                for _, mx in ipairs({ 5, 20, 50, 1e9 }) do
                    local d = pain.plan(hp, maxhp, want, floor, mx)
                    if d < 0 or d > mx or (d > 0 and (hp - d < math.max(10, math.min(floor, maxhp - 1)) or hp - d <= 0)) then
                        bad = string.format("hp %s max %s floor %s want %s max %s -> %s", hp, maxhp, floor, want, mx, d); break
                    end
                end
                if bad then break end
            end
            if bad then break end
        end
        if bad then break end
    end
    if bad then break end
end
check("D1 plan never goes below the floor or to 0 (all combinations)", bad == nil, bad)
check("D1 plan nil health", pain.plan(nil, 100, 20, 40, 20) == 0, nil)

-- fake mainPlayer."Add Player Damage" exactly like the game: subtract (x0.75 if strong), clamp 0..max, kill at <= 0
local pl = W.player
local calls = {}
rawset(pl, "save_health", 100); rawset(pl, "save_maxHealth", 100); rawset(pl, "strong", false)
pl["Add Player Damage"] = function(self, dmg, loc, full, blood, src, fromBlood, ev)
    calls[#calls + 1] = { dmg = dmg, blood = blood, loc = loc }
    if self.dead or self.startInvinc or W.gm.immortal or W.gm.dreaming then return end
    local h = self.save_health - dmg * (self.strong and 0.75 or 1)
    self.save_health = math.max(0, math.min(h, self.save_maxHealth))
    if h <= 0 then self.dead = true end
end

W.settings({ enabled = 1, random = 0, per_minute = 20 }); W.step(2.5)
-- 2) off by default: logged only
local lp = logpos()
W.inbox("test pain_hit"); W.step(5)
check("D2 off by default", #calls == 0 and pl.save_health == 100, #calls)
check("D2 off logs the would-be hit", since(lp):find("would hurt 15"), since(lp))

-- 3) on, but just loaded: waits pain_load_s (60 s)
W.settings({ pain_on = 1 }); W.step(2)
lp = logpos(); W.inbox("test pain_hit"); W.step(5)
check("D3 no hit right after loading", #calls == 0 and since(lp):find("since the save loaded"), since(lp))
W.step(60)
lp = logpos(); W.inbox("test pain_hit"); W.step(5)
check("D3 hit after the load wait", #calls == 1 and pl.save_health == 85, pl.save_health .. " " .. since(lp))
check("D3 never blood (bloodLoss)", calls[1] and calls[1].blood == false, nil)
check("D3 hit logged with health before/after", since(lp):find("health 100 %-> 85 of 100, floor 40"), since(lp))

-- 4) 200 damage test: cut to the floor
lp = logpos(); W.inbox("test pain_big"); W.step(5)
check("D4 200 damage stops at the max per hit (20)", pl.save_health == 65, pl.save_health .. " " .. since(lp))
W.settings({ pain_max = 50 }); W.step(2)
W.inbox("test pain_big"); W.step(5)
check("D4 floor holds", pl.save_health == 40 and not pl.dead, pl.save_health)
lp = logpos(); W.inbox("test pain_big"); W.step(5)
check("D4 at the floor: no hit at all", pl.save_health == 40 and since(lp):find("already at the floor"), since(lp))

-- 5) gap between scare hits (tests skip the gap, scares do not)
W.step(61)
pl.save_health = 100
HAUNT_HURT("hunt", "hunt"); W.step(1)
local h1 = pl.save_health
HAUNT_HURT("hunt", "hunt"); W.step(1)
check("D5 one scare hit per gap", h1 < 100 and pl.save_health == h1, h1 .. " " .. pl.save_health)

-- 6) refusals: asleep, dreaming, immortal, dead, pause menu
W.settings({ pain_gap_s = 0 }); W.step(2)
pl.save_health = 100
W.gm.isSleep = true; HAUNT_HURT("hunt", "hunt"); W.gm.isSleep = false
W.gm.dreaming = true; HAUNT_HURT("hunt", "hunt"); W.gm.dreaming = false
W.gm.immortal = true; HAUNT_HURT("hunt", "hunt"); W.gm.immortal = nil
local g0 = HAUNT_PAUSE_GRACE; HAUNT_PAUSE_GRACE = function() return true end; HAUNT_HURT("hunt", "hunt"); HAUNT_PAUSE_GRACE = g0
check("D6 no hits asleep/dream/immortal/menu", pl.save_health == 100, pl.save_health)

-- 7) soak: 20000 random hits with every setting at its extreme, health drifting, strong on/off: never dead, never < floor
math.randomseed(7)
local low, died = 1e9, false
for i = 1, 1500 do
    local fl = ({ 10, 25, 40, 90 })[math.random(4)]
    W.settings({ pain_floor = fl, pain_max = ({ 5, 20, 50 })[math.random(3)], pain_x = ({ 0.25, 1, 3 })[math.random(3)] })
    W.step(0.6)
    pl.strong = math.random() < 0.5
    if math.random() < 0.1 then pl.save_health = math.random(0, 100) end   -- other game damage / food
    local before = pl.save_health
    HAUNT_HURT(({ "hunt", "lockdown", "chase", "trip", "sikke", "runner" })[math.random(6)], math.random() < 0.2 and math.random(1, 10000) or nil)
    if pl.dead then died = true; break end
    if pl.save_health < before and pl.save_health < math.min(before, pain.floor()) then low = math.min(low, pl.save_health) end
end
check("D7 soak: hits happened", #calls > 300, #calls)
check("D7 soak: never killed", not died, nil)
check("D7 soak: a Haunt hit never ends below the floor", low == 1e9, low)

-- 8) trip with pain on: landing hurts
W.settings({ pain_floor = 40, pain_max = 20, pain_x = 1 }); W.step(2)
pl.save_health = 100; pl.dead = false; pl.canRagdoll = true
pl.ragdollMode = function(self, on) self.isRagdoll = on end
local n0 = #calls
W.inbox("test trip"); W.step(5)
check("D8 trip hurts on landing", #calls > n0 and pl.save_health < 100, pl.save_health)
W.step(8)

-- 9) PANIC / mod off: no hits
W.settings({ enabled = 0 }); W.step(2)
pl.save_health = 100; HAUNT_HURT("hunt", "hunt")
check("D9 mod off: no hit", pl.save_health == 100, pl.save_health)

check("no errors", #W.errors == 0, W.errors[1])
P(string.format("RESULT: %d passed, %d failed", passes, fails))
