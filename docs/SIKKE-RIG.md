# Sikke: rig, Mixamo animations, and getting him into VotV

Assessed 2026-12-03 from `sikke_01.blend` (friend's model). Research only, nothing built in game yet.

## Verdict

Very doable. The model is a clean, low-poly humanoid that Mixamo can auto-rig as it is.
The hard part is not the rig, it is VotV: the game can't load a new *animated* character without a
cooked pak from the Unreal 4.27.2 editor (~40 GB install the user declined for Interference).
Two routes:

- **Route A, no Unreal (recommended to start):** "flipbook" animation. Bake each Mixamo animation in
  Blender into N frozen poses, ship them as mesh data like Interference already does, and show one
  pose at a time in game. No new engine tech, plays fine for walks, stares, lunges, twitching.
- **Route B, Unreal editor:** real skeletal mesh + animations in a pak, played with
  `SkeletalMeshComponent.PlayAnimation` (the game does exactly this for kerfus). Smooth blending,
  any number of anims, but needs the UE 4.27.2 install and a pak build.

## What the model is (measured with Blender 5.0 Python)

| Thing | Value | OK? |
|---|---|---|
| Objects | 1 mesh (`Cube.003`), no armature, no shape keys, no animations | needs rig |
| Size | 1,384 verts, 1,382 quads, 2,764 tris | great, very light |
| Topology | one closed piece, 0 holes, 0 non-manifold edges, 0 n-gons, perfectly mirrored on X | ideal for auto-rig |
| Pose | A-pose, arms ~45° down, facing front | Mixamo accepts it |
| Hands | mitten hands, no separate fingers | use Mixamo "no fingers" skeleton |
| Scale | 16.8 m tall, pivot at the middle of the body | fixed in the clean export (1.80 m, feet at 0) |
| Material | Ucupaint-style layer group + a packed baked map `New Group_Color_Baked` 1024² | baked map is all VotV needs |
| Missing file | `C:/Users/agjer/Desktop/images.jpg` (external, not packed) | harmless, the baked map already holds it |
| Look | balding man in red briefs, photo-textured face | see question 1 |

Prepared files (in `sikke/model/`):
- `sikke_for_mixamo.fbx`: scaled to 1.80 m, feet at 0, texture embedded. Upload this to Mixamo.
- `sikke_color.png`: the baked colour map (the texture VotV will use).
- `sikke_clean.blend`: same, as a Blender file. The friend's original stays as `sikke_01.blend`.

## Steps, easiest first

1. **Rig in Mixamo (~10 min, by hand, needs a free Adobe account).** mixamo.com > Upload Character >
   `sikke_for_mixamo.fbx`. Place the markers (chin, wrists, elbows, knees, groin), Skeleton LOD
   "No Fingers". Check the preview: arms and belly bend cleanly. Mixamo does weighting itself.
2. **Pick animations.** For each: "In Place" ON for walks/runs (Haunt moves the actor itself),
   download FBX Binary, 30 fps, first one "With Skin", the rest "Without Skin". Drop them in
   `sikke/animations/mixamo/`. Good scare picks: Zombie Walk, Crouch Walk, Standing Idle/Breathing,
   Head Tilt / Looking Around, Crawl, Scream, Zombie Attack, Falling, Run, "Mutant" anims.
3. **Bake to flipbook (Route A, Claude does this).** A Blender Python script (same tooling I used
   here) loads the rig + each anim, samples it (default 12 fps, 1 s walk = 12 poses) and writes
   `sikke_mesh.lua` in Interference's format (cm, +X forward, pivot at feet), sharing triangles/UVs
   across frames. Size estimate: ~1,700 verts per pose, ~40 poses total ≈ 1.5-2 MB Lua.
4. **Spawn + play in Haunt (Claude).** Reuse `interference.lua`'s builder: one
   ProceduralMeshComponent, one mesh section per pose (`CreateMeshSection_LinearColor`), game
   material `mat_printedObjectPBR` with `sikke_color.png` via `ImportFileAsTexture2D` (exactly the
   Interference path, game's 3D-printer route). Animate by `SetMeshSectionVisible` on the next pose
   on a timer and moving the actor along the floor. No per-frame vertex upload, so cheap.
5. **Scares on top** (Haunt main thread registers them; HauntBot needs a matching build since it
   hard-codes the scare list). Audio files go in `sikke/audio/`, ship as .wav/.ogg played from disk.
6. **(Optional) Route B later.** Install UE 4.27.2, project named `VotV`, import Mixamo FBX as skeletal
   mesh (+ anims on its skeleton), cook, pak via `scripts/build-pak.ps1`/`ue_import.py` (they only
   handle static meshes now: need skeletal import flags + anim import). Play with `PlayAnimation`
   (no AnimBP needed) or build a tiny AnimBP like the game's.

## How the game does its own creatures (dumps, CL-18319896)

Checked `dumps/assets/skeleton_bones.txt`, `animations.tsv`, `asset_index.tsv`, and
`blueprints/meshes/inomniac/a/insomniac_Skeleton_AnimBlueprint.txt`, `objects/insomniac.txt`,
`objects/p_kerfus.txt`.
- 95 skeletons, each creature has its own custom rig (no Mixamo/UE mannequin skeleton anywhere), e.g.
  mannequin `mannequinRerigged_Skeleton` 39 bones, insomniac 69, kerfurOmega 102.
- Pattern: `<skeleton>_AnimBlueprint` = a 1D BlendSpace driven by a `walk` float (idle→walk), LookAt
  nodes on neck/head/eyes, and a `DefaultSlot` for one-shots. The actor BP just sets `walk`/`look`.
- Simple props play one anim directly: `p_kerfus` calls `SkeletalMesh.PlayAnimation(kerfus_Anim, false)`.
- So Route B could copy that: PlayAnimation for one-shots, or a tiny AnimBP with the same
  walk-blend + head LookAt (Sikke's head tracking the player would be a strong scare).
- Mixamo anims can't be put on the game's own skeletons (different bones), and the game's anims can't
  drive Sikke without a cooked retarget; so Route A bakes Mixamo anims in Blender instead.

## What's reused vs new

| Reused from Interference | New for Sikke |
|---|---|
| Runtime mesh builder (ProceduralMeshComponent, printedObject material, PNG from disk) | Multiple sections = poses, a pose timer, moving actor along floor / nav |
| Spawn out of view, line-of-sight checks, cleanup of sounds on every exit path | Animation baking script (Blender) |
| `build-pak.ps1` / `ue_import.py` (Route B only) | Skeletal import + anim import in those scripts |

## Risks

- **Flipbook looks steppy** at low fps; 12-15 poses/s is OK for creepy movement (stutter even helps).
  No blending between anims: switch on a pose that matches, or cut while out of view.
- **Load hitch** when building ~40 sections at spawn: build once at game load, hide, reuse.
- **Lighting**: normals are baked per pose, fine. No shadows from ProceduralMesh? Interference test will tell.
- **Mixamo deformation** on a 2.7k-tri mesh: elbows/knees have few loops, may pinch. Fixable by the
  friend adding an edge loop or two before rigging.
- **Collision/pathing**: ProceduralMesh has no nav agent. Movement is scripted (straight lines, along
  floor traces), like Interference.
- **Mixamo license**: Adobe lets you use the characters/animations royalty-free in projects including
  games; re-distributing raw Mixamo files is not allowed. Baked pose data inside a mod is the normal use.
  (From memory, check Adobe's Mixamo FAQ before a public release.)

## Questions for the user

1. Whose face is the texture? If it's a real person, are they OK with being a scare in a public mod?
   (Fine for private play either way.)
2. How tall should Sikke be? I set 1.80 m.
3. Route A (no Unreal, flipbook) first, or are you willing to install UE 4.27.2 for Route B?
4. Who does the Mixamo upload: you, the friend, or should I write click-by-click steps?
