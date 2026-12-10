-- Offline test for camera.lua (standalone, mocks UE objects). Usage: lua5.4 t_camera.lua <path to camera.lua>
-- offline harness for camera.lua (mocks UE objects)
local T = {}   -- timers
local now = 0
os.clock = function() return now end
local logs = {}
local function arr(t) return setmetatable({ GetArrayNum = function() return #t end }, { __index = function(_, k) return t[k] end }) end
local function vec(x,y,z) return {X=x,Y=y,Z=z} end
local function comp(loc, yaw)
  return { K2_GetComponentLocation=function() return vec(loc.X,loc.Y,loc.Z) end,
           K2_GetComponentRotation=function() return {Pitch=-10,Yaw=yaw,Roll=0} end,
           GetForwardVector=function() local r=math.rad(yaw); return vec(math.cos(r)*0.98,math.sin(r)*0.98,-0.17) end, FOVAngle=135 }
end
local updn = 0
local cam1 = { active=true, cameraName="CAM_0", updRate=0.083, cam=comp(vec(0,0,250),0), updState=function() updn=updn+1 end, GetClass=function() return {GetFName=function() return {ToString=function() return "prop_camera_C" end} end} end }
local laptopActor = { loc=vec(3000,0,100) }
local ui = { switcher={ GetActiveWidgetIndex=function() return 5 end }, cam=cam1, laptop=laptopActor,
  GetClass=function() return {GetFName=function() return {ToString=function() return "ui_laptop_C" end} end} end }
local watching = false
local player = { }
setmetatable(player, {__index=function(_,k) if k=="activeInterface" then return watching and ui or nil end end})
player.SetOwner = function() end
local gm = { allSecurityCameras = arr({cam1}), ticker_securityMaster = { activeSecurityTvs = arr({}) } }
local spawned = {}
local function mkactor(at)
  local a = { at=at, dissolved=false }
  a.K2_SetActorRotation=function() end; a.K2_DestroyActor=function() a.dead=true end; a.dissolve=function() a.dissolved=true end
  a.SetOwner=function() end
  a.K2_GetComponentsByClass=function() return arr({ {SetOwnerNoSee=function() end}, {SetOwnerNoSee=function() end} }) end
  a.PointLightComponent = setmetatable({}, {__index=function() return function() end end})
  spawned[#spawned+1]=a; return a
end
StaticFindObject = function() return {} end
HAUNT_SIKKE = {
  body_spawn=function(feet,yaw,clips,tag) return { a=mkactor(feet), tag=tag } end,
  body_play=function() return true end, body_kill=function(b, why) b.dead=true; logs[#logs+1]="body_kill "..why end,
  say=function(n) logs[#logs+1]="say "..n; return true end }
local S = {}
local H = { S=S, log=function(m) logs[#logs+1]=m; print(string.format("%6.2f %s", now, m)) end,
  valid=function(x) return x ~= nil and not (type(x)=="table" and x.dead) end,
  camera=function() return vec(3000,0,160), 180 end,
  around=function(c,deg,r,dz) local a=math.rad(deg); return vec(c.X+math.cos(a)*r,c.Y+math.sin(a)*r,c.Z+(dz or 0)) end,
  gps=function() return { BeginDeferredActorSpawnFromClass=function(_,_,_,tr) return mkactor(tr) end, FinishSpawningActor=function() end } end,
  player=function() return player end,
  after=function(s,fn) T[#T+1]={now+s,fn} end, feet_z=function() return 0 end,
  dist=function(a,b) local dx,dy,dz=a.X-b.X,a.Y-b.Y,a.Z-b.Z; return math.sqrt(dx*dx+dy*dy+dz*dz) end,
  loc=function(a) return a.loc or vec(0,0,0) end,
  trace=function(a,b) if b.Z < a.Z - 100 and math.abs(b.X-a.X)<1 and math.abs(b.Y-a.Y)<1 then return true, vec(b.X,b.Y,0) end
     -- player's eyes (x=3000) can't see anything: wall at x=2000
     if (a.X > 2000) ~= (b.X > 2000) then return true, vec(2000,0,0) end; return false end,
  gamemode=function() return gm end, play_at=function() return true end,
  spawn_facing=function(path, at, setup) local a=mkactor(at); setup(a); return a end,
  figure_setup=function(a, stay) a.stay=stay end }
local M = dofile(arg[1])
local E = {}
M.init(H, E)
local function run(sec) local t_end=now+sec; while now < t_end do now = now + 0.05
  local due = {}; for i=#T,1,-1 do if T[i][1] <= now then due[#due+1]=T[i][2]; table.remove(T,i) end end
  for i=#due,1,-1 do due[i]() end end end
local function check(c, m) if not c then error("FAIL: "..m) end; print("ok: "..m) end
-- 1 no cameras
gm.allSecurityCameras = arr({}); local ok,msg = E.cam_watcher.run(nil,false); check(not ok and msg:find("no security cameras"), "refused without cameras: "..msg)
gm.allSecurityCameras = arr({cam1})
-- 2 watcher armed, then feed opens
ok,msg = E.cam_watcher.run({test=true, real=false}, true); check(ok, msg)
run(3); check(#spawned==0, "nothing spawned before feed")
watching = true; run(1); check(#spawned==1 and spawned[1].stay==true, "figure spawned camera-only")
run(5); watching=false; run(1); check(spawned[1].dead, "figure gone after leaving the feed")
check(M.busy()==false, "not busy after")
-- 3 lens
spawned = {}; updn = 0
ok,msg = E.cam_lens.run({test=true, real=false}, true); check(ok, msg)
watching = true; run(1.5); check(cam1.active==true, "camera back on after flicker")
run(3); check(cam1.active==false, "feed cut")
run(5); check(cam1.active==true, "camera back on after cut")
-- 3b (1.9.90) UE4SS gives a NEW Lua object per property read: "==" never matched -> no cut, he stayed 11 min
cam1.GetAddress = function() return 0x1234 end
local real_ui_cam = ui.cam; ui.cam = nil
setmetatable(ui, {__index=function(_,k) if k=="cam" then return setmetatable({GetAddress=function() return 0x1234 end}, {__index=cam1, __newindex=cam1}) end end})
spawned = {}; logs = {}
ok,msg = E.cam_lens.run({test=true, real=true}, true); check(ok, msg)
watching = true; run(1.5)
local camonly = false; for _,l in ipairs(logs) do if l:find("cam_lens: face") and l:find("camera only") then camonly = true end end
check(camonly, "lens is camera-only even when the roll says real")
run(3); check(cam1.active==false, "feed cut with fresh wrapper objects (address compare)")
run(5); check(M.busy()==false and cam1.active==true, "over + camera back on")
-- 3c looked away right after he appeared: gone within cam_lens_away_s, not 11 min
spawned = {}; logs = {}
ok,msg = E.cam_lens.run({test=true}, true); watching = true; run(0.7); watching = false; run(2.2)
local gone = false; for _,l in ipairs(logs) do if l:find("body_kill") then gone = true end end; check(gone and M.busy()==false, "gone 1.5 s after they left that camera")
-- 3d never-ending watch is capped
S.cam_lens_s = 99; spawned = {}
ok,msg = E.cam_lens.run({test=true}, true); watching = true; run(21.5); check(M.busy()==false, "hard cap cam_lens_max_s 20 s")
S.cam_lens_s = 2.5; watching = false
setmetatable(ui, nil); ui.cam = real_ui_cam
-- 4 stop mid-cut restores the camera
ok,msg = E.cam_lens.run({test=true}, true); run(3.2); M.stop("PANIC"); check(cam1.active==true, "PANIC restores the camera")
-- 5 never watched -> blink
watching=false; ok,msg = E.cam_watcher.run({test=true}, true); run(181); run(2); check(cam1.active==true, "blink restored")
-- 6 info + ghost
print(E.cam_info.run()); print(E.cam_ghost.run())
print("ALL OK")
