# Player board in the game-computer frame (brainstorm)

2026-12-08. Brainstorm only: no code changed, no build, no version bump.
Source: the user's edited screenshot of the in-game computer frame ("STOLAS-ASTRO-PROCESSING-UNIT"),
1001 x 584 px. Current board code checked: `HauntForm.BuildBoard`, `BoardSize`, `BoardInfo`, `RemoteText`
in `bot\HauntBot.cs` (1.9.59).

## 1. What the frame gives us

Six black screens inside a rusty metal frame. Measured on the 1001 x 584 image (left, top, width, height):

| # | Screen | Rect (px) | Note |
|---|--------|-----------|------|
| R1 | Upper left, row 1 | 85, 82, 412, 64 | orange outline, small left cell ~45 px wide |
| R2 | Upper left, row 2 | 88, 154, 408, 61 | same |
| R3 | Upper left, row 3 | 88, 225, 408, 62 | same |
| BL | Bottom left | 100, 340, 400, 188 | one wide screen |
| RT | Right, top | 548, 90, 357, 242 | tallest screen |
| RB | Right, bottom | 540, 350, 365, 170 | |

Orange in the outlines is about RGB 255,136,0. The three orange rows each have a narrow box on the left,
like a label or icon slot. Plates: title plate on top, serial plate ("26-LEGION-18-98") bottom right.

What the board shows today (all must still fit somewhere):
- Player list (with ● online / ○ offline) and "Show me too".
- Info for the picked player: Haunt on/off, Right now, in-game time and place, Doing, Spook Points,
  free scares, Mission, streak, teamwork, waiting scares, Heat / caught / teases, open pots, Last scare,
  cooldown list.
- Scare controls: Find a scare, Pick a scare button (opens the big scare panel), Delay, Send scare, PANIC.
- Email: subject, From, text, Send email.
- Waiting line + Cancel waiting. Answers log. Back and How to buttons.

Space check: today the info box is 536 x 526 px (after 1.9.59 made it taller). The biggest frame screen
(RT) is 357 x 242 px at 100 % size. So the info text cannot just move over: it has to be split up
(the key numbers go to their own screen) and the window has to be bigger than 1000 px wide (section 4).

## 2. Three layouts

### Layout A: "orange = you can click" (recommended)

The orange rows are the controls, the black screens are read-only displays. Easy rule for friends.

```
+-------------------------------------------+----------------------------+
| [>] Find a scare: light, door...    [🔍]  | ALEX            mod 1.9.59 |
|-------------------------------------------| Haunt ON   Right now: awake|
| [!] Scare: Lights out (4)   Delay [now v] | Day 12, 21:40, in the base |
|-------------------------------------------| Doing: at the computers    |
| [⏎] [ SEND ]  [ EMAIL ]   [ PANIC ]       | Spook Points  5/6          |
+-------------------------------------------+ Mission: ... Streak 2      |
| PLAYERS                                   | Heat ████░░  Last: knock   |
| ● Everyone                                | Cooldowns: door 40 s ...   |
| ● Alex                                    +----------------------------+
| ○ Sam                                     | 21:40:02 Lights out sent   |
| [x] Show me too                           | 21:40:05 Alex: done (-4)   |
|                       2 waiting [Cancel]  | ...answers log...          |
+-------------------------------------------+----------------------------+
   Back / How to = small buttons on the title plate
```

- R1: Find a scare box. Typing or Enter opens the scare panel with that search (same as today).
- R2: picked scare (click it = open the scare panel) + Delay on the right.
- R3: SEND, EMAIL, PANIC. The left cells show a glyph per row (>, !, ⏎).
- BL: player list + Show me too + waiting count with Cancel.
- RT: info for the picked player, reformatted short (two items per line where they fit), scrolls
  with the 1.9.59 keep-scroll fix.
- RB: answers log (newest at the bottom).
- EMAIL opens the email form inside RT (subject, From, text, Send, Close), so the info comes back after.
- The scare panel (all prices, grid of buttons) covers all six screens at once, with the frame still
  around it, like the computer switched page. Back closes it.

Good: clear "orange = control" rule, the most-used things (pick, send) are top left where eyes start.
Bad: info screen is the smallest of today's boxes, so long cooldown lists scroll.

### Layout B: "dashboard"

The orange rows show the three numbers people check most, big and glanceable. Controls go to the wide
bottom-left screen.

```
+-------------------------------------------+----------------------------+
| [SP] Spook Points   5 / 6   (1 free)      | PLAYERS                    |
|-------------------------------------------| ● Everyone  ● Alex  ○ Sam  |
| [HT] Heat  ████████░░░░  caught 0         |----------------------------|
|-------------------------------------------| Right now, place, doing,   |
| [MS] Mission: scare at night   streak 2   | last scare, cooldowns ...  |
+-------------------------------------------+----------------------------+
| Find: [ light, door...        ]           | answers log                |
| Scare: [ Lights out (4)  ]  Delay [now v] |                            |
| [ SEND ]   [ EMAIL ]   [ PANIC ]          |                            |
| 2 waiting  [Cancel]                       |                            |
+-------------------------------------------+----------------------------+
```

Good: best "at a glance" look, the numbers that matter (points, heat, mission) are huge.
Bad: orange rows are not clickable here, so the orange outline means two things on one window.
The player list and the details share RT, so both get small.

