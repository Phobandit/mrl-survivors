# Weapon traits plan

The per-weapon pass, started 2026-12-31. All nine weapons are built in **Test Lab only** (mode flag `weapon_paths`) to be played and changed; numbers are first guesses (no balance sims). MRL-Survivors keeps the old traits. Trait text and values: `scripts/run/weapons/path_traits.gd`.
Terms: **weapon traits** are the 5 tiers of 3 (taken in tier order).

## Structure (agreed)
- Each weapon has one fantasy and **three paths**. Each tier offers one trait per path, so every pick is a direction. Mixing is allowed; tier 5 is each path's payoff.
- Per-weapon **event traits are to be replaced by relics** (2026-12-31): big effects that reach several weapons, or change how elements and statuses work. Designed later. The current event traits are raw material. Name clash: the code already calls toys "relics".

## Rules every trait is judged by (agreed)
1. No two traits on a weapon do the same job (hero traits count too).
2. A conditional bonus needs a condition that can actually fail.
3. The three choices in a tier change how you play, not only the numbers.
4. A status appears only where the weapon's theme calls for it.

## Layout (agreed)
| Weapon | Path 1 | Path 2 | Path 3 |
|---|---|---|---|
| Foxfire Pistol | Foxfire (Fire) | Gunslinger crits | Bullet storm |
| Shotgun | Point-blank bruiser | Shred (Bleed) | Stagger (Stun) |
| Viper SMG | Venom (Poison) | Bullet hose | Shock turrets (Electric) |
| Rifle | Arc (Electric) | Frost rounds (Cold) | Sniper (Vulnerable) |
| Launcher | Burning ground (Fire) | Concussion (Stun) | Cluster shells |
| Grenades | Frost (Cold) | Toxic (Poison) | Saboteur (Weaken, Vulnerable) |
| Riot Shield | Block wall | Bash (Stun, Weaken) | Frost guard (Cold) |
| Great-Axe | Rend (Bleed) | Burning edge (Fire) | Executioner |
| Rapier | Storm (Electric) | Envenomed (Poison) | Duelist |

## Coverage
"Electric" replaces the name "Shock". No two melee weapons share an element.

| Element | Ranged | Melee |
|---|---|---|
| Fire | Pistol, Launcher | Great-Axe |
| Cold | Rifle, Grenades | Riot Shield |
| Electric | Rifle, SMG | Rapier |
| Poison | SMG, Grenades | Rapier |

Bleed: Shotgun, Great-Axe. Stun: Shotgun, Launcher, Riot Shield. Weaken: Grenades, Riot Shield. Vulnerable: Rifle, Grenades. Slow comes along with Cold and the grenades' basic blast.
The shotgun loses Dragon's Breath (it would be a fourth Fire weapon).

## Cold from slow, heavy hits (built in Test Lab)
Today a hit adds its trait's flat Chill, times up to 3 for a big hit, and the meter drains 20 of 100 a second, so slow weapons lose about half between hits.
Now with weapon paths: Chill from the path traits comes mainly from the share of the enemy's HP the hit removes; the drain waits about 2 s after the last Cold hit; each weapon has its own Cold strength.

## Weapon by weapon (as built)
Block Chance trait ideas for the Riot Shield are in `TODO.md` item 69; none are built.

### Foxfire Pistol
| Tier | Foxfire | Gunslinger | Bullet storm |
|---|---|---|---|
| 1 | Hot Rounds | Deadeye | Triple Tap |
| 2 | Stoke | Magnum Rounds | Ricochet |
| 3 | Flare-Up | Quickdraw | Akimbo |
| 4 | Flashpoint | Bounty Hunter | Adrenaline |
| 5 | Foxfire Spirit | High Noon | Fan the Hammer |

