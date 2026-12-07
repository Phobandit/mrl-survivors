# Design history

Notes about how the game's design got to where it is: decisions that were replaced, systems that were removed,
and tuning values from before a change. Nothing here describes the current design; for that, read the code and
`feedback/TODO.md` (what is open, and what is done and still true).

**Rule for moving a note here:** it describes something removed or replaced, a finished plan or build step, or a
first pass that a later item superseded. A note that still describes how the game works stays where it is.
Item numbers are the ids from `feedback/TODO.md`; they never change.

## Weapon progression and traits

Weapon levels, trait picks and where they come from. The current rules: weapons cap at level 5 (`GameData.WEAPON_MAX_LEVEL`); level-ups offer generic stat cards only; new weapons, weapon levels and Weapon Trait picks come from rewards (Outposts, Camps, Strongholds, map events).

### Item 19

*Why it is history:* Superseded. The level cap was 10 here (now 5), the trait picks at player levels 6, 12 and 18 are gone (item 47), and rewards moved to camps and events (item 43).

19. **Weapon trait redesign** (2026-12-01 04:19, `shots/2026-12-01_041947.png`). Done 2026-12-01.
   - Weapons cap at level 10 and every level is stats (the same 9 steps, so level 10 = the old 15). Level-up cards never offer traits.
   - Weapon Trait picks: the level-ups at player levels 6, 12 and 18 (`GameData.TRAIT_MILESTONES`) show "WEAPON TRAIT!" with a card per weapon ("TRAIT TIER n / 5"); pick the weapon, then one of its next tier's three traits. A trait adds no level. Tiers stay 5 per weapon, taken in order.
   - Camps (Test Lab): an Outpost's Supply Cache now also gives +20 crystals and a free level-up (the old Camp elite chest). A Camp's elite drops no chest; a cleared Camp leaves a **Trait Chest** (one more Weapon Trait pick). Strongholds unchanged.
   - Same rules in both modes (your "build it as proposed"); since item 29 both modes have camps and Trait Chests. Generic trait chance unchanged at 35%. No balance sims run.
   - Checked in `tests/camp_test.gd` (milestones, Trait Chest, Supply Cache level-up, no elite chest), smoke (all tiers on every weapon in traits mode), event, tutorial and loc tests. Screenshot pages: `levelup milestone`, `trait`, `camp_loot`.

### Item 26

*Why it is history:* A reminder that closed item 19 once progression felt right; nothing left to act on.

26. **Weapon levelling: the redesign isn't what you had in mind (reminder)** (2026-12-01 08:29, `shots/2026-12-01_082946.png`). Done 2026-12-02.
   Closed by you: after the changes made overnight, weapon progression feels much better. No more elaboration reminder needed; item 19's build plus the Test Lab weapon rewards prototype (item 43) are the working design. Status effects (item 39) are still to be planned before big trait changes.

### Item 47

*Why it is history:* Records the removal of `TRAIT_MILESTONES`. The rule it created (level-ups never give traits) is the current design and lives in the code.

47. **Weapon traits on level-up should go away entirely; only content rewards them** (2026-12-02 07:52, `shots/2026-12-02_075244.png`). Done 2026-12-03.
   Not built before: the level-ups at player levels 6, 12 and 18 were still Weapon Trait picks (`TRAIT_MILESTONES`). That constant and its trigger in `player.gd` `add_xp` are gone, so no level-up gives a trait. Weapon traits now come from content only: a cleared Camp's Trait Chest (a Weapon Trait pick), Event Chest traits and Camp Chest traits. Glossary text and its Chinese string updated; the unused "Level %d: pick a weapon..." string removed. `tests/camp_test.gd` checks levels 2-20 never offer a trait pick. Not changed: tier traits can't come from anywhere else, so a run now meets fewer of them (only one per Camp); worth watching in a playtest.

### Item 43

*Why it is history:* The Test Lab prototype of weapon rewards was promoted into the main game; the rules it tested are now simply the game.

