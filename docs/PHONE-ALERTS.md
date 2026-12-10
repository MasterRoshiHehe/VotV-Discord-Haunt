# Phone alerts (1.9.85)

User 2026-12-10: notifications in the Haunt Companion app, each switchable on the You page.

## How they travel
HauntBot (Phone app ticked) -> relay op "ev" -> phones of the same Discord servers (relay keeps them 2 h; a phone asks
"evsince" after a reconnect). The app's AlertService (foreground service, type specialUse, silent "Haunt alerts are on"
notice, ping every 2 min) keeps the link open while the app is closed; BootReceiver restarts it after a reboot or an
update. Chosen over Firebase push (needs a Firebase project + keys in the app and HauntBot) and over WorkManager polling
(15 min at best, much later in Doze: a 3-minute fear pot would be over).

## The 8 kinds (bot/PhoneAlerts.cs, app Alerts.kt)
| id | when | from | default |
|---|---|---|---|
| online | the player's game started with Haunt on (again only after 10 min away) | haunt_status.txt fresh + enabled=1 | on |
| sale | Pick a scare's discounted list goes from none to some (at most every 10 min) | status prices vs base | off (noisy: heat) |
| team | fear pot, vote or ritual opened (the starter is skipped) | PotStart / RitualStart | on |
| reset | Clear all cooldowns happened (friend or pot) | FireScare / RunBoard / PotClose answer "Done" | on |
| full | a haunter's wallet reaches budget_max; only that friend | status pool_u<id>; game closed: haunt_wallets.txt + closed_x | on |
| night | game clock reaches 21:00, or nightfall goes idle -> fall/pending | status gtime, nightfall | on |
| cd | a scare YOU sent has a cooldown of 60 s+ and it ended; only you | status cd_<scare> | on |
| mission | a bonus mission was posted | MissionLoop | on |

The player of each PC (/haunt-iam, paired phones) is skipped for alerts about their own game.

## Limits
- Alerts need the player's HauntBot running with Phone app on (the game alone can't send).
- "Night" uses 21:00-06:00 (VOTV's night per docs NIGHTFALL.md); the night_shift/night_hour pool spooks are price
  events, not darkness, so they don't count.
- "full" while every game is closed is worked out from the wallet file the same way the mod will at its next start;
  several players' HauntBots may each see it: the app shows one per 30 min.
- Some phone makers (Xiaomi, Huawei, some Samsung modes) still close background apps: "Battery: don't cut it" helps.

Tests: test/t_alerts.cs (mono, 18 checks), relay/test/relay.test.mjs (36 checks, 4 for alerts).
