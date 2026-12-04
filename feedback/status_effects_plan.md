# Status effects: plan (feedback items 39 and 46)

Built (item 54; see `design_history.md`). Kept as the reasoning behind the system. Originally planning only; written 2026-12-03 after reading `enemy.gd`, `game_data.gd` and
the weapon trait lists. Goal (your note, item 39): design the status effects before any major change
to weapon traits. Item 46's ideas (armor scaling, projectile speed scaling, on-crit triggers) are
folded in as the "trigger" part below.

Decisions I need from you are in **section 6**. Everything else is my proposal.

---

## 1. What exists today

Ten effects, all in `enemy.gd` (apply_* functions) with numbers in `GameData` (constants at lines
164-194). Both game modes use the "v2" rules.

| Effect | Kind | How it works now |
|---|---|---|
| **Burn** | Damage over time | Separate slot. Ticks every 0.5 s. Dying while burning can spread it. Ember Brazier lets a tick leap to a neighbour. |
| **Poison** | Damage over time | Separate slot. 1% of max HP per second plus the trait's flat damage, capped at 8 base hits a tick. Bosses take a quarter of the % share. Plague Censer releases a cloud under 20% HP. |
| **Bleed** | Damage over time | Separate slot. Every direct hit cashes in 1 s of the bleed (at most every 0.2 s). Crimson Chalice: a bleeding enemy's death is a blast. |
| **Chill / Frozen** | Meter, then control | Meter slows by its own value (max 50%), drains 20 a second. Full meter (100, +50% per recent freeze up to 250; x2 elite, x3 boss) freezes for 1.5 s (elite half, boss quarter). Frozen can't move, attack or touch you. |
| **Slow** | Timed control | Older and separate: 12 traits slow by 25-60% for 1.5-2.5 s. Bosses take half. Chill's own slow takes the larger of the two. |
| **Stun** | Timed control | Can't move or touch you. Each stun inside a 5 s window lasts half as long as the last; under 0.2 s is ignored. Elites take half, bosses a quarter. Helmet stat Stun Duration scales it. |
| **Shocked** | Timed debuff | 3 s. Hits on it arc to 1 (Live Wire: 2) neighbours within 120 px for 30% damage, at most every 0.25 s. Bosses halve the time. |
| **Vulnerable** (also "marked", "takes more damage") | Timed debuff | Takes (1 + amount) x damage. Disruptor, Tracer Rounds, Hunter's Mark, War Cry, Rock Salt and others each apply it their own way. |
| **Weakened** | Timed debuff | Deals less damage (capped at 80% less). Bosses take half. |
| **Marked / conditional bonuses** | Rules, not a state | Conduct ("Shocked take 20% more"), Concussion ("stunned take 25% more"), Cryo Charge ("chilled take 20% more"), Expose Weakness ("weakened take 40% more"), Stun Lock, Glacial Edge shatter. |

Who applies what (from the trait lists): Pistol burn; Shotgun burn, stun, slow, weaken, shock, chill;
SMG chill, shock, slow, mark; Rifle shock, burn, slow, poison; Launcher burn, stun, slow, shock, chill;
Grenade stun, weaken, vulnerable, poison, shock, chill; Riot Shield stun, slow, weaken, shock, chill;
Greataxe bleed, slow, stun; Rapier bleed, slow.

## 2. Problems I found

1. **Two slow systems.** Chill slows, and 12 "slows by X%" traits slow separately. Chill is meant to be
   the cold effect, but half the arsenal slows without any cold. That makes Chill redundant as a slow
   and blurs what "cold" means.
2. **"Takes more damage" has no shared rule.** Vulnerable is one effect, but at least six traits
   hand-roll their own conditional bonus ("while Shocked", "while stunned", "while chilled"). Nothing
   says whether they add or multiply, so stacking three of them is unpredictable and can get silly.
3. **Resistances are scattered.** Elite and boss reductions are written separately inside each
   `apply_*` (slow x0.5, stun x0.25, shock x0.5, freeze x0.25, weaken x0.5). Adding an effect means
   remembering to add its boss rule.
4. **The old "classic" status code is still in `enemy.gd`.** It only exists so a test mode can run
   (`tests/status_test.gd`). Every new rule has to be written for two paths, or silently skipped in one.
5. **Cross-effect rules live in individual traits.** Frozen + shatter (two weapons), Chill + grenade
   damage and Contagion (weakened only) are all trait text. Decision (2026-12-03): that stays the
   rule. Statuses never interact on their own; only a trait may say "while X, do Y".
6. **Triggers are hard-coded per weapon.** "Every 4th shot", "every 5th hit", "first enemy each
   burst hits" are all written inside each weapon script. On-crit exists only as one ring unique
   (`on_crit`), which is why "on crit triggers" (item 46) is not buildable yet.
7. **Players can't look the rules up.** The Glossary has weapons but no status page, and the HUD icons
   don't say what each effect does.

## 3. Proposed design

### 3.1 One catalogue, one rule per effect
A single table in `GameData` (`STATUSES`) holds, for each effect: name, colour, kind, the base
duration or meter size, and a **resistance row** for normal / elite / boss enemies. `enemy.gd` reads
that row instead of hard-coding multipliers, so a boss rule can't be forgotten. The table also feeds
a new Glossary page ("Status effects") and the HUD tooltips, so the rules are written once.

