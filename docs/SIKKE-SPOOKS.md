# Sikke spooks: big spook design + feasibility, small spook ideas

2026-12-05, design only, nothing built. Checked against Haunt main.lua/more.lua on the PC (1.9.43) and docs
DISCORD-SOUND-OBJECT.md (game media player), SIKKE-RIG.md (no-Unreal flipbook route).

## Voice lines (user supplies; drop in Haunt\sikke\audio\)
yes_yes_girl, how_to_pay, no_dont, no_1..no_N, what, no_money, heeere, get_a, shock (SHOCK = loud jump scare).
Prefer .wav or .ogg, mono, peak-normalized; SHOCK file loud on its own (game volume can't go much above 1.0).

## The one real unknown: playing his voice in 3D
VotV can only play its own cooked sounds with PlaySoundAtLocation. Our own files need one of:
- **A (recommended): the game's media player.** Radios/TVs (prop_radio_internet, prop_tv2) play files with
  MediaPlayer.OpenFile through a MediaSoundComponent with the game's 3D attenuation. Haunt spawns a hidden emitter
  at the spot and opens the file. Real 3D (direction, distance, game volume). Unproven in Haunt: first build is
  a one-line test scare "Sikke voice test" (says "What?" 8 m away). Risk: ~0.1-0.3 s start delay (pre-open files).
- B (fallback): HauntBot plays the file through Windows with left/right pan (how /voice clips work now). Works,
  but only while HauntBot runs, and sounds "in your headphones".
- C: Unreal pak with SoundWaves. Not available (no UE install).

## Big spook "Get a SHOCK" (~12 pts), stage by stage
| # | Stage | Haunt has it? | Notes |
|---|---|---|---|
| 1 | Power cut | yes (scare power: setPower light channel off, rooms saved + restored) | longer timer, ends with the spook |
| 2 | 2-10 s, "What?" far away on the player's floor | spot picking: new, easy | spot = a lamp/switch 10-25 m away, same floor (height +-2 m), no line of sight (trace) |
| 3 | Sikke hidden there (crawl/crouch idle) | mesh: Interference route + flipbook | spawned behind cover at the "What?" spot |
| 4 | Player walks toward it -> "yes yes yes, girl" | new, easy | distance to spot drops by 4 m, or within 8 m |
| 5 | Flashlight on + aimed at him -> "no don't do it", flashlight flickers then dead 10-20 s | flicker: yes (fx_flashlight); forced off: new | hold light_R hidden even if player clicks it; then hand back to game state |
| 6 | He's gone; only the lamp nearest the player turns on | new, medium | power is off, so the room's light root won't light. Plan: our own PointLight at that lamp (no game state touched), or force that one root on (probe) |
| 7 | Player looking at the light -> footsteps in the dark (or vent if near one) | yes (footstepVent_Cue, mimic steps, vent finder) | |
| 8 | "Heeeere" right behind the player | new, easy | 3D voice 0.8 m behind the head |
| 9 | Pause, lamp dies with a violent sound | yes (bulb spark / breaker sounds) | |
| 10 | Random light flickers a few times, then another flickers and Sikke stands in it for one blink | new, medium | same light trick as 6; flipbook pose shown only during that "on" |
| 11 | Darkness 5-15 s | | |
| 12 | "Get a..." from in front, 6-10 m | | in front of the camera, trace so it's not in a wall |
| 13 | He charges into the face + SHOCK loud | new, medium | run pose, 0.5-0.7 s rush to 0.3 m in front of the eyes, SHOCK 2D at max; then gone, power back |
Fallbacks: every stage times out (player ignores it -> next stage after 20-40 s). Ends on PANIC / mod off /
death / sleep / player leaves the base: power, lamps, flashlight, sounds all restored (sound safety net).
Needs: player indoors in the base (not outside / ATV). Big-scare lock like the other big scares.

## Animations needed (Mixamo)
crawl or crouch idle (hidden), standing idle (flicker reveal), run/charge (In Place), optional peek / head tilt.

## Small spooks (2-7 pts) ideas
1. **Peek, "What?"** (4): head + shoulder leans out of a doorway 8-15 m away, says "What?", pulls back when
   looked at.
2. **Customer at the door** (3): existing knock + "How to pay here for?" behind the door; open it -> nobody,
   faint "No money?" from further away.
3. **Don't do it** (2, reactive): player picks up / eats / opens something -> "no don't do it" behind them.
4. **Cupboard "No!"** (2): a cupboard/fridge the player opens gives a muffled "No!" from inside.
5. **Bedside** (3, queues while asleep): wake to "yes yes yes, girl" whispered beside the bed.
6. **Window guy** (5, night): he stands outside a window in the dark; gone when the flashlight hits him, "No!".
7. **Behind you** (6): copied steps stop, "Heeeere" behind; turn around -> he's there for 0.2 s, gone.
8. **Mini SHOCK** (7): one flicker, "Get a..." in the dark, SHOCK in the face. The big spook's ending alone.
9. **Shop haggler** (3): at the order computer, "How to pay here for?" then "No money?" when the player looks.
10. **Sikke stalker / figure** (3): existing stalker/figure scares with his mesh instead of the game's figure.

## Build order
1. Voice test (route A) + spot picker. 2. Small spooks 1-3 (voice only, no mesh). 3. Mesh + flipbook once Mixamo
files are in. 4. Big spook. 5. Mesh spooks 6-8, 10. HauntBot needs a build for each new scare (hard-coded list).

## Big spook ideas, round 2 (2026-12-05, same size as "Get a SHOCK", 10-14 pts), not picked yet
A. **Hide and Sikke** (11; was "Hide and seek", renamed 1.9.79; since 1.9.79 he crawls to a new hidden spot every 30-60 s): flicker, then he's hidden in the base (under a desk, a corner, the shower). Every ~20 s
   "Heeeere" from his spot, louder as you get closer. Find him + flashlight: "No!", he bolts past you and is gone
   (you win). Not found in ~90 s: lights die, "Get a..." behind you, SHOCK.
B. **The customer** (12, night): knock at the front door, "How to pay here for?" through it. Open: nobody.
   Then small things in the base go missing one by one (existing "moved"/"it took something"), each with a far
   "yes yes yes, girl". The trail leads to his pile in a dark room/basement; flashlight on him: "no don't do it",
   charge, SHOCK. Items are put back after.
C. **Sleepover** (13, while asleep, queued): you wake, he stands in the bedroom doorway. Each time you look away
   he's a step closer (only moves unseen). Turn the lights on: gone, then "Heeeere" from right beside the bed.
   Lights off again by themselves, darkness, SHOCK.
D. **Field trip** (12, outside at night, e.g. fixing a dish): ATV lights die, "What?" from the dark field,
   footsteps circling you in the grass, he crosses the flashlight beam at a sprint (seen for half a second),
   then "Get a..." ahead, SHOCK. The no-power version of the big spook.
E. **Window to window** (11, night, inside): he's outside a window, "What?". Look out another window: he's there
   too. Then knocking on several windows at once, silence, a knock on the front door. Open it: SHOCK.
F. **Copycat** (10): every light you switch on, he switches back off somewhere with a far "No!"; every door you
   open slams later. After 5 copies he stops answering... then "Heeeere" right behind you. Short and nasty.
Needs: A, C, E use idle/crouch; B crouch/crawl; D run; F voice only until the ending.

## Sikke in a chair (sk_chair, scare 112, 1.9.87, built 2026-12-10)
User's spec (2026-12-10): he sits in a chair the player isn't looking at, the player's room first, then the next room and so
on; one of the 3 new sitting poses at random; uses the game's sit point; stays until looked at, then shadow vanish + a random
"no"; lit room or flashlight: they flicker and he goes in the dark.
- Game (dumps): every seat is a `sitBox_C` (ChildActor of prop_sitChair*/Couch*/Bench/..., prop_seat, prop_kt_chair).
  `mainPlayer.sit` -> `recallSit`: player at sitBox transform x `comp_sitting.location` (0,0,60), turned to the sitBox's
  rotation. So sitBox location = seat, +X = the way a sitter faces. Swings, floatie rings, sleds, the harvester skipped.
- Poses: `sikke_anim_sit1..3.lua` from Mixamo "Male Sitting Pose" 1-3 (pose 3 faced sideways: baked +90 deg). Pivot = the
  seat point under his hips (`seat_mm` in the file), so the body goes straight on the sitBox. Bake: `scripts/sikke-bake.py`
  (rewritten 2026-12-10, the old bake.py was lost; reproduces the shipped crouch clip exactly).
- Rooms = light groups (trigger_lightRoot_C: the nearest lamp in clear sight). Other rooms in navmesh walking order.
- Settings: F7 > Debug > Scare tuning > Sikke in a chair (sk_ch_*). Test: F7 > Debug > Tests > 4 points.
