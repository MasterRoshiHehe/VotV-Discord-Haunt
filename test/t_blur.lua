-- Haunt 1.9.76 stuck screen blur tests (fake engine, harness.lua). Run against old code to reproduce, new code to verify.
-- Fake ticker_lightsanity as in the dumps: scare() = PlayFromStart of TL_scareAnim; only the timeline's Update writes
-- dynmat "scare"; Finished writes nothing. A timeline that stops early leaves "scare" where it was.
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra) if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end end
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end

local LEN = 1.5   -- fake curve: 0 -> 1 at 0.3 s -> 0 at LEN
local params = { scare = 0, sanity = 0.3 }
local tl = obj({ playing = false, t0 = 0, frozen = false })
tl.IsPlaying = function(self) return self.playing end
tl.Stop = function(self) self.playing = false end
local dynmat = obj({})
dynmat.K2_GetScalarParameterValue = function(self, n) return params[n] or 0 end
dynmat.SetScalarParameterValue = function(self, n, v) params[n] = v end
local ls = obj({ TL_scareAnim = tl, dynmat = dynmat, rule_entities = true, sanity = 1, scares = 0 })
ls.scare = function(self, sub) self.scares = self.scares + 1; self.sanity = self.sanity - sub; tl.playing = true; tl.t0 = W.sim end
W.gm.obj_tickerInsanity = ls
local ff = FindFirstOf
function FindFirstOf(cls) if cls == "ticker_lightsanity_C" then return ls end return ff(cls) end
-- the timeline's tick (Update -> SetScalarParameterValue scare)
W.loops[#W.loops + 1] = { ms = 50, acc = 0, fn = function()
    if not tl.playing or tl.frozen or W.paused then return end
    local e = W.sim - tl.t0
    if e >= LEN then params.scare = 0; tl.playing = false; return end
    params.scare = e < 0.3 and e / 0.3 or (LEN - e) / (LEN - 0.3)
end }
local function sting() return __EFFECTS.sting.run() end
local function reset() params.scare = 0; tl.playing = false; tl.frozen = false; W.paused = false end

W.settings({ enabled = 1 }); W.step(2.5)

-- B1 a normal pulse ends at 0 by itself; the watchdog does nothing
reset(); local p = logpos()
sting(); W.step(0.5)
check("B1 pulse is on", params.scare > 0.5, params.scare)
W.step(12)
check("B1 back to 0", params.scare == 0, params.scare)
check("B1 watchdog quiet", not since(p):find("blur watchdog"), since(p))

-- B2 the timeline stops mid-pulse (cut short): "scare" stays on -> watchdog puts it back after blur_reset_s (8)
reset(); p = logpos()
sting(); W.step(0.4); tl.playing = false   -- stopped early, Update never reaches the end
local stuck = params.scare
check("B2 stuck value is on", stuck > 0.5, stuck)
W.step(5)
check("B2 still on before the limit", params.scare == stuck, params.scare)
W.step(5)
check("B2 cleared after the limit", params.scare == 0, params.scare)
check("B2 logged with numbers", since(p):find("blur watchdog: screen pulse still at 0%.%d%d") ~= nil, since(p))
check("B2 sanity param untouched", params.sanity == 0.3, params.sanity)

-- B3 timeline frozen while "playing" (its tick never comes back): cleared after 3x the limit, timeline stopped
reset(); p = logpos()
sting(); W.step(0.4); tl.frozen = true
W.step(12)
check("B3 waits while it says playing", params.scare > 0.5, params.scare)
W.step(14)
check("B3 cleared after 3x", params.scare == 0 and not tl.playing, params.scare)

-- B4 paused game: never touched while paused, cleared after
reset()
sting(); W.step(0.4); tl.playing = false; W.paused = true
W.step(15)
check("B4 kept while paused", params.scare > 0.5, params.scare)
W.paused = false; W.step(1)
check("B4 cleared after unpause", params.scare == 0, params.scare)

-- B5 restores the value from before Haunt's pulse (not a hard 0)
reset(); params.scare = 0.1
sting(); W.step(0.4); tl.playing = false
W.step(10)
check("B5 back to the old value", math.abs(params.scare - 0.1) < 1e-6, params.scare)

-- B6 two pulses close together (Sikke: seen, then SHOCK): timer counts from the last one
reset()
sting(); W.step(5); sting(); W.step(0.4); tl.playing = false
W.step(6)
check("B6 not before 8 s after the last pulse", params.scare > 0.5, params.scare)
W.step(3)
check("B6 cleared", params.scare == 0, params.scare)

-- B7 setting 0 = off
reset(); W.settings({ blur_reset_s = 0 }); W.step(2.5)
sting(); W.step(0.4); tl.playing = false
W.step(20)
check("B7 off leaves it", params.scare > 0.5, params.scare)
W.settings({ blur_reset_s = 8 }); W.step(2.5); reset()

-- B8 the figure / Sikke paths go through the same pulse (the game's ticker, counted)
local n = ls.scares
check("B8 pulse() uses the game's ticker", HAUNT_BLUR and HAUNT_BLUR.pulse("t") and ls.scares == n + 1, ls.scares)

check("no errors", #W.errors == 0, W.errors[1])
P(string.format("RESULT: %d passed, %d failed", passes, fails))
