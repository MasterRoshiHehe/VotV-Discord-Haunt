# Haunt: price map (all scares by price)

Update 2026-12-08 (1.9.61): scares above 4 points cost half (rounded up) and the player's heat changes every price (calm 75 %, very scared 150 %). The numbers below are the normal prices; HauntBot shows the price right now.

Made 2026-12-05 from the live code of **Haunt 1.9.41** (the `EFFECTS` table in `main.lua`, `more.lua`, `fnaf.lua`, `nightfall.lua`, `tease.lua`). The mod writes these same prices into `haunt_status.txt` (`cost_<id>=n`) and HauntBot shows them, so this is what friends pay today. Read-only study: no price or code was changed.

## Update 2026-12-05: price changes applied (user's picks)
Moved: sting, light switch, thrown item, dead quiet 2 -> 3; copied steps 2 -> 4; Asmongold 1 -> 5; presence 5 -> 6; jerky figure 5 -> 7; fog hunt 8 -> 7; the chase 9 -> 10. Also new since this map was made: FNAF 63 wake-up visitor (6), 64 back from the screen (7), 65 wake-up steps (3), 66 screen breath (3).

New counts: 0:1, 1:9, 2:13, 3:15, 4:7, 5:4, 6:4, 7:4, 8:3, 9:1, 10:1; pool unchanged (13:1, 15:2, 16:1, 18:2, 20:1). The per-price lists below are from before these changes.

Rules that matter for prices:
- Wallet holds at most **10** points (`budget_max`), so one friend alone can buy up to 10. Anything above 10 needs a fear pot (several friends).
- **6 or more** = "big scare": at most one every 10 min (`big_gap`).
- Daily free scare covers prices **up to 4** (`daily_free_max`).
- "Pool only" = only through a fear pot, a second friend must confirm.

## Count per price

| Price | Scares | |
|---|---|---|
| 0 | 1 | ritual (Discord join button) |
| 1 | 10 | crowded |
| 2 | 18 | most crowded |
| 3 | 9 | |
| 4 | 6 | |
| 5 | 5 | |
| 6 | 2 | sparse |
| 7 | **1** | sparse (you were right) |
| 8 | 4 | |
| 9 | 2 | sparse |
| 10 | **0** | empty (full wallet) |
| 11-12 | **0** | empty |
| 13 | 1 | pool only |
| 14 | **0** | empty |
| 15 | 2 | pool only |
| 16 | 1 | pool only |
| 17 | **0** | empty |
| 18 | 2 | pool only |
| 19 | **0** | empty |
| 20 | 1 | pool only |

Total 65 scares (62 numbered + 3 nightfall ones). Not counted: the 7 teases (own price, see the end) and the lurker controls "show it now" / "end it now" (1 point each, only while a lurker runs).

## Price 0 (1)
- **46 ritual**: Discord only. Friends press Join within 30 s; 2+ = one random big scare, 4+ = the HUNT. No points.

## Price 1 (10)
- **1 sound**: a whisper, scream, steps, laugh or bang 2-25 m away.
- **8 breath**: a whisper right behind your head.
- **13 knock**: 2-4 knocks or the doorbell at a door near you.
- **14 email**: an email from nobody.
- **16 soundboard**: a friend's Discord soundboard sound from a spot in the world.
- **23 bang**: 1-3 loud bangs from another room, behind a wall.
- **39 ATV 1**: your ATV headlights die for a second while riding.
- **40 ATV 2**: a parked ATV far away rolls 1-3 m by itself.
- **41 ATV 3**: a second ATV engine follows you while you ride.
- **43 Asmongold**: 1-5 roaches on the floor nearby.

