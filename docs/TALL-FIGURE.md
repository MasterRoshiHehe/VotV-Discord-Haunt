# Tall figure scare: research and assessment (2026-12-02)

Research only, nothing built. Spoilers: this doc describes the scare. Keep it out of anything players see.

## 1. Proposed name

**"Interference"** (id `interference`). Fits VotV's radio/signal theme and the static sound, says nothing about a figure.
Backups: "Dead Air", "Signal Loss". In surprise mode it shows as "Scare 28" like the others.

## 2. Assets and licenses

Folder: `F:\Moddings\VOTV\Haunt\3rdpartyassets\Slender`

| File | What it is | License status |
|---|---|---|
| `Slender+Model.zip` | `Mesh/Slender.fbx` (Blender 2.79 export, binary FBX), 16.3k verts / 32k tris, objects Body, Face, Suit, Shoes + a `Proxy` object (delete). Rig: ~80 bones, Rigify-style names (hips, spine, chest, neck, head, jaw, eye.L/R, lids, fingers, tongue). 1 blend shape (face expression). **No animations in the FBX.** Textures 6 PNG: Suit A (albedo 2k), Suit N (normal 2k), Suit M (metal/gloss 2k), T N (1k), T S (1k), Clotch (256). | By #NVJOB (Nicholas Veselov, nvjob.github.io). |
| `#NVJOB+Slender.unitypackage` | Same model as a Unity package + 6 animations in Unity's own .anim format (Idle 7 s, Walk, Run, Attack, Scream, T Pose), Unity materials, an example forest scene, `Slender.ogg`. | Same author. Readme has no license text. |
| `Mysterious Radio Static Noises.mp3` | 14.3 s static. Re-encoded with ffmpeg, no author/source tags. | Free per the user (2026-12-02): OK to ship. |

Findings:
- No license file in either download, and his GitHub profile does not host this model. The .unitypackage format points to the Unity Asset Store (free asset). If that is the source, the Standard Unity Asset Store EULA applies: use inside your own product is allowed (as far as I know also in other engines, unless the store page marks it "restricted"), but **the raw files must not be redistributed**. So: only the cooked pak ships; the FBX/PNGs never go into the git repo or release zips (add `3rdpartyassets/` to `.gitignore`). Credit "#NVJOB Nicholas Veselov" in README either way (credits rule).
- The character idea itself (created 2009 by Eric Knudsen, "Victor Surge") has murky rights; fan mods are common and this is free and non-commercial. The vague name and no "Slender" in files/UI keep it low-key.
- MP3: without a source it can't go into a public release. Options: (a) user finds the source + license, (b) use the game's own sounds instead: `/Game/audio/effects/radionoise`, `noise_loop`, `WhiteNoise`, `test_lowQualityNoise` exist and need no pak and no license, (c) generate our own static (no rights issue). Recommend (b) for the first build, keep the mp3 for private testing.
- The user will send the model's source link for the README credit.

## 3. How the original game's figure works (Slender: The Eight Pages, 2012)

From a player strategy write-up (tl.net) and a gamedev.net design article; no official numbers exist.
- He never walks on screen. He **teleports on a clock tick** (about every 2-3 s early, faster later).
- When he can't see you: teleports to a random spot in a radius around you, **never into your view**.
- When he has line of sight but you aren't looking: teleports closer.
- When you look at him: he **freezes** (clock stops) and the **static** builds, on screen and in sound. Static = the damage meter; staring too long ends the game. Static lingers a little after you look away.
- First sighting up close plays a loud sting (piano/bang) timed to the moment you see him.
- Spawn radius starts large and **shrinks with progress** (each page); he also escalates if you stall about 4 minutes.
- He's often just "watching from a distance when you turn around", and sometimes simply isn't there next time you look.

What we keep: out-of-view spawn, freezing while watched, static that rises with eye contact and lingers, sudden vanish, progress-based closeness. What we drop: damage, chasing, game over.

## 4. What we can reuse in Haunt and the game

