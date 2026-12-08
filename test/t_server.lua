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

-- B1 blocks (1.9.67): HauntBot sends "drop u<id>" / "drop g<id>"; held scares of that friend / server are dropped
W.gm.isSleep = true
W.inbox("fx sound from=discord:Bob#111 srv=999:Big_Server id=8")
W.inbox("fx sound from=discord:Cat#333 srv=999:Big_Server id=9")
W.inbox("fx sound from=discord:Ann#222 srv=555:Small id=10"); W.step(1.5)
check("B1 three held", W.status():find("held=3", 1, true), W.status():match("held=%d+"))
lp = logpos()
W.inbox("drop u111"); W.step(1.5)
check("B1 drop friend", W.status():find("held=2", 1, true) and since(lp):find("blocked friend 111: dropped 1", 1, true), since(lp))
lp = logpos()
W.inbox("drop g999"); W.step(1.5)
check("B1 drop server", W.status():find("held=1", 1, true) and since(lp):find("blocked server 999: dropped 1", 1, true), since(lp))
check("B1 other server kept", W.status():find("held_1=sound %d+ Ann %(Small%)"), W.status():match("held_1=[^\n]*"))
W.gm.isSleep = false; W.step(15)

check("no errors", #W.errors == 0, W.errors[1])
P(string.format("RESULT: %d passed, %d failed", passes, fails))
