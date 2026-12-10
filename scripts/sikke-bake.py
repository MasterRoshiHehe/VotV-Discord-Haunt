# Sikke flipbook bake for Haunt (pip install bpy). Writes mod\assets\sikke\sikke_anim_<clip>.lua in the format sikke.lua reads.
# Sikke flipbook bake (rewritten 2026-12-10; original bake.py was lost). Usage: python3 bake.py <skinned.fbx> <anim.fbx> <clip> <out.lua> [fps] [maxposes]
import bpy, sys, re, math
skin, anim, clip, out = sys.argv[1:5]
fps = int(sys.argv[5]) if len(sys.argv) > 5 else 15
maxp = int(sys.argv[6]) if len(sys.argv) > 6 else 999
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=skin)
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
mesh = [o for o in bpy.data.objects if o.type == 'MESH'][0]
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
n0 = set(bpy.data.objects)
bpy.ops.import_scene.fbx(filepath=anim)
new = [o for o in bpy.data.objects if o not in n0]
arm2 = [o for o in new if o.type == 'ARMATURE'][0]
act = arm2.animation_data.action
slot = getattr(arm2.animation_data, 'action_slot', None)
if arm.animation_data is None: arm.animation_data_create()
arm.animation_data.action = act
if slot is not None:
    try: arm.animation_data.action_slot = slot
    except Exception as e: print("slot", e)
for o in new: bpy.data.objects.remove(o, do_unlink=True)
f0, f1 = act.frame_range
scene = bpy.context.scene
src_fps = 30
step = src_fps / fps
frames = []
f = f0
while f <= f1 + 1e-6 and len(frames) < maxp:
    frames.append(f); f += step
me0 = mesh.data
uvl = me0.uv_layers.active.data
# unique (vertex, uv) in first-appearance order over polygon loops
key2i, order, tris = {}, [], []
for p in me0.polygons:
    idx = []
    for li in p.loop_indices:
        v = me0.loops[li].vertex_index; uv = uvl[li].uv
        k = (v, round(uv[0], 4), round(uv[1], 4))
        if k not in key2i: key2i[k] = len(order); order.append(k)
        idx.append(key2i[k])
    for j in range(1, len(idx) - 1): tris.append((idx[0], idx[j], idx[j + 1]))
print("verts", len(order), "tris", len(tris))
poses = []
dg = bpy.context.evaluated_depsgraph_get()
for fr in frames:
    scene.frame_set(int(fr), subframe=fr - int(fr))
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh.evaluated_get(dg)
    me = ev.to_mesh()
    me.calc_normals_split() if hasattr(me, 'calc_normals_split') else None
    mw = mesh.matrix_world
    nm = mw.to_3x3().inverted().transposed()
    vn = {}
    # split normals per vertex (average of loop normals for that (v,uv))
    acc = {}
    for p in me.polygons:
        for li in p.loop_indices:
            v = me.loops[li].vertex_index; uv = uvl[li].uv
            k = key2i[(v, round(uv[0], 4), round(uv[1], 4))]
            n = me.corner_normals[li].vector if hasattr(me, 'corner_normals') else me.loops[li].normal
            a = acc.setdefault(k, [0, 0, 0]); a[0] += n[0]; a[1] += n[1]; a[2] += n[2]
    V, N = [], []
    for i, (v, _, _) in enumerate(order):
        w = mw @ me.vertices[v].co
        V += [round(-w.y * 1000), round(-w.x * 1000), round(w.z * 1000)]
        wn = nm @ me.vertices[v].normal; wn.normalize()
        N += [round(-wn.y * 100), round(-wn.x * 100), round(wn.z * 100)]
    hb = arm.pose.bones.get('mixamorig:Hips')
    hw = arm.matrix_world @ hb.head
    poses.append((V, N, (-hw.y * 1000, -hw.x * 1000, hw.z * 1000)))
    ev.to_mesh_clear()
ROT = float(sys.argv[7]) if len(sys.argv) > 7 else 0.0   # extra yaw (deg) so +X is his forward
SEAT = clip.startswith('sit')
seat = None
if ROT or SEAT:
    c, s_ = math.cos(math.radians(ROT)), math.sin(math.radians(ROT))
    rp = []
    for V, N, h in poses:
        V2, N2 = [], []
        for k in range(0, len(V), 3):
            x, y = V[k], V[k + 1]; V2 += [x * c - y * s_, x * s_ + y * c, V[k + 2]]
            x, y = N[k], N[k + 1]; N2 += [round(x * c - y * s_), round(x * s_ + y * c), N[k + 2]]
        hx, hy = h[0] * c - h[1] * s_, h[0] * s_ + h[1] * c
        rp.append((V2, N2, (hx, hy, h[2])))
    poses = rp
    if SEAT:
        # seat point = under the hips: lowest vertex (above 20 cm) within 12 cm of the hips' x/y; moved to the origin
        V, _, h = poses[0]
        zs = [V[k + 2] for k in range(0, len(V), 3) if (V[k] - h[0]) ** 2 + (V[k + 1] - h[1]) ** 2 < 120 ** 2 and V[k + 2] > 200]
        seat = (h[0], h[1], min(zs))
        poses = [([round(v - seat[k % 3]) for k, v in enumerate(V)], N, h) for V, N, h in poses]
        print("seat (mm, before move):", [round(x) for x in seat], "hips z", round(h[2]))
    else:
        poses = [([round(v) for v in V], N, h) for V, N, h in poses]
with open(out, 'w') as fo:
    fo.write(f"-- Sikke pose clip '{clip}' from Mixamo '{anim.split('/')[-1][:-4]}' ({len(poses)} poses at {fps} fps). v: mm, n: x100, UE space.\n")
    if seat: fo.write(f"-- Pivot = the seat point under his hips (was {round(seat[0])},{round(seat[1])},{round(seat[2])} mm from the feet origin), yaw +{ROT:g}: put it on the chair's sitBox.\n")
    fo.write(f'return {{ name="{clip}", fps={fps}, loop=false, seat_mm={{{round(seat[0]) if seat else 0},{round(seat[1]) if seat else 0},{round(seat[2]) if seat else 0}}}, poses={{\n')
    for V, N, _h in poses:
        fo.write("{v={" + ",".join(map(str, V)) + "},n={" + ",".join(map(str, N)) + "}},\n")
    fo.write("} }\n")
# model dump for comparison
with open(out + ".model", 'w') as fo:
    fo.write(",".join("%.4f,%.4f" % (u, 1 - v) for (_, u, v) in order) + "\n")
    fo.write(",".join("%d,%d,%d" % t for t in tris) + "\n")
