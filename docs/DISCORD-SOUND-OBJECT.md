# Discord sound from an in-game object or place

Study 2026-12-04 (thread "Study Discord sound from an in-game object"). Research only, nothing built.
**PINNED by user 2026-12-04.** Intent (user): this is for SPOOKS (friends' soundboard sounds/clips as scares from an object or place), NOT for bringing Discord itself (live chat) into the game. A resumed design must keep it a scare: sounds go to the spot only as a spook, priced/limited like other scares; normal Discord stays normal.

Haunt 1.9.35 / HauntBot.cs as on the PC (F:\Moddings\VOTV\Haunt), game CL-18319896.

## 1. Why the soundboard "doesn't really work"

**Cause (proven from code + Discord docs):** HauntBot never receives soundboard plays.
- HauntBot reacts to the gateway event `VOICE_CHANNEL_EFFECT_SEND` (`HauntBot.cs` `OnSoundboard`, ~line 2099).
- Discord sends that event only "in a voice channel the current user is connected to"
  ([gateway events](https://docs.discord.com/developers/events/gateway-events)). The *current user* is the bot.
- HauntBot never joins a voice channel (no gateway op 4 anywhere; it only sets the GUILD_VOICE_STATES intent).
- Evidence: `hauntbot.log` (all sessions, 2026-12-02..04) has **zero** "soundboard" lines; `Soundboard()` logs every
  sound it handles. `haunt.log` has no `soundboard` scare either. So the feature has never fired.
- Joining voice to fix it is heavy: op 4 alone probably gets the bot dropped without a voice websocket, and voice
  connections now need Discord's DAVE end-to-end encryption handshake. Not worth it for one event.

Second weakness (even when it worked, e.g. `/voice` clips): HauntBot plays clips through Windows' MediaPlayer with
left/right **balance + volume** only. No game reverb, no walls, no game volume slider; feels "in your headphones".

## 2. How the Sims 4 portal did it (handoff 9A.5)

No capture. `discordaudio.cpp` walked Windows' per-app audio sessions (`IAudioSessionManager2`) of every
`discord*.exe` and set **left/right volume of Discord's own session** from the screen's position vs the head; muted
when no screen; a `%TEMP%` marker file restored volume after a crash. Note: the handoff lists Discord audio as
"compiled, awaiting a headset test", so left/right panning of another app's session is **not proven**.

## 3. Game facts (DECOMPILE RULE: dumps checked)

- Radios and TVs play sound through UE's media framework: `MediaSoundComponent` + `MediaPlayer`
  (`objects/prop_radio`, `prop_radioNew` [mono, `att_default`, class `cl_effects`], `prop_radio_internet`
  [`att_far`, `cl_effects_nopause`], `prop_tv2` [`att_default`, `cl_effects_nopause`]).
- `prop_radio_internet` and `prop_tv2` call `MediaPlayer::OpenUrl` **and `MediaPlayer::OpenFile`**: the game itself
  plays sound files and web streams at runtime. The old HauntBot comment "the game can't load mp3 at runtime" is
  wrong for this route (it is true only for `USoundWave` assets).
- Haunt already plays 3D game sounds with `PlaySoundAtLocation` / `SpawnSoundAtLocation` + `ATT_NEAR/ATT_FAR`
  (main.lua 318-348) and does line traces (occlusion checks) in several scares.
- Other candidates seen: `radioBox`, `prop_radio_atv`, `trigger_speaker*` (map speakers), `basementGrate`,
  `prop_basementSecretWall`, `waterVolume_basementFlooder` (the basement exists as a map area; no named
  "room" actor found, so places are best stored as coordinates).

## 4. Options

| | What | Live voice? | Soundboard? | Real 3D (walls, reverb, game volume) | Effort | Risk |
|---|---|---|---|---|---|---|
| **A. Discord speaker (session pan)** | Like Sims 4: HauntBot sets Discord's own Windows audio volume L/R from the emitter's spot vs the head (pose from the mod, 10/s). Everything Discord plays on this PC (friends talking, soundboard, clips) seems to come from the object/place. | **Yes** | Yes (heard through the player's own Discord client) | Pan + distance + "muffled behind walls" (volume drop from a line trace). No real reverb. | ~1 day | L/R per-app volume on another process's session is unproven (needs a 30-min probe first). Volume-only fallback still works. |
| **B. Game-side clip player** | Mod spawns its own hidden emitter (MediaSoundComponent + MediaPlayer, the way radios/TVs do) at the object/place and calls `OpenFile` on the clip HauntBot downloaded. | No | Only if the bot hears it (it doesn't, see 1) | **Yes**, fully in the game's mix (attenuation, sound class, pause). | ~1 day | Creating MediaPlayer/MediaSoundComponent from UE4SS Lua untested; fallback = spawn a hidden `prop_radioNew_C` and use its MediaSound. |
| **C. Capture Discord's audio** | Windows 10 2004+ per-process loopback capture of Discord, re-rendered by HauntBot (or streamed to the game). | Yes | Yes | With HauntBot render: same as A but true HRTF possible. Into the game: seconds of latency. | 3-5 days | Looks like "records audio" in a public build (release-safety), opt-in only; unclear if capture still works while Discord's own output is muted. Not recommended now. |

## 5. Recommendation

**A as the main feature ("Discord speaker"), B later for `/voice` clips.**
- A is exactly the Sims 4 idea without the screen, and it also gives **live voice from the object**, which was
  thought impossible (we never decrypt anything: we only turn Discord's volume knobs on this PC).
- Retire the bot-side soundboard scare (or hide it): with A, soundboard sounds already come from the speaker
  through the player's own Discord. Trade-off: those plays no longer cost Spook Points or obey cooldowns (see Q3).
- Replaces today's "mute Discord during soundboard" toggle.
- Step 0 (before building): a probe button in HauntBot "Test Discord speaker: left / right" that sets Discord's
  session to 100/0 then 0/100 for 2 s each and logs whether Windows accepted it. If L/R is refused, ship A with
  distance volume + muffle only, and revisit C.

### Emitter: object or place (user add-on 2026-12-04)
Modes (F7 menu > Audio > Discord speaker; VR menu Haunt page later):
- **Off** (Discord sounds normal).
- **Object**: "Use what I'm looking at" stores the actor (class + spot). Sound follows the object if carried.
  After a reload the mod re-finds the nearest actor of the same class within 1 m of the saved spot.
  Default suggestion: a radio (`prop_radioNew` / `prop_radio`) or TV (`prop_tv2`).
- **Place**: "Use this spot" stores where the player stands (e.g. the basement). Up to 5 named slots
  (Place 1..5) so friends' audio can be moved between e.g. basement / base / tower.
- Options: max distance (default 25 m, quiet beyond), floor volume (default 10 %, so friends never fully vanish;
  0 = silent when far), muffle behind walls (default on, -50 %), left/right strength.
- Safety: on game exit, mod off, PANIC or HauntBot crash Discord's volume is restored (marker file like Sims 4;
  HauntBot restores on start if the marker exists). Works flat and VR (pose comes from the camera).

### Data flow (A)
mod (Lua): while mode != Off, write `haunt_pose.txt` (head x y z yaw) + `haunt_speaker.txt` (emitter x y z,
blocked 0/1) 10/s -> HauntBot: every 100 ms compute gains -> set Discord session channel volumes
(existing `DiscordMute` COM code, add `IChannelAudioVolume`). No network, no capture.

## 6. Open questions for the user
1. Which object first: radio, TV, or any object you point at? (Recommended: any object, radio as the example.)
2. Place mode: is "stand there and press Use this spot" OK, or do you want ready-made names (basement, base,
   tower) built in? (Recommended: stand-and-save, 5 slots.)
3. Soundboard via your own Discord no longer costs Spook Points or has a cooldown (anyone in the call can play).
   OK, or keep a paid version (needs the bot in voice, big job)?
4. When you walk far away, should friends go fully silent or stay faintly audible? (Recommended: 10 % floor.)
5. Should it also move friends' live talking, or only when a haunter "takes over" the speaker? (A moves
   everything Discord plays while it is on.)
