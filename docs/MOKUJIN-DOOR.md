# Mokujin behind the door (feasibility study, 2026-12-05)

User idea: like the top-floor storage room, a mokujin leans on the far side of a closed door and falls in when the
player opens it. Study only; no mod code changed.

**Answer: yes, possible at runtime, and not only standing.** The game's own setup is a frozen, tilted prop that a
door unfreezes; Haunt can copy it with functions it already uses.

## How the game does it (dumps CL-18319896 + map untitled_1, read 2026-12-05)

- The doll is a plain placed `prop_mannequin_C` (prop row `mann1`, mesh `mann_s`, the same "mokujin" Haunt already
  spawns in scares 4/28/34). Map actor `prop_mannequin11`, property `sleep = true`, nothing else special.
- Pose: it stands about **105 cm** from the doorway's centre plane, feet ~11 cm above the door root, rotated
  P -9.9 / Y -69.7 / R 24.8. That works out to a **26.6 degree lean straight toward the door** (up vector
  0.448, 0, 0.894 in world; door yaw -90). Yaw relative to the door is +20 degrees (it is turned a bit, not square).
- `sleep = true` -> `prop_C.init` calls `StaticMesh:SetSimulatePhysics(false)` (static or frozen or sleep = no
  physics). So it is **not** resting on the door: it hangs frozen in the leaning pose. Nothing holds it up.
- The door is `door22` (`door_C`, the upper lift / storage door). Its `trigger_opened` is a
  `triggerBase_unfreezeProp_C` whose `objects` array holds just that mannequin.
- `door_C` open path (ubergraph 0B86): `coll:SetCollisionEnabled(0)` -> `trigger_opened:runTrigger(self, 0)` ->
  door slide sound, `isMoving = true`, `doorOpened` broadcast, panels slide (collision on while they move, off at the end).
- `triggerBase_unfreezeProp_C.runTrigger` -> for each object: `setPropProps(prop.static, false, false, false)` ->
  `sleep = false` -> `init()` -> `SetSimulatePhysics(true)`. Gravity tips the 26 degree lean through the doorway.
  No impulse, no special animation; the thud is the prop's own `physicsImpact`.
- It happens once: after that the prop is a normal physics prop and the save keeps it that way.

## How Haunt would do it

Scare 28 "door side" (`FXF.doorside`, main.lua) already does 80% of this: it finds closed `plain_doors`
(active, not moving, not jammed or superClosed, **no trigger_opened/closed**, no keypad), works out the far side
from the door's forward/right axis, checks the spot is hidden and free, and stands a `mann1` there as a sleeping
prop (`stand_item` -> `FXF.scare_prop(v, true)`, ignoreSave, vanish_later). New scare = a variant of it:

1. Pick the nearest closed plain door 3-15 m from the player (not the real storage door: plain_doors already skips
   doors with a trigger). Far side as in scare 28.
2. Spot: 105 cm out from the door centre plane (live setting), floor by `stand_item`'s down trace. Free-space check:
   traces from the doorway at 30, 100 and 180 cm height out to 140 cm, plus a down trace for the floor. Hidden check
   `blocked_between(cam, to)` as in 28.
3. Spawn `mann1` with `spawnPropThroughGamemode`, rotation = door yaw + 180 or 0 (face away from or toward the door,
   + up to 20 degrees random), then tilted 26.6 degrees (live setting, 15-35) about the horizontal axis parallel to the
   door, top toward the door. Spawn already takes any rotation (scare 34 passes one); "standing only" is not a limit.
4. `FXF.scare_prop(m, true)` = sleeping (frozen pose, still grabbable, wakes if bumped) + `setIgnoreSave(true)`.
5. Watch the door every 0.1 s (same polling as fnaf.lua's door watch, no new hook): when `isMoving` or `isOpened`
   turns true -> `m:setPropProps(false, false, false, false)` (the game trigger's exact call). Optional small push
   toward the doorway (`StaticMesh:AddImpulse`, live setting, default 0: the game needs none).
6. Cleanup: if the door has not opened after N minutes (live setting, default 10) and the doll is unseen, remove it
   with `mann_kill` (keeps `gamemode.mannDest`). After it falls: the normal `vanish_later` (waits while held).

No extra sounds are started, so the sound clean-up rule has nothing to stop (the fall thud is the game's).

## Risks

- **Door opened by someone else** (kerfur/NPC, a Haunt door scare) while the player is far away: it falls with nobody
  watching. Options: only unfreeze when the player is within 4 m of the door, otherwise leave it leaning (still creepy
  when found). Recommended.
- **Player reaches the far side another way** and sees it leaning first: harmless, it still falls when the door opens.
- **Cramped closets / clutter** behind the door: the free-space traces must pass or the scare refuses
  ("no hidden free spot"), like 28.
- **Door does not close** afterwards if the doll lies in the doorway: the door's `sensor` counts props in
  `sensorOverlaps` and `checkSensor` stops the close. That is what the real storage door does too.
- **Game's own mannequin ticker** (`ticker_mannequinSpawner`, every 1.5-3 game hours) may swap a random entry of
  `gamemode.allManns` (every prop_mannequin adds itself) for a `mann_b`. Tiny chance it picks ours; Haunt must
  `valid()`-check the doll every tick (it already does for 34).
- **Fall lands on the player** standing in the doorway: a 1.8 m prop tipping onto the player. Whether a
  falling prop hurts the player was not checked in this study; test once.
- **VR**: nothing special, it is a normal physics prop after the fall (grab/pull work as for 28).
- Only sliding `door_C` doors. Hinged doors (`prop_swinger_C`, fridge) would need a different hinge-side check; leave out.

## Price suggestion

Scare 28 (door side) costs 4. This one has a delayed, bigger payoff but may never fire if the player never opens that
door. Suggest **5**, cooldown 900 s, refusal (no charge) when no suitable door is found. Mid tier (5) currently has 4
scares, so it fills that tier.

## Menu and settings (when built)

VR menu Haunt page and F7 menu entry, test button, live settings: distance (105 cm), lean (26.6 deg), yaw jitter
(20 deg), unfreeze radius (4 m), give-up time (10 min), push (0). All autosave.
