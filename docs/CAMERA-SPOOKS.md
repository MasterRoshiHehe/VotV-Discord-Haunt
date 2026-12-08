# Camera spooks (study, 2026-12-08, not built)

Goal (user 2026-12-08): take the current "watched from outside" spooks (Sikke at the window and its kin) and make
versions that show up on the player's in-game security cameras, only if the player has cameras.
Research only. Game build CL-18319896 dumps checked (listed per section).

## 1. How the game's cameras work (dumps checked)

Files read: `objects/prop_camera_bad.txt` (+ `prop_camera`, `_good`, `_s`, `_ultra`, `_cursed`, `_deco`),
`umg/interfaces/ui_laptop.txt`, `umg/components/uicomp_camSlot.txt`, `objects/prop_tv2.txt`,
`objects/tickers/ticker_surveilanceMaster.txt`, `objects/wisp.txt`, `objects/misc/grayEventController.txt`,
`objects/misc/grayTest.txt`, `objects/npc/npc_insanity_genericFigure.txt`, `objects/misc/RCM_camera*.txt`.

- **Camera object** = `prop_camera_bad_C` (wall-attachable prop) and subclasses. Components: `head` (turns),
  `cam` + `cam_ir` (SceneCaptureComponent2D, FOV 135 default, zoom clamp 30-135, capture on demand only),
  `SpotLight` (camera light), `l` (status glow: green/blue = on, red = off), `radarPoint` (cyan radar dot, already).
  Vars: `active`, `cameraName` ("CAM_n"), `isIR`, `isLight`, `supportAudio`, `updRate`, `rot_X/rot_Y/zoom`.
- **Kinds** (updRate = seconds between feed frames): `prop_camera_s` 0.15, `prop_camera_bad` 0.125, `prop_camera`
  0.083, `prop_camera_good` 0.042 (+ audio), `prop_camera_ultra` 0.008, `prop_camera_cursed` 0.05 (the game's own
  creepy one: at hour 3 it has a 10 % roll to switch on with a garbage name; not saved). `prop_camera_deco` is
  only a model, not a camera.
- **Owned cameras** = `mainGamemode.allSecurityCameras` (added on BeginPlay, removed on destroy) and
  `mainGamemode.cams` (indexed list the laptop shows). Empty list = player has no cameras.
  Unverified: whether a new save starts with any. Log the count on load.
- **Where the player watches** (two ways):
  1. **Laptop** (`laptop_C` + `ui_laptop_C`): cameras tab = `switcher` index 5; selected camera = `ui_laptop.cam`
     (or `.drone` for the RC drone). The laptop only renders the feed while the player is within 2 m of it and the
     camera is `active`; otherwise it shows black. It calls `cam.capture()` every `updRate`.
     While using it, `mainPlayer.activeInterface` is the `ui_laptop_C`.
  2. **Security TV** (`prop_tv2_C` set as security, `bindedCamera`): `ticker_surveilanceMaster` captures each
     active TV's camera at its updRate, only if the TV was rendered in the last 0.2 s and the player is in front
     of it. List: `mainGamemode.ticker_securityMaster.activeSecurityTvs`.
  - Good cameras with `supportAudio`: the laptop's listen button moves the player's ears to the camera
    (`SetAudioListenerOverride` + `smix_camera` sound mix). A sound played at the camera is heard only then.
- **Game precedent for camera scares**: wisps and gray events switch nearby cameras off the game's way
  (`cam.active = false; cam:updState()` -> red light, black feed). We can copy that exactly.
- **Shadow figure vs cameras**: `npc_insanity_genericFigure_C` "Check View Dissolve" only tests the player's own
  frustum + a trace from the player camera, within 10 m. A camera seeing it does NOT make it dissolve. Good.

## 2. Shared code needed (one build, "feed watcher")

FNAF batch 11 (FNAF-SPECS-2.md: 20 `drone_sight`, 23 `feed_eyes`) already specs this and was never built.
This study widens it:

- `feed()` every 0.5 s while a camera spook runs: returns `{cam, loc, rot, fov, via = "laptop"|"tv"}` or nil.
  Laptop: `activeInterface` is `ui_laptop_C`, `switcher:GetActiveWidgetIndex() == 5`, `w.cam` valid + `active`.
  TV: an `activeSecurityTvs` entry with `renderCam`, `WasRecentlyRendered(0.2)`, within 6 m, player in front.
  View = `cam.cam` component world location/rotation and its current `FOVAngle`.
- **Viewpoint swap**: the window/figure code now uses the player camera (`cam_rot()`, `seen()`, `aim_off()`).
  Give those a viewpoint argument so the same spot finders work from a security camera.
