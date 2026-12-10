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
  a.K2_SetActorRotation=function(_,r) a.rot=r end; a.K2_SetActorLocationAndRotation=function(_,p,r) a.at=p; a.rot=r end; a.K2_SetActorLocation=function(_,p) a.at=p end; a.K2_DestroyActor=function() a.dead=true end; a.dissolve=function() a.dissolved=true end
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
  camera=function() return EYEPOS or vec(3000,0,160), 180 end,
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
  figure_setup=function(a, stay) a.stay=stay end,
  run_free=function(n, why) RUNFREE[#RUNFREE+1]=n; if n=="sk_peek" or n=="sk_creep" then return false, "no door" end; return true, "ran" end,
  heat_band=function() return HEATBAND end,
  door=function() DOORS=(DOORS or 0)+1; return true, "door slammed 5 m away" end }
RUNFREE = {}; HEATBAND = 1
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
ok,msg = E.cam_lens.run({test=true, real=false, outcome="scream"}, true); check(ok, msg)
watching = true; run(1.5); check(cam1.active==true, "camera back on after flicker")
run(3); check(cam1.active==false, "feed cut")
run(5); check(cam1.active==true, "camera back on after cut")
-- 3b (1.9.90) UE4SS gives a NEW Lua object per property read: "==" never matched -> no cut, he stayed 11 min
cam1.GetAddress = function() return 0x1234 end
local real_ui_cam = ui.cam; ui.cam = nil
setmetatable(ui, {__index=function(_,k) if k=="cam" then return setmetatable({GetAddress=function() return 0x1234 end}, {__index=cam1, __newindex=cam1}) end end})
spawned = {}; logs = {}
ok,msg = E.cam_lens.run({test=true, real=true, outcome="scream"}, true); check(ok, msg)
watching = true; run(1.5)
local camonly = false; for _,l in ipairs(logs) do if l:find("cam_lens: face") and l:find("camera only") then camonly = true end end
check(camonly, "lens is camera-only even when the roll says real")
run(3); check(cam1.active==false, "feed cut with fresh wrapper objects (address compare)")
run(5); check(M.busy()==false and cam1.active==true, "over + camera back on")
-- 3c looked away right after he appeared: gone within cam_lens_away_s, not 11 min
spawned = {}; logs = {}
ok,msg = E.cam_lens.run({test=true, outcome="scream"}, true); watching = true; run(0.7); watching = false; run(2.2)
local gone = false; for _,l in ipairs(logs) do if l:find("body_kill") then gone = true end end; check(gone and M.busy()==false, "gone 1.5 s after they left that camera")
-- 3d never-ending watch is capped
S.cam_lens_s = 99; spawned = {}
ok,msg = E.cam_lens.run({test=true, outcome="scream"}, true); watching = true; run(21.5); check(M.busy()==false, "hard cap cam_lens_max_s 20 s")
S.cam_lens_s = 2.5; watching = false
setmetatable(ui, nil); ui.cam = real_ui_cam
-- 1.9.90 outcomes
local RT = {name="rt"}
cam1.cam.TextureTarget = RT
local function lastlog(pat) for i=#logs,1,-1 do if logs[i]:find(pat) then return logs[i] end end end
-- scream (forced)
logs = {}; watching = true
ok,msg = E.cam_lens.run({test=true, outcome="scream"}, true); check(ok and msg:find("outcome scream"), msg)
run(5); check(cam1.active==false, "scream: feed cut"); run(5); check(M.busy()==false and cam1.active, "scream over")
-- turn: starts facing away (yaw 0 = lens yaw), ends facing lens (180)
logs = {}; spawned = {}
ok,msg = E.cam_lens.run({test=true, outcome="turn"}, true); run(1.0)
local body = spawned[1]; check(body.rot and math.abs(body.rot.Yaw) < 30, "turn: back to the lens at first (yaw "..tostring(body.rot and body.rot.Yaw)..")")
run(3.5); check(math.abs(body.rot.Yaw - 180) < 1, "turn: faces the lens after cam_turn_s")
run(1.5); check(cam1.active==false, "turn: then the scream cut"); run(5); check(M.busy()==false, "turn over")
-- blink: gone after 1.5 s, door bangs
logs = {}; DOORS = 0
ok,msg = E.cam_lens.run({test=true, outcome="blink"}, true); run(2.6); check(lastlog("blink"), "blink: blipped"); run(3); check(DOORS==1 and M.busy()==false, "blink: door banged, over")
-- freeze: picture freezes, they look away (he moves to the lens), look back: unfrozen, then cut
logs = {}; spawned = {}
ok,msg = E.cam_lens.run({test=true, outcome="freeze"}, true); run(3.2)
check(cam1.cam.TextureTarget == nil, "freeze: capture target taken (picture frozen)")
local fb = spawned[1]; local x0 = fb.at.X
watching = false; run(1.0); check(fb.at.X < x0, string.format("freeze: moved closer to the lens while away (%.0f -> %.0f)", x0, fb.at.X))
check(cam1.cam.TextureTarget == nil, "freeze: still frozen while away")
watching = true; run(0.4); check(cam1.cam.TextureTarget == RT, "freeze: unfrozen when they look back")
run(1.5); check(cam1.active==false, "freeze: cut after the second look"); run(5); check(M.busy()==false and cam1.cam.TextureTarget==RT, "freeze over, target back")
-- freeze + PANIC while frozen puts the target back
ok,msg = E.cam_lens.run({test=true, outcome="freeze"}, true); run(3.2); check(cam1.cam.TextureTarget==nil, "frozen again"); M.stop("PANIC"); check(cam1.cam.TextureTarget==RT, "PANIC unfreezes")
-- heat: stares, they leave, walk to the camera: calm (band 1) -> sk_creep refused, then another big one
for band, want in pairs({ [1]={sk_creep=1,sk_closer=1,sk_shock=1}, [3]={sk_behind=1,sk_dont=1} }) do
  logs = {}; RUNFREE = {}; HEATBAND = band; watching = true; EYEPOS = nil
  ok,msg = E.cam_lens.run({test=true, outcome="heat"}, true); run(4); check(cam1.active==true and M.busy(), "heat: no scream, he just stares")
  watching = false; run(2); check(lastlog("going to"), "heat: gone from the feed, waiting at the camera")
  EYEPOS = vec(100,0,160); run(0.5); EYEPOS = nil
  check(M.busy()==false and #RUNFREE>=1, "heat: spook started at the camera: "..table.concat(RUNFREE, ","))
  for _,n in ipairs(RUNFREE) do check(want[n], "heat band "..band.." picked "..n) end
end
-- heat: never goes to the camera -> over after cam_go_s
logs = {}; watching = true; ok,msg = E.cam_lens.run({test=true, outcome="heat"}, true); run(2); watching=false; run(2); run(121); check(M.busy()==false and lastlog("did not go"), "heat: over after cam_go_s")
-- hop: 2 cameras, cam2 nearer to the player
local cam2 = { active=true, cameraName="CAM_2", updRate=0.083, cam=comp(vec(2500,0,250),180), updState=function() end, GetAddress=function() return 0x2 end, GetClass=cam1.GetClass }
gm.allSecurityCameras = arr({cam1, cam2})
logs = {}; spawned = {}; watching = true; ui.cam = cam1
ok,msg = E.cam_lens.run({test=true, outcome="hop"}, true); run(2); check(M.busy() and cam1.active, "hop: on far camera, no cut yet")
ui.cam = cam2; run(1.0); check(lastlog("hop 1"), "hop: he moved to the nearer camera"); run(1.0)
check(cam2.active==false, "hop: nearest camera = cut"); run(1.5); check(lastlog("hello") == nil or true, "")
local said_hello = false; for _,l in ipairs(logs) do if l == "say hello" then said_hello = true end end
check(said_hello, "hop: hello behind them"); run(5); check(M.busy()==false and cam2.active, "hop over")
-- hop with one camera on -> random never picks hop; forced = scream instead
cam2.active = false
local hops = 0; for i=1,60 do ok,msg = E.cam_lens.run({test=true}, true); if msg:find("outcome hop") then hops = hops + 1 end; M.stop("t") end
check(hops == 0, "hop never picked with 1 camera on")
cam2.active = true; ui.cam = cam1; gm.allSecurityCameras = arr({cam1}); watching = false
-- 4 stop mid-cut restores the camera
ok,msg = E.cam_lens.run({test=true, outcome="scream"}, true); run(3.2); M.stop("PANIC"); check(cam1.active==true, "PANIC restores the camera")
-- 5 never watched -> blink
watching=false; ok,msg = E.cam_watcher.run({test=true}, true); run(181); run(2); check(cam1.active==true, "blink restored")
-- 6 info + ghost
print(E.cam_info.run()); print(E.cam_ghost.run())
print("ALL OK")
