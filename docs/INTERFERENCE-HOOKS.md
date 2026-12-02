# Scare 42 "interference": registration snippets (for the Haunt main thread)

All logic: `mod/Scripts/interference.lua` (new file, already in place). Design + spoilers: `docs/TALL-FIGURE.md`.
Only the blocks below touch shared files. Version bump is yours (e.g. 1.9.0).

## 1. main.lua

**a) Right after the `DEFS` table closes (before `SCARE_ORDER`):**
```lua
-- Scare 42 "interference" lives in interference.lua (docs/TALL-FIGURE.md, spoilers); its settings join DEFS here.
local INTERF = nil
do
    local ok, m = pcall(require, "interference")
    if not ok then
        local dir = (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "")
        ok, m = pcall(dofile, dir .. "interference.lua")
    end
    if ok and type(m) == "table" then
        INTERF = m
        for _, d in ipairs(m.DEFS) do DEFS[#DEFS + 1] = d end
    else
        print("[Haunt] interference.lua not loaded: " .. tostring(m) .. "\n")
    end
end
```
**b) `SCARE_ORDER`:** append `"interference"` after `"atv_engine"` (= scare 42).
**c) `SCARE_LABEL`:** add `interference = "interference"`.
**d) `hidden_no`:** make it cover 42 (e.g. `(i >= 26 and i <= 42)`).
**e) `NOT_RANDOM`:** add `interference = true` (friends and tests only, like the other big ones; drop this line if the user wants it in random mode).
**f) After `fx_sting` exists and before `EFFECTS` (e.g. just above the scare table):**
```lua
if INTERF then
    INTERF.init({ S = S, base = base, log = log, after = after, valid = valid, asset = asset, gps = gps, ksl = ksl,
        player = player, blocked = blocked, save = save_settings, sting = function() return fx_sting() end })
end
```
**g) `EFFECTS`:**
```lua
    -- 42 (1.9.0): tall figure, evolving (interference.lua). Expensive, long cooldown (user).
    interference = { cost = 9, cd = 1200, run = function(_, fx)
        if not INTERF then return false, "interference.lua missing" end
        return INTERF.run(fx) end },
```
**h) `restore_all(why)`:** add `if INTERF then INTERF.stop(why) end`.
**i) `TESTS`:** append
```lua
    { id = "interference", label = "interference", fx = "interference", num = 42 },
    { id = "interf_reset", label = "scare 42: reset progress", fx = "interf_reset", num = 42 },
```
**j) `run_test(id)`:** inside the `if t.id == id` branch, before `status = ...`, handle the reset at once:
```lua
            if t.fx == "interf_reset" then
                if INTERF then INTERF.reset("reset button") end
                status = "scare 42 progress reset"
                return
            end
```
(The flat menu row text for it comes out as "Test scare 42" in surprise mode; fine, or special-case it to "Scare 42: reset progress".)

