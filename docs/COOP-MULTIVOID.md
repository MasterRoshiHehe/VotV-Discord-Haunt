# Haunt in co-op (Multivoid): feasibility study

2026-12-03. Research only, nothing built. SPOILERS (scare mechanics), like SCARES.md.
Sources: Multivoid source at github.com/VOTV-MP/Multivoid commit edc0c31 (2026-12-03, MIT), its docs
`architecture.md`, `scope.md`, `devices.md`, `props.md`, `prop-coasting.md`, `events-and-weather.md`,
`versioning.md`, `sdk_profile_names.h` (NPC allowlist), `spawn_authority.cpp`, `roach_sync.cpp`,
`prop_spawn_authoring.h`, `weather_lightning.cpp`; Haunt `mod/Scripts/main.lua`, `more.lua`,
`interference.lua`, `bot/HauntBot.cs`, `docs/MULTIPLAYER.md`, `docs/SCARES.md`; game exe header.

## Verdict

**Feasible, and the "hallucination for one player" option comes almost for free.** Most scares
(about 40 of 60) are already individual: they only touch the machine they run on. The work is
routing: individual scares run on each targeted player's own PC, global ones only on the host's PC.
Three blockers to test first, before any code: the game version, Haunt and Multivoid in one process,
and VR plus Multivoid.

## 1. How co-op works (Multivoid)

- VOTV has no multiplayer. Multivoid (Thunderstore `Pelmentor/Multivoid`) adds it with its own
  network code (Valve GameNetworkingSockets), not Unreal replication. Each player runs a full copy of
  the game; the mod is a UE4SS DLL, so **UE4SS loads on every player's PC and Haunt's Lua runs on
  each one**. Up to 8 players (host + 7; host default 2).
- **The host owns the shared world**: power, light groups, doors, weather, clock, emails, roaches,
  NPCs, props at rest. A client asks the host ("intent"), the host does it and tells everyone.
- What syncs is a fixed list (`scope.md`): "anything not listed is deliberately not synced".
  **Sounds, screen effects, post-process, sanity and the game's hallucination NPCs
  (`npc_insanity_*`, `eyer_C`) are not on it**, so they stay on the machine that made them.
- Multivoid watches specific game functions ("verbs"). Examples that matter for Haunt:
  - door `doorOpen`/`doorClose`: host sends to all; **on a client these are refused** (become a
    request to the host).
  - light group `runTrigger`: host sends; **refused on a client**.
  - light switch `use()`, locker `open`, cupboard lids, appliance `actionOptionIndex`: sent by
    whichever player ran them, relayed to all.
  - props spawned through `spawnPropThroughGamemode`: on the host, every new prop is sent to all; on
    a client, only spawns from the spawn menu/toolgun cross, **anything else stays local**.
  - roaches: host sends its list every second; a client's own roaches are overwritten.
  - emails: the host's append goes to everyone.
  - Not watched: single lamp `setActive`, `updLig`, `setPower` called directly, sky flash
    `daynightCycle.ligh()`, `door.jam`, alarm lamps, prop impulses (only player body pushes and held
    items stream).

**Consequence: the same Haunt call behaves differently on the host and on a client.** On the host,
anything that touches a synced verb becomes global. On a client it is either local, sent to the host
(global), or refused (Haunt would report "done" while nothing happened).

## 2. Every scare classified

