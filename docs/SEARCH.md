# /haunt-search, /discounts and the "real Discord app" question (2026-12-09, Haunt 1.9.78)

## Commands (HauntBot.cs, "1.9.78 /haunt-search and /discounts")
- `/haunt-search [find:] [theme:] [max_price:] [discounted:] [player:]`: hidden card. Lists up to 25 matches (name,
  price, "(was N, X% cheaper!)", cooldown). Row 1: pick list `fxs:<player>` sends the picked scare (same checks as
  /spook: role, block, per-friend wait, Spook Points in the game). Row 2: theme list `hst:<player>` (All, 7 themes,
  Discounted now). Row 3: buttons `hsn:` New search (modal `hsm:`, fields q + max) and `hsd:` Discounts / `hsa:` All.
  No autocomplete on purpose: every HauntBot answers every autocomplete keystroke (slow, and the first answer wins).
- `/discounts [player:]`: price rule (big scares % off), heat price, night shift, mission free scare, daily free
  scare, armed tease payoffs, then discounted scares (biggest saving first) + the same pick list and buttons.
  Heat/mission/tease lines are hidden from the player themself (/haunt-iam), like /haunt-status.
- Data: no new mod output. Uses cost_<id> (price now) and base_<id> (mod 1.9.69) from haunt_status.txt, price_rule,
  heat_price, nightshift, mission/mission_free, daily_free, armed_<theme>. Only the target player's HauntBot answers
  (ForMe), so prices are that player's own.
- Themes: SearchThemes keyword lists (word starts in name + id; keys with "_" match id prefixes). Edit there.
- Tests: test/t_search.cs (27 checks) + test/t_bot.cs; compile with mono mcs + test/wpf_stub.cs:
  `mcs -sdk:4.7.2 -langversion:5 -out:/tmp/hb.exe -r:System.Web.Extensions.dll -r:System.IO.Compression.dll -r:System.Windows.Forms.dll -r:System.Drawing.dll bot/HauntBot.cs test/wpf_stub.cs`
- Android app parity: mirror both (search filters + discount reasons).

## Can it be a real app inside Discord instead of slash commands?
Checked docs.discord.com 2026-12-09.
- **Discord Activity (embedded app, the "game window inside Discord")**: a web page in an iframe, started from an
  app launcher button. Needs the page hosted on a public web address and a small server that swaps the Discord login
  code for a token (client secret stays there). The game data is on the player's PC, so that server would also have
  to relay to HauntBot (the same relay the Android plan needs). Not possible with HauntBot alone; possible later
  together with the Android relay (Cloudflare Worker).
- **Message components (buttons, pick lists, pop-up forms)**: work with HauntBot as it is (no server). 1.9.78 uses
  them: /haunt-search and /discounts are already app-like cards. Next step if wanted: a `/haunt-menu` home card
  (status, points, Search, Discounts, Pots, Help buttons) that every other screen returns to, built with Components V2
  (containers, sections, text) for a nicer look.
- **User-installed app**: friends could use the commands in any server or DM. Discord sends those interactions over
  the same connection, but HauntBot's role and server checks assume a server; needs its own study.
- **App Directory**: listing is for public bots run by one owner; HauntBot is one bot run by each player's PC. Not a fit.
Recommendation: stay with HauntBot + components (cards with buttons and pick lists), add /haunt-menu next; an
Activity only together with the Android relay.

## 1.9.81 /haunt-menu (built 2026-12-09)
Home card (hidden, answer type 4 flag 64) -> every button/list answers type 7 (same message). Ids `pot:hm:<action>:<player>` (the "pot:" start keeps HauntBot 1.9.80 and older quiet: their pot code ignores ids whose 4th part is not their player name):
home, pick (search card), disc, stat (+cncl, refresh), send (dly list, skp toggle), mail (pop-up, `hm:mails:` -> normal
send path), team (pot list, vote multi-list 2-3, rit, ntf0/ntf1), help (hlp page list), iam, blk (ubk/uub user lists,
gbk/gub this server), who (player list, picked player's HauntBot answers), post + open (admins: public button that opens
the menu for whoever presses), panic -> panicgo (confirm). Role/block/admin checks = the slash commands'. Send options
live in memory per friend (until HauntBot restarts) and apply to fxs: picks (menu and /haunt-search).
Tests: test/t_menu.cs (34 checks: Discord limits per card, ids, points, discounts, mission, send options, pot lists).

## 1.9.88 Browse by price (2026-12-10)
User: Discord card had no way to sort/browse scares by price like /spook1../spook10 and the window's Pick a scare price buttons.
Added a "Browse by price" list (row 2, above themes; id pot:hm:prc:<player>, value all / random / price) with the window's tier names
and order (All prices (n), Teases / other (n), 0 points ... 12 points, Random scare). SearchCardAt(..., tier) filters to that price.
Pool-only scares stay out of the Discord lists as before (they need /haunt-pot). Tests: t_search 40, t_menu 34, t_bot 21, t_new 10, t_alerts 18.
