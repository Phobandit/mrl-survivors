# Art guide (draft, 2026-12-30, for the user to approve)

One look for heroes, monsters, park, weapons and pickups: **anime pixel art, moonlit modern city, 3/4 view.**
The terminal UI stays deliberately different (decided earlier: the UI contrasts with the world).

## Seven rules
1. **One pixel size.** Draw each asset at the size it appears (1 art px = 1 game px), no smoothing, no in-engine shrinking. Effects too.
2. **One camera.** 3/4 view: the ground is a flat grid; objects show a full front and a squashed top (about a third). No side-on or straight-down props.
3. **One scale.** About 50 px = 1 m. Hero ~90 px, bench ~100 px long, lamp 180-200 px, loop path 150 px, spur 90 px. (My estimate from Vixen's height.)
4. **One light.** Moonlight from the upper left: cool blue-violet shadows; warm light only from lamps and windows. Soft contact shadow under everything, drawn by the game, never baked in.
5. **Value bands** (0 black to 100 white): ground 12-30, props 25-50, monsters 35-75 with bright rim or eyes, hero and pickups 50-90. Test screenshots in greyscale.
6. **Outline.** 1 px dark outline on anything that moves or can be hit; none on ground; softer on scenery.
7. **Colour roles.** Magenta/cyan = the player and UI only. Red-orange = danger. Cyan gems and gold = rewards. Scenery stays muted and uses none of these.

## Audit of what is in the game now
| Element | Now | Verdict | Fix |
|---|---|---|---|
| Vixen sprite | pixel, 92 px, drawn 1:1, ~700 colours | the reference; many colours | reduce to a shared palette later |
| Monsters | pixel, ~16 colours, shrunk to about 0.57-0.85x with smoothing | pixel size does not match Vixen | export at on-screen size, draw 1:1 |
| Bosses | Rime and Gloomwarden pixel (Gloomwarden 30 colours, darker, flatter); Ember Tyrant flat vector | three styles | redo Gloomwarden and Tyrant |
| Ground | dark pixel (value ~14) | works | keep |
| Path, props | separately generated, mixed angles and scale | off | rebuild to rules 2 and 3 |
| Camps, crates, urns, shrines, gems, chests | flat vector | clashes | redraw as pixel art |
| Weapon shots and effects | vector circles and lines | clashes (TODO 123) | pixel effect set, colour roles |
| PC desktop, Parlor | smooth vector icons, hi-res slime wallpaper, pixel Vixen | mixed | separate decision: keep smooth, or pixel icons and wallpaper |
| Run HUD, level-up | terminal theme | consistent | keep |

## Park
Plan: `shots/art_park_block_plan.png` (`python tools/stage_art/park_plan.py`).
- One block is 2400 x 1600 px: a loop path, one landmark, an open lawn to fight on, tree clumps at the edges. Blocks repeat with different landmarks and join at the same four points.
- Paths go to destinations. One main walk (3 m) and narrower spurs (1.8 m).
- Benches face the pond or plaza, set back from the path, with a bin beside them. Lamps at entrances and along the loop.
- Edges are soft and uneven (tree and shrub clumps), no hard wall of props. No roads, manholes or kerbs inside the park.
- Game code needed: blocking for pond, fountain, tree trunks and benches.

## Pixel size test
`shots/art_pixel_size_test.png` (`python tools/enemy_art/pixel_size_test.py`): today's shrunk monsters (an approximation of the
in-game smoothing) against 1:1 exports with 16 colours and a dark outline. 1:1 is crisper and stands off the ground better.
Small accents (the skeleton's red eyes) get lost in colour reduction and need painting back by hand.

## Shots, pickups, trees, water
- Enemy shots: red, pink or purple with a white core and dark edge (no yellow or orange, which reads as reward or explosion);
  always drawn on top. Player shots dimmer and thinner. (Shmups Wiki.) Magenta is also the player/UI colour, so enemy
  shots use red to violet-red, never the UI magenta.
- Explosions clearly bigger than the thing that exploded, short-lived, so they do not hide threats.
- Trees: trunks block, crowns fade or show silhouettes when anything is underneath; big clumps only at block edges.
- Pond: 2 to 4 frame water with a lighter shore line; fountain is the one animated landmark.
- From ComfyUI: cut out, resize once to the on-screen size by area average, reduce to the shared palette, add the outline,
  then hand-fix faces and accents.

## Found in the greyscale test
In a busy fight, Vixen is the same lightness as the pale-haired monsters around her and gets lost. Give the hero her own
marker: a brighter rim, a ground ring in the UI colour, or both, and keep monster hair below her value.

## Lighting and palette
- Lamp and pickup glows: baked glow sprites, not many real 2D lights (cheaper; community reports, not benchmarked here).
- One shared palette: a first draft from today's art is `shots/art_palette_draft.png` (`python tools/stage_art/palette.py`).
  It still needs hand-building into ramps: cool violet shadows, warm lamp light, separate reds for danger.

## How to make objects (from the style test, approved style)
- Draw a rough shape first with the right camera and structure, then have ComfyUI paint over it (img2img, denoise 0.5-0.66).
  Plain text prompts gave angled benches and spindly trunks. Scripts: `tools/stage_art/style_blockout*.py`.
- Trees: roots flaring at the base, bark streaks, limbs running up into the leaves, the crown in separate lit clumps.
- Paths: slabs laid along the curve with a stone border; grass at the edge. No noise textures. Pond edges the same way.
- Lamps and benches stand on the grass beside a path, never on it.

## Park kit so far (approved direction)
Trees, bushes, lamps, bench, restroom, two vending machines, drinking fountain, abandoned hotdog cart, picnic table,
map board, bicycle, trash can, swing set. Scripts: `kit_blockout.py` (paint), `kit_scene.py` (cut, weather, compose).
Second batch (`kit_blockout2.py`, `kit_scene2.py`): picnic table (redrawn), wrecked hotdog cart, slide, sandbox,
seesaw, stone fountain, fox statue, gazebo, phone booth, ice cream cart, dumpster, iron fence, flower bed, stump, rocks.
Screens: `shots/art_kit_restarea.png`, `art_kit_playground.png`, sheets `art_kit_sheet.png`, `art_kit_sheet2.png`.

### Matching the style
Flat blockout paint looks like a different game next to the trees. Run `kit_detail.py` (adds upper-left light and grain,
repaints at denoise 0.62; 0.5 for thin frames such as bikes and fences), then the shared `grade()` in `kit_scene.py`
for every object, and only a faint added rim.

Thin frames, chains and windows turn to mush when painted over: draw those pixel by pixel at game size
(`tools/stage_art/kit_hand.py`: round tubes with a lit side, linked chains, windows with lintel, sill and bars).

## Order of work
1. Style test: one screen with a park corner, 2 props, 1 monster, 1 pickup, 1 shot, all by these rules. Approve before making more.
2. Monsters at 1:1. 3. Park kit. 4. Pickups, shrines, camps. 5. Weapon effects. 6. Bosses.

## Sources
Park: Sacramento and LA County park design guidelines; Ottawa Park Development Manual (loops, seating); Olmsted (NPS, Olmsted Network: broad lawn, curved paths, planted edges); Project for Public Spaces.
Art: gridwright.store and SLYNYRD (3/4 view, light); blog.makko.ai (value bands); looked at LimeZu's Modern Exteriors and Eastward screenshots.
Not found in any source: lamp spacing standards, a top-to-front ratio. Numbers for those are my judgement.
