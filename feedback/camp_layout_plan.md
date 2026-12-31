# Camp shapes and gated sections (TODO 141, 142)

Plan only: nothing is built. Test Lab only when it is.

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

## Choices

1. Right-angle shapes first (suggested), or slanted walls from the start?
2. Which camps get sections: Garrison 2 and Stronghold 3 (suggested), or Strongholds only?
3. Trigger: kill the section's guards (suggested), kill a key-holder, or hold / break something?
