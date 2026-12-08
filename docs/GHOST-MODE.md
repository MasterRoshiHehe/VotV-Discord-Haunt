# Ghost mode: a friend "joins" the player's game as a ghost (study, 2026-12-08)

Research only, nothing built. Asked by a friend: join the player's game as an invisible presence that moves
objects, opens doors, flickers lights. Checked: Haunt 1.9.65 Lua (`main.lua` inbox/`command()`, door, switch,
lamp, throw/moved/tip code, `where.lua`), HauntBot `#haunt-bus` protocol (`HB1 st/cmd/res`), docs
COOP-MULTIVOID.md (2026-12-03), ANDROID-APP.md, DISCORD-SOUND-OBJECT.md; game dumps (build CL-18319896):
`main/mainPlayer.txt` (use path, `noclip`), `objects/door.txt`.

## Verdict

**Yes, in two realistic sizes, and neither needs us to write multiplayer.**

- **Small (recommended first): "Poltergeist remote".** The friend watches the player's Discord stream and
  picks *what* to touch from a live list of things near the player (doors, switches, lamps, cupboards,
  loose items). Haunt does it in the game 1-2 s later. Uses the Discord link that already exists. ~3 days.
- **Big: "Ghost client" through Multivoid** (the existing VOTV co-op mod). The friend really walks around the
  player's world in real time, hidden from the player, and opens doors / flips switches / carries items with
  their own hands. We'd only add hiding + ghost rules on top of Multivoid. ~4-6 days, but only after the
  co-op blockers from COOP-MULTIVOID.md are tested (game version, Multivoid + Haunt, Multivoid + VR).

A home-made multiplayer mode is not needed and not recommended (weeks, and Multivoid already exists).

## Key game finding: one call does "press E on it"

The player's E key ends in: line trace from the camera, cast the hit actor to the game's `int_player`
interface, call `player_use(player, hit)` (`mainPlayer.txt` 15D0B..15E94). **118 game classes implement
`player_use`** (doors, switches, cupboards, appliances, buttons...). So Haunt can make "the ghost pressed E on
that thing" for anything the player could press, through the game's own code (sounds, animations, saving
work as normal). Haunt already does the special cases: `door:doorOpen/doorClose`, `lightswitch:use()`,
lamp `setActive` flicker, prop `AddImpulse` (throw/tip), `K2_SetActorLocationAndRotation` (moved).

## Tiers, cheapest first

| Tier | What the ghost can do | How | Lag | Effort |
|---|---|---|---|---|
| 0. Today | Paid scares (60+), soundboard, voice clips, emails | `/spook`, Player board | 1-2 s | done |
| 1. Poltergeist remote | Pick a real object near the player and act on it: open/close/slam a door, flip a switch, flicker one room's lights, open a cupboard, knock/throw/tip/slide an item, turn a tap, press a button | New `fx ghost <id> <action>` inbox line; Haunt publishes a short "things near you" list (id, name, room, distance, allowed actions) in `haunt_status.txt`; HauntBot shows it as Discord buttons/menus and in the Player board | 1-2 s | ~3 days |
| 2. Ghost map | Same actions, but on a top-down map in the HauntBot window (player dot + facing, object dots, click = action menu); later the same view in the Android app | Positions every 2 s via `haunt_status.txt` -> `HB1 st` (already sent every 10 s; ghost sessions send more often) | 2-4 s view, 1-2 s act | +3-4 days on top of 1 |
| 3. Ghost presence | A visible-on-purpose ghost body: the friend steers a figure (existing hallucination NPC or Sikke) with "go there / stand / stare / vanish", footsteps follow it | Waypoints, not joystick (Discord lag is too high for live steering) | 1-2 s | +3-5 days |
| 4. Ghost client (Multivoid) | Everything a player can do, live: walk/noclip through the base, open doors, flip switches, carry and drop items (player sees them float), stand behind the player | Friend runs VOTV + Multivoid + Haunt in "ghost" role; Haunt on the player's PC hides the friend's puppet (body, name tag, shadow, footsteps); friend's Haunt turns on noclip + no collision | real time | 4-6 days *after* co-op tests pass |
| 5. Own multiplayer | Same as 4 | Write netcode ourselves | - | weeks; no |

