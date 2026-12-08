-- Haunt 1.9.63 glitched pause (paused.lua) through the whole mod (fake engine, harness.lua).
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra) if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end end
local function logpos() return #W.hlog() end
local function since(pos) return W.hlog():sub(pos + 1) end
local lib = StaticFindObject("/Game/main/lib.Default__lib_C")
local gm = W.gm
gm.activeEvents = 0
local ticker = obj({})
lib.setEvent = function(self, on, amb, s) gm.activeEvents = gm.activeEvents + (on and 1 or -1); W.last_sender = s end
local text = obj({ txt = "Paused" })
text.SetRenderTransform = function(self, t) self.tr = t end
text.SetColorAndOpacity = function(self, c) self.col = c end
text.SetText = function(self, s) self.txt = s end
local menu = obj({ vis = false, text_name = text, entered = 0 })
menu.mainText = { ToString = function() return "Paused" end }
menu.IsVisible = function(self) return self.vis end
menu.setMainText = function(self) text.txt = "Paused" end
menu.enterPause = function(self) self.entered = self.entered + 1; text.txt = "Paused" end
gm.pause_mainMenu = menu
local ff = FindFirstOf
function FindFirstOf(c) if c == "ticker_paused_C" then return ticker end return ff(c) end
W.settings({ enabled = 1, random = 0, per_minute = 20 }); W.step(2.5)

check("P1 module loaded", W.hlog():find("loaded %(paused.lua%)"), nil)
check("P1 settings logged", W.hlog():find("paused: settings: glitch on"), nil)
local lp = logpos()
W.inbox("test pause_event"); W.step(4)
check("P2 event up", gm.activeEvents == 1 and W.last_sender == ticker, gm.activeEvents .. " " .. since(lp))
menu.vis = true; W.step(1)
lp = logpos(); W.inbox("test sound"); W.step(1)
check("P2 scares wait while menu open", not since(lp):find("sound from test:") or since(lp):find("paused"), since(lp))
W.step(31)
check("P2 event down after 30 s", gm.activeEvents == 0, gm.activeEvents)
check("P2 menu re-entered", menu.entered >= 1, menu.entered)
menu.vis = false; W.step(1)
W.inbox("test pause_glitch"); W.step(4)
menu.vis = true
local n = 0
for i = 1, 100 do W.step(0.05); if text.txt ~= "Paused" then n = n + 1 end end
check("P3 title glitches", n > 5 and text.tr ~= nil, n)
menu.vis = false; W.step(1)
W.inbox("test pause_event"); W.step(4)
check("P4 up", gm.activeEvents == 1, gm.activeEvents)
W.inbox("panic"); W.step(2)
check("P4 PANIC lowers", gm.activeEvents == 0, gm.activeEvents)
gm.isSleep = true; W.inbox("test pause_event"); W.step(4)
check("P5 never while asleep", gm.activeEvents == 0, gm.activeEvents)
gm.isSleep = false; W.step(31)
menu.vis = true; W.step(0.5)
check("P6 grace", HAUNT_PAUSE_GRACE() == true, nil)
menu.vis = false; W.step(3)
check("P6 grace off", HAUNT_PAUSE_GRACE() == false, nil)
check("no errors", #W.errors == 0, W.errors[1])
P(string.format("RESULT: %d passed, %d failed", passes, fails))
