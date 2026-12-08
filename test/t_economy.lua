-- Haunt 1.9.61 economy: heat prices, free mission scare, mission paid when a queued scare plays, overflow, pair on free
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra) if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end end
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local B, PO, H = __BON, __POOLS, __FXF.heat
W.settings({ enabled = 1, allow_discord = 1, daily_free = 0, mission_on = 1, heat_on = 1, per_minute = 20 }); W.step(2.5)
B.next_at = os.time() + 99999; B.mission = nil
__EFFECTS.sound.cost = 4
local function heat(v) H.add(-200, "t"); if v > 0 then H.add(v, "t") end end
local function bal(k) if not PO[k] then return 10 end return __FXF.wal_now(PO[k]).b end
local function send(line) W.inbox(line); W.step(1.5) end
local function cool() W.step(125) end
-- T1 calm: 4 -> 3
heat(0)
send("fx sound from=discord:Bob#1")
check("T1 calm price 3", bal("u1") == 7, bal("u1"))
check("T1 msg calm", W.hlog():find("player is calm: 3 instead of 4"), nil)
-- T2 hot: 4 -> 6, status shows 6
cool(); heat(80); W.step(6)
check("T2 status cost 6", W.status():find("\ncost_sound=6\n"), W.status():match("cost_sound=%d+"))
check("T2 status heat_price 150", W.status():find("heat_price=150"), nil)
send("fx sound from=discord:Bob#1")
check("T2 hot price 6", bal("u1") == 1, bal("u1"))
-- T3 not enough when hot
cool(); heat(80)
local lp = logpos(); send("fx sound from=discord:Bob#1")
check("T3 refused, needs 6", since(lp):find("it needs 6"), since(lp))
-- T4 mission scare free (calm 3 <= 4) + reward 2, wallet 1 -> 3
cool(); heat(0)
B.mission = { id = 99, text = "test", till = os.time() + 900, pay = 2, check = function() return true end, n = 1 }
lp = logpos(); send("fx sound from=discord:Bob#1")
check("T4 free + reward", bal("u1") == 3, bal("u1"))
check("T4 mission done", B.mission == nil and B.done and B.done.pay == 2, since(lp))
-- T5 mission scare bigger than free part: hot 6, 4 free, pays 2; wallet 3 -> 1 -> +2 = 3
cool(); heat(80)
B.mission = { id = 98, text = "test", till = os.time() + 900, pay = 2, check = function() return true end, n = 2 }
send("fx sound from=discord:Bob#1")
check("T5 6 with 4 free", bal("u1") == 3, bal("u1"))
-- T6 full wallet: reward goes past the wallet size
cool(); heat(0)
PO.u1.b = 10
B.mission = { id = 97, text = "test", till = os.time() + 900, pay = 3, check = function() return true end, n = 3 }
send("fx sound from=discord:Bob#1")
check("T6 overflow 13", bal("u1") == 13, bal("u1"))
-- T7 queued while asleep: no pay at queue, paid when it plays
cool(); heat(0)
B.mission = { id = 2, text = "asleep", till = os.time() + 900, pay = 3, check = function() local g = W.gm; return g.isSleep or g.dreaming end, n = 4 }
setmetatable(W.gm, nil); W.gm.isSleep = true; setmetatable(W.gm, getmetatable(W.player))
PO.u2 = nil
lp = logpos(); send("fx sound from=discord:Ann#2")
check("T7 queued, mission open", B.mission ~= nil and bal("u2") == 10, since(lp))
setmetatable(W.gm, nil); W.gm.isSleep = false; setmetatable(W.gm, getmetatable(W.player))
W.step(15)
check("T7 paid on play (10 free +3)", bal("u2") == 13 and B.mission == nil, tostring(bal("u2")) .. " " .. since(lp))
-- T8 free scare of the day gives no teamwork bonus
cool(); heat(0); B.mission = nil
W.settings({ daily_free = 1 }); W.inbox("reload"); W.step(1.5)
PO.u3 = nil; PO.u4 = nil
lp = logpos(); send("fx sound from=discord:Cid#3")
__EFFECTS.email.cost = 1
send("fx email from=discord:Dee#4")
check("T8 no teamwork on free scare", not since(lp):find("pair"), since(lp))
-- T9 migration balance 3: mission_pay 1 -> 1.5
local f = io.open(W.base .. "haunt_settings.txt"); local txt = f:read("a"); f:close()
txt = txt:gsub("balance=%d", "balance=3"):gsub("mission_pay=[%d%.]+", "mission_pay=1")
f = io.open(W.base .. "haunt_settings.txt", "w"); f:write(txt); f:close()
lp = logpos(); W.inbox("reload"); W.step(1.5)
check("T9 migration", since(lp):find("mission_pay=1.50x"), since(lp))
check("T9 status mission_free", W.status():find("mission_free=4"), nil)
-- T10 big scares half price: base 8 -> 4 (uneasy heat keeps it), calm -> 3; status shows it
B.mission = nil; __EFFECTS.sound.cost = 8; cool(); heat(40); W.step(6)
check("T10 status 8 -> 4 at uneasy", W.status():find("\ncost_sound=4\n"), W.status():match("cost_sound=%d+"))
PO.u5 = nil; lp = logpos(); send("fx sound from=discord:Eve#5")
check("T10 paid 4", bal("u5") == 6, tostring(bal("u5")) .. since(lp))
check("T10 msg", since(lp):find("big scare half price: 4 instead of 8"), since(lp))
cool(); heat(0); W.step(6)
check("T10 calm 8 -> 4 -> 3", W.status():find("\ncost_sound=3\n"), W.status():match("cost_sound=%d+"))
__EFFECTS.sound.cost = 5; W.step(6)
check("T10 5 -> 3 -> 2 calm", W.status():find("\ncost_sound=2\n"), W.status():match("cost_sound=%d+"))
-- T11 paused: x3 regen (600 s per point -> 200 s); playing: normal
__EFFECTS.sound.cost = 4
PO.u6 = { b = 5, at = os.time(), v = 0, day = "-" }
W.paused = true; W.step(205); W.paused = false
check("T11 paused x3: +1 in 205 s", bal("u6") == 6, bal("u6"))
PO.u7 = { b = 5, at = os.time(), v = 0, day = "-" }
W.step(205)
check("T11 playing x1: +0 in 205 s", bal("u7") == 5, bal("u7"))
-- T12 closed 20 min: x4 -> 8 points instead of 2 (as at game start: wallet loaded, status runs first)
PO.u8 = { b = 1, at = os.time() - 1200, at0 = os.time() - 1200, v = 0, day = "-" }
__FXF.lastrun0 = os.time() - 1200; __FXF.load_t = os.time()
B.pt = nil; lp = logpos(); W.step(2.5)
check("T12 closed x4", bal("u8") == 9, tostring(bal("u8")) .. since(lp))
P(string.format("RESULT: %d passed, %d failed", passes, fails))
