-- Haunt 1.9.55: where the player is and what they are doing, for friends who don't watch the stream
-- (user 2026-12-06). Written into haunt_status.txt as gtime= / where= / doing= / weather=; HauntBot shows them in
-- /haunt-status, the Player board and its Discord status. Plain reads of game variables, at most once every 1.5 s;
-- the room and satellite lists are found once per level (FindAllOf), never per tick.
-- Sources (game dumps, build CL-18319896):
--  time      mainGamemode.daynightCycle.timeZ (X hour, Y minute, Z day), weather .rain (>=1 storm) / .thickFog
--  room      indoorAmbienceMaster_C.currentRoom / isOutside (the game's own indoor-sound system, the camera's room);
--            room names placed in the main map: base, base_bedroom, base_breakroom, base_closet, base_console,
--            base_security, base_servers, base_storage, base_vents, basement, sub_basement, backroom, bunker,
--            bunkhouse, cave, cultVillage_barn, cultVillage_church, deer, dish, killshed, mountainTunnel, rift,
--            windturbine, wineCellar
--  outside   nearest satellite dish_C.nameDish (Bravo..Yankee), else the nearest named building, else the woods
--  level     GameplayStatics.GetCurrentLevelName (lib_C.loadLevel list: caves, void, dimensions, tutorial, Halloween)
--  doing     mainPlayer_C: dead, isRagdoll, isWakingUp, isBurning, activeInterface (which screen), atv, sittingOn,
--            ladder, isClimbing, inWater/underwaterPlayer, noclip, holdingObjectName_main, grabbing_actor, grabsHeavy,
--            isRunning, input_crouch, equipped_*; gamemode isSleep/dreaming; GameplayStatics.IsGamePaused
local M = {}
M.DEFS = {
    { key = "where_on", label = "Friends see time, place, activity", kind = "tog", def = 1 },
}
local H, S
local C = { t = -10, gtime = "", where = "", doing = "", weather = "", lvl = nil, vols = nil, dishes = nil, base = nil, scan_t = -100 }

