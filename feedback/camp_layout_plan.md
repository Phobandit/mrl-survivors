# Camp shapes and gated sections (TODO 141, 142)

Built 2026-12-31 in Test Lab (GAME_MODES `camp_sections`, `scripts/run/camps/camp_shapes.gd`), not played.

## 141: camps that aren't rectangles

- **Step 1, right-angle shapes:** L, T, notched corners and stepped fronts, several templates per
  size. Today's collision and chasing already handle flat and upright walls, so this is mostly new
  templates plus gates in more places.
- **Step 2, slanted walls:** cut corners and diagonals, for a less blocky look. Needs new collision
  and new chasing logic. Art's fence pieces draw any angle; runs steeper than about 68 degrees show
  edge-on, so gates stay on flatter runs.

## 142: larger camps in sections

| Camp | Sections | Deepest section holds |
|---|---|---|
| Outpost | 1 (as now) | Supply Cache |
| Garrison | 2: yard, then keep | Captain, Supply Cache, chest |
| Stronghold | 3: yard, barracks, court | Warchief, his chest, Supply Cache |

- Kill a section's guards and the gate to the next one opens.
- Guards belong to a section; deeper ones don't wake until their gate opens.
- The same total guard count as now, split between the sections.
- A closed gate stops walking and shots. Gates behind you never close.
- Chasers follow the chain of gates to reach you.
- Rewards stay at the end.

## Decided

Right-angle shapes first; Garrisons in 2 sections and Strongholds in 3; a gate opens when its
section's guards are dead.

## To check while playing

- Whether a section's fight is big enough (guards are shared out by floor space).
- Whether the Garrison keep, with the Captain and a few guards, feels worth the gate.
- Whether enemies still snag anywhere inside a camp.

## Later

Slanted walls (new collision and chasing).
