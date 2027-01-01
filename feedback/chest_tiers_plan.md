# Tiered chests (TODO 99a, drops redesign)

Agreed in chat 2026-12-31. A first version is built in Test Lab (GAME_MODES `tier_chests`,
`scripts/run/chests.gd`). Every number is a placeholder to tune after playing.

## The idea

Every chest offers a choice between categories of upgrade. You take one card.
Each card is marked **Choose** (you pick inside the category) or **Random** (paid at once, and
always visibly bigger). Weapon traits are always Choose.

A category with nothing to give (weapons maxed, slots full, paths finished) never gets a card.

## Categories

| Category | Choose | Random |
|---|---|---|
| Weapon trait | One tier, from the three paths | (never random) |
| Weapon level | One level for the weapon you pick | Two levels for a random weapon |
| Weapon (a new one) | Pick from 2; a third card 35% (Greater) or 70% (Grand) of the time; rerollable | (never random) |
| Relic | One of up to three | One random relic plus crystals |
| Training (hero upgrades) | Free picks, Rare or better | More upgrades at once, or better rarity |
| Currency | Crystals or a Silver Sigil / Key / Ingot | A random currency, a larger amount |

- Training upgrades don't raise the hero's level.
- There are no relics yet: the event traits stand in for them.

## Chest tiers and sources

| Source | Tier | Cards | Weapon trait card | Relic card |
|---|---|---|---|---|
| Elites | Lesser | 2 | 15% | 3% |
| Outposts | Lesser | 2 | 15% | 3% |
| Events | Greater | 3 | 35% | 20% |
| Garrisons | Greater | 3 | 90% | 20% |
| Strongholds | Grand | 3 | 50% | 75% |
| Vault Guardians | Grand | 3 | 50% | 75% |

**Pity:** if a Garrison chest has no weapon trait card, the next Garrison chest is sure to.

## Strength by tier

| | Lesser | Greater | Grand |
|---|---|---|---|
| Training, chosen | 1 pick, Rare+ | 2 picks, Rare+ | 2 picks, Epic+ |
| Training, random | 2 upgrades, Rare+ | 3 Rare+ or 2 Epic+ | 3 Epic+ |
| Currency, chosen | 12 crystals or 1 Silver | 20 or 1 | 40 or 2 |
| Currency, random | 30 crystals or 2 Silver | 50 or 2 | 100 or 3 |
| Crystals beside a random relic | 10 | 20 | 40 |

A card is Random half the time.

## Choices made while building (not yet ruled on)

- Outposts still offer a new weapon at their old chance (85% with two empty slots, 50% with one),
  as one of the two cards. Elsewhere a new weapon is an ordinary card.
- An elite chest still pays its 5 crystals and its chance of a Silver token on top.
- Supply Caches still give their crystals, XP and heal; an Outpost's chest comes with them.
- Rizzi's payday reward is unchanged.

## To check while playing

- How many weapon trait tiers a run actually gives you (the aim discussed: about one path finished
  and a second halfway; not confirmed).
- Whether currency is ever worth taking over power.
- Whether weapons level too slowly now that elites no longer guarantee a level.
- Whether two-card chests feel like a choice.

## Later

- Real relics (big effects across weapons, or changing how elements and statuses work).
- Pity for relics, if they turn out too rare.
- Chinese text for the chest window.