- `main.lua` `spawn_npc()` already does the hard parts: random spot around the camera, line trace eyes -> head height, `BeginDeferredActorSpawnFromClass` + `FinishSpawningActor`, facing the player, and `watch_npc()` (0.5 s ticker, view-angle test via `camera()`). The new scare is a bigger sibling of this.
- Game's own figure `npc_insanity_genericFigure_C` (mesh `/Game/meshes/figura/darkFigura`, kerfurOmegaV1_Skeleton, material `mat_insanityVoidDissolve_sk`) has `Check View Dissolve`, `playerLineOfSight`, `distanceToPlayer`, a dissolve timeline. Useful as a **stand-in** before our model exists: spawn a `SkeletalMeshActor` with `darkFigura` + `mat_void_sk` = a black faceless figure, zero new assets.
- Game sounds for the static (see 2) and the sting (`ls:scare(0)`, already used by Haunt, no sanity loss).
- UI static material `/Game/materials/basic/mat_uiScreenNoise` exists, maybe usable later for a brief screen-static flash.
- Paks load already: the r2modman profile has `shimloader/pak/famishedfish-ContinueButton/ContinueButton.pak`, so shimloader's `--pak-dir` route works for our own pak.

## 5. Converting the model to UE (assessment)

Feasible, moderate effort, one-time. Game = UE 4.27.2, pak v11, no encryption.