43. **Test Lab weapon rewards: playtest and decide** (2026-12-02, built; see GDD "Test Lab: weapon rewards"). Done 2026-12-03: promoted to MRL-Survivors.
   You chose to merge both Test Lab rules into the main game: weapon rewards (`weapon_rewards`: level-ups offer generic traits only, the first 2 Outposts give new weapons, Camps / Strongholds / Event Chests give weapon levels, weapons cap at level 5 with a stat package on every trait tier) and the frost and shock status effects (`status_v2`). Both were turned on for GAME_MODES "standard" as well as "test", like camps and the minimap before them; Test Lab's subtitle reads "Nothing in testing right now: the same rules as MRL-Survivors." Later the same day the old 10-level weapon rules were deleted at your request: the `WEAPONS` "steps", the 10-level cap, the `weapon_rewards` flag, and level-up weapon cards (and `GENERIC_TRAIT_CHANCE`) are gone. `WEAPON_MAX_LEVEL` is now 5, and the level data is `WEAPON_LEVELS` (was `LAB_WEAPONS`; also renamed: `OUTPOST_WEAPONS`, `WEAPON_REWARD_CARDS`, `REWARD_BONUS_MIN_TIER`). Old run records without a "maxed" flag still count level 10 as maxed. The old status code stays (only weapon rules were deleted); `tests/status_test.gd` checks it through a test-only "classic" mode. The Glossary shows the new rules (levels 1-5, the reward note, "Any pick also gives" per trait tier) and the frost/shock traits from game start (`Main._use_mode_traits`). The 20 frost/shock trait strings are translated. Not done: no balance sims, no playtest of the merged game; the GDD still describes weapon rewards as a Test Lab prototype. The prototype's playtest questions are still worth checking in normal runs: does the second weapon arrive early enough, does level 5 with trait packages feel good, are weapon level picks frequent enough, and does the no-weapon fallback need crystals?

## Status effects

The status effect rework (burn, poison, bleed, chill, stun, shock, vulnerable, weaken) and its plan. The reasoning behind it is kept in `feedback/status_effects_plan.md`; the built result is `GameData.STATUSES` and `enemy.gd`.

### Item 39

*Why it is history:* The planning step; the plan was written and then built (item 54).