## 2. scripts/pack.ps1 and scripts/deploy.ps1
Copy next to main.lua: `mod\Scripts\interference.lua` and `mod\Scripts\interference_mesh.lua` (model data, 590 KB).
Copy `mod\assets\interference_clothing.png` and `mod\assets\interference_skin.png` to `<mod>\assets\` (the module loads them from `Scripts\..\assets\`).
No pak and no Unreal install needed: the model is built at runtime the way the game builds 3D-printed custom models
(ProceduralMeshComponent + mat_printedObjectPBR). `scripts\build-pak.ps1` / `ue_import.py` are an optional route only.

## 3. VR menu (Claude repo, src/votv_controls)
**haunt_link.hpp `kTests`:** append `"interference", "interf_reset"` (indexes 43, 44), `kTestCount = 45`.

**settings_rows.hpp**, page `haunt_fx5` (rename title to "Haunt: scare types 39-42" and its link text):
```cpp
    tog("haunt_fx5", "Scare 42", "haunt.fx_interference", 1, "On: this scare type can happen (friends only, never random). Off: never. (What it is: docs/SCARES.md in the Haunt folder, spoilers.)");
    link("haunt_fx5", "Scare 42 settings", "haunt_s42", "Distances, look times, static volume and progress of scare 42.");
    page("haunt_s42", "Haunt: scare 42", "haunt_fx5");
    num("haunt_s42", "Progress", "haunt.interf_stage", 0, 0, 10, 1, "%.0f", "How far scare 42 has come: 0 = farthest. Goes up by one each time you actually notice it. Set to 0 (or press Reset progress) to start over.");
    act("haunt_s42", "Reset progress", kActHauntTest + 44, "Sets the progress back to 0 now.");
    num("haunt_s42", "Auto reset after", "haunt.interf_reset_h", 2, 0, 24, 1, "%.0f h", "Progress goes back to 0 when scare 42 was not noticed for this many hours (also while the game is closed). 0 = never.");
    num("haunt_s42", "First distance", "haunt.interf_far", 40, 10, 80, 1, "%.0f m", "How far away it starts at progress 0.");
    num("haunt_s42", "Closest distance", "haunt.interf_near", 6, 3, 30, 1, "%.0f m", "The closest it ever gets (last step).");
    num("haunt_s42", "Steps to closest", "haunt.interf_steps", 5, 1, 10, 1, "%.0f", "How many times you must notice it before it reaches the closest distance.");
    num("haunt_s42", "Look time far", "haunt.interf_look_far", 4, 0.5, 15, 0.5f, "%.1f s", "At progress 0: how long you can look at it before it is gone.");
    num("haunt_s42", "Look time close", "haunt.interf_look_near", 2, 0.5, 15, 0.5f, "%.1f s", "At the last step: how long you can look at it before it is gone.");
    num("haunt_s42", "Static start volume", "haunt.interf_vol_start", 0.1, 0, 1, 0.05f, "%.2f", "How loud the noise is while you have not looked yet.");
    num("haunt_s42", "Static max volume", "haunt.interf_vol_max", 2, 0.1, 3, 0.1f, "%.1f", "How loud the noise gets while you keep looking (2 = twice the game's own loudness, meant to be uncomfortable).");
    num("haunt_s42", "Gone if unseen after", "haunt.interf_unseen", 90, 20, 300, 10, "%.0f s", "If you never notice it, it leaves after this long (progress does not go up).");
    tog("haunt_s42", "Indoors too", "haunt.interf_indoors", 1, "On: it can also appear inside, in your room or the next one. Off: only when you are outside.");
    tog("haunt_s42", "Sting when seen close", "haunt.interf_sting", 1, "On: from progress 2, the jump sting plays the moment you first see it (within 15 m). Off: silent apart from the noise.");
    tog("haunt_s42", "Moves once when unseen", "haunt.interf_move", 1, "On: from progress 3, after you saw it and looked away, it stands somewhere else, a bit closer. Off: it stays put.");
```
Page `haunt_test5` (title "test scares 39-42"):
```cpp
    act("haunt_test5", "Test scare 42", kActHauntTest + 43, "Fires 3 s after pressing, at the current progress, behind you. Turn around. Testing never changes the progress.");
```
Regenerate docs/MENU-PATHS.md. Click paths: hold left grip + B > Haunt > Scare types > More scare types > Scare types 29-38 > Scare types 39-42 > Scare 42 settings; test: Haunt > Test scares > ... > Test scares 39 to 42 > Test scare 42.

## 4. HauntBot.cs
`Scares` (before `"random"`):
```csharp
        new[] { "interference", "BIG: something tall watches them (gets closer each time)" },
```
`DefaultCost`: `{ "interference", 9 }`. It's 9 points, so it belongs with the big ones in `/scare` (not `/spook`). Rebuild with build-bot.ps1.

## 5. Docs
- SCARES.md: row 42 (spoilers) pointing to TALL-FIGURE.md.
- README Credits: "Tall figure model: Noah Summers, https://nsmmrs.itch.io/slender-man-character-model (free for any use)" and the static sound (user: free) once the pak ships. Model pak is a later build.
- Files: `%LOCALAPPDATA%\VotV\haunt_interference.txt` (seen_at=<unix time>, for the auto reset).

## Look and sound
Model = runtime mesh (2 sections, 7.9k vertices, 13k triangles) with its colour maps; if that fails (logged), the game's
shadow figure 1.3x as stand-in. Setting `interf_look` (Model / Stand-in) forces the stand-in. VR row to add on haunt_s42:
`choice("haunt_s42", "Look", "haunt.interf_look", 0, {"Model", "Stand-in"}, "Model: the tall figure. Stand-in: the game's own shadow figure, taller (if the model ever looks wrong).");`
Static = the game's `noise_loop` (or `radionoise`) as a 2D sound (user: camouflaged, keep it), volume from interf_vol_start rising to interf_vol_max with eye contact.
README credit: "Tall figure model: repromancer (Noah Summers), https://repromancer.itch.io/slender-man-character-model (free for any use)".
