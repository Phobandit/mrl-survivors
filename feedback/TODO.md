# Feedback to-do list

Changes requested through in-game feedback notes (F5 in a debug build: `scripts/dev/feedback_notes.gd`).
The game appends raw notes to `inbox.md` when it closes, with the screen each was written on and a screenshot in `shots/`.
Claude reads the inbox, turns each note into an item here and marks it done once it is built.

Inbox processed up to: session 2026-12-01 02:37:24.
Numbers are stable ids: an item keeps its number when it moves to Done.

## Open

(nothing open)

## Done

14. **"Exit to desktop" on the run results screen** (2026-12-01 02:37, Test Lab results, `shots/2026-12-01_023718.png`). Done 2026-12-01.
   The results panel (victory, defeat or Abandon Run; both modes) has an "Exit to Desktop" button below Back to Start Run that closes MRL-Survivors straight to the PC desktop. The tutorial's "go back to the desktop" steps (Yukiko's and Daisy's) now highlight it on the results screen, and their hints no longer name Exit Program. Code: `hud.gd` show_end; checked in `tests/tutorial_test.tscn`.

13. **Weapon traits shouldn't move the player** (2026-12-01 02:35, Test Lab run, `shots/2026-12-01_023538.png`). Done 2026-12-01.
   Two traits moved the hero: the rapier's Lunge (50 px toward the target each attack) and the riot shield's Shield Charge (90 px forward each bash). Both now add that distance as reach instead (thrusts 50 px longer, bashes 90 px further), keeping their damage bonuses; the hero only moves by your input (and your own dodge). Descriptions and Chinese text updated. Checked in `tests/camp_test.gd` (an enemy held 190 px away is hit, the hero moves 0 px).

12. **Equipment tutorial** (2026-12-01 02:22). Done 2026-12-01.
   A third tutorial part, Daisy's. After the toys part ends, it waits for one more MRL-Survivors run (a Test Lab run doesn't count, and nothing blocks while it waits). Then Exit Program leads to Daisy's DM, and the Royal Parlor opens Equipment Banners (locked before that: the tab says so and summons are refused). The player gets a "Got it" on the banner, then the Shop, where a new one-time **Free Body Armor** card in Daily Deals is claimed (R rarity). Then the player closes the Parlor, opens the Equipment app and drags the armor onto the Body Armor slot (lit with a green ring; double-click works too). Esc skips the part, and the armor stays on offer. Already-claimed or worn armor skips those steps. The debug panel's **Equipment tutorial** replays the part and turns tutorials on. Code: `tutorial.gd` (steps eq_wait to eq_done; keys skip_if, unlock_equipment, drag, drop), `meta.gd` (equipment_unlocked, claim_free_armor), `parlor_shop.gd`, `parlor_window.gd`, `equipment_window.gd`, events `tutorial_daisy_equip*`. Test: `tests/tutorial_test.tscn`. Screenshot pages `tutorial eq_banner_info / eq_deal / eq_drag`.

11. **Equipment app on the PC** (2026-12-01 02:22). Done 2026-12-01.
   New "Equipment" desktop app (armor icon, after Parley): a Diablo 2 style paper doll of the six slots around the active hero, a list of owned items with slot filters, and a detail pane with Equip / Unequip, Lock and Salvage. Drag an item onto its slot to wear it (only that slot lights up), drag a worn item back to the list to take it off; double-click does the same. The Haven Armory's Equipment tab was then removed (2026-12-01, your call): the Armory is weapons only, and the app gained Salvage all unlocked R from it. Tutorial tags are in place for item 12 (`equip_slot:<slot>`, `equip_item:<uid>`, `equip_button`). Code: `scripts/ui/pc/equipment/equipment_window.gd`; test: `tests/equipment_test.tscn`; screenshot page `equipment [drag]`.
