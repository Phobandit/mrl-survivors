# Art direction research (started 2026-12-30)

Research mode: notes only, nothing built or committed. Scope (user): in-run HUD, world art, PC desktop menus, character sheet and pause screens. Direction is open (new visual direction allowed).

## References the user named
- **Cult of the Lamb** (Massive Monster): cute pastoral art set against occult and horror (Midsommar, The Witch); box art in three colours (white, black, red). Reviewers call the base-management UI uncluttered. No UI-specific breakdown found in text sources. To copy: the cute-vs-dark contrast as a rule, a restrained palette. To change: the lamb and cult identity.
- **Persona 5** (Atlus): one red accent, black and white base, central lines guiding the eye, character portraits and 3D models in menus, punk iconography. The director says the menus were hard to design and hard to read at first. To copy: one accent colour, motion and layout that guide the eye. To change: slanted bars, ransom-note lettering, red/black identity (would read as Persona).
- **Fi da Puti Samurai** (Zanardi and Liza, retro FPS roguelite): a "virtual happy place" inside a personal computer, hidden files and digital creatures, anime waifus. Seen on its Steam page: low-poly PS1-era 3D, billboard sprite enemies, chunky bar HUD, warm pink and orange. To copy: the game-inside-a-computer frame, retro 3D with sprites. To change: the FPS view, the specific character art.
- **Peripeteia** (Ninth Exodus): unconfirmed it is the game meant. Found: a surreal, paranoid cyberpunk immersive sim set in alternate-history Poland. Needs the user's confirmation.

## What we have today (screenshots taken 2026-12-30, scratchpad `cur/`)
- Desktop: teal dot-grid wallpaper with an anime slime, small rounded icon tiles, dark taskbar.
- Run HUD, level-up and character sheet: dark navy rounded panels, thin blue borders, gold and pink accents, plain sans text. Generic, no identity of its own.

## Candidate "material" (the Persona-copy trap: take a material that belongs to our game)
The fake PC desktop is already our frame. Fida Puti and the user's room idea both point at it: a room with the PC in it, apps as windows, and the run as something that happens inside the computer.

## 3D world with 2D game
- Godot pieces: Sprite3D with billboard modes, a Y-axis billboard (Paper Mario / Octopath style), bottom-centre anchoring so sprites don't float, SubViewport for 2D UI on 3D surfaces. An MIT HD-2D GDExtension exists (Godot 4.5).
- Known pitfalls: billboards clip into geometry, sprite sort order, visibility culling at screen edges.
- Constraint: the run is full 2D (Node2D, art drawn in `_draw`, hundreds of enemies); a 3D world for runs is a rewrite of the world, enemies, projectiles and camera. The desktop and room are low risk by comparison.

## Answers so far (2026-12-30)
1. Peripeteia is the game meant (the surreal Poland immersive sim).
2. The room and the desktop become 3D; runs stay 2D for now.

3. Decided: **A**. The PC is only the menu shell; the run stays a fantasy world (no bug/glitch enemies, no OS-window story). The run's HUD and cards borrow the PC's material (window chrome, one pixel typeface, one accent colour) so the two read as related. Light B-style touches (glitch on bosses or events) can come later.

4. Decided: develop direction **C (terminal)** first: pixel type (VT323), scanline panels, magenta main accent with a cyan edge, glitchy offset on titles. Level-up, in-run HUD and character sheet sketched 2026-12-30 (placeholder blocks for sprites, not the game).

5. 2026-12-30: fixed C's two readability points (dense text now in IBM Plex Mono 15-16 px, pixel type only for headings, numbers and labels; the orange lines are cyan). Sketched pause, results and desktop in C, and all six screens in B for comparison. Sketch source: HTML in the session scratchpad (`screens.html`, `?t=c|b&s=1..6`), not kept in the repo.

6. 2026-12-30: user prefers **C**: the UI should contrast starkly with the run's world. Risk the user named: it may not work once it is in the real game. So prove it in the engine before committing to the whole set.

## Next
Plan mode: a small spike in Godot (one shared theme, applied to the HUD and level-up screen), gated to a Test Lab flag, to check legibility over the busy world and against the pink/purple hero art. Keep or drop C after playing it.