1. **Blender** (free): import FBX, delete `Proxy`, scale check (FBX 2.79 exports often need 0.01/100 fix), pose him: arms straight down at his sides (user's choice), then apply the pose and remove the rig. The Unity .anim files can't be read by Blender or UE directly; hand-posing takes ~15 min and is enough since he stands still (the original game's figure didn't animate either). Export FBX.
2. **Unreal Engine 4.27.2 editor** (free, Epic launcher, ~40 GB disk). Blank project named **`VotV`** so the asset paths mount as `/Game/...`. Import into `/Game/Mods/Haunt/Interference/`:
   - **Static mesh** (user 2026-12-02: one static pose, arms down at his sides, no animation). Pose in Blender, apply the pose to the mesh, delete the rig, import as StaticMesh. No skeleton, no animation, no head turn.
   - 3 materials (Suit, Body/skin, Shoes): albedo + normal + roughness (Unity gloss is inverted: roughness = 1 - smoothness, from the M texture's alpha). Add one scalar `Fade` driving **dithered masked opacity** (DitherTemporalAA). Masked, not translucent, so it renders correctly in both VR eyes and casts shadows. Two-sided off.
   - Sound: one looping SoundWave if we use our own static (only if licensed; game sounds need nothing).
3. **Cook + pak:** cook for Windows, then `UnrealPak` only our folder into `Haunt_P.pak` (~10-15 MB with BC-compressed 2k textures; Suit N could drop to 1k).
4. **Ship:** pak inside the Haunt Thunderstore zip (`shimloader/pak/...` in the profile, deployed by `deploy.ps1`); flat players without r2modman use `Content\Paks\~mods\`.
5. **Spawn from Lua:** `LoadAsset("/Game/Mods/Haunt/Interference/SM_Interference.SM_Interference")`, deferred-spawn a `StaticMeshActor` (movable), `SetStaticMesh`, collision off, shadows on, `CreateDynamicMaterialInstance` per slot for `Fade`. If the pak is missing, fall back to the darkFigura stand-in and log it.

Risks: wrong scale/orientation on first import (fix in Blender), Rigify extra bones (harmless), first cook setup takes an evening. All doable by a thread with the editor on the PC; the editor install is the user's one-time step.

## 6. Design: how the scare runs

Never hunts, never moves while watched, never damages, never touches sanity (setting, default off).

**Trigger:** Discord `/scare type:Interference`, random mode, or test button. High cost and long cooldown.

**1. Pick a spot** (radius = current stage's distance, see Evolution):
- Outdoors: random angle **outside the view cone** (more than ~70 deg from where the player looks; works for flat 90 deg and VR ~100 deg FOV), but with a clear line from the player's eyes to his head, so turning around reveals him. Snap to the floor (trace down), require 2.4 m headroom and no water/steep slope.
- Indoors (trace up from the camera hits a roof within 10 m): 60% "behind you in this room" (same rules), 40% "another room": spot with the line of sight blocked, reachable through a doorway, so he's seen when the player walks in or looks through the door.
- Up to 20 tries; if nothing fits, cancel quietly and refund the cost.

**2. Waiting (unseen):** he stands facing the player, frozen. The static loop plays at his position, very quiet (start volume ~5%). If never seen within 60-90 s he vanishes silently and the stage does **not** advance.

**3. Eye contact** = player looking within ~12 deg of his head + clear line of sight (+ `WasRecentlyRendered`). While watched:
- static volume rises (start 5% -> max over ~3-5 s, faster at closer stages); proximity also raises it;
- optional first-sight sting at stages 3+ (setting);
- Looking away: volume decays slowly (lingers ~2 s), like the original.

**4. Vanish** when eye contact totals the stage's limit (e.g. 4 s far -> 2 s close), or the player walks within 3 m. Instant (static cuts at full volume, then silence) or a 0.3 s dither fade. Optional at stage 4+: one reposition first: when the player looks away after seeing him, he appears once more at a new out-of-view spot a little closer, then vanishes for good.

**5. Evolution (the "it's coming closer" idea):**
- A sighting counter, saved per game save in `%LOCALAPPDATA%\VotV\haunt_state.txt`. Advances only when he was actually seen.
- Stage distances (defaults): 1: 35-45 m, 2: 25-35, 3: 18-24, 4: 12-16, 5: 8-10, 6+: 5-6 (floor; never closer). Indoors uses the same order but capped by room size.
- **Auto reset (user 2026-12-02):** the counter goes back to 0 when he hasn't been seen for `reset_hours` (default 2 h, real time, counted also while the game is closed; menu setting, 0 = never). So one evening's session builds up, the next session starts far again.
- Each stage also shortens the eye-contact limit and raises the static ceiling.
- Long cooldown: default 30 min real time, cost 9 (budget max is 10, so it empties the pot). Not during HUNT, sleep, menus or vehicles.

## 7. Settings (MOD MENU RULE)

New page **Haunt > Scare types > Scare types 28+** (haunt_fx3 is full) with the on/off, plus a sub-page **Scare 28** (names hidden in surprise mode):
on/off, current stage (read-only) + **Reset progress**, auto reset after (h), farthest distance, closest distance, steps to closest, eye-contact time far/close, static start volume, static max volume, unseen timeout, allow indoors, reposition on/off, first-sight sting on/off, cooldown (min), cost. Test button under **Haunt > Test scares > Test scares 28+ > Test scare 28** (spawns at the current stage, fixed spot behind the player, skips budget, never advances the stage). All autosave.

Flat and VR: the view test uses `camera()` (the HMD camera in VR), dithered-masked material renders in both eyes, no screen-space-only effects in v1.

## 8. Discord, and how friends update

- **Mod (main.lua + pak):** new scare logic, settings, test button. Players update Haunt in r2modman (the pak comes in the same package).
- **HauntBot:** its scare list and default prices are hard-coded (`HauntBot.cs` ~line 65 and 74), so it needs a new build to offer "Interference" in `/scare` and the panel. The host updates via the HauntBot update button / new exe.
- **Friends who only scare via Discord install nothing.** In multiplayer, each player running the game updates the mod.
- VR menu rows live in the VR repo (`settings_rows.hpp`, `haunt_link.hpp` `kTests`), so a VR-mod build too.

## 9. Suggested build order (one change per build)

1. Behaviour with the **stand-in** (game's darkFigura + game static sound): spot picking, eye contact, static volume, vanish, settings, test button, Discord id. Proves the scare without any asset work.
2. Evolution (stages, save file, reset).
3. Model: Blender pose + UE 4.27.2 cook + pak, swap the mesh in; fallback stays.
4. Extras: reposition, first-sight sting, screen-static flash.

Sources: tl.net "Slender TEP: playing to win" (https://tl.net/blogs/426167-slender-tep-playing-to-win), gamedev.net "Taking Slender apart" (https://gamedev.net/tutorials/game-design/game-design-and-theory/taking-slender-apart-an-introduction-to-horror-games-r3030), NVJOB GitHub (https://github.com/nvjob).