### Layout C: A with "zoom" (add-on, can come later)

Same as A, plus: click the small magnifier in a screen's corner and that screen fills the whole frame
(like leaning in to the monitor); click again to go back. Fixes "info too small" without making the
window huge. Extra work: about half a day on top of A.

## 3. Sizes and fonts

- The frame keeps its shape (1001 : 584, about 1.71 : 1). Every screen and control is placed from a table
  of fractions of the frame (e.g. RT = 0.547, 0.154, 0.357, 0.414), so it all scales together.
- Window size: default 1300 x 760 (frame at 130 %), shrunk to fit the screen if smaller.
  At 130 % RT is 464 x 315 px.
- Text: monospace, amber on black, like the game's computers.
  - Consolas (on every Windows PC) by default. A pixel/terminal font could be bundled later, with its
    license credited in README.
  - Amber text RGB 255,170,60; labels dim amber 200,120,40; warnings (PANIC, Heat high) red 235,40,90;
    online dot green 110,220,170 (kept from today so online/offline isn't colour-only: ● and ○ stay).
  - Font size scales with the frame: 10.5 pt at 100 %, never under 9 pt.
- Contrast: amber 255,170,60 on black is about 11:1, dim amber about 6:1 (both above the 4.5:1 minimum).

## 4. Window behaviour (no jumping)

- Recommended: the board opens in **its own window** (like the Live log window does), not inside the
  main HauntBot window. The main window then never changes size, which is what made it jump.
- That window is resizable by dragging, but the frame keeps its shape (the window snaps to the right
  ratio while dragging), it remembers its size and place, and it never goes off-screen.
- The 1 s refresh only replaces text that changed and keeps the scroll position (the 1.9.59 fix, used in
  every screen that scrolls). Lists keep the picked player.
- Optional "Classic board" checkbox in the main window brings back today's plain board, as a fallback.

## 5. How clicking works (technical choice)

| Way | How | Work | Risk |
|-----|-----|------|------|
| 1. Real controls over the picture (recommended) | WinForms panel with the frame as its background picture; normal text boxes, lists and buttons placed on each screen. The screens are black, so the controls just use a black background: no transparency tricks needed. | ~1 day | Low. Typing, scrolling, copy, Tab key and screen readers all keep working. |
| 2. Fully owner-drawn | One panel paints all text and buttons itself and works out what was clicked. | 3-4 days | High. Must rebuild typing, scrolling, selection, keyboard use; screen readers see nothing. Only gain: glow/scanline effects. |
| 3. WPF window | Build the board as a WPF window; a "Viewbox" scales everything automatically. | ~2 days | Medium. HauntBot is WinForms, built with csc and no XAML, so all layout is in code; two UI systems in one app. |

Way 1 details:
- The frame picture is pre-scaled once per window size and cached (not stretched on every repaint), and
  the panel is double-buffered, so no flicker.
- Buttons are flat, black with an amber edge, so they look like part of the screen.
- The orange row outlines stay in the picture; the controls sit inside them.
- Effects later if wanted: a faint scanline overlay drawn in the empty part of each screen only.

## 6. Accessibility and readability must-haves

- Real controls (way 1), so Tab moves through: find, scare, delay, send, email, panic, players, info.
- Keep ● / ○ and words ("ON", "OFF"), never colour alone.
- Respect Windows text scaling (125 %, 150 %): the layout table scales, fonts never below 9 pt.
- Must always be readable without scrolling: picked player, Spook Points, Haunt on/off, Right now,
  picked scare, Send and PANIC.
- PANIC keeps its "are you sure" box.

## 7. Work and risks

- Layout A with way 1, own window, fixed ratio: about 1 to 1.5 days, one build.
- Zoom (layout C): +0.5 day, separate build.
- Risks:
  - **Game art in a public release.** The frame is cut from a game screenshot. Our release rules say
    nothing of the game's goes in the public package. Options: (a) ask the game's developer
    (MrDrNose) for permission and credit it, (b) keep the picture only on our own PCs (not in the
    release), (c) redraw a look-alike frame ourselves (code-drawn metal frame, no game pixels), which
    is safe to ship. Recommend (c) for the release, the screenshot for testing now.
  - The info text needs a new short format; some lines (pots, long cooldown lists) will scroll.
  - A second window is a small change in habits (board no longer replaces the main window).

Credit wording if the screenshot is used (only with permission):
"Player board frame: edited screenshot of the computer screens in Voices of the Void by MrDrNose,
used with permission." If we redraw it: "Player board frame drawn for HauntBot, inspired by the
computers in Voices of the Void (MrDrNose)."

## 8. Questions for the user

1. Layout A (orange rows = controls) or B (orange rows = big numbers)?
2. OK for the board to open in its own window, so the main window never jumps?
3. The frame picture comes from the game: ship it as is (needs the developer's OK), or redraw a
   look-alike for the public release?
4. Default size 1300 x 760, or as big as your screen allows?
5. Keep the email form, or move email into the scare panel as one more "scare"?
6. Want the zoom (layout C) now or later?
7. Please drop the PNG into `F:\Moddings\VOTV\Haunt\assets\board-frame.png` (the PC copy is needed for the build).
