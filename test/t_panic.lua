-- Haunt 1.9.89 PANIC tests (fake engine, harness.lua): PANIC stops running + waiting scares, Haunt stays on;
-- PANIC sent from Discord or another player's board is ignored.
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra) if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end end
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local function setting(k) local f = io.open(W.base .. "haunt_settings.txt", "r"); local s = f and f:read("a") or ""; if f then f:close() end return s:match("\n" .. k .. "=(%d+)") end
local B = __BON
W.settings({ enabled = 1, allow_discord = 1, daily_free = 0, mission_on = 0, heat_on = 0, per_minute = 20, random = 1 }); W.step(2.5)
B.next_at = os.time() + 99999; B.mission = nil
-- a waiting scare (dream)
W.gm.dreaming = true; W.step(1)
local lp = logpos()
W.inbox("fx sound from=discord:Bob#1 id=5"); W.step(1.5)
check("P0 queued", since(lp):find("queued sound"), since(lp))
-- P1 PANIC from Discord / board: ignored
lp = logpos()
W.inbox("panic from=discord:Eve"); W.step(1)
W.inbox("panic from=board:Mallory"); W.step(1)
local s = since(lp)
check("P1 discord ignored", s:find("PANIC from discord:Eve ignored"), s)
check("P1 board ignored", s:find("PANIC from board:Mallory ignored"), s)
check("P1 no panic ran", not s:find("panic: every"), s)
check("P1 still waiting", W.status():find("held=1"), W.status())
-- P2 the player's PANIC: waiting scare dropped, Haunt and random stay on
lp = logpos()
W.inbox("panic from=hauntbot"); W.step(1)
s = since(lp)
check("P2 panic ran", s:find("1 waiting scare%(s%) dropped; Haunt mod stays on %(enabled=1 random=1%)"), s)
check("P2 held empty", W.status():find("held=0"), W.status())
check("P2 status enabled", W.status():find("enabled=1"), W.status())
check("P2 settings file not off", setting("enabled") ~= "0" and setting("random") ~= "0", tostring(setting("enabled")) .. "/" .. tostring(setting("random")))
-- P3 a friend's scare after PANIC is not refused as "mod is off"
W.gm.dreaming = false; W.step(40)
lp = logpos()
W.inbox("fx sound from=discord:Bob#1 id=6"); W.step(2)
s = since(lp)
check("P3 not off", not s:find("Haunt mod is off"), s)
P(string.format("RESULT: %d passed, %d failed", passes, fails))