### Breacher Shotgun
| Tier | Point-blank | Shred | Stagger |
|---|---|---|---|
| 1 | Sawed-Off | Flechettes | Stagger |
| 2 | Close Quarters | Wide Choke | Punisher |
| 3 | Double Barrel | Deep Cuts | Concussive Shells |
| 4 | Big Game Shells | Ricochet | Frag Shells |
| 5 | Breaching Charge | Razor Storm | Dead Stop |

### Viper SMG
| Tier | Venom | Bullet hose | Shock turrets |
|---|---|---|---|
| 1 | Venom Rounds | Extended Mag | Arc Turret |
| 2 | Toxin Buildup | Light Rounds | Tracer Rounds |
| 3 | Outbreak | Hot Barrel | Twin Turrets |
| 4 | Necrosis | Bullet Hose | Overload |
| 5 | Viper's Kiss | Lead Storm | Tesla Turret |

### Vanguard Rifle
| Tier | Arc | Frost rounds | Sniper |
|---|---|---|---|
| 1 | Arc Rounds | Cryo Rounds | Headhunter |
| 2 | Conductor | Brittle Shot | Marksman |
| 3 | Chain Lightning | Shatter Shards | Marking Rounds |
| 4 | Live Wire | Frost Grenade | Armor Piercing |
| 5 | Storm Front | Blizzard | Overwatch |

### 40mm Launcher
| Tier | Burning ground | Concussion | Cluster |
|---|---|---|---|
| 1 | Incendiary Shells | Concussion Shells | Cluster Shells |
| 2 | Napalm | Gravity Shells | Skip Shells |
| 3 | Burning Gas | Rattled | Shrapnel Shells |
| 4 | Thermobaric Shells | Aftershock | Autoloader |
| 5 | Firebomb | Orbital Strike | Barrage |

### Tactical Grenades
| Tier | Frost | Toxic | Saboteur |
|---|---|---|---|
| 1 | Frost Grenades | Rot Grenades | Disruptor |
| 2 | Permafrost | Corrosive Charge | Smoke Screen |
| 3 | Icebreaker | Toxic Cloud | Proximity Mines |
| 4 | Flash Freeze | Nerve Gas | Sticky Bombs |
| 5 | Absolute Zero | Pandemic | Carpet Bomb |

### Riot Shield
| Tier | Block wall | Bash | Frost guard |
|---|---|---|---|
| 1 | Tower Shield | Shield Charge | Cold Iron |
| 2 | Reinforced | Dead Weight | Rime Aura |
| 3 | Deflector | Shockwave | Hard Frost |
| 4 | Riot Wall | Stun Pulse | Frost Block |
| 5 | Aegis | Earthshaker | Glacier |

### Great-Axe
| Tier | Rend | Burning edge | Executioner |
|---|---|---|---|
| 1 | Rending Edge | Ember Edge | Headsman |
| 2 | Open Wounds | Wildfire | Heavy Head |
| 3 | Bloodthirst | Flame Wave | Overhead Chop |
| 4 | Deep Wounds | Fuel the Fire | Blood Frenzy |
| 5 | Reaper's Harvest | Eruption | Guillotine |

### Duelist's Rapier
| Tier | Storm | Envenomed | Duelist |
|---|---|---|---|
| 1 | Spark Tip | Venom Tip | First Blood |
| 2 | Amperage | Envenom | Weak Point |
| 3 | Lightning Gale | Flurry | Riposte |
| 4 | Arc Jump | Blight | Pinning Thrust |
| 5 | Thunder Dance | Neurotoxin | Vital Strike |

## To check while playing
- Do the three paths feel different, and is any tier an automatic pick?
- Foxfire Spirit is close to Vixen's Nine Tails.
- Cold from slow hits: grenades, riot shield and rifle. (The Great-Axe went to Fire, so no melee-swing Cold besides the shield.)
- Event traits still drop as before (Close Quarters and Aftershock are now weapon traits, so their event versions are held back). Relics replace them later.
- No Chinese text for the new traits yet.
