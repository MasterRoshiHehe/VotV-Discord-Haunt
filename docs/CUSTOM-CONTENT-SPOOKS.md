# Custom content spooks (research, 2026-12-05)

Research only, nothing built. Game build CL-18319896. Sources read: dumps `main/lib` (GetAssetFolder,
generateAssetDirectory, radioStations), `main/mainGamemode` (loadTexturesFromFolder, import_tv, import_radio,
getPrinterMeshesNames, loadPrinterMesh, photos), `objects/poster, prop_poster, prop_picture_h, sticker, prop_flag, rug,
prop_tv2, prop_radio_internet, printedObject, ATV, prop_micRepeater`, `umg/interfaces/ui_laptop, ui_printer`,
`umg/components/uicomp_videoSlot(Encrypted), uicomp_saveSlot`, `main/saveSlot`, SDK `RealTimeImport.hpp`,
`RuntimeAudioImporter.hpp`, `Engine.hpp`. Checked against SCARES.md (1-80), PRICE-MAP.md, ZIKKE-SPOOKS.md: none of
the ideas below exist yet. SCARES.md line ~102 rejected "TV/radio turns on" because of internet links; the local
file route below gets round that.

## 1. How the custom content loader works

**Folder.** `lib_C.GetAssetFolder` = `gamemode.assetFolder` (from settings `customAssetFolder`) or, if empty,
`C:\Users\<user>\AppData\Local\VotV\Assets`.
If `<folder>\icons` is missing, `generateAssetDirectory` creates: `pcvid, rec, icons\signals, icons\items, stickers,
posters, tv, meshes\printer, rugs, flags, radio, paintings\t|v|s|h`, empty `radio\online.txt`, `tv\online.txt`, and
`res.txt` (resolution list). Haunt must resolve the folder the same way (read `gamemode.assetFolder`, else build it).

**Plugins the game ships** (all callable from UE4SS Lua as static library functions):
RealTimeImport (`LoadImageFile`, `LoadMeshFile` .obj, `LoadFile/SaveFile`, `streamWavFile`,
`loadAndPlaySoundFileAsync`, sound-wave-from-file), RuntimeAudioImporter (`ImportAudioFromFile` -> ImportedSoundWave,
`CapturableSoundWave` = microphone), FileSDK (dir listing, create/delete/rename), Victory (`LoadStringArrayFromFile`,
`JoyFileIO_GetFiles`), MediaPlayer (OpenFile/OpenUrl), stock `KismetRenderingLibrary.ImportFileAsTexture2D`.

| Folder | Loaded when | By | What the game does with it |
|---|---|---|---|
| posters, stickers, rugs, flags, paintings\h\s\t\v | once, gamemode BeginPlay | `loadTexturesFromFolder`: every file -> `LoadImageFile` -> Texture2D; base filename -> Name | Arrays `gamemode.posters/filenames_posters` etc. Placed objects store only `filename` (a Name) in the save and on load do `Array_Find(filenames, filename)` -> texture -> `dynmat.SetTextureParameterValue("tex")`. Picker UI = `gamemode.openPicker`. (Game bug: paintings\s overwrites `filenames_picsH`.) |
| tv\*.mp4 + tv\online.txt | BeginPlay and the TV menu's refresh (`import_tv`) | `JoyFileIO_GetFiles(".mp4")` | `gamemode.tvVids` = struct_tv {name, link, isUrl}. online.txt = name/url line pairs (isUrl). `prop_tv2.openLink(data, pause)` -> MediaPlayer.OpenFile/OpenUrl on its screen. TV needs power + cord. |
| radio\*.mp3 + radio\online.txt | BeginPlay and radio menu refresh (`import_radio`) | same, ".mp3" | `radioLinks` (+ `radioLinks_offlin` local only). `prop_radio_internet.openLink(data, pause)`. |
| rec\*.mp4 + rec\thumbnails\<name>.jpg | each time the laptop lists videos | `ui_laptop`: `GetFilesFromDirectory(rec, ".mp4")`, thumbnail via LoadImageFile | The player's own handheld-camera recordings (MSC_Record -> game's own ffmpeg in `Content\AppMerger`). Any mp4 dropped there shows up in the laptop's list. |
| pcvid | when a floppy video is unlocked | `uicomp_videoSlotEncrypted` | Password-locked floppy videos written out as mp4. Game data, not useful. |
| meshes\printer\<n>\<n>.obj (+ textures, properties.cfg, icon.png) | catalog at BeginPlay; mesh each time a printed object loads | `getPrinterMeshesNames`, `loadPrinterMesh(name)` | 3D printer catalog. `printedObject_C` (physics actor, ProceduralMesh, convex collision, material tex/pbr/normal/emissive, optional lamp via cfg `is_lamp`, `lamp_color`...). Saved by `name` only; if the model is missing on load it says "Error loading a model" and destroys itself. |
| icons\items\*.vimg, icons\signals, icons\propbounds | rebuilt by `propProcessor` when the prop table row count changes | LoadFile/SaveFile raw | Inventory/item icons cache. |
| Assets\atvDecal.png | ATV BeginPlay | LoadImageFile | Custom ATV decal. |
| `<game>\VotV\photos\*.jpg` | on each digital camera photo | ImageWriteQueue | Export only. The real photo is bytes in the save (`saveSlot.photos`, `photos_phys`), shown by `prop_photo`. |
| `Saved\SaveGames\<slot>\main.png / autosave.png` | each save; read by the load menu | saveSlot / uicomp_saveSlot | Save-slot picture. |
| mic | when the player uses the mic repeater | `prop_micRepeater`, `mainPlayer.mic` (AudioCaptureComponent) | The game already records and replays the player's microphone. |

