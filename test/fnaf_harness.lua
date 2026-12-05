-- Fake UE4SS engine for offline Haunt tests (Lua 5.4). Usage: lua5.4 harness.lua <scripts dir> <test file>
local SCRIPTS, TESTFILE = arg[1], arg[2]
local real_type = type
local FAKE = {}
function type(v) if real_type(v) == "table" and getmetatable(v) == FAKE then return "userdata" end return real_type(v) end
local W = { sim = 0, paused = false, asleep = false, cam = { X = 0, Y = 0, Z = 170 }, yaw = 0, trace_block = true, trace_hit = nil,
    sounds = {}, sounds2d = {}, comps = {}, emails = {}, missing = {}, logs = {}, classes = {}, ue_timers = 0, errors = {} }
_G.W = W
local function obj(t)
    t = t or {}
    if t.IsValid == nil then t.IsValid = function(self) return not rawget(self, "_dead") end end
    t.GetAddress = t.GetAddress or function(self) return tostring(self):sub(8) end
    t.GetFullName = t.GetFullName or function() return "fake" end
    return setmetatable(t, FAKE)
end
FAKE.__index = function(t, k) return nil end
_G.obj = obj
local function V(x, y, z) return { X = x, Y = y, Z = z } end
_G.V = V
-- time
local os_clock, os_time0 = os.clock, os.time()
os.clock = function() return W.sim end
os.time = function(t) if t then return os_time0 end return os_time0 + math.floor(W.sim) end
-- files
local tmp = os.getenv("HX_DIR") or "/tmp/hx"
os.execute("rm -rf " .. tmp .. " " .. tmp .. "?VotV* \"" .. tmp .. "\\\\VotV\\\\\"*; mkdir -p " .. tmp)
local real_getenv = os.getenv
os.getenv = function(k) if k == "LOCALAPPDATA" then return tmp end return real_getenv(k) end
W.base = tmp .. "\\VotV\\"
-- print = log capture
local real_print = print; W.print = print
print = function(...) local s = table.concat({ ... }, " "); W.logs[#W.logs + 1] = s; if os.getenv("HX_VERBOSE") then real_print(s) end
    if s:find("ERROR") or s:find("not loaded") or s:find("init failed") then W.errors[#W.errors + 1] = s end end
-- engine objects
local cm = obj({ GetCameraLocation = function() return W.cam end, GetCameraRotation = function() return { Pitch = 0, Yaw = W.yaw, Roll = 0 } end })
local pc = obj({ PlayerCameraManager = cm, IsInputKeyDown = function() return false end })
W.player = obj({ dead = false, K2_GetActorLocation = function() return W.cam end })
W.gm = obj({ dreaming = false })
setmetatable(W.gm, nil); W.gm.isSleep = false; setmetatable(W.gm, FAKE)
local function comp(cue, at)
    local c = obj({ cue = cue, at = at, playing = true })
    c.Stop = function(self) self.playing = false end
    c.K2_DestroyComponent = function(self) self._dead = true end
    W.comps[#W.comps + 1] = c
    return c
end
local gps = obj({
    IsGamePaused = function() return W.paused end,
    PlaySoundAtLocation = function(self, p, cue, at, rot, vol, pitch) W.sounds[#W.sounds + 1] = { cue = cue.path, at = at, vol = vol, pitch = pitch, t = W.sim } end,
    PlaySound2D = function(self, p, cue, vol) W.sounds2d[#W.sounds2d + 1] = { cue = cue.path, t = W.sim } end,
    SpawnSoundAtLocation = function(self, p, cue, at) return comp(cue.path, at) end,
    SpawnSound2D = function(self, p, cue) return comp(cue.path, nil) end,
    BeginDeferredActorSpawnFromClass = function(self, p, cls, tr)
        local at = { X = tr.Translation.X, Y = tr.Translation.Y, Z = tr.Translation.Z }
        local a = obj({ cls = cls.path, at = at, t = W.sim })
        a.K2_GetActorLocation = function(x) return x.at end
        a.dissolve = function(x) x.dissolved = true; x.dissolve_t = W.sim; x._dead = true end
        a.K2_DestroyActor = function(x) x.destroyed = true; x._dead = true end
        a.disappear = function(x) x._dead = true end
        W.actors[#W.actors + 1] = a
        return a
    end,
    FinishSpawningActor = function() end,
})
W.actors = {}
local ksl = obj({ LineTraceSingle = function(self, p, a, b, ch, cx, ign, dbg, hit)
    if W.trace_fn then local blk, l = W.trace_fn(a, b); if blk then hit.Location = l or b end; return blk end
    if W.trace_block then hit.Location = W.trace_hit or b end
    return W.trace_block end, K2_ClearTimer = function() end })
local lib = obj({ addEmail = function(self, pfp, from, topic, text, p)
    if W.email_fail then error("addEmail broke") end
    W.emails[#W.emails + 1] = { from = from, topic = topic, text = text, t = W.sim } end,
    addHint = function() end })
local ASSET = {}
function StaticFindObject(path)
    if path == "/Script/Engine.Default__GameplayStatics" then return gps end
    if path == "/Script/Engine.Default__KismetSystemLibrary" then return ksl end
    if path == "/Game/main/lib.Default__lib_C" then return lib end
    if W.missing[path] then return nil end
    if path:find("^/Game/") or path:find("^/Script/") then
        ASSET[path] = ASSET[path] or obj({ path = path })
        return ASSET[path]
    end
    return nil
end
function LoadAsset() end
function FindFirstOf(cls)
    if cls == "mainPlayer_C" then return (not W.no_player) and W.player or nil end
    if cls == "mainGamemode_C" then return (not W.no_player) and W.gm or nil end
    if cls == "PlayerController" then return pc end
    if cls == "ticker_lightsanity_C" then return W.sanity end
    return nil
end
W.scans = {}
function FindAllOf(cls) W.scans[cls] = (W.scans[cls] or 0) + 1; local l = W.classes[cls]; if l and #l > 0 then return l end return nil end
function FText(s) return s end
function FName(s) return s end
W.loops = {}
function LoopInGameThreadWithDelay(ms, fn) W.loops[#W.loops + 1] = { ms = ms, fn = fn, acc = 0 } end
function ExecuteInGameThread(fn) fn() end
function ExecuteWithDelay() W.ue_timers = W.ue_timers + 1 end
function ExecuteInGameThreadWithDelay() W.ue_timers = W.ue_timers + 1 end
function RegisterKeyBind() end
function RegisterHook() end
function NotifyOnNewObject() end
function RegisterConsoleCommandHandler() end
-- sim
function W.step(sec)
    local n = math.floor(sec / 0.05 + 0.5)
    for _ = 1, n do
        W.sim = W.sim + 0.05
        for _, l in ipairs(W.loops) do
            l.acc = l.acc + 50
            if l.acc >= l.ms then l.acc = 0; l.fn() end
        end
    end
end
function W.inbox(line)
    local f = assert(io.open(W.base .. "haunt_inbox.txt", "a")); f:write(line .. "\n"); f:close()
end
function W.settings(kv)
    local f = io.open(W.base .. "haunt_settings.txt", "r"); local txt = f and f:read("a") or ""; if f then f:close() end
    for k, v in pairs(kv) do
        local pat = "\n" .. k .. "=[^\n]*"
        if ("\n" .. txt):find(pat) then txt = ("\n" .. txt):gsub(pat, "\n" .. k .. "=" .. v):sub(2) else txt = txt .. k .. "=" .. v .. "\n" end
    end
    f = assert(io.open(W.base .. "haunt_settings.txt", "w")); f:write(txt); f:close()
end
function W.hlog() local f = io.open(W.base .. "haunt.log", "r"); local s = f and f:read("a") or ""; if f then f:close() end return s end
function W.status() local f = io.open(W.base .. "haunt_status.txt", "r"); local s = f and f:read("a") or ""; if f then f:close() end return s end
-- load main
os.remove(W.base .. "haunt.log"); os.remove(W.base .. "haunt_settings.txt"); os.remove(W.base .. "haunt_inbox.txt")
local src = assert(io.open(SCRIPTS .. "/main.lua")):read("a")
src = src:gsub('\nmath%.randomseed%(os%.time%(%)%)\n', '\n_G.__FM = FM; _G.__EFFECTS = EFFECTS; _G.__TESTS = TESTS; _G.__SND = SND; _G.__FXF = FXF\nmath.randomseed(os.time())\n', 1)
local chunk = assert(load(src, "@" .. SCRIPTS .. "/main.lua"))
local ok, e = pcall(chunk)
if not ok then real_print("MAIN LOAD ERROR: " .. tostring(e)); os.exit(2) end
W.step(1)
dofile(TESTFILE)