39. **Plan status effects before reworking weapon traits** (2026-12-02 02:58, `shots/2026-12-02_025816.png`). Done 2026-12-03 (the plan; the build is item 54).
   Plan in `feedback/status_effects_plan.md`: ten current effects and the seven problems found, a catalogue with one rule per effect, one damage-taken pool, a trigger vocabulary (item 46's ideas), weapon identity and a build order. Your decisions: keep Slow and Chill both (cold adds Chill, everything else uses Slow); stacked "takes more damage" capped at +100%; no built-in status interactions (combos only inside trait text); Stun Duration widens to a general Status Duration; tidy weapon traits toward the identity table.

### Item 46

*Why it is history:* An idea note folded into the plan; built as the trigger vocabulary.

46. **Ideas for weapon effects** (2026-12-02 07:50, `shots/2026-12-02_075057.png`) Done 2026-12-03: built as the trigger vocabulary and `Weapon.scaled_by` / `crit_chance_bonus` (item 54); no trait uses armor or projectile-speed scaling yet.
   Idea note, not a build task: damage scaling based on armor; damage scaling based on projectile speed; on-crit triggers. Folded into the status effects plan (trigger vocabulary and the armor / projectile-speed hooks, step 4 of item 54); build it there.

### Item 54

*Why it is history:* The build record for the plan. The system it built is the current design.

54. **Build the status effects plan** (from item 39, 2026-12-03) Done 2026-12-03.
   Follow `feedback/status_effects_plan.md` section 5, in order: (1) delete the classic status path and move `tests/status_test.gd` to the v2 rules; (2) status catalogue `GameData.STATUSES` with resistance rows, a Glossary "Status effects" page, and Stun Duration widened to Status Duration; (3) one damage-taken pool capped at +100%; (4) trigger vocabulary plus armor / projectile-speed hooks; (5) trait rewrite per weapon, tidied toward the weapon identity table, one weapon at a time with tests and a Chinese pass. No built-in status interactions. Balance sims only when you ask. Step 1 done 2026-12-03: the `status_v2` flag, `Enemy.v2`, the classic one-slot burn/slow/stun code, the trait swap (`STATUS_V2_TRAITS`, `use_status_v2_traits`) and the old trait code (smg Suppressor/Ricochet, rifle Shredder/Sweeping Fire, shield Rebound/Riot Control, axe Hamstring) are deleted; the frost and shock traits now sit directly in `WEAPONS`. `tests/status_test.gd` no longer builds a classic mode. One tiny behavior change: Ember Brazier compares against 0 (not another effect's dps) when a neighbour isn't burning. Step 2 done 2026-12-03: `GameData.STATUSES` (ten effects, kind, colour, one-line rule, elite/boss `resist` rows for time / power / meter) replaces the boss and elite numbers that were hard-coded in `enemy.gd` (`_res`); a Glossary "Status effects" page reads it (first button in the nav list; `loc_check` scans it). Stun Duration is now **Status Duration** (player stat `status_dur`, same helmet affix id so saved items still work, renamed Prolonged / of Affliction): it scales slow, vulnerable, weaken, shock, stun, the DoTs and Frozen time; Contagion copies skip it (`world.status_copy`). Gameplay change to watch: burn, poison and bleed now last longer with that affix too, which also means more total damage. `tests/status_test.gd` checks the catalogue, boss/elite rows and the scaling. Shatter narrowed 2026-12-03 at your word: only a crit shatters a frozen enemy (+50% damage, ends the freeze). Blasts and bashes no longer do (`world.blast_hit` is gone). Trait-stated shatters stay: Glacial Edge (every axe hit, +100%) and Cold Snap (a shield bash, +50%, now set by the trait itself). The Glossary's Frozen entry says so. Cold Snap wasn't driven in a run. Step 3 done 2026-12-03: the damage-taken pool. `Enemy.apply_vuln(amount, duration, key)` keeps one entry per source key (a source refreshes its own: strongest amount, longest time) and different sources now ADD (before, one slot kept only the strongest, so Tracer 15% + Sunder 25% was 25%, not 40%). Every timed source has a key: tracer, corrode, salt, sunder, warcry, disruptor, expose, concuss, stunlock, mark (Hunter's Mark), gas. The two conditional bonuses (Conductive Rounds: Shocked take +20% from the rifle; Cryo Charge: Chilled take +20% from grenades) moved out of `deal()` into `Weapon.damage_taken_bonus(e)` and join the same sum. Total capped at +100% (`GameData.DAMAGE_TAKEN_CAP`) and applied as one multiplier. Contagion copies every entry. Balance watch: stacking is stronger than before, so debuff-heavy builds hit harder until the cap; the weapon hook also covers that weapon's DoT ticks, blasts and procs (not just direct hits). Not changed: HP-based bonuses (Headhunter, Executioner, Big Game and similar) are not statuses and stay outside the pool. `tests/status_test.gd` checks adding, refreshing, the cap, timers and both hooks. Step 4 done 2026-12-03: the trigger vocabulary. `GameData.TRIGGERS` lists the events (hit, crit, kill, applied, expired, freeze, shatter). `Enemy._emit` tells the weapon that caused it; a weapon script reacts by defining `_on_<event>(e, arg)` (arg = damage, or the status id for applied / expired); fired from `take_damage`, every `apply_*`, each expiry and `_freeze`, three deep at most (`world.trigger_depth`). `Enemy.status_src` remembers who applied a status so its expiry reaches the right weapon. Helpers on `Weapon`: `every_n(key, n)`, `every_seconds(key, period, delta)`, and `scaled_by(stat, per_unit, base, cap)` for armor and projectile-speed scaling (melee weapons get 1.0 for projectile speed). No gameplay change: Searing Rounds is now `_on_crit` and the pistol's Shock Rounds uses `every_n`. `tests/status_test.gd` covers every event, the depth guard and the helpers. Step 5 started: Foxfire Pistol done 2026-12-03. Shock Rounds (off-theme) is replaced by **Flashpoint** (tier 2): +15% critical chance for the pistol, and its crits set the target ablaze for 100% of the hit's damage over 3s (new `Weapon.crit_chance_bonus()` hook, `_on_crit` override, burn via `afflict`). Everything else on the pistol stays (Burn: Hot Rounds, Foxfire Spirit; crit: Flashpoint). Breacher Shotgun done 2026-12-03 (leads with Stun and Burn): Rock Salt (weaken + vulnerable) became **Flash Powder** (15% of pellets stun for 0.6s; stunned enemies take +20% from the shotgun via `damage_taken_bonus`); Concussive Shells now stun 0.3s instead of slowing; Thunder Blast (shock ring) became **Inferno Blast** (50% of the ring's pellets ignite for 60% damage over 2s). Trait ids are unchanged. Rest of step 5 done 2026-12-03 (all weapons now stay inside the identity table; trait ids unchanged, names and effects changed): **SMG** (Chill/Slow): Tracer Rounds add 3 Chill instead of marking; Toxic Rounds became Winter Rounds (30% slow, 50% on Chilled); Live Wire became Deep Freeze (a freeze bursts 40 Chill within 120 px, via the `freeze` trigger); Corrosive Rounds became Brittle Cold (+15% from the SMG on Chilled). **Rifle** (Shocked/Vulnerable): Incendiary became Marking Rounds (+15% taken, 3s); Suppressing Fire became Arc Rounds (25% to Shock); Cold Front became Storm Front (lightning shards that Shock). **Launcher** (Burn/Stun): Cryo Shells became Thermobaric Shells (blasts ignite; burning enemies take +25% from it); Shock Shells became Cinder Shells (blasts ignite, embers ignite 5 more); Tear Gas became Burning Gas (the cloud ignites). **Grenade** (Poison/Weakened/Vulnerable): Flashbang became Rot Grenades (poison); EMP weakens 50% instead of stunning; Cryo Charge became Corrosive Charge (+20% on Poisoned); Shock Charge became Chain Charge (no Shock). **Riot Shield** (Stun/Weakened): Static Discharge became Stun Pulse; Cold Snap became Dead Weight (bashes weaken 4s; weakened take +25% from it). **Greataxe** (Bleed/Stun): Sunder became Open Wounds (+25% on Bleeding); Glacial Edge became Concussive Edge (hits stun 0.4s; stunned take +50%); War Cry no longer adds the damage-taken bonus. **Rapier** needed nothing. Nothing now uses Shatter from a trait, so only crits shatter (`world.shatter_bonus` stays as an unused hook). Camp and event traits tidied 2026-12-03: only two were off-identity. Camp Suppressing Fire (SMG) now slows 40% and adds 30 Chill instead of weakening; Camp Powder Keg (grenade) poisons instead of burning. All event traits already fit. `status_test` scans event and camp traits for identity too. The Glossary builds its weapon text from the same data. `tests/status_test.gd` checks identity per weapon plus every new hook. Test note 2026-12-03: `camp_test`'s HUD-layout checks and the smoke test's hero-picker check used to fail in headless because the dummy text server makes label and button heights about 3x a real font's (window 64x64, HUD root 1280x1280); the game was fine. Both tests now take heights from layout offsets / font size under headless (`_text_height` in `camp_test`; the smoke check compares where the buttons start). Event trait pass 2026-12-03: identity was already fine (none changed). Kill-counting event traits now ride the `kill` trigger: Kill Streak and Trick Shot (pistol), Close Quarters (shotgun), Endless Mag (SMG); Hollow Points uses `every_n`. Behavior change: a kill by any means counts, burn and poison ticks included, so these procs fire a little more often. Not converted: Rapier's Tempo (counts per attack, not per kill), grenade Contagion (World already calls it), Launcher Chain Detonation (own chain logic). Flagged, not changed: Stun Lock stacks +50% taken, triple bash damage and Concussion's +25%; Hunter's Mark is +75% for 4s, so pool sources hit the +100% cap fast; no event trait uses `scaled_by` or `every_seconds` (Four Winds, Danger Close, Returning Axe and Shield Throw still keep their own timers). Glossary text updated 2026-12-03: the Frozen entry no longer mentions trait shatters, the Vulnerable entry lists the new weapon conditions, and each status now has a "Led by" line from `GameData.WEAPON_STATUSES` (the identity table, which `status_test` also uses). Weapon pages already read trait text from data. **Step 5 and #54 complete.** Balance not simulated: several weapons lost control effects and some lost a bonus, so a balance pass is worth asking for.

## Test Lab, camps and the map

The Test Lab mode tried enemy camps, the Tab map and the minimap before the main game had them. Both modes now have all of it, so these notes describe how it got there.

### Item 29

*Why it is history:* The merge of the Test Lab rules into MRL-Survivors.

29. **Bring the Test Lab changes into MRL-Survivors** (2026-12-01 08:35, `shots/2026-12-01_083539.png`). Done 2026-12-01.
   MRL-Survivors runs now have everything the Test Lab was trying: enemy camps (Outposts, Camps, Strongholds, their rewards, Trait Chests, camp traits), the Tab map and corner minimap with fog, no shrine edge arrows, and the Camps cleared results line. Both modes have `"camps"` and `"minimap"` on; the Test Lab's description says nothing new is being tested. The F12 camp tools work in both. Checked in `tests/camp_test.gd`; smoke, event and tutorial tests pass.

### Item 2

*Why it is history:* Said the Tab map was Test Lab only; both modes have it now (item 29).

2. **Remove the camp edge markers; add a Diablo 2 style minimap on Tab** (2026-12-01, Test Lab run, `shots/2026-12-01_003724.png`). Done 2026-12-01.
   Camp arrows are gone. Tab (or the controller's Back button) toggles a see-through map over the play area, centered on the hero, showing every camp (size color, ashen with a tick when cleared, skull over Strongholds, red ring while alerted), unused shrines, the event, chests and other loot, the boss, and the hero's arrow; things off the edge show as pips. Menus close it. Test Lab only. Code: `scripts/run/minimap.gd`; checks in `tests/camp_test.gd`; screenshot page `map_overlay`.

### Item 3

*Why it is history:* Same: its "Test Lab only" scope and fog rules were decided before the merge.

3. **Follow-ups to the map** (decided 2026-12-01). Done 2026-12-01.
   Shrines, the event and chests keep their edge arrows. The map shows camps (and the event and boss) from the start, but shrines and loot only once you've been within 1,000 px of them; explored ground is drawn a shade lighter. The map stays Test Lab only for now.

### Item 23

*Why it is history:* Said the standard mode had no map and kept its shrine arrows; superseded when the standard mode got the map (item 29).

23. **Remove the shrines' edge arrows** (2026-12-01 05:13, `shots/2026-12-01_051325.png`). Done 2026-12-01.
   Gone in modes with the minimap (Test Lab): shrines are found on the corner minimap and the Tab map. The standard mode has no map yet, so its shrine arrows stay for now.

## Haven and the PC desktop

The old Haven town screen was retired in favour of the PC desktop apps (Royal Parlor, Parley, Collection, Equipment, Glossary, Quests). Nothing of Haven remains in the code; Parley chat ids were renamed from `haven_hall` to `mrl_fanclub` on 2026-12-03.

### Item 35

*Why it is history:* The audit and removal of Haven, with where each of its systems went.

35. **Retire the old Haven menu** (2026-12-01 09:23, `shots/2026-12-01_092340.png`) Done 2026-12-02.
   First audit the old Haven screens for systems the PC desktop doesn't have yet and list them for you; port what's needed, then delete the Haven code.
   Audit done 2026-12-01: Haven-only systems were the Barracks (hero roster / Choose hero, used by run setup's Change hero), the Armory weapons tab, the Workshop (hopper + tool crafting) and building upgrades.
   - Workshop tools: done 2026-12-01. No longer crafted: Reroll Token / Banish Seal / Echo Charm are sold one at a time for crystals in Royal Parlor > Shop > Consumables (placeholder prices 25 / 40 / 60, `GameData.CONSUMABLES` "price"). You own a stock (`Meta.stock`, up to 99) and each use spends one for good. Old saves' tool charges became that many in stock. Haven's Workshop panel keeps only the Hopper.
   - Hopper, Materials and building upgrades: dropped 2026-12-01. The Workshop building is gone from Haven (4 buildings now, all drawn at level 1, no Upgrades button); no Materials currency; no run-end Workshop line. Old saves get their hopper crystals back in the wallet; their building levels and Materials are dropped.
   - Barracks: the new hero picker on the MRL-Survivors run setup screen covers choosing a hero and the active hero's details and records. The four gaps found were fixed 2026-12-01: Start Run moved bottom right and the hero panel/roster tightened so the screen fits in both modes; Left/Right and A/D now step the hero even with Start Run focused (stage buttons keep Left/Right for navigation); gamepad D-pad and LB/RB step it too; the details popup browses every hero (locked ones too, opened by their token) with a Choose button. Checked by the smoke test's HERO PICKER INPUT line. Barracks deleted 2026-12-01: `barracks_screen.gd`, `main.show_barracks` and its Haven building are gone (Haven has the Armory, The Royal Parlor and the Watchtower).
   - Armory weapons tab: moved 2026-12-02 into the new PC **Glossary** app (`pc/glossary/glossary_window.gd`): weapon list on the left; per weapon the stats, your records, upgrade path, weapon traits and event traits. The Armory screen and its Haven building are deleted (Haven has the Royal Parlor and the Watchtower). Screenshot `pc glossary [<weapon id>] [scrolled]`; `loc_check` scans every weapon page.
   - Haven deleted 2026-12-02: the town screen, backdrop and building art (`town_screen.gd`, `town_backdrop.gd`, `town_building.gd`), `Main.show_town`, the desktop Haven icon (and its house glyph), `GameData.BASE_NAME` / `BASE_BUILDINGS` and their strings. Also removed because only Haven reached them: the old summon screen (`gacha_screen.gd`, `Main.show_gacha`; the PC Royal Parlor does summons) and the Armory's leftover `collection_base.gd`. The Watchtower (a "Coming soon" placeholder for stage intel, scouting and run modifiers) went with it: re-add it as a PC app if you still want it. Smoke test now summons through `Meta` directly and has a HAVEN removed line; loc_check, screenshot and tutorial tests no longer use Haven.

### Item 15

*Why it is history:* Said equipment summons were "Coming Soon" and mentioned Haven's summon screen; superseded by item 31 (they open after the equipment tutorial).

15. **Equipment Summons: no buying yet, "Coming Soon!" notice; fresh saves start with 0 crystals** (2026-12-01 04:08, `shots/2026-12-01_040805.png`). Done 2026-12-01.
   Equipment Banners stay listed but can't be summoned on: the buttons are disabled with a "Coming Soon!" notice (also on Haven's summon screen). One switch reopens them: `GameData.equipment_summons_open`. Daisy's messages and hints now say the banners are coming soon. The 900 crystals came from the PC-wide tutorials-off setting (item 25): a reset user now starts with tutorials on and 0 crystals.

## Code comments that named Haven

Removed 2026-12-03 (the Haven screen no longer exists):
- `equipment_window.gd`: "This replaced the Haven Armory's Equipment tab."
- `glossary_window.gd`: "Weapons (moved here from Haven's Armory: ...)" and "Weapon page (moved from the Haven Armory)".

## Tuning history

Values from before a rebalance, moved out of code comments on 2026-12-03 (current values are in `game_data.gd`).

| Constant | Was | Note |
|---|---|---|
| `VICTORY_BONUS` | 200 | now 75 crystals |
| `KILL_CRYSTALS` | 2-5 | now 1-2 |
| `ELITE_CHEST_CRYSTALS` | 20 | now 5 |
| `CHEST_FALLBACK_CRYSTALS` | 60 | now 20 |
| `CRYSTAL_CARD` | 15 | now 5 |
| `VICTORY_TOKEN_CHANCE` | certain | now 0.35 per gold currency |
| `CAMP_CACHE_CRYSTALS` | 6-10 | now 3-6; crystal economy |
| `SPAWN_GROWTH_TIME` | 16 | now 24; 16 felt far too dense by 6 minutes |
| `stun_pct` stat | named "Stun Duration" | now "Status Duration", covers every timed status |

## Items moved from the to-do list on 2026-12-07 (superseded by later items)

These were first passes or decisions that a later item replaced. Their numbers stay reserved.

55. **Pause menu: stats behind a button** (2026-12-03 04:36, `shots/2026-12-03_043602.png`). Built 2026-12-03; played: easy to find, hard to read (see 76).
   The pause menu is short again (Resume, Stats and traits, volume, Abandon Run). The stats grid, equipment line and weapon traits moved to a "Stats and traits" page (`hud.gd` `show_pause_stats`; Back or Esc returns).
56. **Banish shouldn't repopulate the slot** (2026-12-03 04:42, `shots/2026-12-03_044259.png`). Built 2026-12-03; superseded by 70 (played: works).
   A banished card just disappears (`world.gd` `banish_card`). The last card can be banished too: the menu then says "Every card was banished." with a Continue button (`world.skip_empty_offer`) that spends the pick and takes nothing (level-up or weapon reward). `lab_test` and `smoke_test` updated.
59. **Marker on camp enemies** (2026-12-03 05:08, `shots/2026-12-03_050855.png`). Built 2026-12-03; played: the pennant doesn't read (see 78).
   Camp guards draw a small red pennant beside their feet (`enemy.gd` `_draw`, when `camp != null`).
61. **Elites as the source of weapon levels** (2026-12-03 07:16, `shots/2026-12-03_071612.png`). Decided 2026-12-04 (see 75). Original note:
   Event chests shouldn't carry both weapon traits and weapon levels; elites that spawn through the run should be where weapon levels come from, instead of dropping a free level-up. Overlaps 58a / 58h (regular elites keep today's chest; the Vault Elite gives the weapon level).
74. **Vault Elite: marker, message, trigger** (2026-12-04 04:05, `shots/2026-12-04_040540.png`). All three built 2026-12-04; played: the trigger changes again (see 83). Confirmed by you: 3 at most with today's camp sizes.
   Built: no edge arrow any more (`offscreen_indicators.gd`); a spawn popup replaces the plain banner: a gold framed card, "VAULT ELITE" with a line saying the gold chest on the map marks it (`hud.gd` `show_vault_alert`, 5 s). The minimap chest stays. (c) No timer any more: clearing half (rounded down) of a size's camps earns one Vault Elite, once per size (`camp_director.gd` `on_camp_cleared`, `world.gd` `earn_vault_elite` / `vault_pending`); one alive at a time, an earned one waits its turn. `GameData.VAULT_FIRST`, `VAULT_INTERVAL` and `VAULT_LAST_CALL` are gone. `camp_test` `_vault` rewritten and passes.
   Reads differently and is tough enough. Changes: (a) minimap marker only, no edge arrow; (b) a special message popup when one spawns; (c) no spawn timer. A Vault Elite spawns after the player clears half (rounded down) of the camps of a size: one when half the small camps (Outposts) are cleared, one for half the medium (Camps), one for half the large (Strongholds). I read this as one Vault Elite per size, 3 in a run at most (about 1 Stronghold of 2, 1 Camp of 3, 2-4 Outposts); say if you meant one for each camp cleared past half. `GameData.VAULT_*` timers go away.