### 3.2 Keep three families, give each a job
- **Damage over time: Burn, Poison, Bleed.** Already well separated. Keep their identities: Burn
  spreads, Poison scales with max HP (the anti-elite DoT), Bleed rewards fast hitting. No changes
  beyond moving numbers into the catalogue.
- **Control: Chill/Frozen, Stun, Slow.** Chill is the only meter; Stun is the hard stop with
  diminishing returns; Slow stays as a light, short effect that does not build to anything. Rule:
  **cold effects add Chill, everything else that slows uses Slow.** Today's trait names would be
  sorted into one or the other (see 6a).
- **Debuffs: Shocked, Vulnerable, Weakened.** Shocked = chain damage, Vulnerable = takes more damage,
  Weakened = deals less. Each says what it does and nothing else.

### 3.3 One damage-taken pool (cap decided: +100%)
All "takes X% more damage" effects, including the conditional ones (Conduct, Concussion, Cryo Charge,
Expose Weakness, Stun Lock), feed **one additive bonus per enemy**, capped at +100% (decided), applied
as a single multiplier. A condition stays a condition ("while Shocked"), but it adds into the pool
instead of multiplying separately. This makes stacking predictable and gives balance one number to
tune. Player damage stats stay separate and multiply as they do today.

### 3.4 No built-in interactions (decided)
Statuses do not react with each other by themselves: no thawing, no automatic shatter, no
Shocked + Frozen bonus. A combo exists only when a trait spells it out ("while Frozen..."), and its
bonus feeds the damage-taken pool in 3.3. This keeps every effect readable on its own and keeps all
combos in the weapon traits you design.

### 3.5 Triggers (item 46)
Give traits a shared vocabulary instead of per-weapon counters: **on hit, on crit, on kill, on status
applied, on status expired, on freeze, on shatter, every Nth hit, every N seconds**. A trait then
reads "on crit: ..." and the weapon only reports events. This is what makes "on crit triggers"
trivial to add. The two scaling ideas fit as stat hooks:
- **Damage scaling from armor** (e.g. a trait adding damage per point of armor): an input to the trait,
  needs the stat read at hit time. Cheap.
- **Damage scaling from projectile speed**: same, reads the Projectile Speed stat. Cheap, but Projectile
  Speed only applies to projectile weapons (melee has none), so these two are for guns only.

### 3.6 Player-facing stats (Status Duration decided, see 6e)
Existing per-kind chance/damage stats for burn, poison and bleed stay. Proposed additions only if the
design needs them: **Status Duration** (all timed effects) and **Chill Power**. Not adding these
until traits ask for them.

## 4. Weapon identity (input for the trait redesign)
Today almost every weapon can do almost every effect. Proposal: each weapon *leads* with 1-2 effects
and the rest are reachable only through rewards. A starting split to argue with:

| Weapon | Leads with |
|---|---|
| Foxfire Pistol | Burn, on-crit |
| Shotgun | Stun, Burn |
| SMG | Chill, Slow |
| Rifle | Shocked, Vulnerable (marks) |
| Launcher | Burn, Stun |
| Grenade | Poison, Weakened, Vulnerable |
| Riot Shield | Stun, Weakened |
| Greataxe | Bleed, Stun |
| Duelist's Rapier | Bleed, Slow |

This is a sort of the current traits, not a rewrite: it just shows where a weapon already does
something "off-theme" (e.g. shotgun and shield having Chill/Shock traits).

## 5. Build order (nothing starts until section 6 is answered)
1. **Delete the classic status path** and move `status_test.gd` to the v2 rules. Removes the two-path
   problem first.
2. **Status catalogue** (`GameData.STATUSES`, resistance rows) and a Glossary "Status effects" page.
   No gameplay change; numbers move, behaviour must stay identical (tests compare).
3. **Damage-taken pool** with a cap, converting the conditional-bonus traits. First real balance change.
4. **Trigger vocabulary** and the armor / projectile-speed hooks.
5. **Trait rewrite per weapon** using 4, one weapon at a time, each with tests and a Chinese
   pass. This is the "major change to weapon traits" your note says to hold until now.
Balance sims only when you ask (saved preference).

## 6. Questions for you
a. **Slow vs Chill:** DECIDED 2026-12-03: keep both. Cold effects add Chill; everything else that
   slows uses Slow (no meter).
b. **Damage-taken cap:** DECIDED 2026-12-03: +100%.
c. **Interactions:** DECIDED 2026-12-03: none built in; combos only inside trait text.
e. **Duration stat:** DECIDED 2026-12-03: widen Stun Duration into one **Status Duration**. It scales
   the length of every timed status you cause: Stun, Slow, Shocked, Vulnerable, Weakened, the time
   Frozen lasts, and the DoTs (Burn, Poison, Bleed). The helmet affix "Stun Duration" (`stun_pct`)
   becomes Status Duration. Existing Burn/Bleed Duration (ring, projectile weapons) stays for now and
   stacks with it. Bosses and elites keep their own reductions from the status catalogue, applied after.
   Chill (a meter, not a timer) is not affected. Built as part of step 2 of section 5.
d. **Weapon identity (section 4):** DECIDED 2026-12-03: tidy toward the table. Off-theme effect traits
   (e.g. Chill and Shock on the shotgun and the shield) are moved to the weapon that leads with that
   effect, or reworked into the weapon's own effects, during the trait rewrite (step 5).

**All six questions are answered; the plan is final.** The build is tracked as feedback item 54.
