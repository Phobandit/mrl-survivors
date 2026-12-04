# Hero traits: mock-up plan (Vixen Voss first)

Planning only; nothing here is built. Written 2026-12-03, revised the same day after your answers
(always active, 4 traits per hero, slots = *effect triggers*, challenges are separate). Based on
`GameData.HEROES`, `player.gd`, `weapon.gd`, the weapon trigger system (`GameData.TRIGGERS`),
`world.on_enemy_killed`, `Meta.hero_stats` and the Quests window (a placeholder). Only Vixen is real,
so this builds the system and fills in Vixen alone.

## 1. The idea

Every hero has **4 hero traits**, all always active once unlocked. The *slot* says what the effect
**does or triggers on**, not how it is unlocked:

| Slot | The effect... | Unlocked |
|---|---|---|
| **Weapon** | changes how their starter weapon fires (a passive twist) | From the start |
| **Dodge** | triggers when they dodge | Challenge |
| **Trigger** | fires on a trigger that suits the hero: a kill, killing a *burning* enemy, setting an enemy ablaze, a crit, a freeze, a shatter... chosen per hero | Challenge |
| **Capstone** | free-form: a bigger signature effect, any shape | Challenge (the hardest) |

The challenge that unlocks a trait is **unrelated to its slot**: "dodge 300 times" can unlock a kill trait
and "win a run" can unlock the dodge trait. That's a data decision per trait (section 3).
Two heroes with the same gun get different traits, so the pistol is never strong in everyone's hands.

## 2. Vixen Voss: the mock-up (numbers are guesses)

Her theme: foxfire, burning, speed, a pistol with high attack speed.

| Slot | Trait | Effect | Challenge (placeholder) |
|---|---|---|---|
| Weapon | **Vixen's Gambit** | 15% of shots are *fox shots*: pierce everything, 3x damage, and the next shot fires with no wait. | none (starts unlocked) |
| Dodge | **Foxfire Dash** | Dodging leaves a foxfire trail that burns enemies for 3s; her next 6 shots after a dodge hit +80% harder. | e.g. burn 500 enemies |
| Trigger | **Kindling** | When an enemy dies while burning, a foxfire spirit leaps from it to the nearest other enemy and sets it ablaze. | e.g. 25 camp guards killed |
| Capstone | **Nine Tails** | Every 9th shot releases 3 homing foxfire spirits that burn enemies. | e.g. win a run with Vixen |

Kindling uses the trigger the weapons already have ("kill" while the enemy has a burn slot).
Ideas kept for other slots or later heroes: Tail Chaser (stacking attack speed per kill), Fleet Fox,
Fox Step, Cunning Fox, Bounty Hunter, Slipstream, Spirit Familiar, and for the trigger slot a crit one
(on crit, a spirit seeks the target) or a freeze/shatter one for a cold hero.

## 3. Data (GameData)

A new table next to `HEROES`, one list per hero, plus a challenge table. The trait lists *which*
challenge unlocks it, so the slot and the goal are independent:

```gdscript
var HERO_TRAITS := {
	"vixen": [
		{"id": "vx_gambit", "slot": "weapon",   "name": "Vixen's Gambit", "desc": "...", "challenge": ""},
		{"id": "vx_dash",   "slot": "dodge",    "name": "Foxfire Dash",   "desc": "...", "challenge": "vx_burn_500"},
		{"id": "vx_kindle", "slot": "trigger",  "name": "Kindling",       "desc": "...", "challenge": "vx_guards_25"},
		{"id": "vx_tails",  "slot": "capstone", "name": "Nine Tails",     "desc": "...", "challenge": "vx_win"},
	],
}
# A challenge = a lifetime counter on a hero and a target (shown on the Quests app's Challenges tab).
var HERO_CHALLENGES := {
	"vx_burn_500":  {"hero": "vixen", "stat": "burned",       "need": 500, "title": "Burn 500 enemies with Vixen"},
	"vx_guards_25": {"hero": "vixen", "stat": "guards_killed","need": 25,  "title": "Defeat 25 camp guards with Vixen"},
	"vx_win":       {"hero": "vixen", "stat": "wins",         "need": 1,   "title": "Win a run with Vixen"},
}
```

Counters already tracked in `Meta.hero_stats`: `kills`, `wins`, `runs`, `elite_kills`, `boss_kills`,
`best_level`, `best_time`. New counters get added to `Meta.HERO_RECORD_KEYS` and bumped by the run (a
per-run dictionary handed to `record_run`, which already carries kills and tokens). Any quest can
count anything the run can report.

## 4. Save and unlock flow (Meta)

- `hero_stats` already stores lifetime counters per hero and is saved per user.
- New save key `hero_traits`: hero id -> list of unlocked trait ids (the weapon trait is implied).
- `Meta.record_run` bumps the counters, checks each locked trait's challenge against them, unlocks
  what's met, and returns the new unlocks for the end screen and a desktop toast.
- Old saves load with the key missing = nothing unlocked, same pattern as `hero_stats`.

## 5. Quests app tie-in

The Challenges tab (a "Coming Soon" placeholder today) gets one row per locked hero trait, with a
progress bar from the counter. Daily and Weekly stay as they are. Whether a challenge also pays
crystals is a decision (section 10).

## 6. In a run

- New script `scripts/run/hero_traits.gd`: one node added to the player after the starter weapon in
  `Player.setup`. It holds the hero's unlocked traits and exposes `has("vx_gambit")`. All unlocked traits are on.
- **Weapon trait**: a branch in the weapon's own script (`pistol.gd` for Gambit), gated on the hero's
  trait list, so it never touches another hero's pistol.