9. **Corner minimap when the Tab map is closed** (2026-12-01 02:04). Done 2026-12-01.
   A 200 px minimap in the top-right corner whenever the Tab map is closed: the same drawing (camps, explored ground, revealed shrines and loot, the event, the boss, the hero's arrow) at 0.06 scale, about 3,300 px across, clipped to its square, with off-map things as pips on its border and a TAB hint. Kills, crystals and buff icons moved below it; the event panel and edge arrows keep clear of it. Test Lab only, like the big map. Code: `minimap.gd` (corner mode), `hud.gd`.
7. **Boot screen: drop "Press any key to skip", make it a little longer** (2026-12-01 02:01). Done 2026-12-01.
   The skip line is gone; the fake load takes 2.4 s (was 1.2) and its bar fills unevenly, with a stall near halfway, like a real loader. Any key, click or controller button still skips it silently. Code: `scripts/ui/pc/pc_boot.gd`.
8. **Shield art too small for Vixen** (2026-12-01 02:03). Done 2026-12-01.
   The overshield is now a glassy bubble round the whole drawn hero (sized to the 66 px art, wide enough for tails and capes) with a slow shimmer, instead of a ring the size of the 14 px hit circle. Code: `player.gd` _draw_shield; screenshot page `shrine shield used`.
10. **Shrine spawns should be random, in a diminishing chain** (2026-12-01 02:09). Done 2026-12-01.
   95% for the first shrine, each next at 0.9 times the last chance, stop at the first miss: about 3.4 a run on average, none 5% of the time, at most 10 (`SHRINE_CHAIN_FIRST`, `SHRINE_CHAIN_DECAY`, `SHRINE_MAX`). Kinds don't repeat until every kind has appeared; placement rules unchanged. Both modes. The smoke test checks the spread over 20,000 rolls.
3. **Follow-ups to the map** (decided 2026-12-01). Done 2026-12-01.
   Shrines, the event and chests keep their edge arrows. The map shows camps (and the event and boss) from the start, but shrines and loot only once you've been within 1,000 px of them; explored ground is drawn a shade lighter. The map stays Test Lab only for now.
6. **Shrine buff icons with remaining time and a tooltip** (2026-12-01 01:00, `shots/2026-12-01_010001.png`). Done 2026-12-01.
   The buff text is replaced by icons top right, one per timed shrine buff: the shrine's sign, a ring that drains as it runs out, the seconds left (red and blinking under 5 s), and a hover tooltip with the buff, its shrine, its effect and the time left. Both game modes. Code: `scripts/ui/buff_icon.gd`, `hud.gd` _update_buffs / _buff_tooltip; checked in the smoke test's SHRINES line.
4. **Player projectiles should not go through walls** (2026-12-01 00:57, `shots/2026-12-01_005735.png`). Done 2026-12-01.
   Palisades and buildings stop your shots and enemy shots (a small splinter puff; launcher shells still burst there); enemies behind a wall can't be hit through it. Lobbed grenades and flasks still arc over, and melee, explosions, zones, beams and chain lightning ignore walls. Code: `obstacles.gd` first_block / point_blocked, `projectile.gd`, `enemy_bullet.gd`; checks in `tests/camp_test.gd`.
5. **Too many camps, too close together and to the spawn** (2026-12-01 00:58, `shots/2026-12-01_005833.png`). Done 2026-12-01.
   About 11-13 camps a run instead of ~25: 2 Strongholds, 3 Camps, 1-2 Outposts per Camp plus 2 loose. Nothing within 2,000 px of the start (was 700), at least 600 px between camps (was 120), spread over about 9,000 px (Strongholds 5,000-8,500 out, 6,000 apart; Camps 3,000-7,000 out, 3,800 apart). Map scale 0.038 so it all still fits.
1. **Enemy camps 2x to 3x larger** (2026-12-01, Test Lab run at an Outpost, `shots/2026-12-01_003458.png`). Done 2026-12-01.
   Camps are 2.3x larger (`CAMP_TILE` 36 -> 84 px): Outpost 840 x 672, Camp 1,176 x 1,008, Stronghold 1,680 x 1,344. Bigger buildings, a bigger fire and banner, gates kept 120 px wide, and a few extra crates / tents / huts on open squares. More guards (6-8, 14-18, 24-30), camps spread further apart, and wake / leash / pack now measured from the walls (1,000 / 900 / 2,000 px). Map scale 0.052. Perf with the hero inside a Stronghold: about 3.0-3.2 ms a frame, same as without camps.
2. **Remove the camp edge markers; add a Diablo 2 style minimap on Tab** (2026-12-01, Test Lab run, `shots/2026-12-01_003724.png`). Done 2026-12-01.
   Camp arrows are gone. Tab (or the controller's Back button) toggles a see-through map over the play area, centered on the hero, showing every camp (size color, ashen with a tick when cleared, skull over Strongholds, red ring while alerted), unused shrines, the event, chests and other loot, the boss, and the hero's arrow; things off the edge show as pips. Menus close it. Test Lab only. Code: `scripts/run/minimap.gd`; checks in `tests/camp_test.gd`; screenshot page `map_overlay`.
