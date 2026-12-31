---
name: enemy-art
description: Make a new enemy sprite for MRL-Survivors (monster-girl pixel art) with the local ComfyUI Desktop, then load it into Test Lab. Use when asked to generate, redo or load enemy art, sprites, or to continue the enemy art pass.
---

# Enemy art workflow (monster girls, one enemy at a time)

Read `tools/enemy_art/NOTES.md` first: it holds the exact prompts, seeds and picks for finished enemies, plus lessons.
Direction: every enemy is a compact monster girl with adult proportions (clothed, non-explicit), pixel art in the heroes' style (glossy eyes,
dark plum outline, two-tone cel shading). Shown only in Test Lab (terminal skin). One enemy at a time: generate options,
the user picks one by number, then make the sprite and load it. Never skip the pick.

## 1. Connect to ComfyUI Desktop
- It must be open (ask the user to open it; do not start or update it yourself). API: `http://127.0.0.1:8188`
  (check `/system_stats`). Install is `E:\Comfy-Desktop`; outputs go to `E:\Comfy-Desktop\ComfyUI-Shared\output`,
  inputs to `...\ComfyUI-Shared\input`. Models: `AziibPixelMix.safetensors` (checkpoint), `pixel-art-xl.safetensors` (LoRA).
- Python needs Pillow and numpy (`python -m pip install pillow numpy`). Run scripts from `tools/enemy_art/`.
- The user's own open workflow and its fox-girl prompt are never used: scripts send complete workflows through the API.

## 2. Generate options
- `import gen2; from gen2 import *` then `gen2.NEG += ", ..."` and `lora_run(prompt, seed, n=3)` (512x768 default; pass `size=512, h=512` for squat enemies).
  It returns PIL images. Make a numbered contact sheet (4 columns, label each tile) and send it with SendUserFile.
- Generate big batches: about 48 options per round (12 pose/prompt variants x 4 seeds), shown as two contact sheets of 24 (4 columns x 6 rows,
  320x256 tiles, number labels). The user asked for larger batches so there is more to choose from; generation takes only a few minutes.
  Always say what is wrong with the best few, recommend one, ask which.
- Simple hand poses (hands on hips, behind the back, at the sides) avoid scribbled hands; inpainting hands made things worse. Just regenerate.
- Do not use the Vixen IPAdapter (`gen2.run`) for monsters: it forces human faces and outfits.
- Prompt for the material ("whole body is glossy translucent jelly") and ban skin tones in the negative. Keep weights 1.2-1.3.
- Fixes for stubborn parts: recolour (`jelly.py`), or inpainting with `SetLatentNoiseMask` over the face. Pasting art on afterwards looks bad.

## 3. Make the sprite
- `mk2.make(source_png_or_output_number, "<enemy_id>", size, eyes, ncol=16, key=False, eye_box=None)` cuts out the white background,
  shrinks to `size` px (about 1 sprite px per world px: small enemies 48-72, big ones 70+), limits colours, keeps bright red eyes
  (set `eye_box` in source pixels so red hair/cloaks stay), writes `assets/enemies/<id>.png`.
- Look at the 6x preview before loading. Keep the raw source in `tools/enemy_art/sources/` and the prompt/seed/pick in `NOTES.md`.

## 4. Load into the game
- In `scripts/autoload/game_data.gd`, on the enemy row in `ENEMIES`, add `"sprite_override": "res://assets/enemies/<id>.png"`
  (optional `"sprite_scale"`: default 1.5 times the vector box, use 1.0 for big creatures, ~1.8 for tall figures).
  Only the exact enemy id changes (ember/frost variants keep vector art until done).
- Run `godot --headless --import --path .` so the `.import` file exists (commit it with the png).
- Sprites only show when the run's mode has `"ui_c"` (Test Lab): `CreatureArt.sprite_override` returns null otherwise, and the
  atlas is baked per skin. Motion (bob, waddle, flash, tint) is already applied by `enemy.gd`.

## 5. Check and report
- Screenshot a dense scene: `godot --path . res://tests/screenshot.tscn -- skin <out.png> hud dense` (windowed, not headless).
- Run the eight test scenes one at a time, fingerprinting every `*.json` in `%APPDATA%\Godot\app_userdata\MRL-Survivors` before and after.
- Send the screenshot and the sprite preview with SendUserFile. Say honestly what reads badly. Do not commit unless asked.

## Bosses
- Art goes in `assets/bosses/<id>.png`. On the boss def in `game_data.gd` set `"sprite"` (path) and `"sprite_h"`
  (height as a multiple of the radius, default 2.9). `boss.gd` `_draw_sprite()` shows it as a child `Sprite2D`
  (drawing the texture directly came out as a white box), mirrored to face the player.
- Sprites that face left need `"sprite_faces": "left"` on enemy rows, or they walk backwards.

## Order so far
Done: slime, skeleton, bat, wraith, brute, all ten recolour variants (tools/enemy_art/recolour.py), Gloomwarden boss.
Next: Ember Tyrant (waiting for the user's reference edit), then Rime Sovereign. Dark enemies need more contrast.

## Heroes
Vixen uses a different pipeline (character and face LoRAs, pose ControlNet): `tools/enemy_art/vixen_workflow/VIXEN.md`.

## Style direction (from the user)
- Adult game, Disgaea-level fan service is fine (crop tops, short skirts, midriffs, attitude). No explicit content or nudity; keep nsfw/nude negatives.
- Characters are young-adult proportions like Vixen and Rizzi (about 4 heads tall), never childlike big-head chibi. No tails unless asked. Both wings visible; fix a hidden wing by mirroring in post.
