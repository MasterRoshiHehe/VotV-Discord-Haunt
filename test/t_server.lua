-- Haunt 1.9.66+: Discord server (srv=) and blocks through the whole mod (fake engine, harness.lua).
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra) if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end end
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
W.settings({ enabled = 1, random = 0, per_minute = 20 }); W.step(2.5)

-- S1 a friend's scare: haunt.log names the server, Spook Points still keyed by the user id
local lp = logpos()
W.inbox("fx sound from=discord:Bob#111 srv=999:Big_Server id=5"); W.step(2)
local l = since(lp)
check("S1 log names server", l:find("discord:Bob#111 via Big_Server", 1, true), l)
check("S1 pool by user id", l:find("Spook Points of u111", 1, true), l)
check("S1 srv not an argument", not l:find("unknown scare") and not l:find("ignored inbox"), l)
-- S2 without srv: old HauntBot lines unchanged
lp = logpos()
W.inbox("fx sound from=discord:Ann#222 id=6"); W.step(2)
l = since(lp)
check("S2 no via without srv", l:find("discord:Ann#222:", 1, true) and not l:find(" via ", 1, true), l)
-- S3 held while asleep: status shows the server, log names it when queued and when it plays
W.gm.isSleep = true
lp = logpos()
W.inbox("fx sound from=discord:Bob#111 srv=999:Big_Server id=7"); W.step(1.5)
l = since(lp)
check("S3 queued via server", l:find("queued sound from discord:Bob#111 via Big_Server", 1, true), l)
check("S3 status held shows server", W.status():find("held_1=sound %d+ Bob %(Big Server%)"), W.status():match("held_1=[^\n]*"))
W.gm.isSleep = false
lp = logpos()
W.step(15)
l = since(lp)
check("S3 played via server", l:find("discord:Bob#111 via Big_Server:", 1, true), l)

check("no errors", #W.errors == 0, W.errors[1])
P(string.format("RESULT: %d passed, %d failed", passes, fails))
