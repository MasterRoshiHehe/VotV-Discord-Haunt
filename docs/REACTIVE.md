# Reactive scares (SPOILERS)

Idea 1 of STAKES.md: the scare watches what the player does and answers. Built in batches of 5, each batch tested
in game before the next starts (user, 2026-12-03).

## What a scare can notice (game facts, checked in the dumps)

| Signal | How Haunt reads it | Source |
|---|---|---|
| Running | body speed over `react_run_speed` (550 cm/s); the game walks at `defSpeed` 400 and runs at 2x (800) | `mainPlayer.updateSpeed`: `MaxWalkSpeed = input_run ? defSpeed*2 : defSpeed`, `isRunning` |
| Standing still | body speed under 20 cm/s (turning the head does not count) | `GetVelocity()` (as scares 49 and 52) |
| Crouching | `bIsCrouched` | Character; the game calls `Crouch(false)` / `UnCrouch(false)` itself |
| Flashlight on | `flashlight` turns from false to true while the scare runs | `mainPlayer.flashlight` (the game's own state, scare 20 uses it) |
| Looking at it | the source is within 35 deg of where the head looks (yaw) | PlayerCameraManager, as every Haunt scare |
| Behind a closed door | a `door_C` with `isOpened` false lies on the line between the head and the source (within 1.1 m of it) | `door_C.isOpened` |
| Walks toward / away | distance to the source shrinks / grows by 2.5-4 m | positions |

**No script rule.** Every reaction is a random pick among 2-3 answers, and `react_skip` % of the time (15) the scare
ignores what the player did. So the player can't learn "the light always kills it".

## Batches (5 by similarity)

| Batch | Theme | Scares |
|---|---|---|
| **1** | Unseen sounds that come for you | 9 stalker, 8 breath, 49 copied steps, 13 knock, 1 sound |
| 2 | Figures that watch | 5 figure, 6 ghost, 33 don't look, 47 watcher, 57 lurker |
| 3 | Room lights | 2 flicker, 10 switch, 18 lights out, 27 light on, 51 lights toward you |
| 4 | Darkness and what's in it | 11 power, 20 flashlight flicker, 54 red light, 55 shadow corner, 56 jerky figure |
| 5 | Doors and cupboards | 3 door, 23 bang, 24 cupboard, 25 cupboards, 28 door side |
| 6 | Things that move | 4 spawn, 12 throw, 21 tip, 22 moved, 44 rearrange |
| 7 | Hunts | 15 HUNT, 29 chase, 30 false hunt, 38 fog hunt, 58 fake-out |
| 8 | Close encounters | 34 mannequin, 35 ceiling, 36 eyes, 37 presence, 48 vent doll |
| 9 | Mood | 7 sting, 45 dead quiet, 50 fake safe, 52 don't move, 53 infrasound |
| 10 | Odd ones | 14 email, 19 trip, 26 water, 42 interference, 43 Asmongold |
| 11 | ATV | 39, 40, 41 (only 3) |
| 12 | Pool-only | 31 lockdown, 32 storm, 59 long night, 60 lurker finale (made of other scares, so they react once those do) |
| - | Not reactive | 16 soundboard, 17 voice, 46 ritual (the friend's own sound / a vote) |

Already partly reactive before this work: 33, 34, 36, 42, 49, 52, 57 (looking / moving). Their batch adds the rest.

## Planned reactions per scare

### Batch 1 (built 1.9.25)
| # | Running | Standing still | Hiding (crouch / closed door) | Flashlight on | Looking / walking to it |
|---|---|---|---|---|---|
| 9 stalker | steps come twice as fast and close in harder | it stops too: a breath at the head, or one more step right behind, or it keeps coming | it slows and stops 3 m away; a knock on the closed door between, or a shuffle | it runs off (2-3 steps going away) | turning to the steps: they cut off; maybe one step from the other side 2-4 s later |
| 8 breath | waits (up to 20 s) for you to stop | the breath comes when you stand still | crouched: lower and closer | the light chases it (no breath) or cuts the breath short | turning round after it: a second whisper from the other side, or nothing. Running off after it: steps run after you |
| 49 copied steps | its steps catch up (3 m -> 1.2 m) | one late step after you stop; after a while a breath and it's over | crouched: its steps go soft too | its steps stop for good, or one fast step then stop | looking back at it: that step is skipped and it drops back 1 m |
| 13 knock | - | ignored: more knocks, louder (3 rounds, the last can be a bang) | hiding: same as ignoring | knocking stops; maybe one last knock | walking to the door: it stops dead, maybe one soft knock up close. Opening it: nothing there, maybe steps running off |
| 1 sound | running from it: footsteps follow twice | - | crouched and still: nothing more (it lost you), sometimes a quieter repeat | light pointed at it: the sound cuts off | never starts where you look; walking toward it: it repeats from behind you, or silence; turning to it: maybe a whisper from the other side |

### Batch 2 (figures)
5 figure: walking toward it -> it steps back out of sight / it walks toward you instead; flashlight on it -> dissolves (game's dissolve). Running away -> it is ahead of you next time you look. 6 ghost: looking away while it walks -> it is closer when you look back; flashlight -> fades with a whisper. 33: crouching counts as not looking. 47 watcher: walking to the window -> gone, a knock on the glass from another window. 57 lurker: flashlight on -> next appearance closer; hiding indoors -> the next roll skipped.

### Batch 3 (room lights)
2 flicker: running out of the room -> the next room flickers too; standing still -> it calms down. 10 switch: switching it back on fast -> it flips off once more (once). 18 lights out: flashlight on -> one footstep in the dark. 27 light on: walking toward the lit room -> it goes off when you arrive. 51 lights toward you: running -> it goes faster; standing still in the last lit room -> it stops at your room.

### Batch 4 (darkness)
11 power: flashlight on during the cut -> footsteps near you. 20 flashlight flicker: turning it off and on -> a breath in the dark. 54 red light: leaving the room -> red follows into the next room. 55/56: flashlight on -> the figure is right there for the blink and gone; walking toward it -> it is behind you on the next blink.

### Batch 5 (doors)
3 door: walking to the door -> it slams again in your face (not jammed). 23 bang: walking toward it -> a bang from behind instead. 24/25 cupboards: closing one -> another opens. 28 door side: opening the door -> the item is gone, a knock from the other door.

### Batch 6 (things that move)
4/22/44: picking up / looking at the item -> it is in another spot when you look back (once). 12/21 throw/tip: running from it -> a second item falls behind you.

### Batch 7 (hunts)
HUNT / chase / fog hunt: hidden behind a closed door and crouched -> the steps pass by and leave (a "safe" end); running -> the steps run too; flashlight on in the hunt -> it flickers and dies for 2 s. false hunt / fake-out: hiding -> the knocks come at the door you hide behind.

### Batch 8 (close encounters)
34 mannequin: flashlight on it -> it doesn't move while lit. 35 ceiling: moving away -> the crawl follows above you. 36 eyes: flashlight -> they close and open somewhere else. 37 presence: running -> it keeps up (breath right behind). 48 vent doll: crouching -> it comes further out.

### Batch 9 (mood)
7 sting: delayed until you stop moving (like 8). 45 dead quiet: talking/moving fast -> the sound comes sooner. 50 fake safe: the second part comes when you relax (standing still). 52: crouching counts as still. 53 infrasound: rises while you run.

### Batch 10 (odd)
14 email: sent while the player is at a PC -> arrives at once. 19 trip: only while running (when allowed). 26 water: turning it off -> another tap turns on (once). 42: crouching hides you from it for 5 s. 43: running -> more roaches.

## Rules every batch keeps
- Every sound Haunt starts is a tracked component, stopped on the scare's end, PANIC, mod off, level change.
- Timers: only Haunt's own timer list (`after`, one game-thread loop). No UE4SS timer made while playing.
- Queue rules (asleep/paused waits) and costs/cooldowns are unchanged: the reactive version runs in place of the old one.
- Each scare has its own switch (menu: Haunt > Reactive scares); off = the old behaviour.
- A reactive scare ends after at most 30-40 s, whatever happens.
