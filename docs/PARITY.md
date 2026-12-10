# Discord vs HauntBot window (Player board): feature parity

Checked 2026-12-04 against bot/HauntBot.cs 1.9.33. "App" = the Player board in the HauntBot window, which sends
through #haunt-bus to the chosen player's HauntBot (each friend there pays from their own board Spook Points).

| Feature | Discord | App | Status |
|---|---|---|---|
| Send a scare, by price | /spook1 ... /spook10 | Price list + scare list | Same |
| Search every scare (any price, typos ok) | /spook (1.9.33) | "Find a scare" box (1.9.33) | Same |
| Fast search card: words, theme, max price, discounted only; pick from a list to send (1.9.78) | /haunt-search (+ New search pop-up, theme list, buttons) | "Find a scare" box + Pick a scare | Android: mirror it (docs/SEARCH.md) |
| What is discounted now, and why (1.9.78) | /haunt-discounts (1.9.83; was /discounts) | Pick a scare gold "(X% cheaper!)" tags (1.9.69) | App shows prices only; Android: mirror /discounts |
| Home menu with buttons for every feature below (1.9.81) | /haunt (1.9.83; was /haunt-menu) (hidden card, Home on every screen; admins: Post menu button, PANIC) | (the window is the app) | Android: its tabs already are the menu; mirror the new entries below |
| Send options for picked scares: delay + skip cooldown (1.9.81) | /haunt-menu > Send options (applies to menu and /haunt-search picks) | Delay picker + Skip wait | Android: has delay + Skip wait |
| Open a pot or vote from a list (1.9.81) | /haunt-menu > Teamwork (pool-only first, then dearest 25) | No | Android: check its pot/vote pickers cover pool-only spooks |
| Blocks from buttons (1.9.81) | /haunt-menu > Blocks (user lists, this server) | Servers and blocks | Android: "You" page (player's own phone) |
| Random scare | /spook-random | Price list > "Random scare" | Same |
| Tease / payoff / tease + payoff | /spook-tease, /spook-payoff, /spook-bundle | In the price lists and search | Same |
| Delay before it happens | delay: option | Delay picker (1.9.33) | Same (app keeps it on the sender's PC) |
| Cancel waiting scares | /haunt-cancel | "Cancel waiting" (1.9.33) | Same |
| In-game email | /haunt-email subject text | Email subject + text | Same |
| Email sender | /haunt-email from: | "From:" picker (1.9.33) | Same |
| Pick a player / everyone | player: (only online, 1.9.33) | Player list (only online, 1.9.33) | Same |
| Status: on/off, Spook Points, free daily scare, waiting, bonus/streak/mission, heat, caught/safe, cooldowns, last result | /haunt-status | Right panel | Same |
| Armed teases (payoff cheaper now) | /haunt-status | Right panel (1.9.33) | Same |
| Open pots and votes | shown in the message | Shown in the right panel | Same (view) |
| PANIC | /haunt-panic (admins) | PANIC button | Same |
| Start or join a fear pot / vote | /haunt-pot, /haunt-vote, buttons | No | Discord only: pledges belong to Discord accounts and live on Discord buttons (budget per Discord user) |
| Pool-only big spooks | /haunt-pot | No | Discord only, same reason (a second Discord friend confirms) |
| Ritual | /haunt-ritual + Join button | No | Discord only: it is a public channel post friends join with a button |
| Voice clip | /voice clip: | No | Discord only: the file is a Discord upload; the bus channel carries text only |
| Soundboard sounds | Discord soundboard in voice | No | Discord only by nature (a Discord voice feature) |
| Button panel | /haunt-panel | (the board is the app's panel) | n/a |
| Alerts by DM | /haunt-notify | No | Discord only (DMs) |
| "This is me" (no alerts about my own game) | /haunt-iam | Hint in the log if not linked (1.9.33) | Discord only (needs the Discord account) |
| Yellow *NEW* on new spooks (1.9.84, docs/NEW-SPOOKS.md) | 🟨 *NEW* in choices, buttons, search and pot lists | Pick a scare page (yellow) | Android: Pick a scare + pot/vote lists (yellow) |

## Who gets notified (1.9.33 check)
Only two things send a notification, both as DMs to friends who typed /haunt-notify on:True:
pot/vote openings and missions. Both skip the player whose game it is (linked with /haunt-iam). Every other post
(pots, votes, ritual, answers) sends with allowed_mentions empty, so it pings nobody; answers are only visible to the sender.
Public channel posts (ritual, /haunt-panel, #haunt-bus) are also sent silent (flag 4096), so a channel set to
"All messages" does not notify either.
Until the player has typed /haunt-iam once, HauntBot sends no pot, vote or mission DMs at all (user's choice), and its log says so.
Fixed in 1.9.33: the /haunt-iam link was by name, so after a rename the player got DMs about their own game again.
It now also stores the PC's fixed id, and Save in the app moves links from the old name to the new one.
