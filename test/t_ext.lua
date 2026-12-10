-- Haunt F7 pages for other mods (JeepFix). Run: lua5.4 harness.lua <scripts> t_ext.lua
local P = W.print or print
local fails, passes = 0, 0
local function check(name, cond, extra)
    if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local FM = __FM
FM.draw = function() end
local function rd(n) local f = io.open(W.base .. n, "r"); if not f then return nil end local s = f:read("a"); f:close(); return s end
local function wr(n, s) local f = assert(io.open(W.base .. n, "w")); f:write(s); f:close() end
local function find_link(title) for i, r in ipairs(FM.pages.top.rows) do if r.go and r.label == title then return i, r end end end

-- no JeepFix files: no page
os.remove(W.base .. "jeepfix_menu.txt"); os.remove(W.base .. "jeepfix_settings.txt")
FM.pages = nil; FM.ext = {}
FM.toggle(); FM.toggle()
check("no menu file = no link", find_link("Jeep (JeepFix)") == nil)

-- JeepFix 1.0.2's menu file (as its write_menu makes it)
wr("jeepfix_menu.txt", table.concat({
    "# JeepFix 1.0.2 rows for Haunt's F7 menu (rewritten at every game start)", "title=Jeep (JeepFix)",
    "enabled|JeepFix on|tog|1|0|1|1", "hide_body|Hide the ATV inside the jeep|tog|1|0|1|1",
    "seat_down|Driver view: down (cm)|num|25|-20|60|1", "sway|View sway on bumps (cm, game 25)|num|5|0|25|1" }, "\n") .. "\n")
wr("jeepfix_settings.txt", "# x\nenabled=1\nhide_body=1\nseat_down=30\nsway=5\n")
FM.pages = nil; FM.ext = {}
FM.toggle()
local i, link = find_link("Jeep (JeepFix)")
check("link on top page", link ~= nil)
local dbg; for j, r in ipairs(FM.pages.top.rows) do if r.go == "debug" then dbg = j end end
check("link before Debug", i and dbg and i < dbg)
FM.go(link.go)
local pg = FM.cur()
check("page rows", #pg.rows == 5 and pg.rows[1].back)
check("value from settings file", FM.row_text(pg.rows[4]) == "Driver view: down (cm):  30", FM.row_text(pg.rows[4]))
check("toggle text", FM.row_text(pg.rows[2]) == "JeepFix on:  ON")
pg.sel = 4; FM.right(); FM.right()
check("raise writes file", (rd("jeepfix_settings.txt") or ""):find("seat_down=32", 1, true) ~= nil, rd("jeepfix_settings.txt"))
FM.left()
check("lower", (rd("jeepfix_settings.txt") or ""):find("seat_down=31", 1, true) ~= nil)
pg.sel = 2; FM.press()
check("toggle off", (rd("jeepfix_settings.txt") or ""):find("enabled=0", 1, true) ~= nil and FM.row_text(pg.rows[2]) == "JeepFix on:  off")
pg.sel = 5; for _ = 1, 40 do FM.left() end
check("clamped at min", (rd("jeepfix_settings.txt") or ""):find("sway=0", 1, true) ~= nil)
pg.sel = 1; FM.left()
check("left on Back goes back", FM.cur() == FM.pages.top)
-- file edited outside: re-read on next open
FM.toggle()
wr("jeepfix_settings.txt", "seat_down=44\n")
FM.toggle()
check("re-read on open", FM.row_text(FM.pages["x_jeepfix"].rows[4]) == "Driver view: down (cm):  44")
check("draw text ok", pcall(FM.text))
P(string.format("t_ext: %d passed, %d failed", passes, fails))
if fails > 0 then os.exit(1) end
