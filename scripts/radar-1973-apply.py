# Haunt 1.9.73 radar dots (step a): patches main.lua, sikke.lua, interference.lua, deploy.ps1, CHANGELOG.md in place.
# Usage: python3 -I apply_1973.py <Haunt root>. Refuses if any anchor is missing or not unique (nothing written then).
import sys, os, shutil
root = sys.argv[1]
def P(*a): return os.path.join(root, *a)
edits = {}
def rep(path, old, new, count=1):
    s = edits.get(path)
    if s is None: s = open(path, encoding='utf-8', newline='').read()
    n = s.count(old)
    if n != count: sys.exit(f"ANCHOR {n}x (want {count}) in {path}: {old[:80]!r}")
    edits[path] = s.replace(old, new)
nl = '\r\n' if '\r\n' in open(P('mod','Scripts','main.lua'), encoding='utf-8', newline='').read(4000) else '\n'
def L(*lines): return nl.join(lines)
main = P('mod','Scripts','main.lua')
rep(main, 'local VERSION = "haunt 1.9.72"', 'local VERSION = "haunt 1.9.73"')
rep(main, L('    gps():FinishSpawningActor(a, tr)', '    if not valid(a) then return nil, "spawn failed" end', '    return a', 'end'),
          L('    gps():FinishSpawningActor(a, tr)', '    if not valid(a) then return nil, "spawn failed" end',
            '    if FXF.radar then pcall(FXF.radar.attach_class, a, path) end   -- 1.9.73 radar dots: the game\'s figures (radar.lua)',
            '    return a', 'end'))
rep(main, '-- 1.9.27 stakes (stakes.lua, docs/STAKES.md Revision 2 idea 1)',
          L('-- 1.9.73 radar dots (radar.lua, docs/RADAR-SPOOKS.md): spooks\' own actors get the game\'s comp_radarPoint_C.',
            'do',
            '    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\\\/])") or "") .. "radar.lua")',
            '    if ok and type(m) == "table" then',
            '        local ok2, e2 = pcall(m.init, { S = S, log = log, safe = safe, valid = valid, asset = asset, camera = camera,',
            '            player = player, gps = gps }, DEFS, EFFECTS)',
            '        if ok2 then FXF.radar = m else print("[Haunt] radar.lua init failed: " .. tostring(e2) .. "\\n") end',
            '    else print("[Haunt] radar.lua not loaded: " .. tostring(m) .. "\\n") end',
            'end',
            '-- 1.9.27 stakes (stakes.lua, docs/STAKES.md Revision 2 idea 1)'))
rep(main, 'if FXF.paused then for _, t in ipairs(FXF.paused.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.63 glitched pause tests',
          L('if FXF.paused then for _, t in ipairs(FXF.paused.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.63 glitched pause tests',
            'if FXF.radar then for _, t in ipairs(FXF.radar.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.73 radar dot test'))
rep(main, '    elseif k:find("^pause_") then return "c_pause"   -- 1.9.63',
          L('    elseif k:find("^pause_") then return "c_pause"   -- 1.9.63',
            '    elseif k:find("^radar_") then return "t_radar"   -- 1.9.73'))
rep(main, '    page("t_other", "Other", true)',
          L('    page("t_radar", "Radar dots", true)   -- 1.9.73', '    page("t_other", "Other", true)'))
rep(main, '"t_night", "t_fnaf", "t_other" }) do link("tune", id, P[id].title) end',
          '"t_night", "t_fnaf", "t_radar", "t_other" }) do link("tune", id, P[id].title) end')
sk = P('mod','Scripts','sikke.lua')
old = '    if not ok or not H.valid(comp) then pcall(function() a:K2_DestroyActor() end); return nil, "AddComponentByClass failed" end'
rep(sk, old, L(old, '    if HAUNT_RADAR then pcall(HAUNT_RADAR.attach, a, "Sikke (" .. tostring(tag or "?") .. ")") end   -- 1.9.73 radar dot, gone with the body'))
it = P('mod','Scripts','interference.lua')
old = L('    local a, kind = spawn_figure(at, cam)', '    if not a then return false, kind end')
rep(it, old, L(old, '    if HAUNT_RADAR then pcall(HAUNT_RADAR.attach, a, "scare 42 figure") end   -- 1.9.73 radar dot, gone with the figure'))
dp = P('scripts','deploy.ps1')
s = open(dp, encoding='utf-8', newline='').read(); dnl = '\r\n' if '\r\n' in s else '\n'
old = "        Copy-Item (Join-Path $src 'Scripts\\paused.lua') (Join-Path $dst 'Scripts\\paused.lua') -Force   # 1.9.63"
rep(dp, old, old + dnl + "        Copy-Item (Join-Path $src 'Scripts\\radar.lua') (Join-Path $dst 'Scripts\\radar.lua') -Force   # 1.9.73")
cl = P('CHANGELOG.md')
s = open(cl, encoding='utf-8', newline='').read(); cnl = '\r\n' if '\r\n' in s else '\n'
rep(cl, '# Changelog' + cnl + cnl + '## 1.9.72', cnl.join(['# Changelog', '', '## 1.9.73',
  '- **Spooks show up on the base radar.** Sikke, the tall figure and the game\'s shadow figures, ghosts and other',
  '  creatures Haunt brings in now get a red dot on the control-room radar while they are there (the game\'s own radar',
  '  dot, the same one creatures and UFOs have). Gone when they are. Never sets off the radar alarm.',
  '- Haunt menu (F7) > Debug > Scare tuning > Radar dots: switch them off, and a safety limit for how long a dot can stay.',
  '- Test: a dot that circles you for a minute.', '', '## 1.9.72']))
for path, s in edits.items():
    shutil.copy2(path, path + '.pre1973.bak') if not os.path.exists(path + '.pre1973.bak') else None
    open(path, 'w', encoding='utf-8', newline='').write(s)
    print('patched', path)