local ROOM = {
    base = "in the base", base_bedroom = "in the base bedroom", base_breakroom = "in the base break room",
    base_closet = "in the base closet", base_console = "in the base computer room", base_security = "in the base security room",
    base_servers = "in the base server room", base_storage = "in the base storage room", base_vents = "in the base vents",
    basement = "in the base basement", sub_basement = "in the sub-basement", backroom = "in the backrooms",
    bunker = "in the bunker", bunkhouse = "in the bunkhouse", cave = "in a cave", cultVillage_barn = "in the cult village barn",
    cultVillage_church = "in the cult village church", deer = "in the deer shack", killshed = "in the kill shed",
    mountainTunnel = "in the mountain tunnel", rift = "in the rift", windturbine = "in the wind turbine", wineCellar = "in the wine cellar",
}
local NEAR = {   -- outdoors within NEAR_M of one of these rooms' volumes
    bunker = "the bunker", bunkhouse = "the bunkhouse", cave = "a cave entrance", cultVillage_barn = "the cult village",
    cultVillage_church = "the cult village", deer = "the deer shack", killshed = "the kill shed", mountainTunnel = "the mountain tunnel",
    rift = "the rift", windturbine = "a wind turbine", wineCellar = "the wine cellar",
}
local LEVEL = {
    sl_caves = "in the caves", tutorial3 = "in the tutorial", sl_woid = "in the void", sl_poopDim = "in the toilet dimension",
    sl_alexpdim = "in the skull dimension", sl_place = "in 'the place' dimension", sl_goop = "in the goop dimension",
    sl_backroomsObsolete = "in the backrooms", halloween26 = "in the Halloween town", halloween26_farm = "on the Halloween farm",
    halloween26_forest = "in the Halloween forest", menu = "in the main menu",
}
local UI = {   -- mainPlayer.activeInterface widget class -> what the player is doing (setActiveInterface / Enter Interface callers)
    ui_console_C = "using a base computer", ui_radar_C = "at the radar computer", ui_reactor_C = "at the reactor panel",
    ui_laptop_C = "using the laptop", ui_arcade_invaders_C = "playing the arcade machine", UI_signalSender_C = "using the signal sender",
    uiwindow_transformerScreens_C = "fixing a transformer (minigame)", ui_serverMinigame_C = "fixing a server (minigame)",
    ui_boltMinigameTest_C = "doing the bolt minigame", ui_safe_C = "opening a safe", ui_atm_C = "at the ATM", ui_printer_C = "using the printer",
    ui_crafting_C = "crafting at the workbench", UI_oven_C = "using the oven", ui_tvInterface_C = "using the TV", ui_radioInterface_C = "using the radio",
    ui_notebook_C = "reading the notebook", ui_alarmClock_C = "setting the alarm clock", ui_playerInventory_C = "in the inventory",
    ui_objectUpgrades_C = "upgrading something", ui_vcam_C = "using a camera screen", ui_calculator_C = "using the calculator",
    ui_hsvWindow_C = "picking a colour", ui_texturePicker_C = "picking a picture", ui_objectViewer_C = "looking at an object",
}
local SIT = {   -- sittingOn class (every sitBox user in the dumps)
    prop_sitOfficeChair_C = "on an office chair", prop_sitCouchB_C = "on a couch", prop_sitCouchL_C = "on a couch", prop_sitCouchS_C = "on a couch",
    prop_sitBench_C = "on a bench", prop_sitVillageBench_C = "on a bench", prop_sitBreakroomTable_C = "at the break room table",
    prop_sitSwingSeat_C = "on a swing", prop_sitLoungeChair_C = "on a lounge chair", prop_sitGardenChair_C = "on a garden chair",
    prop_sled_C = "on a sled", prop_FloatieRing_sit_C = "on a floatie ring", prop_FloatieRing_sit1_C = "on a floatie ring",
    prop_FloatieRing_sit2_C = "on a floatie ring", prop_minecart_C = "in a minecart",
}
local HOLD = {   -- held item name (lowercase, substring) -> activity
    { "broom", "sweeping with the broom" }, { "mop", "mopping" }, { "pickaxe", "with a pickaxe" }, { "shovel", "with a shovel (digging?)" },
    { "fishingrod", "fishing" }, { "axe", "with an axe" }, { "crowbar", "with a crowbar" }, { "hammer", "with a hammer" },
    { "camera", "with a camera" }, { "metaldetector", "metal detecting" }, { "gun", "armed" }, { "flashlight", "with the flashlight" },
}
local NEAR_M, DISH_M, BASE_M = 5000, 4000, 9000   -- cm

local function valid(o) return o ~= nil and type(o) == "userdata" and o.IsValid ~= nil and o:IsValid() end
local function cname(a) local n = "?"; pcall(function() n = a:GetClass():GetFName():ToString() end); return n end
local function str(v) local s; pcall(function() s = v:ToString() end); return s end
local function words(n)   -- "prop_fishingRod_C" / "fishingRod" -> "fishing rod"
    n = (n or ""):gsub("^prop_", ""):gsub("_C$", ""):gsub("_%d+$", ""):gsub("_", " "):gsub("(%l)(%u)", "%1 %2")
    return n:lower()
end
local function d2(a, b) local x, y, z = a.X - b.X, a.Y - b.Y, a.Z - b.Z; return x * x + y * y + z * z end

