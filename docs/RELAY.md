# Relay (Moddy, Thunderstore 0.9.2) for Haunt: study 2026-12-04

Sources read: Thunderstore page v0.9.2 (README), Blueprint README on blueprintue (g3s09x9c).
Source repo github.com/modestimpala/Relay and the package zip could not be downloaded from here (blocked), so
signatures below are from the README, not from the pak. Relay is not installed in the r2modman profile.

## What Relay is
Blueprint API (`/Game/Mods/Relay/RelayLib`, CDO `Default__RelayLib_C`) backed by a shimloader DLL
(`Mods/Moddy-Relay/dlls/main.dll`) + `Relay.pak`. Version checks: `Relay_Version()` (0 = no DLL, 3 now),
`Relay_NetVersion()` (19). Public test, no lobby, every player needs the same DLL+pak+rules.

## Key limit for Haunt
Haunt is UE4SS Lua. Lua can call Relay's plain functions on the RelayLib CDO (e.g. Relay_Version), but almost
every useful Relay feature answers through Blueprint delegates (Sub.OnFired, Net.OnMessage, OnConnect, keybind
press events, voice sinks). UE4SS Lua cannot bind those. Real use needs a small Haunt Blueprint pak
(UE 4.27 editor) as a bridge.

## Per feature
| Relay feature | Use for Haunt | Verdict |
|---|---|---|
| Relay_Watch hooks (observe/modify/cancel BP calls) | react to player actions | No gain: Haunt already hooks BP functions with UE4SS RegisterHook (reactive.lua). Cancel rewrites bytecode, risky for saves. |
| Notifications | "mod out of date" popup | Relay has none. Built with the game's own lib_C.addHint instead (no Relay needed); now owned by thread "Add in-game update notice to Haunt". |
| Voice API (mic capture/playback, opt-in) | Discord sound from an object | Doesn't fit: it captures the local mic, not Discord's audio. DISCORD-SOUND-OBJECT.md plan A (pan Discord's Windows audio session) stays better. |
| Networking + replication (UDP, friend codes, encrypted) | co-op scare routing instead of Multivoid | Best long-term base (per-player inventory/grab adapters, typed messages, Relay_NetExcludeClass for per-player scares). Needs BP bridge pak, all players on same Relay build, network opt-in, public test. Big: needs user decision. |
| RegisterDream / RegisterEvent / RegisterKeybind / RegisterShopItem (WIP) | Haunt dreams (DREAMS.md), night events, F7 as a real game keybind, haunted shop items | Possible later via the BP bridge; WIP in Relay. Removing Relay can reset keybinds. |
| Relay_Emit / SubscribeTag | tell other Relay mods about scares | Low value now. |

## Recommendation
Nothing Relay-specific is safe and useful from Lua alone today. If wanted: one optional Haunt BP bridge pak
(`HauntRelay.pak`, LogicMods) that only loads when Relay is present, step 1 = Relay detection + co-op scare
routing over Relay messages (network off unless the player hosts/joins; explained in README). Haunt keeps working
without it.