- **Dodge trait**: hooked where `Player` already calls `weapon.on_dodge`; add `hero_traits.on_dodge(dir)`.
- **Trigger traits** reuse the weapon trigger system (`GameData.TRIGGERS`: hit, crit, kill, applied,
  expired, freeze, shatter). Weapon events already flow through `Enemy._emit(...)`; hero traits get
  the same events (`hero_traits.on_trigger(event, src, arg)`), so *killing a burning enemy* is "kill"
  plus a check of the dead enemy's burn slot, and *causing a burn* is "applied" with the status id.
  No new event plumbing for most triggers.
- **Capstone**: free-form; its hooks are whatever it needs (a shot counter, a timer).
- Timers, stacks and buffs live in `hero_traits.gd`; weapons read multipliers through `player.stats`
  style getters, so a weapon never needs to know how a stack was made.

## 7. UI mock-up

Hero page in the Collection app, under the perk line:

```
 Vixen Voss  -  Foxfire Gunslinger
 Perk: +15% speed, +14% attack speed

 HERO TRAITS
 [weapon  ] Vixen's Gambit  15% of shots are fox shots...            UNLOCKED
 [dodge   ] Foxfire Dash    Dodging leaves a burning trail...        [=====-----] 250 / 500 burned
 [trigger ] Kindling        A burning enemy's death spreads fire...  [==--------]  5 / 25 guards
 [capstone] Nine Tails      Every 9th shot releases spirits...       LOCKED  (win a run)
```

Also the Challenges tab rows, a toast and end-screen line for a new unlock, and the pause screen listing active hero traits.

## 8. Files touched

| File | Change |
|---|---|
| `scripts/autoload/game_data.gd` | `HERO_TRAITS`, `HERO_CHALLENGES`, record keys |
| `scripts/autoload/meta.gd` | `hero_traits` save key, counters, unlock check in `record_run` |
| `scripts/run/hero_traits.gd` (new) | the in-run node and Vixen's four traits |
| `scripts/run/player.gd` | create the node in `setup`, call `on_dodge` |
| `scripts/run/enemy.gd` | forward trigger events to the hero node |
| `scripts/run/world.gd` | report run counters (burned, guards killed) |
| `scripts/run/weapons/pistol.gd` | Vixen's Gambit branch |
| `scripts/ui/pc/quests/quests_window.gd` | Challenges rows |
| `scripts/ui/pc/collection/*` | the hero trait list |
| `locale/strings.csv` + translation | names, descriptions, challenge titles (`tests/loc_check.gd` flags misses) |
| `tests/smoke_test.gd` | hero-trait checks (below) |

## 9. Tests

- Gambit: over many shots about 15% are fox shots, and one follows with no wait.
- Dodge hook fires; Kindling fires only when an enemy dies *while burning*; nothing leaks to other heroes' pistols.
- `record_run` unlocks a trait exactly once when its challenge is met; old saves load; counters never lose or double count.
- Localization check passes.

## 10. Build order

1. Vixen's Gambit alone, always on (fastest way to feel it).
2. `HERO_TRAITS` table and `hero_traits.gd`, with Gambit moved onto them.
3. The dodge hook and trigger forwarding, with Foxfire Dash and Kindling.
4. Counters, challenges and unlock tracking, then the Challenges tab.
5. Hero page UI and toasts.
6. The capstone.

## 11. Decided

- All unlocked traits always active.
- 4 traits per hero.
- Slots describe the trigger or effect shape; challenges are independent of the slot.
- Vixen's four: Vixen's Gambit (weapon), Foxfire Dash (dodge), Kindling (trigger), Nine Tails (capstone), as in section 2.

## 12. Still open

1. The challenge goals (placeholders above) and the effect numbers.
2. (Vixen's four traits are decided: see section 11.)
3. Do challenges also pay crystals?
4. Do hero traits stack with the player's own weapon traits (Hair Trigger and friends)? Assumed yes.
5. Counters count lifetime on that hero, or per run? Assumed lifetime.

## 13. Built so far (3 Dec 2026)

- Steps 1-3 of the build order: Vixen's Gambit, Foxfire Dash and Kindling are in and always on. All hero traits load unlocked while `GameData.HERO_TRAITS_UNLOCK_ALL` is true; turn it off when the challenge system lands.
- **Deviation from section 6:** there is no `hero_traits.gd` node yet. The traits live in `pistol.gd` and are gated by `Weapon.has()`, which only answers for the hero's own starter weapon. The weapon already receives the dodge call (`on_dodge`) and the kill trigger (`_on_kill`), so no extra plumbing was needed. A node becomes worthwhile when a trait has to work without its weapon or a second hero needs the same machinery.
- Numbers are constants in `game_data.gd` (`FOX_SHOT_*`, `DASH_*`, `KINDLE_*`).
- Nine Tails (capstone) is built too: every 9th shot releases 3 homing foxfire spirits that burn (`TAILS_*` constants).
- Unlock system built (steps 4-5, minus the hero page list): `GameData.HERO_CHALLENGES`, new counters `burned` and `guards_killed` in `Meta.HERO_RECORD_KEYS`, save key `hero_traits_unlocked`, check at run end in `Meta.record_run`, an end-screen line, Challenges tab rows in the Quests app, and a debug button "Unlock all hero traits". `HERO_TRAITS_UNLOCK_ALL` is gone: only traits whose challenge is done (or with none) load into a run. Chinese translations added to `locale/strings.csv`.
- Not built: the hero page trait list in the Collection app, a desktop toast, per-run (not lifetime) counters.
