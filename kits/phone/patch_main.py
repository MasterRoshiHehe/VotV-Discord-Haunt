# Haunt 1.9.84 phone spook + doorbell removal: in-place patch of main.lua and reactive.lua. Usage: python3 patch_main.py <Scripts dir>
import sys, os
ORIG_ONLY = set()
D = sys.argv[1]
def rw(name, fn):
    p = os.path.join(D, name); s = open(p, encoding='utf-8').read(); n = fn(s)
    if n != s:
        open(p + '.pre1984.bak', 'w', encoding='utf-8').write(s) if not os.path.exists(p + '.pre1984.bak') else None
        open(p, 'w', encoding='utf-8', newline='\n').write(n)
    print(name, 'patched' if n != s else 'unchanged')
def rep(s, a, b, count=1):
    if b.strip() and b in s: return s
    if s.count(a) == 0 and a not in ORIG_ONLY and (not b.strip()): return s   # deletion already done
    assert s.count(a) == count, (a[:80], s.count(a))
    return s.replace(a, b)
def main(s):
    s = rep(s, '''        print("[Haunt] camera.lua not loaded: " .. tostring(m) .. "\\n")
    end
end
''', '''        print("[Haunt] camera.lua not loaded: " .. tostring(m) .. "\\n")
    end
end
-- 1.9.84 the phone spook (phone.lua, docs/PHONE.md): the control room desk phone rings, outcomes when they answer.
do
    local ok, m = pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\\\/])") or "") .. "phone.lua")
    if ok and type(m) == "table" then
        HAUNT_PHONE = m
        for _, d in ipairs(m.DEFS) do DEFS[#DEFS + 1] = d end
    else
        HAUNT_PHONE = nil
        print("[Haunt] phone.lua not loaded: " .. tostring(m) .. "\\n")
    end
end
''')
    s = rep(s, '''    for _, n in ipairs(HAUNT_SIKKE.ORDER2) do SCARE_ORDER[#SCARE_ORDER + 1] = n; SCARE_LABEL[n] = HAUNT_SIKKE.LABEL[n] end
end
''', '''    for _, n in ipairs(HAUNT_SIKKE.ORDER2) do SCARE_ORDER[#SCARE_ORDER + 1] = n; SCARE_LABEL[n] = HAUNT_SIKKE.LABEL[n] end
end
if HAUNT_PHONE then   -- 1.9.84 the phone, after every earlier number
    for _, n in ipairs(HAUNT_PHONE.ORDER) do SCARE_ORDER[#SCARE_ORDER + 1] = n; SCARE_LABEL[n] = HAUNT_PHONE.LABEL[n] end
end
''')
    s = rep(s, '''if not HAUNT_CAM then
    for _, n in ipairs({ "cam_watcher", "cam_lens" }) do''', '''-- 1.9.84 the phone (phone.lua). run_free: a scare run by the phone itself (no charge, no cooldown; its own rules
-- still refuse it), as fnaf payoffs call scares.
if HAUNT_PHONE then
    local CTRL = { noise_tap = true, noise_unleash = true, noise_end = true, lurker_now = true, lurker_end = true, phone = true, phone_info = true }
    local function free_ok(n)
        local e = EFFECTS[n]
        if not e or CTRL[n] or DISCORD_ONLY[n] or (e.cost or 0) <= 0 or e.plain then return false end
        if n:find("^tease_") or n:find("^payoff_") or n:find("^spook_") or n:find("^noise_") or n:find("_t_") or n:find("^radar_") then return false end
        if S["fx_" .. n] == nil or S["fx_" .. n] == 0 then return false end
        return true
    end
    local okp, ep = pcall(HAUNT_PHONE.init, { S = S, log = log, valid = valid, asset = asset, camera = camera, around = around, gps = gps, player = player,
        after = after, feet_z = feet_z, dist = dist, loc = loc, gamemode = gamemode, play_at = play_at, blocked = blocked,
        spawn_facing = function(...) return spawn_facing(...) end, figure_setup = function(...) return figure_setup(...) end,
        lamps_set = lamps_set, lights_busy = function() return lights_busy end, lights_take = function(g) lights_busy = g end,
        lights_restore = function(why) lights_restore(why) end,
        power_busy = function() return power_busy ~= nil end,
        power_cut = function(t)   -- as fnaf.lua's: only the light channel, rooms saved; its timer restores only its own cut
            local g = gamemode()
            if not g then return false, "no gamemode" end
            if power_busy ~= nil then return false, "power is already cut" end
            if not g.usesp_light then return false, "base lights are already switched off on the power panel" end
            local rooms = {}
            for _, lr in ipairs(FindAllOf("trigger_lightRoot_C") or {}) do if valid(lr) then rooms[#rooms + 1] = { lr, lr.isActive } end end
            local mine = { light = true, rooms = rooms }
            power_busy = mine
            FXF.panel_light(g, false)
            after(t, function() if power_busy == mine then power_restore("timer") end end)
            return true, string.format("base lights power cut for %.0f s (%d rooms saved)", t, #rooms), mine
        end,
        email = function(topic, text, from) return fx_email(topic, text, from) end, breath = function() return fx_breath(false) end,
        knock = function() return FXF.knock(false) end, stalker = function() return FXF.stalker(false) end, sting = function() return fx_sting() end,
        pool_only = function(n) return MORE ~= nil and MORE.POOL[n] == true end, free_ok = free_ok,
        run_free = function(n, why)
            if not free_ok(n) then return false, n .. " is off or not a scare" end
            local b = blocked()
            if b then return false, b end
            local ok, done, msg = pcall(EFFECTS[n].run, {}, false)
            if not ok then log("ERROR in " .. n .. " (" .. tostring(why) .. "): " .. tostring(done)); return false, "error" end
            if done then log(string.format("%s ran %s for free: %s", tostring(why), n, tostring(msg))) end
            return done, msg
        end }, EFFECTS)
    if not okp then log("phone.lua init failed: " .. tostring(ep)); HAUNT_PHONE = nil end
end
if not HAUNT_PHONE and not EFFECTS.phone then
    EFFECTS.phone = { cost = 0, cd = 0, run = function() return false, "not usable now: phone.lua did not start (see haunt.log)" end }
end
if not HAUNT_CAM then
    for _, n in ipairs({ "cam_watcher", "cam_lens" }) do''')
    s = rep(s, '''    if HAUNT_CAM then pcall(HAUNT_CAM.stop, why) end   -- 1.9.74
    hunt_busy = false''', '''    if HAUNT_CAM then pcall(HAUNT_CAM.stop, why) end   -- 1.9.74
    if HAUNT_PHONE then pcall(HAUNT_PHONE.stop, why) end   -- 1.9.84
    hunt_busy = false''')
    s = rep(s, '''    if HAUNT_CAM then pcall(HAUNT_CAM.stop, why) end   -- 1.9.74
    if FXF.where then pcall(FXF.where.forget) end''', '''    if HAUNT_CAM then pcall(HAUNT_CAM.stop, why) end   -- 1.9.74
    if HAUNT_PHONE then pcall(HAUNT_PHONE.stop, why) end   -- 1.9.84
    if FXF.where then pcall(FXF.where.forget) end''')
    s = rep(s, '''    if HAUNT_CAM then pcall(HAUNT_CAM.status, f) end   -- 1.9.74 cameras=<n> <on>, feed=, armed_cam=
''', '''    if HAUNT_CAM then pcall(HAUNT_CAM.status, f) end   -- 1.9.74 cameras=<n> <on>, feed=, armed_cam=
    if HAUNT_PHONE then pcall(HAUNT_PHONE.status, f) end   -- 1.9.84 phone=<outcome> <s left>
''')
    s = rep(s, '''if HAUNT_CAM then for _, t in ipairs(HAUNT_CAM.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.74 camera spooks
''', '''if HAUNT_CAM then for _, t in ipairs(HAUNT_CAM.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.74 camera spooks
if HAUNT_PHONE then for _, t in ipairs(HAUNT_PHONE.TESTS) do TESTS[#TESTS + 1] = t end end   -- 1.9.84 the phone
''')
    s = rep(s, '''if HAUNT_CAM and HAUNT_CAM.BOT_NAME then for k, v in pairs(HAUNT_CAM.BOT_NAME) do FM.BOT_NAME[k] = v end end   -- 1.9.74
''', '''if HAUNT_CAM and HAUNT_CAM.BOT_NAME then for k, v in pairs(HAUNT_CAM.BOT_NAME) do FM.BOT_NAME[k] = v end end   -- 1.9.74
if HAUNT_PHONE and HAUNT_PHONE.BOT_NAME then for k, v in pairs(HAUNT_PHONE.BOT_NAME) do FM.BOT_NAME[k] = v end end   -- 1.9.84
''')
    s = rep(s, '''    elseif k:find("^radar_") then return "t_radar"   -- 1.9.73
''', '''    elseif k:find("^radar_") then return "t_radar"   -- 1.9.73
    elseif k:find("^ph_") then return "t_phone"   -- 1.9.84
''')
    s = rep(s, '''    page("t_radar", "Radar dots", true)   -- 1.9.73
''', '''    page("t_radar", "Radar dots", true)   -- 1.9.73
    page("t_phone", "Phone spook", true)   -- 1.9.84
''')
    s = rep(s, '''"t_fnaf", "t_radar", "t_other" }) do link("tune"''', '''"t_fnaf", "t_radar", "t_phone", "t_other" }) do link("tune"''')
    s = rep(s, '''or (HAUNT_SIKKE and HAUNT_SIKKE.busy())
        D.parked = timers''', '''or (HAUNT_SIKKE and HAUNT_SIKKE.busy()) or (HAUNT_PHONE and HAUNT_PHONE.busy())
        D.parked = timers''')
    # doorbell out of scare 13 (user 2026-12-10)
    s = rep(s, '''-- Knocking or the doorbell at a door (any door_C within 30 m, it only plays sounds there).''', '''-- Knocking at a door (any door_C within 30 m, it only plays sounds there). 1.9.84: no doorbell any more (user 2026-12-10).''')
    s = rep(s, '''    local kind = fixed and 1 or math.random(1, 3)
    if kind == 3 then
        play_at(BELLS[math.random(#BELLS)], at, 1, fixed)
        return true, string.format("doorbell at a door %.0f m away", bd / 100)
    end
''', '''    local kind = fixed and 1 or math.random(1, 2)
''')
    s = rep(s, '''local BELLS = { FX .. "doorbell1.doorbell1", FX .. "doorbell2.doorbell2", FX .. "doorbell3.doorbell3", FX .. "doorbell4.doorbell4" }
''', '')
    s = rep(s, '''    knock = "Knocking or the doorbell",''', '''    knock = "Knocking at a door",''')
    import re
    s = re.sub(r'local VERSION = "haunt 1\.9\.8[0-3]"', 'local VERSION = "haunt 1.9.84"', s)
    return s
