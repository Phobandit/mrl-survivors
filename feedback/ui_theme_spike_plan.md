# Plan: UI theme spike, direction C (terminal)

Status: plan, awaiting approval. Nothing built. Sketches: `feedback/art_direction_research.md`.

## Goal
Find out whether direction C holds up in the real game, before restyling everything: legible over a busy late-run screen, distinct from the hero and enemy colours, and fine in Chinese. Keep or drop after you play it.

## Scope (in-run only, Test Lab only)
Behind a new mode flag `ui_c` on `GameData.GAME_MODES["test"]`. MRL-Survivors and the desktop stay as they are.

1. **Skin switch.** `UI.skin` (a static string, `""` or `"c"`) in `scripts/ui/ui.gd`. `UI.style`, `UI.panel`, `UI.button` and `UI.label` read it: square corners, 2 px magenta border with a cyan left edge on selected things, dim grey border otherwise, near-black panel, headings in the pixel font. The HUD sets it when a run starts with the flag and clears it when the HUD is freed, so desktop screens built later are never skinned.
2. **Font.** VT323 for headings, numbers and tab labels. Body text keeps the game's current font (already legible, and it already carries the Chinese fallback). The pixel font gets the default font as its fallback so Chinese never shows blanks.
3. **HUD pieces** (`scripts/run/hud.gd`): timer with a cyan/magenta offset shadow; objective banner; the health globe swapped for a segmented HP bar (new small control `scripts/ui/hp_bar.gd`, same `ratio` and `shield_ratio` fields as `health_globe.gd`); segmented XP bar; framed minimap; kills and crystals lines; weapon slot frames.
4. **Menus that come for free through the helpers:** level-up cards, the other reward screens, pause, character sheet, results. Fix any layout that breaks.

## Out of scope
Desktop apps, the 3D room, world and enemy art, redrawing weapon and trait icons, a scanline shader (a later option), and new fonts for body text.

## Constraints and risks (each with a disposition)
1. **Font file needed.** VT323 (SIL OFL) is not in the project. Needs your OK to download it. Kept: one file only, with its licence next to it like Noto Sans SC.
2. **Chinese.** The pixel font has no CJK glyphs. Handled by the fallback in point 2; checked in the build with `loc_check` and a zh screenshot.
3. **Colour clash.** Magenta UI next to magenta enemy rings and pink/purple heroes. Kept as the thing the spike tests; if it fails, the fallback is cyan-first with magenta only for selection.
4. **Helpers used everywhere.** Skinning `UI.*` also touches any screen built while the skin is on (pause, sheet, results, tutorial popups during a run). Kept, since that is the point; anything that looks wrong is listed in the report.
5. **Hard-coded styles in `hud.gd`** (the level-up cards, the bars, the tooltip). Changed in place under the flag, with the old code path untouched.

## Build order
1. Flag, `UI.skin`, font import and fallback.
2. Helpers read the skin; pause and level-up come first as the quickest to judge.
3. HUD pieces: timer, banner, HP bar, XP bar, minimap frame, counters, weapon frames.
4. Sheet, results, reward screens: fix what breaks.
5. Screenshot page `skin_c` (HUD in a dense late-run scene, level-up, pause, sheet, results; English and Chinese).
6. Tests: smoke, lab, camp, event, status, equipment, tutorial and quest all pass; new checks that the skin is on in Test Lab, off in MRL-Survivors, and off again after the run.

## Done when
- The eight test scenes pass and saves are untouched.
- Real screenshots of the five screens above, in a dense late-run scene, sent to you.
- A short note on what reads badly, so you can keep, change or drop C.

## Needs you / runs alone
- Needs you: OK to download the font; playing a few Test Lab runs; the keep/change/drop call.
- Runs alone: everything else.