- **Hidden from the player's own eyes**: spot must not be in the player's line of sight, and the spook actor is
  set `SetOwner(player pawn)` + `SetOwnerNoSee(true)` on its meshes, so only cameras render it (the scene
  capture's view actor is the camera, not the player). Fallback if that fails in test:
  `PlayerController.HiddenActors`. Must be proven in one test before the spooks rely on it.
- **Gating**: `#allSecurityCameras == 0` -> "not usable now: they have no security cameras" (no points taken,
  same rule as other refusals). Armed mode like FNAF batch 11: bought while not watching = waits up to 10 min
  for them to open a feed, then runs; if never, refunded.
- **Exit paths**: feed closed / camera changed / laptop left / camera destroyed / sleep / dream / PANIC / mod off
  -> spook removed, any camera we switched off switched back on (`active = true; updState()`), sounds stopped.
- Status line for friends: `feed=laptop CAM_2 | tv CAM_1 | none`.

## 3. Which spooks adapt, and how

| # | Camera version | From | What the player sees | Effort |
|---|---|---|---|---|
| C1 | **cam_watcher** | 47 watcher, 5 figure | Shadow figure stands 4-15 m in the camera's view, facing the lens. Not there in real life. Gone when they switch camera or walk over. | S (after shared code) |
| C2 | **sk_cam_window** | 100 sk_window | Sikke's face at the edge of a window pane that the camera can see (same pane-edge code, viewpoint = camera). Needs a window in that camera's frame: often not usable. | M |
| C3 | **sk_lens** | 100 sk_window (new idea) | Feed flickers, then Sikke's face fills the screen, 40 cm from the lens, looking in. Feed cuts (camera off the game's way, red light), back on 3-5 s later, empty. Works on any camera. | S-M |
| C4 | **cam_closer** | 57 lurker, 42 interference | FNAF style: each time they look at a camera feed (any camera), the figure (or tall figure) is closer to that lens: 15 m, 8 m, 3 m, then face at the lens + feed cut. Session up to 10 min. | M |
| C5 | **sk_cam_peek** | 98 sk_peek | Sikke peeks round a door that a camera sees. Needs a door in frame: often not usable. | M |
| C6 | **cam_whisper** | (camera audio) | Good cameras only, listen mode on: a whisper / "hello" heard only through the camera mic. | S |
| C7 | **drone_sight / feed_eyes** | FNAF 20/23 (specced, unbuilt) | Figure in the RC drone feed / eyes in a dark room on a camera. | S each |

Not adapted: big Sikke SHOCK/charge (needs the player's body), shadow_corner (needs room light blinks the
player sees), dont_look (behind the player).

Price ideas (mod-side, editable in F7 like all others): C1 3, C2 5, C3 5, C4 7, C5 5, C6 2, C7 4/3.
Never random until tested (cameras are rare).

## 4. Radar overlap (RADAR-SPOOKS.md, not built here)

Radar plan adds dots to Sikke bodies, figures and the tall figure through the shared spawn helpers. Camera
spooks reuse those helpers, so they would get radar dots too. A dot for something that only exists on camera
gives it away (or is extra creepy). Needs a user choice; camera spooks pass a "no radar" flag either way.
Cameras already show as cyan dots (game).

## 5. Effort

1 build: shared feed watcher + viewpoint swap + owner-no-see test row + C1 + C3 (the two that work on any camera).
2nd build: C4. 3rd: C2 + C5 (window/door in frame) + C6 + C7. HauntBot rows each time (new bot build, new version).

## 6. Risks

- Few players own cameras, so these will be rarely usable; refusal must never take points.
- Laptop renders only within 2 m of it; TV feed only when the TV is seen. Detection must match that exactly or
  the spook runs unseen (then it should wait, not end).
- Owner-no-see in a scene capture is not proven in this game yet: test row first.
- Tab index 5 and variable names are from this game build; re-check after a game update.
- Switching a camera off must always be undone (save stores `active`); only the game's own `updState` path.
- VR is off for now; these are flat-tested. In VR (UEVR) the laptop screen is the same render target, so no change expected.

## 7. Questions for the user

1. Which first? (recommended: shared code + C1 watcher on camera + C3 Sikke at the lens)
2. Only exists on camera (invisible if they walk there)? (recommended: yes)
3. Bought while they are not watching: wait up to 10 min for them to open a camera? (recommended: yes)
4. Fold in the unbuilt FNAF drone sighting / eyes on the feed? (recommended: yes, later build)
5. Radar dots for camera-only things: yes or no?

## 8. Build 1 (Haunt 1.9.74, 2026-12-08)

User answers: first build = my call (C1 + C3); camera-only 60/40 (`cam_real_pct` 40 = really there); armed wait yes
(`cam_wait_min` 10); FNAF 20/23 later maybe; radar dots yes (spawn helpers add them).
Built: `mod/Scripts/camera.lua` (scares 108 `cam_watcher`, 109 `cam_lens`, never random), main.lua hooks (load, order,
init, tests, stop, status, bot names), deploy.ps1 copies camera.lua, HauntBot.cs rows + prices (bot NOT rebuilt yet).
Tests: `test/t_camera.lua` (standalone mocks, all pass), t_fnaf M7 count 50. Deployed to r2modman Default.
F7 > Debug [SPOILERS] > Tests > 3 points / 4-5 points / No price. Settings: F7 > Debug > Scare tuning > Other (cam_*).
Unproven in game: OwnerNoSee hides it from the player but not the camera (row "invisible figure"); laptop tab index 5.