### Tier 1 details

- **What's offered**: only things in the player's current room or within ~15 m, max ~20, re-listed every 2 s.
  Each entry: short id, plain name ("bedroom door", "server room lights", "mug on the desk"), and actions
  the game allows for it. Uses the room names `where.lua` already finds.
- **Doing it**: door = `doorOpen/doorClose` (existing scare 3 code), switch = `use()` (scare 18), lamp flicker
  = `setActive` steps (scare 2), item = impulse/slide (scares 12/21/22), anything else = `player_use` as if the
  player pressed E (new, per-class allow list, start with cupboards, taps, buttons, radios, TV).
- **Rules (same as scares)**: Haunter role only, off by default ("Allow ghost" in F7 > Haunt and the VR menu),
  one ghost at a time, priced per action (cheap, e.g. 1-3 points) or as a paid "possession" of N minutes
  with a cooldown, PANIC ends it, waits while asleep/paused/dreaming, nothing while the player is on a
  screen, the player never sees who. Every action logged with who and result.
- **What it can't do**: see. Vision = the player's Discord stream (or the board's time/place/activity line).
- **Open design point**: moving a real item or opening a real door changes the save (scares 3/18/22 already
  do this). Optional "put it back after 2 min" for items.

### Tier 4 details (from COOP-MULTIVOID.md)

- Multivoid already syncs: door open/close (a client's request goes to the host), light switch `use()`,
  lockers/cupboard lids, appliance actions, held items. Not synced: sounds, flicker, impulses on loose props.
  So the ghost client gets doors/switches/carried items for free; Haunt scares still run on the player's PC.
- Needs testing first: (1) same game build on both PCs (Multivoid targets 0.9.0n, user's exe is newer),
  (2) Haunt + Multivoid in one game, (3) UEVR + Multivoid (player in VR), (4) can Haunt hide a puppet fully
  (mesh, nameplate, shadow, sounds), (5) does the puppet move through walls with noclip.
- The friend needs the game (free) and Multivoid installed; the player hosts.

## Network and safety

| Tier | New network | Notes |
|---|---|---|
| 0-3 | **None.** Same path as now: Discord -> HauntBot -> inbox file -> Haunt. No ports, no new exe. | `#haunt-bus` messages grow a little; Discord's ~5 messages / 5 s per channel limit means ghost sessions use one edited message, not new ones |
| 2 in Android app | The relay from ANDROID-APP.md (outgoing only) | Only if that app is built |
| 4 | **Multivoid's own peer-to-peer connection** (Valve GameNetworkingSockets). Not our code, but it's a network connection between two PCs | Needs your approval; public README must say ghost mode uses Multivoid's networking and is optional |
| 5 | Own netcode, open port | No |

Release safety (docs SAFETY): tiers 1-3 add no network code, no new files outside `%LOCALAPPDATA%\VotV\`,
no .bat. Ghost off by default, explained in README. Abuse guard: only Haunter role, one ghost, PANIC, per-action
price, max actions per minute, never damage or kill the player, never touch the save menu, PC or quit.

## Recommendation

1. Build **tier 1** first (about 3 days, 1-2 builds): it gives the friend "I'm the ghost in your house"
   with what we already have, and it's the base for tiers 2-4.
2. Add **tier 2 map** if the friend likes it.
3. Only consider **tier 4** if you also want Haunt co-op (same tests, shared work); otherwise skip it.

## Open questions

1. Is the friend happy watching your Discord stream to see (tier 1), or is seeing the world themself the whole
   point (only tier 4 gives that)?
2. Pricing: per action (e.g. 1-3 Spook Points each) or a paid possession of a few minutes?
3. Should moved items / opened doors put themselves back after a while, or stay like real changes?
4. Tier 4: OK in principle to rely on Multivoid's peer-to-peer connection (a second PC joins your game)?
5. Who may ghost: any Haunter, or only friends you mark?