local function scan(g)   -- once per level: room volumes, satellites, base centre
    C.vols, C.dishes, C.base = {}, {}, nil
    local bx, by, bz, bn = 0, 0, 0, 0
    for _, v in ipairs(FindAllOf("indoorAmbienceVolume_C") or {}) do
        pcall(function()
            local r = v.room:ToString()
            local l = v:K2_GetActorLocation()
            local p = { X = l.X, Y = l.Y, Z = l.Z }
            C.vols[#C.vols + 1] = { r = r, p = p }
            if r:find("^base") then bx, by, bz, bn = bx + p.X, by + p.Y, bz + p.Z, bn + 1 end
        end)
    end
    for _, d in ipairs(FindAllOf("dish_C") or {}) do
        pcall(function()
            local l = d:K2_GetActorLocation()
            C.dishes[#C.dishes + 1] = { n = d.nameDish:ToString(), p = { X = l.X, Y = l.Y, Z = l.Z } }
        end)
    end
    if bn > 0 then C.base = { X = bx / bn, Y = by / bn, Z = bz / bn } end
    H.log(string.format("where: %d room volumes, %d satellites, base centre %s", #C.vols, #C.dishes, C.base and "found" or "not found"))
end

local function nearest_dish(p)
    local best, bd
    for _, d in ipairs(C.dishes or {}) do local x = d2(p, d.p); if not bd or x < bd then best, bd = d, x end end
    return best, bd and math.sqrt(bd)
end

local function where(p, g, lvl)
    local L = LEVEL[lvl or ""]
    if L then return L end
    local m = FindFirstOf("indoorAmbienceMaster_C")
    local room
    if valid(m) then pcall(function() if not m.isOutside then room = m.currentRoom:ToString() end end) end
    local l = p:K2_GetActorLocation(); local pos = { X = l.X, Y = l.Y, Z = l.Z }
    if room and room ~= "" then
        if room == "dish" then
            local d = nearest_dish(pos)
            return d and ("inside satellite " .. d.n .. "'s building") or "inside a satellite building"
        end
        return ROOM[room] or ("in " .. words(room))
    end
    local out = ""
    pcall(function() if p.underwaterPlayer then out = " (underwater)" elseif p.inWater then out = " (in the water)" end end)
    local d, dd = nearest_dish(pos)
    if d and dd < DISH_M then return "outside at satellite " .. d.n .. out end
    local bd = C.base and math.sqrt(d2(pos, C.base))
    if bd and bd < BASE_M then return "outside the base" .. out end
    local best, bx
    for _, v in ipairs(C.vols or {}) do
        if NEAR[v.r] then local x = d2(pos, v.p); if not bx or x < bx then best, bx = v, x end end
    end
    if best and math.sqrt(bx) < NEAR_M then return "outside near " .. NEAR[best.r] .. out end
    local s = "in the woods"
    if bd then s = s .. string.format(", %d m from the base", math.floor(bd / 100 + 0.5)) end
    if d then s = s .. ", nearest satellite " .. d.n end
    return s .. out
end

local function doing(p, g)
    local function b(k) local v = false; pcall(function() v = p[k] == true end); return v end
    if b("dead") then return "dead" end
    local sleep, dream = false, false
    pcall(function() sleep = g.isSleep == true; dream = g.dreaming == true end)
    if dream then return "dreaming" end
    if sleep then return "sleeping" end
    local fire = b("isBurning") and "ON FIRE, " or ""
    if b("isRagdoll") then return fire .. "knocked down (ragdoll)" end
    if b("isWakingUp") then return fire .. "getting up" end
    local ui; pcall(function() if valid(p.activeInterface) then ui = cname(p.activeInterface) end end)
    if ui then return fire .. (UI[ui] or ("using a screen (" .. words(ui:gsub("^ui_", "")) .. ")")) end
    local act
    pcall(function() if valid(p.atv) then act = "driving the ATV" end end)
    if not act then pcall(function() if valid(p.sittingOn) then local c = cname(p.sittingOn); act = "sitting " .. (SIT[c] or ("on a " .. words(c):gsub("^sit ", ""))) end end) end
    if not act then pcall(function() if valid(p.ladder) then act = "climbing a ladder" end end) end
    if not act and b("isClimbing") then act = "climbing" end
    if not act and b("noclip") then act = "flying (noclip)" end
    if not act and b("underwaterPlayer") then act = "swimming underwater" end
    if not act and b("inWater") then act = "swimming" end
    if not act then
        local v = 0; pcall(function() local x = p:GetVelocity(); v = math.sqrt(x.X * x.X + x.Y * x.Y) end)
        local falling = false; pcall(function() falling = p.CharacterMovement:IsFalling() end)
        act = falling and "jumping or falling" or v < 20 and (b("input_crouch") and "crouching still" or "standing still")
            or b("input_crouch") and "sneaking (crouched)" or (b("isRunning") or v > 450) and "running" or "walking"
    end
    local extra = {}
    local held; pcall(function() held = p.holdingObjectName_main:ToString() end)
    if held and held ~= "None" and held ~= "" then
        local lw, verb = (held:lower():gsub("[_%s]", "")), nil
        local on_foot = act:find("^standing") or act:find("^walking") or act:find("^running") or act:find("^crouch") or act:find("^sneaking")
        if on_foot then for _, h in ipairs(HOLD) do if lw:find(h[1], 1, true) then verb = h[2]; break end end end
        extra[#extra + 1] = verb or ("holding " .. words(held))
    end
    pcall(function()
        if valid(p.grabbing_actor) then extra[#extra + 1] = (p.grabsHeavy and "dragging " or "carrying ") .. words(cname(p.grabbing_actor)) end
    end)
    if b("equipped_metalDetec") and not (held or ""):lower():find("detector") then extra[#extra + 1] = "metal detector on" end
    pcall(function() if p.lookAtActor and valid(p.lookAtActor) and cname(p.lookAtActor) == "passwordLock_C" then extra[#extra + 1] = "at a keypad" end end)
    if #extra > 0 then act = act .. ", " .. table.concat(extra, ", ") end
    return fire .. act
end

function M.update(player, gamemode, gps)
    if os.clock() - C.t < 1.5 then return end
    C.t = os.clock()
    local p, g = player(), gamemode()
    if not p or not g then C.gtime, C.where, C.doing, C.weather = "", "main menu or loading", "in the main menu or loading", ""; C.lvl = nil; return end
    local lvl; pcall(function() lvl = gps():GetCurrentLevelName(p, true):ToString() end)
    if lvl ~= C.lvl or (C.vols and #C.vols == 0 and os.clock() - C.scan_t > 30) then C.lvl = lvl; C.scan_t = os.clock(); pcall(scan, g) end
    pcall(function()
        local t = g.daynightCycle.timeZ
        C.gtime = string.format("Day %d, %02d:%02d", math.floor(t.Z), math.floor(t.X), math.floor(t.Y))
    end)
    pcall(function()
        local d = g.daynightCycle
        C.weather = (d.rain >= 1 and "storm" or d.rain > 0 and "rain" or "clear") .. (d.thickFog >= 0.4 and ", thick fog" or "")
    end)
    local ok, w = pcall(where, p, g, lvl); C.where = ok and w or "?"
    local paused = false; pcall(function() paused = gps():IsGamePaused(p) end)
    local ok2, a = pcall(doing, p, g); a = ok2 and a or "?"
    C.doing = paused and ("paused (" .. a .. ")") or a
end

function M.status(f)
    if S.where_on == 0 then f:write("where_on=0\n"); return end
    local function c(s) return (tostring(s or ""):gsub("[\r\n]", " ")) end
    f:write("where_on=1\ngtime=" .. c(C.gtime) .. "\nwhere=" .. c(C.where) .. "\ndoing=" .. c(C.doing) .. "\nweather=" .. c(C.weather) .. "\n")
end

function M.forget() C.lvl, C.vols, C.dishes, C.base = nil, nil, nil, nil end

function M.init(helpers, defs)
    H = helpers; S = H.S
    for _, d in ipairs(M.DEFS) do defs[#defs + 1] = d; if S[d.key] == nil then S[d.key] = d.def end end
    H.log("where: loaded (where.lua), where_on=" .. tostring(S.where_on))
end

return M