## Price 2 (18)
- **2 flicker**: nearby lights blink, black out for 2-10 s or die slowly.
- **3 door**: a door 3-20 m away slams or opens.
- **4 spawn**: a creepy item appears behind you.
- **7 sting**: the game's jump-scare sting and screen pulse.
- **10 switch**: your room's light switch flips off and stays off.
- **12 throw**: a loose item nearby gets flung sideways.
- **17 voice**: a friend's Discord voice clip from a spot in the world.
- **20 flashlight flicker**: your flashlight blinks or blacks out.
- **21 tip**: an item slides off a shelf towards you.
- **22 moved**: an item behind you turns and shifts; you notice when you turn round.
- **24 cupboard**: one cupboard, fridge or locker opens by itself (maybe slams again).
- **26 water**: a sink, shower or tap turns on by itself.
- **27 light on**: a light comes on in a dark empty room.
- **44 moved things**: 1-3 items creep a little each time you walk away and come back.
- **45 dead quiet**: all ambient sound stops for 8-15 s, then one small noise behind you.
- **49 copied steps**: for 40-75 s, a footstep copies each of yours from 3 m behind.
- **53 infrasound**: a deep rumble swells for 20-40 s.
- **61 kitchen clatter**: things fall in the kitchen for 8-14 s, stops when you look.

## Price 3 (9)
- **5 figure**: the shadow figure (or Kel) watches you from 8-25 m.
- **6 ghost**: the game's ghost walks, whispers and fades.
- **9 stalker**: footsteps walk from far away to right behind you.
- **11 power**: base power off for 5-20 s.
- **47 watcher**: at night, the shadow figure stands outside a window looking in.
- **48 vent doll**: a doll's head pokes out of a vent or the ceiling.
- **50 fake safe**: a jumpscare, a minute of nothing, then a breath at your head.
- **54 red light**: nearby lamps go deep red for 10-20 s with a threat sound.
- **62 cut-off message**: three calm work emails; the third stops mid-word, then a bang.

## Price 4 (6)
- **18 lights out**: every lit room nearby gets its switch flipped off.
- **28 door side**: a creepy item appears behind a closed door, on the far side.
- **52 don't move**: a heartbeat for 15-25 s; move and you get punished.
- **55 shadow in the corner**: lights die; the figure shows only in 3-4 light blinks.
- **57 lurker**: a 10-15 min session; a far figure comes and goes at the edge of view.
- **58 fake-out**: the HUNT build-up, then nothing; a small scare 20-40 s later.

## Price 5 (5)
- **25 cupboards**: 3-6 cupboards, fridges and lockers burst open one after another, then slam.
- **30 false hunt**: the full HUNT build-up, nothing comes; loud knocks later.
- **37 presence**: 60 s of something invisible behind you (the ghost detector picks it up).
- **51 lights toward you**: lights go out one by one, farthest first, coming towards you.
- **56 jerky figure**: like 55, but it stands closer each blink; last blink is a jumpscare.

## Price 6 (2)
- **33 don't look**: the figure is right behind you. Look and lights die with a sting.
- **35 in the ceiling**: something crawls in the vents to you, breaks through, drops an item.

## Price 7 (1)
- **34 mannequin**: a mannequin creeps closer every time you look away.