**Key facts for Haunt.** (1) Everything image-based ends in a material parameter `tex` on the object's own dynamic
material, so Haunt can swap a texture at runtime without touching files or saves. (2) Saves store only file names,
so runtime swaps are never saved. (3) TV, radio and laptop play local files through the game's own MediaPlayer.
(4) The printer pipeline is a ready-made runtime OBJ loader with physics and collision.

## 2. Scare ideas

Price = Spook Points, judged against PRICE-MAP tiers (rough). Feasibility from the code paths above; nothing tested.

| # | Idea | What the player sees | How | Feas. | Price |
|---|---|---|---|---|---|
| C1 | **Wrong painting** | A poster or painting they hung (their own image) is subtly different: darker, eyes where there were none, a figure in the background. Back to normal after they look away twice or 3 min. | Find `poster_C/prop_poster_C/prop_picture_h_C/sticker_C` within 15 m, not on screen. HauntBot makes the edited copy from the original file in Assets (name = actor `filename`) with System.Drawing (darken + overlay PNG from Haunt\assets), writes to Haunt's own folder; Lua `ImportFileAsTexture2D` -> `dynmat:SetTextureParameterValue("tex", t)`; revert = original texture from `gamemode.posters[i]`. | Easy (pre-made overlay only) / Medium (bot edit) | 3 |
| C2 | **The portrait watches** | Light version of C1 run as a flipbook: each time they look back the face in the picture has turned a bit more toward them. | 3-4 textures, swap only while not on screen. | Medium | 4 |
| C3 | **Poster you never hung** | A new poster on a base wall: "MISSING" with a blurred figure, or "I'M INSIDE". Gone when they leave and come back. | Spawn `prop_poster_C`/`poster_C` (or a plain decal actor) with Haunt texture; never saved (use the 1.9.41 scare-props no-save path, destroy before save). | Easy-Medium | 3 |
| C4 | **Haunted broadcast** | A plugged-in TV turns on by itself: static, a still of a dark hallway, a figure, cut to black, TV off. | `prop_tv2` with `powered`; save its `data`, call `openLink({name, link=<Haunt mp4>, isUrl=false}, false)`, then `mediaPlayer:Close()` and restore `data`. Ship 2-3 short H.264 mp4 clips in Haunt\assets. Light version: only 2 s of static + a whisper. | Medium | 6 (light 3) |
| C5 | **Radio takeover** | Their internet radio cuts to a numbers station counting down, then a voice says "behind you", then back to their music. | `prop_radio_internet.openLink` with a Haunt mp3, restore old `data`. Only if they own one; else refuse with refund. | Easy-Medium | 4 |
| C6 | **New station** | A station they never added appears in the radio list (named e.g. `dont_listen`). Playing it = breathing/knocking that also sounds outside the radio. | Copy Haunt mp3 into Assets\radio, call `gamemode:import_radio()`. Delete file + re-import on end/PANIC/next launch. | Easy | 2 |
| C7 | **Recording you never made** | On the laptop's camera recordings list there is a new clip from tonight. It shows their own base, dark, with something standing in it. | Simple: pre-made mp4 + jpg copied to Assets\rec (\thumbnails). Full: HauntBot copies their newest real recording and overlays a figure for ~1 s with the game's own ffmpeg (`Content\AppMerger\ffmpeg.exe`). Remove after the session. | Easy (pre-made) / Hard (edited copy) | 5 / 9 |
| C8 | **Your photo** | A photo they took with the digital camera now has a pale shape in a doorway. | HauntBot edits the newest `VotV\photos\*.jpg` export; Lua swaps texture on the matching `prop_photo_C` (not the save bytes). Matching export to photo index needs a test. | Hard | 6 |
| C9 | **Save picture** | Next time they open Load, their save picture shows a figure behind them. The next save overwrites it. | After a save, back up `<slot>\main.png`, write an edited copy (bot). Restore the backup on PANIC/uninstall. Never touch .sav/.meta. | Medium | 5 |
| C10 | **Printed visitor** | A small statue/doll (Zikke, Interference, kerfur-shaped) stands on their table; real physics, they can pick it up. Later it is somewhere else (works with rearrange 44). | Haunt OBJ + textures, spawn `printedObject_C`, set `name`, `load(false)`, `setIgnoreSave(true)`. Gives Zikke/Interference static poses with collision and the game's material without the 576 KB Lua mesh. Folder outside the catalog via name `..\<x>` path trick (untested; else a catalog folder). | Medium | 4-6 |
| C11 | **New in the catalog** | The 3D printer lists a model they never added, called their name. Its icon is a figure. Printing it gives a doll that later moves on its own. | Folder in Assets\meshes\printer + icon.png; shows next load (or printer refresh). Printed objects ARE saved by name: keep the folder while any copy exists, else the object self-destructs on load. | Medium | 3 |
| C12 | **Scratched ATV** | Their ATV decal turns into muddy handprints / claw marks after a night outside. | ATV dynmat `tex` swap at runtime (decal from Assets\atvDecal.png is the original). | Easy-Medium | 2 |
| C13 | **It repeats you** | Hours later, from outside the window, their own voice (a few words they said to friends) plays pitched down. | Game already ships mic capture (`prop_micRepeater`, `mainPlayer.mic`, RuntimeAudioImporter CapturableSoundWave). Record 2-4 s from the mic in memory only, replay via 3D sound. **Must be opt-in, off by default, never written to disk, explained in README** (release safety). | Hard | 10 (pool only) |
| C14 | **Inventory face** | Opening the inventory, one item icon is a face for a split second. | In-memory brush/texture swap on `ui_playerInventory` slot; never edit `.vimg` files. | Medium-Hard | 3 |