I = individual (only the target sees/hears it). G = global (everyone in the session).
D = individual but leaves a desync (the item/tap really changed only for one PC; harmless until
someone grabs or uses it, then it snaps to the host's state). X = fails on a client.
"Host" / "Client" = which PC the scare runs on. (?) = read from source, not tested.

| # | Scare | Host | Client | Why |
|---|---|---|---|---|
| 1 | sound | I | I | PlaySoundAtLocation, local |
| 2 | flicker | I | I | lamp setActive/updLig, not watched (?) |
| 3 | door | G | G or X (?) | door verbs: host sends; client refused / asks host |
| 4 | spawn item | G | D | spawnPropThroughGamemode: host births sync, client's stay local |
| 5 | figure | I | I | npc_insanity_* not on the NPC allowlist |
| 6 | ghost | I | I | same |
| 7 | sting | I | I | sanity ticker scare(0), sanity not synced |
| 8 | breath | I | I | sound |
| 9 | stalker | I | I | sounds |
| 10 | switch | G | X | lightRoot.runTrigger: refused on clients. Fix: use switch `use()` like 18 (then G) |
| 11 | power | I (?) | I (?) | setPower called directly, not the panel's watched apply. Must test |
| 12 | throw | D | D | impulse, not streamed |
| 13 | knock | I | I | sound |
| 14 | email | G | ? | host's email append syncs; client's unknown |
| 15 | hunt | I | I | lamps + sounds + figure |
| 16 | soundboard | I | I | HauntBot plays it on that PC |
| 17 | voice | I | I | same |
| 18 | lights out | G | G | switch use() is relayed |
| 19 | trip | I | I | your own ragdoll; others see you fall (ragdoll state syncs) |
| 20 | flashlight flicker | I | I | own light_R visibility |
| 21 | tip | D | D | impulse |
| 22 | moved | D | D | transform, not streamed |
| 23 | bang | I | I | sound |
| 24 | cupboard | G | G | locker open / lid verbs relayed (?) |
| 25 | cupboards | G | G | same |
| 26 | water | D | D | sets isOn + upd directly, not actionOptionIndex: only that PC's tap runs |
| 27 | light on | G | G | switch use() |
| 28 | doorside | G | D | spawned item, like 4 |
| 29 | chase | I | I | npc_insanity_corpse, local |
| 30 | false hunt | I | I | lamps + sounds |
| 31 | lockdown | G | X | doorClose refused on clients; jam and alarm lamps local |
| 32 | storm | I | I | sky flash ligh() + figure local; needs host's rain (synced) |
| 33 | don't look | I | I | figure + lamps |
| 34 | mannequin | G (messy) | D | prop spawn syncs on host, but its jumps are not streamed |
| 35 | ceiling | I + G item | I + D item | sounds local; the dropped item is a spawned prop |
| 36 | eyes | I | I | eyer_C not synced |
| 37 | presence | I + G door | I + X door | ends with a door |
| 38 | fog hunt | I | I | needs host's fog (synced) |
| 39 | ATV light | I | I | light visibility |
| 40 | ATV moved | D | D | impulse on a parked ATV |
| 41 | ATV engine | I | I | sound |
| 42 | interference | I | I | own runtime mesh actor + post-process |
| 43 | asmongold | G | X | host's roach list overwrites clients |
| 44 | rearrange | D | D | transforms |
| 45 | quiet | I | I | own SoundMix |
| 46 | ritual | picks 29-38 | | follows the scare it picks |
| 47 | watcher | I | I | figure |
| 48 | vent doll | I | I | runtime mesh / keldoll |
| 49 | copied steps | I | I | sounds |
| 50 | fake safe | I | I | sound + lamps |
| 51 | lights toward | I | I | lamps |
| 52 | don't move | I | I | lamps, sanity |
| 53 | infrasound | I | I | 2D sound |
| 54 | red light | I | I | lamp colours |
| 55 | shadow corner | I | I | lamps + figure |
| 56 | jerky | I | I | same |
| 57 | lurker | I | I | figure |
| 58 | fake-out | I | I | |
| 59 | long night | I | I | built from individual pieces |
| 60 | lurker finale | I | I | |

Summary: **individual on any PC**: 1, 2, 5-9, 13, 15-17, 19, 20, 23, 29, 30, 32, 33, 36, 38, 39, 41,
42, 45, 47-60 (plus 11 if the test confirms). **Global, run on the host**: 3, 10 (after the switch
fix), 14, 18, 24, 25, 27, 31, 43. **Desync on any PC**: 12, 21, 22, 26, 40, 44 (and 4, 28, 34 on a
client). Mixed: 35, 37.

## 3. How routing would work

- Every player who can be targeted runs Haunt + HauntBot (as today, docs/MULTIPLAYER.md).
- **Individual scare on N players** = the same command goes to each target's HauntBot; each PC
  rolls its own position around its own player. Already possible with `player:everyone`; needs only
  the per-scare class and the cost rule.
- **Global scare** = sent to the **host's** HauntBot, which runs it once; Multivoid shows it to all.
  If the host does not run Haunt, global scares are greyed out. A client's Haunt refuses global-only
  scares in co-op instead of reporting a fake "done".
- **Desync scares**: two options (question 6): (a) keep as individual hallucinations and put the item
  back after the scare, or (b) run them on the host so everyone sees the real move.
- Haunt must know it is in co-op and its role. Options, in order: Multivoid's puppets are real
  `mainPlayer_C` actors without a controller (count them = "in co-op with N"); role from
  `multivoid.log` lines or a menu setting "I am the host". Needs a look at a real session.

## 4. Bot design

- **Who is in the same game**: each HauntBot already posts its game's state to `#haunt-bus` every
  10 s. Add: in co-op yes/no, role, own position, puppet positions. Two players are in the same
  session when one PC's puppet stands where the other PC says its player is (same save = same world
  coordinates). No names, no IPs, no Multivoid data needed.
- **Player board / `/spookN`**: when a target is in a session, show its teammates and mark each scare
  `just them`, `pick players` or `everyone (world)`. Global scares show "hits all N players".
- **Costs** (proposal, to confirm): individual on 1 player = price; each extra player +50 %
  (3 players = 2x). Global = price x 1.5 once (it always hits everyone). Desync scares as individual.
  Cooldowns per target PC (as now); a global scare puts its cooldown on every player in the session.
- **Payment**: today each PC has its own fear budget per friend. Proposal: the spooker pays once from
  the main target's budget; the other targets' cooldowns still apply (question 4).
- Secrecy rules stay: the victims never see who sent it or that a pot is open.

## 5. Risks

1. **Game version.** Multivoid targets VOTV 0.9.0n (exe stamp 0x6A08597D, 2026-05-16). The user's exe
   is 0x6AF4B3E1 (2026-11-11), a newer build. Multivoid warns ("untested game version") and runs, or
   stands down if the engine reads wrong. Every player must run the same game build.
2. **Haunt + Multivoid in one process**: Multivoid detours ProcessEvent and the Blueprint script loop;
   Haunt's Lua calls go through both. Untested. Refused calls on clients make Haunt log false
   successes (we need outcome checks).
3. **VR + co-op**: Multivoid and UEVR both hook rendering (present) and ProcessEvent. Multivoid's own
   docs and ours (COMMUNITY-MODS.md) mark the pairing as untested.
4. Desync scares can make an item jump when another player grabs it.
5. Bot token is shared between players already (docs/MULTIPLAYER.md); unchanged.
6. Multivoid is alpha; its verb list changes often, so the table above needs re-checking per update.

## 6. Test plan before any code (needs two PCs)

1. Both PCs: same game build + Multivoid + Haunt in one r2modman profile; flat, no VR.
2. Join; on each PC run the Haunt test buttons for 1, 2, 3, 4, 10, 11, 12, 18, 26, 43 and note what the
   *other* PC sees. That settles every (?) in the table.
3. Then the same in VR on the user's PC.