def reactive(s):
    s = rep(s, '''local BELLS = { FX .. "doorbell1.doorbell1", FX .. "doorbell2.doorbell2", FX .. "doorbell3.doorbell3", FX .. "doorbell4.doorbell4" }
''', '')
    s = rep(s, '-- 2-4 knocks (or a door hit, or the doorbell) at the nearest door_C', '-- 2-4 knocks (or a door hit; 1.9.84 no doorbell, user 2026-12-10) at the nearest door_C')
    s = rep(s, ', 3 rounds (bell: 2); round 3', ', 3 rounds; round 3')
    s = rep(s, '    local kind = fixed and 1 or math.random(1, 3)\n    local opened0', '    local kind = fixed and 1 or math.random(1, 2)\n    local opened0')
    s = rep(s, 'local round, rounds_max, t0, next_round, d_round = 0, kind == 3 and 2 or 3, os.clock(), 0, bd', 'local round, rounds_max, t0, next_round, d_round = 0, 3, os.clock(), 0, bd')
    s = rep(s, '''        if kind == 3 then
            spawn(BELLS[math.random(#BELLS)], at, louder)
        else
            local bang''', '''        do
            local bang''')
    s = rep(s, 'round, kind == 3 and "bell" or "knocks", d_round', 'round, "knocks", d_round')
    s = rep(s, 'louder if ignored, stops if they come", kind == 3 and "doorbell" or "knocks", bd / 100)', 'louder if ignored, stops if they come", "knocks", bd / 100)')
    assert 'BELLS' not in s and 'doorbell"' not in s
    return s
rw('main.lua', main)
rw('reactive.lua', reactive)
