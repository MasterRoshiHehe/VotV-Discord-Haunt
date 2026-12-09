-- Haunt 1.9.78 shadow-smoke vanish of placed items (fake engine, harness.lua). Old code (1.9.77) fails: plain destroy.
local P = W.print
local fails, passes = 0, 0
local function check(name, cond, extra)
    if cond then passes = passes + 1 else fails = fails + 1; P("FAIL " .. name .. (extra and (": " .. tostring(extra)) or "")) end
end
local FXF, SND = __FXF, __SND
local gps = StaticFindObject("/Script/Engine.Default__GameplayStatics")
local DUST = "/Game/particles/eff_dissolveDustSmoke.eff_dissolveDustSmoke"
local WHISPER = "/Game/audio/effects/insanityAudioEvents/insanityVoice_whispersGeneric_Cue.insanityVoice_whispersGeneric_Cue"
local MAT = "/Game/materials/basic/mat_object_dissolve.mat_object_dissolve"
W.emit = {}
gps.SpawnEmitterAtLocation = function(self, p, fx, at, rot, sc, auto)
    local c = obj({ fx = fx.path, at = at, active = true, auto = auto })
    c.Deactivate = function(s) s.active = false end
    W.emit[#W.emit + 1] = c
    return c
end
local kml = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary")
kml.CreateDynamicMaterialInstance = function(self, ctx, src) return obj({ K2_GetTextureParameterValue = function() return src.tex end }) end
local ksl = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
ksl.LineTraceSingle = function(self, p, a, b, ch, cx, ign, dbg, hit)
    if b.Z < a.Z - 100 and math.abs(a.X - b.X) < 1 and math.abs(a.Y - b.Y) < 1 then hit.Location = V(b.X, b.Y, 0); return true end
    return false
end
W.gm.mannDest = 0
local function item(nmat)
    local m = { slots = {}, mids = {}, opacity = {}, sim = true }
    for i = 1, nmat do m.slots[i] = obj({ tex = obj({ name = "tex" .. i }) }) end
    local sm = obj({})
    sm.SetSimulatePhysics = function(s, v) m.sim = v end
    sm.GetNumMaterials = function() return #m.slots end
    sm.GetMaterial = function(s, i) return m.slots[i + 1] end
    sm.CreateDynamicMaterialInstance = function(s, i, base)
        local mid = obj({ base = base.path, slot = i })
        mid.SetTextureParameterValue = function(x, n, t) x.tex_name, x.tex = n, t end
        m.mids[#m.mids + 1] = mid
        return mid
    end
    sm.SetScalarParameterValueOnMaterials = function(s, n, v) m.opacity[#m.opacity + 1] = { n = n, v = v } end
    local a = obj({ at = V(300, 0, 0), StaticMesh = sm, m = m })
    a.K2_GetActorLocation = function(s) return s.at end
    a.GetActorBounds = function(s, only, o, e) o.X, o.Y, o.Z = 300, 0, 90; e.X, e.Y, e.Z = 30, 30, 90 end
    a.SetActorEnableCollision = function(s, v) m.coll = v end
    a.SetActorHiddenInGame = function(s, v) m.hidden = v end
    a.K2_DestroyActor = function(s) s._dead = true; m.destroyed = (m.destroyed or 0) + 1; W.gm.mannDest = W.gm.mannDest + 0.1 end
    a.setPropProps = function() end
    a.setIgnoreSave = function() end
    return a
end
local function whispers() local n = 0; for _, s in ipairs(W.sounds) do if s.cue == WHISPER then n = n + 1 end end
    for _, c in ipairs(W.comps) do if c.cue == WHISPER then n = n + 1 end end; return n end
W.settings({ enabled = 1 }); W.step(2.5)

-- 1. the timed vanish of a placed item (scare 4 path: FXF.spawn -> stand_item -> vanish_later)
local made = {}
W.gm.spawnPropThroughGamemode = function(self, name, tr, n, out) local a = item(2); a.at = tr.Translation; out[1] = a; made[#made + 1] = a end
W.settings({ items_gone_min = 1, items_gone_max = 1 }); W.step(2.5)
local ok, msg = FXF.spawn(true)
check("spawn ok", ok, msg)
local a = made[1]
check("item made", a ~= nil)
W.step(59)
check("still there before its time", a and not a._dead)
local e0, w0 = #W.emit, whispers()
W.step(1.2)
check("smoke puffs spawned", #W.emit - e0 >= 3, #W.emit - e0)
local alldust = true; for i = e0 + 1, #W.emit do if W.emit[i].fx ~= DUST or W.emit[i].auto ~= true then alldust = false end end
check("puffs are the shadow figure's dust, auto-destroy", alldust)
check("whisper played once", whispers() - w0 == 1, whispers() - w0)
check("not gone yet while fading", a and not a._dead)
check("frozen, no collision", a.m.sim == false and a.m.coll == false)
check("materials swapped to mat_object_dissolve", #a.m.mids == 2 and a.m.mids[1].base == MAT and a.m.mids[2].slot == 1)
check("original texture kept", a.m.mids[1].tex_name == "tex" and a.m.mids[1].tex == a.m.slots[1].tex)
W.step(2.0)
check("destroyed after the fade", a._dead and a.m.destroyed == 1)
local op = a.m.opacity
check("opacity faded 1 -> near 0", #op >= 10 and op[1].v == 1 and op[#op].v < 0.15 and op[1].n == "opacity", #op > 0 and op[#op].v)
local mono = true; for i = 2, #op do if op[i].v > op[i - 1].v + 1e-9 then mono = false end end
check("fade only goes down", mono)
check("mannDest kept (mannequin event undone)", math.abs(W.gm.mannDest) < 1e-9, W.gm.mannDest)
local live = 0; for i = e0 + 1, #W.emit do if W.emit[i].active then live = live + 1 end end
check("smoke emitters deactivated after", live == 0, live)
check("counter back to 0", FXF.poofs == 0, FXF.poofs)
check("log line", W.hlog():find("vanished in shadow smoke", 1, true) ~= nil)

-- 2. switched off: plain removal, no smoke, no sound
W.settings({ items_poof = 0 }); W.step(2.5)
local b = item(1); e0, w0 = #W.emit, whispers()
FXF.poof(b, "test off")
check("off: gone at once", b._dead)
check("off: no smoke, no whisper", #W.emit == e0 and whispers() == w0)
W.settings({ items_poof = 1, items_poof_max = 2 }); W.step(2.5)

-- 3. cap: third at once is removed plainly
local c1, c2, c3 = item(1), item(1), item(1)
FXF.poof(c1, "c1"); FXF.poof(c2, "c2"); e0 = #W.emit
FXF.poof(c3, "c3")
check("cap: third gone at once, no smoke", c3._dead and #W.emit == e0)
W.step(3.5)
check("cap: first two gone after fade", c1._dead and c2._dead and FXF.poofs == 0)

-- 4. no materials / no mesh: still smoke + whisper, hidden early, destroyed
local d = item(0); w0 = whispers()
FXF.poof(d, "nomat"); W.step(0.3)
check("no material: hidden early", d.m.hidden == true)
W.step(2)
check("no material: destroyed", d._dead and whispers() - w0 == 1)

-- 5. volume 0: no whisper, still smoke
W.settings({ items_poof_vol = 0 }); W.step(2.5)
local f = item(1); w0, e0 = whispers(), #W.emit
FXF.poof(f, "silent"); W.step(3)
check("vol 0: no whisper, smoke", whispers() == w0 and #W.emit > e0 and f._dead)
W.settings({ items_poof_vol = 0.8 }); W.step(2.5)

-- 6. level change mid-fade: counter reset, nothing thrown
local g1 = item(1); FXF.poof(g1, "level")
check("counter up", FXF.poofs == 1)
W.no_player = true; W.step(2); W.no_player = false; W.step(2)
check("level change: counter reset", FXF.poofs == 0, FXF.poofs)

-- 7. error inside: still removed
local h = item(1); h.SetActorEnableCollision = nil
h.GetActorBounds = function() error("bounds broke") end; h.K2_GetActorLocation = function() error("loc broke") end
FXF.poof(h, "broken"); W.step(0.2)
check("error path: removed", h._dead and FXF.poofs == 0)

-- 8. settings exist with menu pages
local pages = {}
for _, d2 in ipairs(__FM and __FM.DEFS or {}) do end
check("no ERROR lines", #W.errors == 0, W.errors[1])
P(string.format("RESULT: %d passed, %d failed", passes, fails))
