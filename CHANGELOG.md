# Changelog

## 1.9.94
- **The phone: you hear the receiver being picked up when you answer** (our own synthesized handset lift, the game has none), and it is ready for a happy jingle (one of three) when it pays out money. F7 > Debug > Scare tuning > Phone spook: jingle on/off, jingle volume, pickup volume. The jingle files are not in this build yet.

## 1.9.93
- **Sikke behind you no longer just stands there.** Each time he picks one of 7 endings: gone in a shadow poof with a sound, charges you (knock-down + SHOCK), runs away, runs away and turns up behind you again later, crawls off on all fours, follows you (right behind you every time you look away), or says something and vanishes. Never noticed for 25 s: the ending happens anyway.
- Same for "closer every time" and "behind you, then closer": if you stop looking for 20 s, walk 10 m away, or the time runs out, he takes one of those endings instead of waiting forever.
- F7 > Haunt settings: "Sikke behind you ending: ..." switches each ending on or off, plus speeds, distances and times. F7 Tests has one row per ending.

## 1.9.92
- **Phone app reaches every friend.** Friends who play with HauntBot but never turned on "Phone app" now show on the phone's
  Player board too. Your own HauntBot passes the scare on to them through #haunt-bus, the same way the window does, and it uses
  your own Spook Points. Your friends don't need to update or change anything. Spooks, random spooks, emails, waiting and
  Cancel waiting work; voice clips, sounds and team scares still need the friend's own HauntBot with Phone app on.

## 1.9.91
- **Your Spook Points at the top.** The HauntBot window shows "Spook Points 4/10" in gold in the title row of the Player board
  (between "Player board" and "How to") and of the Pick a scare page, so you see it while you browse scares. The phone app shows it
  in the top bar of the Haunt tab and on its Pick a scare page. It updates live (every second in the window), the same number as
  "Your Spook Points here" in the info box, which stays. It is empty when no player is picked, for Everyone, and for your own game.
- **NEW tags:** Sikke in a chair is not new any more (it was new in 1.9.87 to 1.9.89).

## 1.9.90
- **Sikke at the camera lens fixed.** He only ever shows on the camera now, never in the room (his light only lights him).
  He used to stay on the camera for up to 11 minutes: Haunt never noticed you were watching that camera, so his scream
  and the dead feed never came. Now: watch him 2.5 s and he screams and the feed dies; look away from that camera for
  1.5 s, or walk up to the camera, and he is gone; 20 s at most. F7 > Debug > Scare tuning > Other has both times.
- **Figure on the camera feed** (same cause): it now goes when you leave that camera, as it was meant to.
- **Sikke at the camera lens: 6 random endings.** Each time he picks one: (1) he screams and the feed dies; (2) he just stares,
  and if you then walk to that camera within 2 minutes a Sikke spook starts there, bigger the calmer you are (heat meter);
  (3) his back is to the camera and he slowly turns round to face you, then screams; (4) with 2+ cameras: every camera
  you switch to that is nearer to you has him on it, and on the nearest one the feed dies and he says "hello" right
  behind you; (5) the picture freezes with him in it: look away and back and he is right at the lens; (6) one static
  blip, he is gone, and a door near you bangs. Each ending can be switched off in F7 > Debug > Scare tuning > Other.

## 1.9.89
- **PANIC no longer turns Haunt off.** It stops every running scare and sound at once, drops scares that were waiting
  (asleep/paused) and puts lights and power back. Haunt and random scares stay on, so you don't have to switch them back on in F7.
- **No PANIC from Discord.** Only you can press PANIC: Haunt menu (F7) or the HauntBot app (window or phone, your own PC).
  /haunt-panic is gone, the /haunt menu has no PANIC button, and the player board (window and phone app) has no PANIC
  for other players. A PANIC sent by an older HauntBot or board is ignored by the mod (logged in haunt.log).

## 1.9.88
- **Discord: browse scares by price again.** The /haunt Pick a scare card (and /haunt-search, /haunt-discounts) has a "Browse by price" list,
  the same choices as the HauntBot window's Pick a scare price buttons: All prices, Teases / other, 0 points, 1 point, 2 points ... (with how many
  scares each), Random scare. Pick a price and the card shows only the scares of that price, with their discounts and cooldowns as before.

## 1.9.87
- **New spook (4 points): Sikke sits in a chair.** He sits in a chair, couch or bench you aren't looking at: in your room if there is one,
  else the next room, and so on. He sits in one of 3 poses (random) and stays until you look at him. Then he is gone in the shadow smoke
  with a "no". If the lights near him or you are on (or your flashlight), they flicker and he goes in the dark they leave.
  F7 > Debug > Scare tuning > Sikke in a chair has his pose, the usual position offsets, how long he waits and the flicker times.
- **NEW tags:** Sikke in a chair is new. The mannequin and the phone are not new any more.

## 1.9.86
- **HauntBot answers commands while your game is closed.** With "Start with the game" on, HauntBot used to wait in the tray *disconnected* until
  the game started, so a friend's /haunt (or any command) got Discord's "The application did not respond". Now it connects to Discord as soon as it
  starts and stays connected: friends get "the game is not running" (the menu still opens, Spook Points still refill). Press Stop to go offline;
  it then stays offline until you press Start.

## 1.9.85
- **Haunt Companion: phone notifications, also while the app is closed.** Switch each one on or off on the You page > Phone notifications:
  a player starts their game; discounts begin (off at first: the heat meter can switch them often); team events (fear pots, votes, rituals);
  someone uses Clear all cooldowns; your Spook Points are full; night falls in a player's game (21:00) or a nightfall spook starts;
  a scare you sent is ready again (cooldowns of 1 minute or more); a mission is posted. You never get alerts about your own game or your own pot.
- While they are on, Android shows a silent "Haunt alerts are on" notice: that keeps the app's link to the relay open (no Google/Firebase account needed).
  A phone that lost its link gets what it missed (up to 2 hours). Android 13+ asks once to allow notifications. "Battery: don't cut it" keeps
  phones with strict battery saving from closing the link. "Send a test" shows one right away.
- **HauntBot** sends these alerts when "Phone app" is ticked (nothing new to set up). The relay passes them on (update the relay too).