**Enabler (not a scare): real 3D sound from files.** RealTimeImport `loadAndPlaySoundFileAsync`/sound-wave-from-file
and RuntimeAudioImporter `ImportAudioFromFile` turn a wav/mp3/ogg into a SoundWave that can play with the game's
attenuation at a world location. That would give Zikke voice lines and Discord clips true in-world 3D sound instead of
the hidden MediaPlayer actor (zikke.lua) or HauntBot's WPF panning. Worth one small test before more voice work.

**Rejected / impossible.** Online links (`online.txt`, `isUrl`, OpenUrl): network use, breaks the no-network
promise. `ui_laptop` VPCMG `run.func` external exe launcher: developer leftover, never use. Editing `.sav`, `.vimg`
or pcvid files: persistent damage. Pointing `customAssetFolder` elsewhere: changes the player's setup.
`gamemode.april1st` scrambles custom textures (an April Fools mode): unclear, check before using.

## 3. What could go wrong

- **Files left behind.** Anything written into Assets (C6, C7, C11) or SaveGames (C9) survives a crash. Prefix all
  Haunt files `haunt_`, keep a list in `%LOCALAPPDATA%\VotV\haunt_files.txt`, clean up on scare end, PANIC, mod off
  and next launch. Back up before overwrite.
- **Saves.** Runtime texture/MediaPlayer swaps are not saved (saves keep file names). Spawned posters/printed objects
  are `actor_save_C`/`int_save_C`: must be no-save (C3, C10). A saved printed object whose model is gone deletes itself.
- **Garbage collection crash.** A texture/MediaPlayer created from Lua with no engine reference can be collected
  while in use (black texture or crash). Keep it referenced by the material (`SetTextureParameterValue`) or a
  component, the way zikke.lua holds its MediaPlayer.
- **Hitches.** `LoadImageFile`/`ImportFileAsTexture2D` and `LoadMeshFile` run on the game thread: keep images
  <= 1024 px and meshes small, load at scare buy time, not at the moment of the reveal.
- **Codecs.** mp4 must be H.264/AAC (Windows Media Foundation); mp3 for radio. Test one clip first.
- **TV/radio state.** Restore the device's own `data`, `playIndex`, volume; don't touch a TV in security-camera mode
  (`isSecurity`) or one with no power.
- **Other mods.** Texture-pack mods also add posters/paintings; edit only the instance material, never the shared
  arrays in gamemode. The path trick (C10) and catalog folders may confuse printer mods.
- **Co-op (Multivoid).** Texture and media swaps are local only; the other player sees nothing. Fine for "only you
  saw it", bad for shared scares.
- **Privacy/safety.** C13 uses the microphone and C7-full runs ffmpeg: both need clear opt-in and README text; keep
  them out of the default public build until the user decides.

## 4. Suggested first batch

C4 Haunted broadcast (+ light), C1 Wrong painting (pre-made overlay version), C6 New station: all three use paths
the game already runs, change no files that matter, and revert cleanly. Then test the 3D sound enabler.