## Price 8 (4)
- **15 HUNT**: 18-28 s of stuttering lights, heartbeat, steps closing in, blackout, a figure in your face.
- **19 trip**: you fall over (the game's ragdoll) and get up 4-7 s later.
- **36 eyes in the dark**: lights out; glowing eyes come closer each time you look.
- **38 fog hunt**: fog only. Steps circle you, three figures at the fog's edge, then something runs up behind.

## Price 9 (2)
- **29 the chase**: a hallucination corpse spawns far off and walks at you.
- **42 interference**: the tall figure that comes closer every time you notice it, with screen static.

## Price 10-12: nothing

## Price 13 (1, pool only)
- **32 storm reveal**: thunderstorm only. Each lightning flash shows a figure closer; the last shows nothing.

## Price 15 (2, pool only)
- **31 lockdown**: doors nearby shut and jam, alarm lamps, then a HUNT.
- **nightfall**: by day, the sky turns to night for a while.

## Price 16 (1, pool only)
- **60 lurker finale**: three lurker sightings, then it steps up behind you while you don't look.

## Price 18 (2, pool only)
- **59 the long night**: a 4-5 min three-act event made of many scares.
- **nightfall + lights out**: scare 18 then the nightfall.

## Price 20 (1, pool only)
- **blackout**: the base generator breaks down, then the nightfall.

## Teases (own prices, not in the counts)
Tease = 1 point (7 themes: server hum, computer clicks, clock, fridge slam, knock + door, second ATV, hallucination sound). Payoff = the price of its payoff scare (30 % off for 5 min after a tease). Tease + payoff bundle: clock/ATV 2, fridge 3, servers/computer/hallucination 4, door 5.

## Already planned FNAF scares (not built yet)
From FNAF-FEASIBILITY.md: price 3 gets 3 more (static that follows, echo, eyes on the feed), price 4 gets 5 more (back from the screen, breathing behind the door, wake-up visitor, hello, drone sighting), **price 5 gets 6 more** (runner, toy, lying guide, friend turns, chimes, vent failure), price 6 gets 3 more (noise meter, showtime, keep it ready), 8 gets 1 (shut yourself in), pool 14 gets 1 (night shift). So 4 and 5 will become as crowded as 2, and **7 still stays at one**.

# Move candidates (suggestions only)

Crowding at 1-2 is partly on purpose: cheap scares are the ones friends spam. The real holes are **7**, **10** and (once FNAF lands) the jump from 5 to 6. Ideas, each with why:

**Into 7 (has only mannequin)**
- **38 fog hunt 8 -> 7**: only works in fog, so friends often can't use it; a cheaper price makes it worth saving for.
- **56 jerky figure 5 -> 7**: an escalating figure plus a jumpscare is as strong as "don't look" (6); 5 undersells it.
- Planned **showtime 6 -> 7** (FNAF): power cut plus a tune plus a reveal is a longer event than the other 6s.

**Into 6 (has 2)**
- **37 presence 5 -> 6**: a full minute of sustained dread is bigger than the other 5s.
- Planned **friend turns 5 -> 6** and **runner 5 -> 6** (FNAF): would relieve the 5s before they fill up.

**Into 10 (empty, = a full wallet)**
- **29 the chase 9 -> 10**: the biggest solo scare; "spend your whole wallet" fits it.
- Or **42 interference 9 -> 10**: it escalates over several sightings, so it is worth more than one-shot 9s.

**Out of 2 (has 18)**
- **7 sting 2 -> 3**: a jump sting is a real scare, stronger than most 2s (a tap turning on).
- **49 copied steps 2 -> 3**: lasts 40-75 s and is creepy; closer to the stalker (3).
- **20 flashlight flicker 2 -> 1**: only works with the flashlight on and is mild.
- **53 infrasound 2 -> 1**: just a rumble, no event; good as a cheap build-up before a bigger scare.

**Out of 4 (will be crowded after FNAF)**
- **57 lurker 4 -> 5**: a 10-15 min session is worth more than a single moment (but it then loses the daily free scare).

**Pool gaps (14, 17, 19)**
- **nightfall 15 -> 14**: day only and no creature, so lighter than lockdown (which includes a HUNT). Planned night shift also sits at 14.
- **nightfall + lights out 18 -> 17**: leaves the long night alone at 18 as the top story event.
- **32 storm 13 -> 12**: thunderstorm only, so rarely usable. 12 is still above one wallet, so it stays a team buy.

Watch-outs if you move anything:
- Going from 5 to 6+ makes it a "big scare" (10 min gap between big ones).
- Going from 4 to 5+ removes it from the daily free scare.
- A price lives in the mod's `EFFECTS` (the live one), HauntBot's `DefaultCost` fallback and `docs/SCARES.md`; change all three.