## 1.9.84
- **New spook (5 points): the phone.** The red phone on the signal desk rings for 30-90 s. Click it to answer (or don't). What happens is rolled each time: it can't be answered at all; a shock from the receiver (Pain, never kills); Sikke says a muffled "hello", then maybe one of his spooks; the power goes; the room light goes off; it rings only while you're away and stops when you open the door to it; the base alarm goes off; a creepy email; you pass out asleep; breathing on the line; knocking at a door 10 s later; it won't stop ringing, gets faster, then silence and something behind you; footsteps walk up behind you; ignore it and you get a "missed call" email; very rarely $1-100; even more rarely a random scare of any price (the pricier, the rarer). Sometimes the room lights also flicker with every ring. F7 > Debug > Scare tuning > Phone spook has every chance and length.
- **Knocking (scare 13) no longer rings the doorbell**, only knocks or bangs on the door.
- **New spooks are tagged:** a spook that is new in this version shows a yellow *NEW* before its name in Discord (a yellow square, since Discord can't colour text), in the HauntBot window's Pick a scare page and in the Haunt Companion app. New now: Sikke takes a mannequin's place, the phone.

## 1.9.83
- **HauntBot: the menu is now /haunt, the top command in Discord's list.** Discord sorts a bot's commands A to Z and
  doesn't let bots choose the order, so the menu got the name that comes first. /discounts is now /haunt-discounts
  (it would have come before it). /haunt-menu and /discounts still work until the server's command list is refreshed.
- Discord's own "frequently used" row (your recent commands) is above every bot's list; Discord fills it, not HauntBot.

## 1.9.82
- **New Sikke spook (4 points): the mannequin behind you.** Sikke waits (up to 10 minutes) until one of the store mannequins is within 3 m behind you while you're not looking, and quietly takes its place. Turn around and see him: "Shock it!", you're knocked over and his face is in yours, then he's gone and the mannequin is back. Not noticed for 90 s: he swaps back and waits for the next chance. Needs a mannequin in the world (else refused, no points used).
- F7 > Haunt settings: "Sikke mannequin: takes its place when it is within (m) behind you" (3), "waits for that up to (s)" (600), "back to a mannequin if not noticed in (s)" (90), "'Shock it' volume" (2.2).
- **Pain is now on by default:** the spooks that can hurt (caught in HUNT/Lockdown/The Chase, FNAF shut-in and runner, trip, Sikke knock-downs) really take health, never below 40 and never killing you. Older settings files are switched on once. Turn it off in F7 > Debug [SPOILERS] > Heat and consequences > Pain.

## 1.9.81
- **HauntBot: new /haunt-menu, HauntBot as an app in Discord.** One command opens your own menu (only you see it) with
  buttons for everything: Pick a scare, Discounts, My points (cooldowns, Cancel my waiting scares), Send options
  (delay and skip cooldown for the scares you pick), Email (a pop-up box), Teamwork (open a fear pot or vote from a
  list, start a ritual, DM alerts on/off), How to (all pages), This is me, Blocks (player and home-server admins).
  Every screen has a Home button and changes the same message, so the channel stays clean. Several players? A list
  on the home screen picks who you haunt.
- Server admins also get **PANIC** (asks "Sure?" first) and **Post menu button here**: a button stays in the channel
  and opens the menu for whoever presses it.
- The /haunt-search and /discounts cards got a Home button. All slash commands still work as before.
- Older HauntBots answered new commands with "Unknown scare." From 1.9.81 on, HauntBot stays quiet about commands
  and buttons it doesn't know, so future new commands won't confuse it. Friends on 1.9.80 or older still show that
  extra "Unknown scare." line next to the menu until they update.
- **Haunt Companion (Android app):** checks for app updates by default, like HauntBot (untick it on the You page); a fear pot or vote lists the pool-only spooks first.

## 1.9.80
- **New: Haunt Companion, an Android app.** Friends log in with Discord and scare you from their phone: the Player board (pick a scare, delay, Skip wait, PANIC, emails, Cancel waiting), fear pots, votes and rituals, voice clips and the soundboard, the How to pages, and the answers from your game. It looks like the HauntBot window and updates itself from this page (checked against SHA256SUMS.txt).
- **HauntBot: "Phone app" button** (off by default). Tick it so phones can reach your game through the Haunt relay. A pairing code lets your own phone control your HauntBot (start/stop, PANIC, settings, servers and blocks, updates, logs).
- Download `HauntCompanion-<version>.apk` below on your phone (Android 8 or newer).

## 1.9.79
- **Sikke hide and seek is now called "Hide and Sikke"** (mod, F7 menu, HauntBot, Discord).
- **He hides much longer:** 240 s instead of 90 s (F7 > Haunt settings > "Hide and Sikke: time to find him (s)", 60-280).
- **He moves:** every 30-60 s (random) he crawls quietly to a new hiding spot, along a route you can't see. If no hidden route exists he stays put. Settings: "Hide and Sikke: crawls to a new spot every (s) from / up to" and "crawl speed (m/s)".
- **The ending is louder:** when he catches you after time runs out, "Get a" now comes from right behind you and loud (it was 4 m away and quiet, lost under the breaker and the heartbeat).

## 1.9.78
- **Items left by spooks now vanish in shadow smoke.** When an item placed by a spook (the creepy item behind you,
  the one by the door, a dropped item, the toy that was never found) reaches its time, it no longer just blinks out:
  it fades away in the same dark smoke the shadow figure leaves behind, with the shadow figure's whisper. If you are
  carrying it, you drop it first. At most 4 vanish at the same time (more are removed plainly).
- Haunt menu (F7) > Haunt settings > "Items vanish in shadow smoke": on/off (default on).
- Haunt menu (F7) > Audio > "Item vanish whisper volume": default 0.8, 0 = silent.
- F7 > Debug [SPOILERS] > Scare tuning > Scare details: fade time (1.5 s), most at once (4), most smoke puffs per item (8).
- **HauntBot: new /haunt-search** (user: /spook was slow and hard to navigate). Type a word, pick a theme (lights,
  sounds, doors, creatures, hunts, screens, things that move) or a max price, or ask for discounted ones only. The
  answer comes at once (only you see it): every match with its price, discount and cooldown, and a pick list that
  sends the scare right away. Buttons on it: New search (a small pop-up box), Discounts, and a theme list to browse.
  /spook stays for delays and skips.
- **HauntBot: new /discounts.** Shows what is cheaper right now and why: big scares at half price, a calm player
  (cheaper prices), night shift, a mission's free scare, your free scare of today, cheaper tease payoffs, then the
  discounted scares with the biggest saving first, with the same pick list to send one.
- **Also in this update** (1.9.76 and 1.9.77 were never released on their own): blurry dark screen edges no longer
  stay on after a spook (1.9.76), and the vent doll is cancelled, with no Spook Points used, while a People Multipack
  grille covers its vent (1.9.77). Details below.

## 1.9.77
- **Vent doll (scare 48) respects People Multipack's vent grilles.** People Multipack puts four grilles back on the
  base's ceiling vents. While the grille is on the vent the doll would use, the scare is cancelled and no Spook Points
  are used (the friend is told why). Knock the grille off (crowbar, or a hook pulled tight) and the doll can come out
  of that vent again. Without People Multipack nothing changes.
- F7 > Debug [SPOILERS] > Scare tuning > Scare details > "Vent doll: mounted Multipack grille blocks a vent within (cm)": default 150, 0 = off.

## 1.9.76
- **Fix: the blurry dark screen edges could stay on after a spook** (until you saved and reloaded). It is the game's own
  "you saw something" pulse that Haunt uses for the jump sting, figures fading away when seen, and Sikke's
  hallucination pulse and vanish. If that pulse was cut short, the game never turned it off again. Haunt now checks
  a few seconds after its last pulse and puts the screen back the way it was. Your real low-sanity blur from the game
  is left alone.
- Haunt menu (F7) > Haunt settings > "Clear stuck screen blur after (s), 0=off": default 8.

## 1.9.75
- **New: Pain, spooks can really hurt (never kills).** Off by default. When it is on, being caught in a HUNT, Lockdown,
  The Chase or Shut yourself in, a Sikke knock-down, the runner reaching you and the trip scare take some health
  (5-20, a bit more when the heat is high), with the game's own red hit arrow. Haunt never takes health below the floor
  (40 by default), so a spook can never kill you. No bleeding, at most one hit a minute, none in the first minute
  after loading, none while asleep, dreaming or in the pause menu.
- Haunt menu (F7) > Debug > Heat and consequences > Pain (real damage, never kills): on/off, health never below,
  most damage per hit, damage x, time between hits, wait after loading. Two test rows under Tests (no price).

## 1.9.74
- **New: spooks on the security cameras.** Only when the player has security cameras (if they have none, the spook is refused and
  no points are taken). They wait up to 10 minutes for the player to look at a camera on the laptop or a security TV:
  - **Camera figure** (3 points): a shadow figure stands in the camera's view, staring into it. Usually it is only on
    the camera: go there and nothing is there. Sometimes it really is.
  - **Sikke at the lens** (5 points): the feed flickers, Sikke's face is right at the camera, "look at you", he screams
    and the camera dies for a few seconds. When it comes back he is gone.
- Haunt menu (F7) > Tests: camera rows, including "list my cameras" and an invisible-figure check.

## 1.9.73
- **Spooks show up on the base radar.** Sikke, the tall figure and the game's shadow figures, ghosts and other
  creatures Haunt brings in now get a red dot on the control-room radar while they are there (the game's own radar
  dot, the same one creatures and UFOs have). Gone when they are. Never sets off the radar alarm.
- Haunt menu (F7) > Debug > Scare tuning > Radar dots: switch them off, and a safety limit for how long a dot can stay.
- Test: a dot that circles you for a minute.

## 1.9.72
- Discounted scares in "Pick a scare": a darker box, just a bit brighter than the normal ones, with a brighter purple
  trim; "(X% cheaper!)" stays gold.

## 1.9.71
- Discounted scares in "Pick a scare": the box is the same purple as the price headings, with a slightly brighter trim;
  "(X% cheaper!)" stays gold. Their text has normal word gaps again and no longer touches the left edge.

## 1.9.70
- Discounted scares in "Pick a scare" now have a pink button and pink trim that match the app; the "(X% cheaper!)" text
  stays gold.

## 1.9.69
- **See which scares are on sale.** HauntBot > Player board > "Pick a scare": a scare that costs less right now than its
  normal price (big scares are half price, a calm player makes scares cheaper) has a gold button and "(X% cheaper!)"
  after its points.
- **Show discounts** switch at the top of "Pick a scare" (on by default, remembered). Off: every scare shows its normal
  base price and the price buttons on the left group by base price, handy for checking prices. Friends still pay the
  discounted price in the game.

## 1.9.68
- **Choose who can scare you from each server.** HauntBot window > "Servers and blocks" lists every server the bot is
  in: **Friends** (only people with the Haunter role, as before), **Open** (anyone in that server, no role needed;
  handy for a big server) or **Off** (nobody there). Off also cancels that server's waiting scares. Changing your mind
  is one click.
- **Home servers.** Only admins of a home server have admin powers: scare without the role or the 10 s wait, post the
  panel, PANIC and /haunt-block. Admins of other servers are normal haunters there. Servers the bot was already in
  become home servers on the first start of this version; servers it joins later are not (click "Home" to change).
- Each PC keeps its own server settings: when two players share one bot, each decides for their own game.

## 1.9.67
- **Block a friend or a whole server.** HauntBot window > "Servers and blocks": friends who tried to scare you lately
  (name, server, time, never the scare) with "Block friend" and "Block server", and your blocked list with "Unblock".
  In Discord the player can type /haunt-block user:@name (or server:True for the server you type it in) and
  /haunt-unblock. Only the player whose game it is can block (after /haunt-iam).
- A block works at once: new scares, voice clips, soundboard sounds, pots, rituals, the panel and PANIC from them are
  refused ("You can't haunt this player."), their waiting scares are cancelled, and the game drops the ones it was
  holding while you slept or paused.
- Blocks are per PC: when two players share one bot, each player's blocks only protect their own game.
- When the bot is kicked from a server, HauntBot forgets it (no more errors from updating its commands there) and
  cancels scares from there that were still waiting. A deleted Haunter role is forgotten too.

## 1.9.66
- **See which Discord server a scare came from.** The HauntBot window now shows "Bob (Big Server) scared you." for
  every friend's scare, even with Surprise on. It never says which scare. Waiting scares show "sent a scare that waits".
  PANIC from Discord shows the server too.
- /haunt-status lists the server next to each waiting scare ("from Bob (Big Server)"), also for scares held while the
  player sleeps or pauses.
- The game's haunt.log says "via <server>" on every friend's scare line. hauntbot.log has the server on every line.
- Friends should update HauntBot and the mod together (the mod reads the new server part of HauntBot's message).

## 1.9.65
- **Cooldowns are at most 10 minutes.** Every scare's cooldown is now 10 min or less (the ritual keeps its 30 min).
  The pot-only events (long night, lurker finale, lockdown, storm...) share a 10 min cooldown instead of 20. Menu:
  Spook Points > "Longest scare cooldown (s)".
- **Skip the wait.** A scare on cooldown (or waiting for the big-scare gap) can still be sent: +1 Spook Point per
  minute left, at most 5. Discord: /spook with skip:True. Player board: the new "Skip wait" button. The extra points
  are never discounted.
- **Clear all cooldowns: 10 Spook Points**, alone or together with friends through /haunt-pot. It clears every
  scare's cooldown, the big-scare gap and the pot-only cooldown (not the ritual). If nothing is on cooldown it is
  refused and costs nothing.
- **Bonus points can overflow the wallet.** Missions, streaks, the pair bonus and PANIC refunds now fill the wallet past
  its size, up to 20 Spook Points (menu: Spook Points > "Bonus points can fill the wallet up to"). The normal refill
  still stops at the wallet size (10).
- **HauntBot no longer starts with Windows by default.** New installs have "Start with the game" off. If you already
  chose it (on or off), nothing changes.
- Friends should update HauntBot too, for the Skip wait button and the new /spook option.

## 1.9.64
- **Player board shows your real Spook Points and cooldowns again.** Since 1.9.61 almost every price changes with the
  heat and the half price, and the list of prices filled the status message, so your wallet and the cooldowns were cut
  off: the board then showed a full wallet (10/10) and "Nothing is on cooldown". Now only prices that differ from the
  rules are sent, and the price list goes last.
- **The 10-minute gap between big scares shows as a cooldown** on the board and in /haunt-status ("Big scares (6+
  points, normal price)").
- Friends should update HauntBot too, so their board shows the right prices for your game.

## 1.9.63
- **You can't pause your way out of a hunt.** During a HUNT (the fake ones too), Lockdown, The Chase, Shut yourself in
  and Sikke's SHOCK, hide and seek and field trip, Esc opens the menu but the game keeps running behind it, like during
  the game's own events: the "Paused" title shakes, flickers red and black and its letters scramble. Saving and
  sleeping wait until the scare is over (at most 90 s). Nobody is caught or knocked down while the menu is open or in
  the 2 s after you close it.
- **The pause menu remembers.** For a minute after any spook of 4+ points, opening the pause menu shows the same
  glitched "Paused" title. The game still pauses normally.
- Settings: F7 > Debug [SPOILERS] > Heat and consequences > Glitched pause menu. Tests: F7 > Debug > Tests > No price.
- Also includes everything in 1.9.62, 1.9.61 and 1.9.59 below (this is the first release with them).

## 1.9.62
- **Spooks stay out of dreams.** When the player starts dreaming, any scare that is running stops and cleans up
  (sounds, lights, power, bodies), and Spook Points paid in the last minute for it come back. Nothing from Haunt
  happens inside a dream.
- **Scares sent during a dream wait.** They show under Waiting scares, cost nothing until they play, and play a few
  seconds after the player is back from the dream (this works even with "Scares wait while asleep/paused" off).
  Random mode waits too instead of skipping its turn.
- Settings (F7 > Haunt settings): Keep scares out of dreams (on), Quiet after a dream (6 s).
- Test: F7 > Debug > Tests > No price > "start a dream now".

## 1.9.61
- **Missions are worth doing now.** The scare that does a mission is **free** (up to 4 points; a bigger scare gets
  4 off), and missions pay **2, 3 or 5** points instead of 1, 2 or 3. The DM, /haunt-status and the Player board say so.
- **Big scares are half price.** Every scare above 4 points costs half, rounded up (5 and 6 cost 3, 8 costs 4, 10
  costs 5). Order: half price first, then the night shift discount, then the heat (calm 75 %, very scared 150 %), then a
  mission's free part. The daily free scare still covers scares whose normal price is 4 or less. Pots for the 13-20
  point events keep their price.
- **Points come faster when the player isn't playing.** 3x as fast while the game is paused or in the main menu, 4x for
  the time the game was closed (counted when it starts again). Before this, points came at the same speed all the time
  (the old 2x while paused was removed in 1.9.36).
- Settings (Spook Points page): Scares above this price are cheaper, Scares above that: off %, Points come faster while
  paused / main menu (x), Points come faster while the game is closed (x).
- **Prices follow the player's heat.** Calm player: scares cost **75 %** (a 4 costs 3). Very scared player (heat 60+):
  **150 %** (a 4 costs 6). In between: normal. Lots of friends at once push the heat up, so the group slows down on its
  own without anyone earning less. The board and price lists show the price right now. Pots pay the normal price.
  Settings: Spook Points page (Prices follow the heat, Price when calm %, Price when very scared %).
- Fixed: mission and streak points were lost when your wallet was full. They now go past the wallet size (at most
  double), and regen waits until you spend below the size again.
- Fixed: the "asleep" mission paid when the scare was queued, even if it never played. It now pays when the scare
  plays (on wake-up).
- Fixed: the teamwork bonus also fired on the free scare of the day.
- Fixed: a mission scare no longer uses up your free scare of the day.

## 1.9.59
- **Player board: the player info box no longer jumps back to the top.** It refreshes every second; before, each
  refresh scrolled it up so you couldn't read the lower lines. Now it keeps where you scrolled to (and any text you
  selected).
- **Bigger player info box.** While the Player board is open the window grows taller (up to 260 px, less on small
  screens) and all the extra room goes to the player list and info box, so everything usually fits without
  scrolling. Back returns the window to its normal size.

## 1.9.58
- **Same as the 1.9.57 you may already have, plus the HauntBot fixes that came after it.** 1.9.57 was changed after it
  was released without a new number, so two different "1.9.57" apps were going around. 1.9.58 is the real latest one;
  from now on every change friends can see gets a new number.
- **HauntBot shows its version** in small text next to the title at the top, so you can see at a glance who is out of date.
- **Pick a scare with buttons.** Long scare names were cut off in the drop-down lists. "Pick a scare" now opens a panel
  with one button per scare (full name), prices on the left and a search box on top. Typing in the search box opens it too.
- **13+ point spooks are listed** in the picker as well (the list used to stop at 12).
- **The PANIC button is visible again** (the No spoilers line was drawn over it).
- **Friends can buy the Sikke spooks** from HauntBot and Discord (they play in the game of whoever has Sikke installed).
- Includes everything from 1.9.57: the Sikke spooks and the live debug log window.
- Credits: Sikke model by Alexander Gjerdevik, animations from Adobe Mixamo.

## 1.9.57
- **Sikke, ready for play testing.** Eleven Sikke spooks (97-107, see docs/SCARES.md): get a SHOCK (big), peek, don't
  do it, window, behind you, behind you at a screen, closer every time, behind you then closer, hide and seek (big),
  field trip (big), copycat. Every place he stands is checked against the game's walkable floor (navmesh), so no more
  bodies in walls or floors. All voices are WAV with full-length playback. F7 > Debug > Tests lists them by price; the
  peek "stays 60 s" screenshot row is on the No price page. Friends can buy them in Discord after the next HauntBot build.
- **Live debug log in HauntBot.** Tick "Live debug log (own window)" (under the Waiting scares, next to "What is happening")
  to open a second window that follows what happens while you test: new haunt.log lines from the game, HauntBot's own
  log, haunt_status.txt changes (on/off, state, Spook Points, place, activity...) and every line HauntBot sends to the
  game. Filters per source, Pause, Clear, Copy, Open folder, Always on top. Off by default; remembered (live_log).
- **No spoilers is respected:** while it is ticked, friends' scare lines stay hidden in the live window too (game lines
  only from a list of housekeeping lines, your own tests and errors; status only player/mod keys; bridge only update
  notices and HauntBot's own panic). Untick No spoilers and the hidden lines appear.
- Cheap: one 500 ms timer reading only new bytes; at most 2000 lines kept. Mod version bumped only so mod and HauntBot match.

## 1.9.56
- **Sikke** (dev build "sikke 2", 2026-12-07, version unchanged): his body in game (Mixamo animations baked into poses,
  built like the game's 3D-printed models), 36 voice lines (levelled), and four spooks: get a SHOCK (big, 12), peek (4),
  don't do it (2), window (5). F7 > Debug > Tests has a row for each plus voice/body checks. Needs a HauntBot build
  before friends can buy them in Discord. Not in public packs yet.
- **Friends see the in-game time, where you are and what you are doing.** /haunt-status, the HauntBot Player board
  and the bot's Discord status now show e.g. "In game: Day 12, 23:41 (storm). Where: in the base bedroom. Doing: sleeping."
  Places come from the game itself: every named room (base rooms, vents, basement, sub-basement, bunker, bunkhouse,
  wind turbines, cult village, kill shed, wine cellar, mountain tunnel, rift, caves, backrooms), each satellite by name
  (Bravo to Yankee), "outside the base", near a landmark, or "in the woods, N m from the base", plus the caves, the void,
  the dream dimensions and the Halloween maps. Activities: paused, asleep, dreaming, dead, knocked down, at a computer
  (which one), minigames (server, transformer, bolts, safe, arcade), ATM, printer, workbench, oven, TV, radio, notebook,
  inventory, driving the ATV, sitting (on what), climbing / on a ladder, swimming, running / walking / crouching,
  holding or using a tool (sweeping, mopping, digging, fishing, metal detecting, armed...), carrying or dragging things, on fire.
- Turn it off: F7 > Discord > "Friends see time, place, activity". Updated every 2 s from the status file the mod already
  writes; the Discord status changes at most once a minute.
- Needs HauntBot 1.9.56 (friends too, to see it on their Player board). Includes 1.9.55.

## 1.9.55
- **A waiting scare now tells the friend when it plays, and what it cost.** A scare sent while the player is paused
  or asleep waits and takes its Spook Points only when it plays. The friend used to hear nothing then, so a later
  "Did not happen ... no Spook Points used. Your Spook Points now 1/10" looked like the refused scare ate the points
  (a friend's countdown chimes waited 5 s, played and took 7 points; his HUNT 9 min later was refused by the big-scare
  gap). Now a second answer arrives when the waiting scare plays (or is dropped): "Your waiting scare (...) happened:
  ... Your Spook Points now 0/10." Works for /spook commands and the player board. Needs HauntBot 1.9.55 on the
  player's PC, and on the friend's PC for board scares.
- The big-scare refusal now says when the next big scare is possible ("next one in 0:43").

## 1.9.54
- **Four new scares, 93-96** (Discord: 6, 9, 4 and 5 points). 95 and 96 are lighter versions of 93 and 94.
  93 is run by the friends: after buying it they get three buttons (tap 1 point, UNLEASH 2 points, end free) and
  /haunt-status shows how full it is. 94 is a big scare. Details in `docs/SCARES.md` (spoilers).
- Test buttons: F7 > Debug [SPOILERS] > Tests (93-96 sit with the other FNAF tests); settings under
  F7 > Debug [SPOILERS] > Scare tuning > FNAF scares.
- HauntBot 1.9.54 knows the new scares and buttons; mod and HauntBot share one version.

## 1.9.53
- **HauntBot shows the right prices.** The app's scare list could show old prices (a friend saw Asmongold at 1 point,
  the game charges 5): it read them from the game's status file even when that file was left over from an older mod.
  Now the file's prices count only while the game is running; otherwise the app uses its own version's prices.
- **Scaring another player shows his game's prices.** When you pick a friend on the left of the scare board, the price
  list now comes from his game (his game is the one that takes the points). Needs HauntBot 1.9.53 on both PCs; with an
  older HauntBot on his side the list falls back to your prices.
- Mod unchanged apart from the version number (mod and HauntBot share one version).

## 1.9.52
- **HauntBot: no spoilers in its window.** With "No spoilers" ticked (on by default, top of the HauntBot window),
  the log no longer shows which friend scared you, when, or that a scare is waiting. Start, connection and error
  lines still show. The full detail is written to `hauntbot.log` only; untick the box to see it in the window again.
- Mod unchanged apart from the version number (mod and HauntBot share one version).

## 1.9.51
- **Four new scares, 89-92** (Discord: 14 and 11 points as pool-only /haunt-pot spooks, then 5 and 2). 91 and 92 are
  lighter versions of 89 and 90. 90 and 92 need a Kerfur near the player. Details in `docs/SCARES.md` (spoilers).
- While 89/91 runs, every other scare costs a little less (pool-only spooks and teases excepted); `/haunt-status`
  shows how long it lasts.
- F7 > Debug [SPOILERS] > Scare tuning > FNAF scares: 89 length and discount, 90 stare time and face.
- Needs HauntBot 1.9.51 for the new scares in Discord.

## 1.9.50
- **Dead quiet (45) works again**: it stopped with an error before silencing anything (a lookup of the game's
  temporary package failed). Now it goes quiet, then one small noise.
- **Cupboard scare (24) is louder**: opening x1.8, slamming x4 plus an extra bang at the door.
  F7 > Debug [SPOILERS] > Scare tuning > Scare details: open volume, slam volume, extra bang.
- **Watcher (47) no longer whispers non-stop**: the game's figure whispered every second for 2 minutes because the
  window glass hid it from the game's own "seen" check. Now one whisper when you look at it, and it fades away
  after you look at it for a moment.
- **Interference (42) screen static fades in smoothly** and depends on distance: faint when it is far, strong only
  when it is close. F7 > Debug [SPOILERS] > Scare tuning > Scare 42: static when far, static when close, fade-in.
- **Vent doll (48) is a whole mokujin now**, lying in a ceiling vent with its head out over the edge, looking down.
  It used to miss the vent (the base's vents weren't found) and poke a head out of a bare ceiling tile. No vent in
  view = the scare is refused. F7 > Debug [SPOILERS] > Scare tuning > Scare details: tilt, how far the head comes
  out, doll height, bare-ceiling fallback.
- **Random mode pacing**: random scares come at a random gap between a shortest and a longest time.
  F7 top page: "Random scares: shortest gap (min)" (12) and "Random scares: longest gap (min)" (25).

## 1.9.49
- **Four new scares, 85-88** (Discord: 7, 10, 4 and 6 points). 87 and 88 are lighter versions of 85 and 86.
  Details in `docs/SCARES.md` (spoilers).
- F7 > Debug [SPOILERS] > Scare tuning > FNAF scares: 85 beam width, light time and time limit; 86 tune volume.
- Needs HauntBot 1.9.49 for the new scares in Discord.

## 1.9.48
- **Four new scares, 81-84** (Discord: 7, 9, 4 and 5 points). 83 and 84 are lighter versions of 81 and 82.
  82 is never picked by random mode. Details in `docs/SCARES.md` (spoilers).
- Scare 75 variation 11 now works (it needed scare 81).
- F7 > Debug [SPOILERS] > Scare tuning > FNAF scares: 81 length, 82 distance, length and sound.
- Needs HauntBot 1.9.48 for the new scares in Discord.

## 1.9.47
- **Scare 75 has six more variations (7-12)**, each with its own F7 test row. Variation 11 waits for a later batch
  (it starts a scare that isn't built yet), so it never comes up for now.
- **Two new scares, 79-80** (Discord: 6 and 4 points). 80 is the lighter version of 79. Details in
  `docs/SCARES.md` (spoilers).
- F7 > Debug [SPOILERS] > Scare tuning > FNAF scares: how often 79/80 move.
- Needs HauntBot 1.9.47 for the new scares in Discord.

## 1.9.46
- **Four new scares, 75-78** (Discord: 8, 7, 5 and 4 points). 77 and 78 are lighter versions of 75 and 76.
  Details in `docs/SCARES.md` (spoilers). 75 has six scenarios; F7 has a test row for each.
- Prices: 75 and 76 go to the 7-8 point tiers, the light ones to 5 and 4.
- F7 > Debug [SPOILERS] > Scare tuning > FNAF scares: how long 75/77 wait, the chime gap and figure chance of 76.
- Needs HauntBot 1.9.46 for the new scares in Discord.

## 1.9.45
- **Four new scares, 71-74** (Discord: 6, 5, 4 and 3 points). 73 and 74 are lighter versions of 71 and 72.
  Details in `docs/SCARES.md` (spoilers).
- Prices: 71 and 72 go to the thinner 5-6 point tiers, the light ones to 4 and 3.
- F7 > Debug [SPOILERS] > Scare tuning > FNAF scares: breath time, volume and sound (creature or whispers), how long
  72 keeps the flashlight off.
- Needs HauntBot 1.9.45 for the new scares in Discord.

## 1.9.44
- **Sikke voice player** (dev build "sikke voice 1", 2026-12-05, version unchanged): `sikke.lua` plays our own sound
  files in 3D the way the game's radios/TVs do (media player). F7 test row "Sikke voice: 'What?' 6 m to your right".
  No scare yet. Files in `mod/assets/sikke/` (.wav or .mp3). Not in public packs yet.
- **Four new scares, 67-70** (Discord: 8, 9, 4 and 5 points). 67 and 69 react to what the player does; 68 and 70
  are sound-only. 69 and 70 are lighter versions of 67 and 68. Details in `docs/SCARES.md` (spoilers). 68 is never
  picked by random mode.
- Prices: after today's price map 7 points had 4 scares, so 67 goes to 8 and 68 to the thin 9 tier; the light ones
  go to 4 and 5.
- F7 > Debug [SPOILERS] > Scare tuning > FNAF scares: echo listen time and replay delay.
- Needs HauntBot 1.9.44 for the new scares in Discord.

## 1.9.43
- **Four new scares, 63-66** (Discord: 6, 7, 3 and 3 points). 63 and 65 are bought while the player sleeps and
  happen right after they wake (Haunt's queue plays them first). 64 and 66 are bought while the player uses a
  computer or another screen and happen when they leave it. 65 and 66 are lighter versions of 63 and 64. Details in
  `docs/SCARES.md` (spoilers). None of them is picked by random mode.
- Prices: the new full scares go into the thin 6-7 point tiers, the light ones into 3 (1 and 2 points already have
  21 scares each).
- `/haunt-status` shows when a screen scare is armed and when the player is at a screen.
- F7 > Debug [SPOILERS] > Scare tuning > FNAF scares: wake window, screen arm time, screen use time.
- Needs HauntBot 1.9.43 for the new scares in Discord.
- Prices (2026-12-05, docs/PRICE-MAP.md): sting, light switch, thrown item and dead quiet 2 -> 3; copied steps 2 -> 4;
  presence 5 -> 6; jerky figure 5 -> 7; fog hunt 8 -> 7; the chase 9 -> 10 (a full wallet); Asmongold 1 -> 5.

## 1.9.42
- **Asmongold (scare 43) roaches now come in sizes** (your idea, 2026-12-05). The fewer roaches it rolls, the more
  likely each is bigger than a normal one: with 1 roach 60 % chance it is big, 2: 48 %, 3: 36 %, 4: 24 %, 5: 12 %.
  A quarter of the big ones are giant (5-10 times normal), the rest large (2-4 times). Only when exactly 1 roach is
  rolled, 5 % chance it is a huge one about 2 m long. They are the game's own roaches: big ones split off babies and
  shrink over time, a hit shrinks a giant or huge one and drops babies instead of killing it, and they stay in your save
  like any roach. F7 > Debug > Scare tuning > Scare details: the chances, the huge length, and "always one huge roach
  (test)".

## 1.9.41
- **Fixed: items a scare puts behind you could not be moved or used** (your report, 2026-12-04). Scares 4 (item
  behind you), 28 (door side) and 35 (in the ceiling) now place normal game props: they stand still until you grab or
  bump them, then they move, carry and fall like any prop. They still vanish after their time (F7 > Items vanish after);
  if you are carrying one when its time is up, it waits until you let go. They are never written into your save and
  can't be pocketed into the inventory, so nothing is left behind after a save or reload. Scare 34's mannequin stays
  frozen while it hunts you (it jumps), but is never saved either.

## 1.9.40
- **Fixed: the mannequin's scrape (scare 34) could stay stuck playing where it stood** (a friend's report, 2026-12-04).
  That game sound loops forever, and Haunt played it in a way that can't be stopped. Each scrape now stops after
  about a second, and the scare's end, PANIC and turning the mod off stop it too.
- **Safety net for every scare's sounds** (docs/SOUND-AUDIT.md): any looping game sound a scare plays is cut after
  1.2 s; every sound Haunt can stop is on one list that PANIC and mod off stop; a watchdog stops anything still
  playing after 5 minutes, and ends a big scare that got stuck. Settings: F7 > Audio > "Looping sound cut after (s)",
  "Any scare sound stops after (s)".

## 1.9.39
- **Fixed: scare 45 could refuse with "could not make Haunt's sound mix"** (a friend's game, 2026-12-04). The way
  Haunt created its own sound mix was refused by UE4SS; it now uses the same call another installed mod uses in this
  game, tries a second place if the first fails, and writes UE4SS's own error text to haunt.log if it still can't.
  The refund was already right (no Spook Points used).

## 1.9.38
- **Two new scares, 61 and 62** (Discord: `/scare`, the panel and `/spook` list them with their prices: 2 and 3
  points). What they do is in `docs/SCARES.md` (spoilers). They are the first of a new set (module `fnaf.lua`).
- F7 menu: Debug [SPOILERS] > Scares on/off > "Scares 61-81 on/off", Debug > Scare tuning > "FNAF scares"; their
  test buttons are on the Tests pages by price.
- Needs HauntBot 1.9.38 for the new scares to show in Discord.

## 1.9.37
- **Fixed: a friend had two wallets.** Scares from a friend's Player board paid from a separate board wallet, while
  /spook and /haunt-status used their Discord wallet, so a board scare didn't show in Discord (free scare still
  there). Once the friend has typed `/haunt-iam` (their own name), the board pays from their Discord wallet: one
  wallet, one daily free scare. Friends who send from the board need HauntBot 1.9.37.

## 1.9.36
- **Fear points are now Spook Points** (bot, app, F7 menu, docs).
- **One wallet per haunter, for every player.** Your Spook Points are the same whichever player you haunt, and they
  are kept when the game or HauntBot restarts (`haunt_wallets.txt`). With `#haunt-bus`, HauntBot shares wallets
  between players: the newest spend or bonus wins. Missions, streaks and teamwork bonuses go into that one wallet.
- **Recharge: 1 point every 10 min** (was 260 s), in real time, also while nobody plays; still up to 10 points.
- **Daily free scare: only scares up to 4 points** (new setting `daily_free_max`).
- **Sleep refill is always half**: when the player sleeps through the night, every friend who scared them that
  session gets half of their missing points back (2/10 -> 6/10). Nights in a row no longer give 65 %/80 % (switch
  `sleep_streak`, now off).
- Removed: quiet debt (wallets could go 4 past the top after an hour without scares) and the double refill while the
  player is paused: wallets are shared by all players now. Bonuses and the PANIC refund no longer go past the top.
- Settings files from before move to the new defaults once (`balance=3`).
- Update both the mod and HauntBot.
- **F7 menu in pages:** the top page has PANIC, Haunt settings, Discord bot and Debug. Right arrow opens a page,
  Left goes back (on a value row Left/Right still change the value), Backspace goes back from anywhere. Scare names,
  per-scare switches, tuning and test buttons are only under Debug (Tests has its own pages). Table: docs/MENU.md.

## 1.9.35
- **Fixed: `player:` showed a list of scares.** In 1.9.33-1.9.34 the player list was filled in live by HauntBot, and
  every HauntBot in the server answers that; an older HauntBot (1.9.32 or before, on a friend's PC) answered with the
  scare list, and Discord shows whichever answer comes first. `player:` is a fixed list again, kept up to date by one
  HauntBot: players whose HauntBot has been off for 2 minutes drop out, new ones are added (within about 30 s).
- Friends who run HauntBot should still update: an old HauntBot also puts old names back when it starts (fixed again
  within 30 s) and searches `/spook` the old way.
- Update HauntBot (the mod only changes its version number).

## 1.9.34
- **Nightfall scares (pool-only, friends buy them together with `/haunt-pot`):** the day sky turns into a night sky
  for a while. Only the sky changes: the game's clock, events, spawns and night creatures stay as by day.
  - Nightfall (15): day to night over 10 s, dark for 10 min (or until the real evening comes), then a 20 s sunrise.
  - Lights out + nightfall (18): lit rooms with a wall switch within 10 m switch off (real switch flips, they stay off),
    then the nightfall.
  - Blackout (20): the base generator really breaks down (repair it at the generator the normal way), then the night
    falls in 3 s. At night only the breakdown happens.
- PANIC, mod off, sleep, dreams, loading a save or leaving the level bring the real sky back at once. PANIC can't undo
  the breakdown or the switch flips (they are the game's own, like real ones).
- Settings: F7 "Nightfall:", "Lights + nightfall:", "Blackout:" rows; tests: F7 "Test: nightfall...", "Test: blackout...".
  VR menu rows are in the VR mod's source (Haunt > Scare types 53-60 > Nightfall scares), not built yet.
- Update the mod and HauntBot.

## 1.9.33
- **Find any scare in Discord:** new `/spook` command. Type a word (light, door, steps...) and pick from the list; it
  searches every price at once and shows the price next to each scare. Small typos are fine. `/spook1` to `/spook10`
  stay as they were. `/haunt-pot` and `/haunt-vote` search the same way now.
- **Search in the HauntBot window:** the Player board has a big "Find a scare" box above the scare list. It searches all
  prices, typos allowed; Up/Down picks, Enter opens the matches, Esc clears.
- **Fixed: an old name stayed after renaming.** Each HauntBot now has a fixed id, so a new name replaces the old one on
  the Player board and in Discord. Discord's `player:` choice and the Player board show only players whose HauntBot is
  running right now (they drop out about 40 s after it stops). Picking someone who is not online now says so.
  Old leftover names in #haunt-bus are cleaned up after 6 hours.
- **No alerts about your own game, also after renaming.** Pot, vote and mission DMs already skipped the player linked
  with `/haunt-iam`, but the link was by name, so after a rename you got them again. The link now keeps your PC's id,
  and Save moves it to the new name. HauntBot's log reminds you to type `/haunt-iam` once if you never did.
  Until the player has typed /haunt-iam once, HauntBot sends no pot, vote or mission DMs at all (user's choice), and its log says so.
- **Silent channel posts:** ritual posts, the button panel and #haunt-bus messages are sent as silent messages, so
  nobody gets a notification for them, even with the channel set to "All messages".
- **More of Discord in the window** (list: docs/PARITY.md): delay picker, "Cancel waiting", email sender, armed teases
  in the status. Still Discord only: starting/joining pots and votes, rituals, voice clips, soundboard, DM alerts.
- Everyone who runs HauntBot should update to 1.9.33 (the mod only changes its version number).

## 1.9.32
- **Teases, batch 2.** Three more: someone knocks on a closed door near you, then the door tries to open (it
  shudders like a jammed door, once or twice, and stays shut); a second ATV engine far behind you (while riding,
  or outdoors); one of the game's own hallucination sounds (metal clings, snapping, crackling, shuffling).
  Their payoffs: something left behind a closed door, an ATV scare, and footsteps that walk up behind you.
- Discord: the same `/spook-tease`, `/spook-payoff`, `/spook-bundle` now list 7 themes. F7: "Tease:" rows and
  test rows for the new three.
- Update the mod and HauntBot.

## 1.9.31
- **Caught or safe.** The HUNT, Lockdown and The Chase now hunt you by sight. Get a wall or a closed door between you
  and it for a few seconds and you are safe: it leaves, the lights come back, nothing else happens. Get caught in the
  open (it reaches you with a clear view, or you run around in its sight) and you get a blackout, a sting and one small
  cost you can undo, the same ones as the consequence roll: what you hold drops, the flashlight dies, the room stays
  dark for a while, or it takes what you held. Never any damage.
- In the HUNT the footsteps now come from where the hunter really is, and it can't walk through walls.
- Caught raises the heat meter, getting away lowers it. Friends see the last result in `/haunt-status` and on the Player board.
- Settings: VR menu: Haunt > Reactive scares > Heat meter > Caught or safe (flat menu F7: the "Caught/safe" rows). Off = the old scares.
- Update the mod and HauntBot.

## 1.9.30
- **The house remembers** (part of the consequence roll, so only while that is on; very rare and very small, as asked).
  While the heat is "uneasy" or hotter, about once in 50 minutes one quiet thing changes for 3-6 minutes: the lights
  of the room you are in glow a little dimmer (80 %), or a door somewhere out of sight is found open (it closes again
  later while nobody is near). No scare, no sound. Sleeping, PANIC or turning it off ends it at once.
- Settings: VR menu Haunt > Reactive scares > Consequence roll > House remembers (flat menu F7: "House:" rows).
  "Always roll (testing)" also makes it happen every minute, at any heat.
- Update the mod (HauntBot unchanged).

## 1.9.29
- **Teases (first 4).** Small, harmless sounds from the base's own machines, so you start listening to the base:
  the server hum dips for 3 seconds and comes back, keys click at a computer nobody is using, a clock ticks where
  there is no clock, a fridge door slams. Most stay just a sound. About 1 in 4 is followed, 20-90 seconds later,
  by a real scare of the same kind: the power cut (servers, computer), a bang (clock), a tap turning on (fridge).
  If you go and look, it waits until you walk away.
- Discord friends: `/spook-tease` (1 point), `/spook-payoff` (the real scare now, 30 % cheaper for 5 minutes after
  its tease), `/spook-bundle` (tease now, real scare later, one purchase). `/haunt-status` shows which themes are
  "armed". They are in HauntBot's Player board list too.
- Settings: VR menu Haunt > Reactive scares > Teases (switches, payoff %, Timing and prices, Test teases);
  flat menu F7 "Tease:" rows. PANIC or mod off puts the server hum back and cancels everything still to come.
- Update the mod and HauntBot.

## 1.9.28
- **It took something** (part of the consequence roll, so only while that is on). After a startle or a big scare the
  item in your hand, or the last item you held, can vanish: it is moved, never destroyed, to the floor of a dark room
  (or somewhere behind you, out of sight). Find it and it's yours again. If you don't, it goes back where it was after
  10 minutes, while you aren't looking. After 3 minutes an email hints where to look.
- PANIC, turning it off or the mod off puts the item back at once. If you save and quit while an item is taken, it is
  put back after you load the save. Items in your inventory and the equipped flashlight are never taken.
- Settings: VR menu: Haunt > Reactive scares > Consequence roll > How long (flat menu F7: "Stakes:" rows).
- Update the mod (HauntBot unchanged).

## 1.9.27
- **Consequence roll (opt-in, off by default).** After some scares there is a small chance (15 %, 25 % for big scares,
  a bit more when the heat is high) that something real comes with it a few seconds later, so no scare is "free":
  your flashlight dies for 1-2 minutes, the item in your hand is dropped, or the room you are in stays dark for 1-2
  minutes (the switch does nothing until then). Everything comes back on its own, and at once on PANIC or with the
  mod or the setting turned off. Nothing is saved into your game.
- Which scares can do it: the light scares (flicker, flashlight flicker, light switch) can kill the flashlight or keep
  the room dark; sounds, knocks, bangs, doors, cupboards, figures, the stalker and the other jump scares can kill the
  flashlight or make you drop what you hold; the HUNT and the other big ones can do any of the three.
- Friends see it in the scare's reply ("Stakes: flashlight dies."). You never see it coming.
- Settings: VR menu: Haunt > Consequence roll (flat menu F7: the "Stakes:" rows): chances, which costs, how long, and
  "always roll" for testing.
- Update the mod (HauntBot unchanged).

## 1.9.26
- **Heat meter.** A hidden heat (0-100) for the player. Every scare raises it (a sound a little, a figure more, the HUNT
  a lot) and it cools down when nobody scares (faster while the player sleeps, not while paused). The hotter it is,
  the harder the same scare hits: figures and sounds come closer, blackouts, power cuts, the stalker and the HUNT last
  longer, and when it's hot a scare may bring a small free second piece a few seconds later.
- Friends see the heat in `/haunt-status` and on HauntBot's *Player board*. The player never sees it.
- Settings: VR menu: Haunt > Heat meter (flat menu F7: the "Heat:" rows). Two test buttons there: heat +20 and back to 0.
  Off = every scare plays as before. PANIC sets the heat back to 0.
- Update the mod and HauntBot.

## 1.9.25
- **Reactive scares, first 5.** Five scares now watch what you do and answer it, so you can't learn them by heart:
  the sound scare, the breath, the footsteps that come up behind you, the knocking and the copied footsteps.
  Running, standing still, crouching, hiding behind a closed door, turning the flashlight on, looking at the
  sound or walking to it can each change what happens next, and not always the same way.
- Each one has its own switch (VR menu: Haunt > Reactive scares; flat menu F7: "Scare N reacts to you"). Off = the old scare.
- Also there: how often a scare ignores you on purpose (15 %) and what speed counts as running.
- Update the mod (HauntBot only changes its version number).

## 1.9.24
- Fix: scares 47 to 60 (the doll in the vent, the watcher, the lurker and the rest added since 1.9.14) all failed
  with "Did not happen: error". The mod handed them four of its helpers (line checks, indoors check, spawning
  the figure) from a place where they didn't exist. The same fix makes the five missions that check indoors or outside
  (outside at night or day, looking up at the sky, indoors at night, the email one) count again. No fear points were ever taken for these.
- If a scare ever fails because of a bug again, the friend now sees the reason in Discord instead of just "error".
- Update the mod (HauntBot only changes its version number; its Update now can update the mod for you).

## 1.9.23
- HauntBot's *Player board* now shows the same lines as `/haunt-status` in Discord: whether your first scare of
  today is free, your streak, the teamwork bonus and the PANIC refund (the same text, from the same code).
  It needs HauntBot 1.9.23 on the other player's PC too (their HauntBot sends those values).
- Update HauntBot (the mod only changes its version number).

## 1.9.22
- HauntBot's *Player board* scare list is sorted by price like `/spook1` to `/spook10`: pick a price (1 point,
  2 points ... with how many scares each), then the scare, which shows its price. Typing in the *Search...* box
  next to it searches every price. *Random scare* is the last choice in the price list. It uses the same prices as
  Discord (the game's own). Pool-only spooks need a fear pot, so they are not in it.
- Update HauntBot (the mod only changes its version number).

## 1.9.21
- HauntBot's *Mod folder...* now opens the normal Windows Explorer window, so you can paste a path into its address
  bar (it starts in r2modman's folder). Pick the profile folder and press *Select Folder*.
- Update HauntBot (the mod only changes its version number).

## 1.9.20
- **HauntBot tells you loudly when it is out of date.** It checks GitHub at start and every 6 hours ("Check for
  updates", now on by default; untick it to stop). If HauntBot or your Haunt mod is older than the newest release,
  a red bar shows across the top of HauntBot's window (click it to update), plus a tray message when it waits in
  the tray.
- **Update now also updates the game mod.** HauntBot finds the Haunt mod in your r2modman (or Thunderstore Mod
  Manager) profile by itself, or press *Mod folder...* and pick your profile folder (r2modman: Settings > Browse
  profile folder). After you say Yes it downloads the release from GitHub, checks it against the release's SHA-256
  list, keeps a backup of the old mod files (`%LOCALAPPDATA%\VotV\haunt_mod_backup`) and puts the new ones in.
  Restart the game afterwards.
- Update both the mod and HauntBot (this one time by hand; after this, Update now does both).

## 1.9.19
- Fix: the shadow figure (scare 5) and the HUNT's figure no longer vanish the moment they appear. The game made them
  walk to the player and dissolve when no path was found; now they stand and watch, as intended.
- Smoother scare starts: Haunt remembers where the level's lights, doors, windows, switches and alarm lamps are
  (looked up once, about 20 s after a save loads) instead of searching the whole game for them at every scare. A loud
  knock used to cost about 28 ms in one frame, a HUNT or chase about 10 ms.
- Scare 42: no longer searches the whole game 10 times a second while it stands there, and its colour maps load
  over the next 0.2 s instead of in the frame it appears (it is out of view then). haunt.log shows how long each took.
- Update the mod only.

## 1.9.18
- Fix: the mission "have had no scare for 10 min" could never be done (the scare that should count reset the clock
  before the check).
- Fix: HauntBot never sent the first mission of a game session by DM when it was already running before the game.
- Fix: `/haunt-status` showed friends the player's own random-scare budget when the daily free scare is off.
- Infrasound (53): a rumble that ended and restarted no longer leaves its old sound behind.
- Update both the mod and HauntBot.
## 1.9.17
- **Pool-only spooks.** Four big ones that friends can only buy together with `/haunt-pot`: two new ones (59 and
  60, what they are: docs/SCARES.md, spoilers) and the old scares 31 and 32, now 15 and 13 points. When the pot
  reaches the price, a second friend (not the one who opened it) has to press **Confirm**. Only one runs at a time,
  then none of them for 20 min (Haunt > Scare types > ... > Scare types 53-60 > Pool-only cooldown).
  They have no `/spook` command, can't go in a vote, and random mode and the ritual never pick them.
- Friends see in `/haunt-status` when one is running and when the next one is possible.
- On/off for 59 and 60 in Haunt > Scare types > ... > Scare types 53-60; test buttons in Haunt > Test scares > ... >
  Test scares 53 to 60.
- Update both the mod and HauntBot.

## 1.9.16
- **Six more scare types, 53 to 58** (what they are: docs/SCARES.md, spoilers). On/off in Haunt > Scare types > ... >
  Scare types 47-52, scare 42 settings > Scare types 53-58; test buttons in Haunt > Test scares > ... > Test scares
  53 to 58. 57 and 58 are for friends only (never random).
- Friends see a running scare 57 in `/haunt-status` and can show it now or end it for 1 point (in `/spook1`).
- Update both the mod and HauntBot.

## 1.9.15
- **HauntBot: one command per price.** `/spook` and `/scare` are gone. Now `/spook1` lists every 1-point scare,
  `/spook2` every 2-point scare, up to `/spook10`, each as a plain list you can scroll (no typing needed), and each
  command's description says what's in it. `/spook-random` sends a random scare. Delay, player and the waiting list
  work as before. If the player changes prices in the game, the lists update within a minute.
- Every PC with HauntBot must update (an old HauntBot puts the old commands back when it starts). Discord may need a
  restart (Ctrl+R) to show the new commands.
- The mod only changes its version number.

## 1.9.14
- **Six new scare types, 47 to 52** (what they are: docs/SCARES.md, spoilers). On/off and their settings in Haunt >
  Scare types > More scare types > ... > Haunt: scare types 39-46 > Scare types 47-52, scare 42 settings. Test buttons
  in Haunt > Test scares > ... > Test scares 47 to 52.
- Jumpscare sounds in the new scares never play the same sound twice in a row.
- Scare 42's settings moved one page deeper (into that same new page).
- Update both the mod and HauntBot (the bot lists the new scares and their prices).

## 1.9.13
- **HauntBot: Start with the game** (on by default, checkbox in HauntBot's window): HauntBot adds itself to Windows
  startup (visible in Task Manager > Startup apps), waits hidden in the tray, connects to Discord when Voices of the
  Void starts and disconnects and hides when it closes. Right-click the tray icon to open or quit. Untick the box to
  remove the startup entry.
- Starting HauntBot a second time now just shows the one that is already running.
- The mod only changes its version number (HauntBot warns when the two don't match).

## 1.9.12
- **Bonuses for friends** (all on by default, settings in Haunt > Haunt: limits > Haunt: budget rules > Haunt: pots,
  refill, daily > Bonuses and missions):
  - Streak: a friend who scares you on 3 real days in a row gets +3 fear points (every 3rd day).
  - Pair: two different friends scaring within 30 s both get +1.
  - PANIC refund: when you press PANIC, fear points friends paid in the last minute come back.
- **Missions**: every 20 min or so friends get a small challenge (scare them while they drive the ATV, sit on a
  chair, are outside at night, read their mail...). HauntBot DMs it to friends who used `/haunt-notify`, never to
  you. The first friend whose scare lands while you are in that situation gets extra points. 17 missions so far.
- `/haunt-status` and the Player board show the mission, the last mission, your streak and the bonus rules (hidden
  from the player). Update both the mod and HauntBot.

## 1.9.11
- **Only the real pause counts**: scares now wait (and fear points refill faster) only while the game is really
  paused: the Esc menu and the server mini game. Terminals, keypads, the computer, ATM, safe and other mini games
  no longer hold scares back, so friends can scare you while you use them. Sleeping keeps its own rule.

## 1.9.10
- **Daily free scare**: each friend's first scare of each real day (the player's PC date) costs no fear points.
  Cooldowns and the other rules still apply. `/haunt-status` says whether yours is still free. On/off in Haunt >
  Haunt: limits > Haunt: budget rules > Haunt: pots, refill, daily > Daily free scare.
- Scare 42: always turns to face you while it stands there, and TV snow grows over your view while you look at it
  (spoilers in docs/SCARES.md). Settings in Haunt > ... > Haunt: scare 42 (more) > Screen static / strength.

## 1.9.9
- **Faster refill while paused**: while the game is paused or you are on a screen (terminal, keypad, mini game),
  friends' scares wait, so every friend's fear points refill twice as fast. Set it in Haunt > Haunt: limits >
  Haunt: budget rules > Haunt: pots, refill > Refill while paused (x1 to x5; x1 = off). Sleeping keeps its own rule.
- The pot settings moved to that same new page.

## 1.9.8
- **Email sender**: `/haunt-email` has a new `from:` option, so the email looks like it comes from one of the game's
  own senders: Dr_Bao (with his photo), Prof_Lea, Auto, Dr_Max, Dr_Ken, Dr_Ena (with photos), Dr_Ula, Dr_Ler, user
  or Dr_Noa. The game only has these 10 senders, so other names can't be typed. The default for random scare emails
  and for emails without `from:` is in Haunt > Haunt: limits > Email sender (user, as before).

## 1.9.7
- **Fear pots**: `/haunt-pot` opens a pot for one scare. Friends press **+1 point** to chip in their own fear points,
  and the scare happens as soon as the price is reached. `/haunt-vote` lets friends put points on one of 2 or 3
  scares. When time is up, the scare with the most points that reached its price happens. Nobody pays unless it
  happens, and only the friends on the winning scare pay.
- **Kept secret from the player being haunted**: the starter's message is only visible to them. Other friends get a
  DM, but only if they typed `/haunt-notify on:True`. Each player types `/haunt-iam` once, so they never get a DM
  about their own game and can't put points in their own pots. Nothing goes into the player's HauntBot window or
  their own Player board.
- New settings in Haunt > Haunt: limits > Haunt: budget rules: **Pots: teamwork discount** (default 0 %) and
  **Pots: open for** (default 3 min).
- `/haunt-status` and the Player board now list the scares that are waiting (a delay, or the player is asleep or
  paused), with who sent each one and how long it has waited. The player themself only sees how many are waiting.
- Clearer Player board hint about the `haunt-bus` channel.

## 1.9.6
- **Scare 44, moved things**: a few loose items near you shift and turn a little each time you leave and come back.
- **Scare 45, dead quiet**: the world's ambience goes silent for a few seconds, then one small noise.
- **Scare 46, ritual** (Discord only): a friend types `/haunt-ritual`, the others press **Join** within 30 s. With
  enough friends (Haunt > Haunt: scare types > ... > scare types 39-46 > Ritual: friends needed) one big scare comes,
  costing nobody fear points. Its own cooldown is on the same page.
- Test buttons for 44-46 in Haunt > Test scares > ... > Test scares 39 to 46.

## 1.9.5
- **Fear budget per haunter**: every friend who scares you has his own fear points (same size and refill speed as
  before, set in Haunt > Limits). One friend spending all his points no longer blocks the others. Replies and
  /haunt-status show *your* fear budget. Cooldowns per scare, max per minute and the big-scare gap stay shared.
  Random scares and the menu use their own pool. Sleeping through the night refills every pool.
- Placed items (scares 4, 28, 35) are now only player-sized: the ghost and the two store mannequins. They stand
  upright on the floor facing you instead of tumbling down; the small items (doll, bones, fox head, frog, candle,
  plush) are gone.

## 1.9.4
- HauntBot: **Player board** (button under the logo). The window turns into a live board of every player on your
  bot: online, Haunt on/off, fear budget, cooldowns, asleep/paused, waiting scares. Pick a player (or Everyone) and
  send a scare, an in-game email or PANIC from there, like the Discord commands. Your own player is hidden unless
  you tick "Show me too". Needs a private text channel named `haunt-bus` with the bot in it (see docs/MULTIPLAYER.md).
  Replaces the Live status window.

## 1.9.3
- HauntBot: **Live status** button. A small window shows what /haunt-status shows (Haunt on/off, fear budget, every
  cooldown counting down, waiting scares) for the game on this PC, updated every second. Discord commands work as before.

## 1.9.2
- Scare 26 also uses a tap or shower right next to you (it needed one at least 3 m away, so a friend next to a
  shower got "Did not happen").
- "Did not happen" replies now say no fear points were used (they never were; the number shown is what is left).

## 1.9.1
- Scare 36: when the lights go out you hear the base's own power-off sound. VR menu: Haunt > Flicker, items >
  Scare 36 power-off sound.
- Scare 29: its moan no longer stays stuck in the room after it ends. The moan now walks with it and stops when it
  ends (also on PANIC / mod off). All other scares checked: no other sound could stay.
- HauntBot: **Bug report** button. Saves one text file on the desktop to send when something is wrong (logs, versions,
  crash records; nothing uploaded). After a game crash HauntBot points at it.
- HauntBot: the token box no longer looks empty at start (the token was saved all along); it says it is saved.
- HauntBot tells you when the Haunt mod in your game is older (or newer) than itself, and what to update.
- Friends' scares that come while you sleep, the game is paused or you use a screen now wait and play when that is over
  (one every 5-10 s, at most 5 waiting, kept 10 min; the fear budget is checked when they play). The friend gets
  "Waiting: ...". VR menu: Haunt > Limits > Budget rules.
- Scare 42 cooldown 20 minutes (was 1 hour).
- Scare 36: the flashlight switches itself off while it runs (flat and VR).
- HauntBot has the Haunter logo as its icon and in its window (fan art, credited in README).
- /haunt-status lists every scare on cooldown with its time left, soonest first.
- Cupboard scares pick the closest cupboards/lockers/fridge doors first (were random within 15 m).
- Crash fix ("PANIC: unprotected error in call to Lua API"): all of Haunt's timers now run from one loop on the game's own thread. Before, some ran on a second thread at the same time, which could break UE4SS's Lua state and crash the game.
- Crash audit of every scare (docs/CRASH-AUDIT.md):
  - Scare 36 crash fix: the game's own eyes delete themselves 1.5 s after appearing when close; Haunt respawned them over and over. They now stay until the scare ends.
  - The F7 menu keys are read on the game's own thread (before, every F7, arrow or Enter press ran Haunt code on a second thread, the same kind of fault as the friend's crash).
  - Big scares can no longer stay "running" forever (no camera, or an error while starting) and block all other big scares.
  - Loading another save or going to the main menu drops everything Haunt was doing in the old level.
  - Flat menu (F7): two stress-test rows that run every scare one by one.
- HauntBot: after saving your name (or any restart of the connection) the bot was connected to Discord twice, so every scare ran twice: the first took the points, the friend saw the second's cooldown refusal. Fixed.

## 1.9.0
- Scare 42, a big one that grows over time (a surprise; spoilers in docs/TALL-FIGURE.md). Its own settings page.
- HauntBot: `/spook` and `/scare` remember the player each friend picked last; `player:` can be left out after the
  first time.
- Scare 43 "Asmongold": a few roaches show up around you (1 point).
- HauntBot: typing in `/spook` or `/scare` matches each word on its own, best match first.
- Coming from 1.7.1? Everything in 1.7.2 to 1.8.3 (custom emails, `/spook`, new scares, slower budget) is in this
  release too; see CHANGELOG.md. Update both the game mod and HauntBot.

## 1.8.3
- Three small ATV scares (39-41), surprises (spoilers in docs/SCARES.md). Cheap, long cooldowns, on/off and test
  buttons in the menus. Friends find them in /spook.

## 1.8.2
- Sleep skipping: nights slept through in a row give friends back more each time (half, 65 %, then 80 % of the
  missing points). A night you stay up starts again at half.
- Quiet debt: after an hour with no scares, the fear budget keeps filling past its maximum (10 + 4 = 14), so friends
  can chain two big scares. Extra points stay until spent.
- VR menu: Haunt > Limits > Budget rules (gap between big scares, sleep refill, nights in a row, quiet debt).

## 1.8.1 (slow-burn balance)
- Fear budget refills 1 point every 4 min 20 s (was 20 s). Random scares every 12 min on average (was 4).
- All scares got new prices and longer cooldowns (2 min to 40 min); every scare costing 3+ waits at least 10 min.
- Big scares (6+ points): at most one every 10 min (Haunt > Limits > Gap between big scares).
- Sleeping through the night (fall asleep 18:00-04:59, wake 06:00-17:59) gives friends back half of their missing
  points (Haunt > Limits > Sleep refills half).
- Old settings files keep player-set values; only the old fast defaults (20 s, 4 min) move to the new ones.
- Haunt > Flicker, items now holds the two scare 11 timings (Limits page was full).

## 1.8.0
- Ten new big scares (29-38), surprises (spoilers in docs/SCARES.md and docs/HUNT-RESEARCH.md). Friends only, never
  picked by random mode, expensive with long cooldowns (prices not final). Some only work in certain weather or places;
  then the friend gets a "not usable now" answer and pays nothing.
- One big scare at a time. PANIC and turning the mod off end them and undo everything they changed.
- VR menu: Haunt > Scare types > More scare types > Scare types 18-28 > Scare types 29-38, and
  Haunt > Test scares > Test scares 29 to 38.

## 1.7.2
- HauntBot: scares are split over two commands: `/spook` (smaller ones, cheapest first) and `/scare` (the big ones
  that don't fit in one Discord list). Typing in either searches all scares.
- Haunt: items placed by scare 4 vanish again after a random 5 to 60 minutes (Haunt menu > Flicker, items; 0 = they
  stay). Not while you hold one.
- One new scare (28), a surprise (spoilers in docs/SCARES.md). Toggle and test button in the menus.
- HauntBot: `/haunt-email` sends the player an in-game email with your own subject and text.
- Haunt: an error inside its timers, loops or keys is caught and written to haunt.log instead of reaching the mod
  loader.

## 1.7.1
- HauntBot: with one shared bot, each player now types only his own name. Every HauntBot adds its name to
  /scare's player choices by itself; the host's "All players" box is gone.
- Install notes no longer point to Thunderstore (Haunt isn't there yet).

## 1.7.0
- Two new scares (26-27), inspired by Paranormal Activity. They stay a surprise (spoilers in docs/SCARES.md).
  Each can be turned off and has a test button. PANIC and turning the mod off undo them.
- HauntBot 1.7.0: /scare now has a search box (Discord allows only 25 fixed choices); the button panel
  continues in a second message when there are more than 25 scares.
- HauntBot: haunt several players with one bot. The host lists the players; each player runs HauntBot with the
  host's bot and his own name; /scare, /voice, /haunt-panel, /haunt-status and /haunt-panic get a "player" option
  (a name or everyone). See docs/MULTIPLAYER.md.

## 1.6.0
- Five new scares (21-25). 24 and 25 shake up cupboards, lockers and fridge doors near you (one, or a whole
  bunch); 21-23 stay a surprise (spoilers in docs/SCARES.md). Each can be turned off and has a test button.
- PANIC and turning the mod off also stop anything from 24-25 still pending.
- HauntBot 1.6.0: the new scares in /scare and the panel, priced and sorted cheapest first.
- HauntBot: optional "Check for updates" (off by default). A green "Update available" text shows over an
  "Update now" button. It shows what's new, asks first, checks the download's SHA-256, then restarts.

## 1.5.0
- Fixed: after a power cut scare the base lights stayed off (power panel on, every room switched off). Lights now come
  back exactly as they were, also on PANIC and when you turn the Haunt mod off.
- Three new scares (18-20, surprise mode hides what they are; spoilers in docs/SCARES.md). New setting: Scare 18 reach.
- PANIC and turning the mod off now also undo everything still running.
- HauntBot 1.5.0: new scares in /scare and the panel; every scare shows its price, cheapest first; panel 5 buttons per row.

## 1.4.0
- Scares 5 and 6 no longer vanish the moment they appear (the game removes them at once for a calm player; Haunt now
  keeps them until you see them). Random spot you can see from where you stand, distance range in the menu.
- HauntBot: friends can delay a scare or voice clip (`/scare type:... delay:2m`, up to 10 min); no delay = right away.
  `/haunt-cancel` cancels your waiting ones, PANIC cancels all. The HauntBot window lists waiting scares
  (only the count while Surprise is on).

## 1.3.0
- HauntBot is now a window instead of a command prompt: token (Paste / Save / open Developer Portal), Start / Stop,
  "Add the bot to my server", game status and fear budget, mute toggle, surprise log, PANIC.

## 1.2.1
- HauntBot first start explains every step, opens the Developer Portal (press O) and the invite page, Ctrl+V works.

## 1.2.0
- Mute Discord during soundboard (Haunt menu, on by default): HauntBot mutes Discord's sound on your PC while a
  friend's soundboard sound plays in your game, so you can stay in the voice channel and still be surprised.

## 1.1.0
- Discord soundboard in 3D: when a friend with the Haunter role plays a soundboard sound in a voice channel (stock,
  the server's own, or another server's with Nitro), it plays in your game from a random spot around you.
- `/voice clip:<audio file>`: a friend's voice clip plays from a random spot (first 10 s, adjustable).
- Both follow your head as you turn and walk (left/right and distance), respect the fear budget, cooldowns and PANIC.

## 1.0.0
- 15 scare types (list with spoilers: docs/SCARES.md). Random placement, distance, pitch and volume every time.
- Surprise mode: your menu shows numbers instead of scare names.
- Optional Discord companion HauntBot: `/scare`, button panel, Haunter role, per-friend cooldown.
- Fear budget, per-scare cooldowns, max per minute, PANIC.
