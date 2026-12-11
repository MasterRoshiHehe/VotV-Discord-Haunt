# The phone spook (1.9.84)

User request 2026-12-10 (thread "Build phone ringing spook"). Code: `mod/Scripts/phone.lua` (global HAUNT_PHONE), scare 111 `phone`, 5 points, cooldown 600 s. Test: `test/t_phone.lua` (offline, all outcomes + cleanup).

## Game facts (dumps CL-18319896, test/analogDScreenTest)
- The phone is part of the signal desk: `audio_redphone` (Sound redphone, att_default) on `button_phone`, red glow `eff_redpgoneLight` (hidden by default).
- The game's own call (the event the user saw with the big sponge reward): `startRinging` -> `lib.setEvent(true)` + `tryRinging`, which plays the ring every 3.5 s until the player is within 3.5 m. Clicking the button = `playerUsedOn` with lookAtComponent `button_phone`.
- Haunt has no hooks, so an answer = `mainPlayer.lookAtComponent` is `button_phone` while E or the left mouse button goes down, within 3 m (polled 0.1 s).
- Sleep `mainGamemode:sleep(None, true, false)` (as the mattress), money `mainGamemode:addPoints(n)`, base alarm `trigger_alarm_C:runTrigger(nil, 1/0)`.

## Outcomes (weights in F7 > Debug > Scare tuning > Phone spook)
User's: basic (can't answer), hurt, Sikke hello (+ random Sikke spook or nothing), power cut, room light off, away-only (stops when the door to it opens), base alarm on answer, spooky email, sleep, $1-100 (very rare), random scare per price tier (rarer the pricier). User's picks from the brainstorm: A breathing on the line, C callback knock 10 s later, D won't stop (faster, silence, figure behind), E lights flicker with every ring (add-on, ph_flicker %, on top of any outcome), F footsteps behind, G missed-call email when ignored. Not built: B cat and mouse, H radar blip, I Kerfur looks, J laugh + flashlight.

Payoffs run when the phone is answered (click). Ignored = nothing, except G. Cleanup on every exit (answer, time up, PANIC, mod off, level change, sleep/dream/death): ring stopped, glow hidden, lamps back, alarm off, figure removed. Frozen while the game is paused.

1.9.94 (planned as 1.9.85): pickup sound on every answer (not the can't-be-answered one): assets/phone/phone_pickup.wav, a synthesized handset lift made by kits/phone/pickup_gen.py (the game has no handset sound; the desk phone only has redphone, its ring), played through sikke.lua's MediaPlayer. Money plays a random assets/phone/money_*.wav at the player through sikke.lua's MediaPlayer (the owner's Upgrade, Promo, Success, 22050 Hz stereo, 6.6-7.4 s).
