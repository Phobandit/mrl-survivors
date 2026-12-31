# Enemy art: what was picked and how to redo it

Direction (decided 2026-12-30): every enemy is a chibi monster girl, clothed, non-explicit, pixel art in the
heroes' style, made in ComfyUI, one enemy at a time. Shown only in Test Lab (terminal skin, `skin_c`).
Use the `enemy-art` skill (`.claude/skills/enemy-art/SKILL.md`) for the workflow.

## Shared settings (gen2.lora_run defaults)
- Checkpoint `AziibPixelMix.safetensors` + LoRA `pixel-art-xl.safetensors` (strength 0.8), no style reference.
- 4 steps, CFG 2, `dpmpp_sde`, `normal`. Size 512x768 (tall) or 512x512 (squat). Batch n=3-4.
- Negative = `gen2.NEG` plus the extra terms in each run below.
- The Vixen IPAdapter (`gen2.run`, weight 0.3-0.55) pulls human faces/clothes into everything: avoid it for monsters.

## Slime (picked: option 5 of the second puddle round) -> assets/enemies/slime.png, 64 px, 16 colours
- `lora_run(PROMPT + "one arm raised, curious expression", seed=9204, size=512, h=512, n=4)`, image index 0.
- PROMPT = "pixel art, slime girl, solo, front view, eye level, straight-on side-facing view, chibi, whole body including face, arms, hands, hair and dress is one single colour of glossy translucent aqua-green jelly, no skin tone at all, face made of the same jelly with only eyes and a small mouth, large glossy red eyes, dark outline, strong bright white specular highlights, glassy shiny gelatin, translucent with lighter and darker depth, long dripping slime hair, upper body rising out of a small puddle, lower half melted into the puddle, small and cute, drips, small air bubbles inside the jelly, plain white background, "
- extra NEG: ", nsfw, nude, cleavage, revealing, breasts, two characters, multiple girls, shoes, boots, human legs, feet, hoodie, jacket, clothing, human skin tone, peach skin, pink skin, tan skin, beige skin, white skin, brown hair, black hair, purple hair, ground ring, magic circle, tentacles, flat colors, legs, feet, from above, high angle, top-down, overhead view, bird's eye view, looking up, isometric"
- Face came out skin-toned: `jelly.jelly(img)` recolours it (hue 0.46). Result saved as `sources/slime_final_recoloured.png`.
- Sprite: `mk2.make("sources/slime_final_recoloured.png", "slime", 64, True, ncol=16)`.
- Game: `"sprite_override": "res://assets/enemies/slime.png"` on `slime` (default sprite_scale 1.5).

## Skeleton (picked: option 1 of the skull-mask sheet) -> assets/enemies/skeleton.png, 72 px, 16 colours
- `lora_run(PROMPT + "short white hair, small bone horns, holding a small bone", seed=10101, n=3)` (512x768), image index 0.
- PROMPT = "pixel art, chibi skeleton monster girl, solo, full body, standing, front view, eye level, (wearing a white skull half-mask over the upper half of her face:1.25), mask covers forehead eyes and nose, mask has no lower jaw, her mouth and chin visible, pale bone-white skin, large glossy glowing red eyes in the mask eye holes, bone armor pieces, ribcage chestplate, dark tattered hooded cloak covering her body, dark plum outline, two-tone cel shading, plain white background, "
- extra NEG: ", nsfw, nude, cleavage, revealing, breasts, two characters, multiple girls, human skin tone, peach skin, from above, high angle, top-down, isometric, ground ring, magic circle, flat colors, bikini, bare legs, realistic skull, gore, many skulls, stacked skulls, skull on head only, full skull face, skull jaw, black scarf, cloth face mask"
- What the model gives: a skull-white face with a black scarf, not a real half-mask (it cannot draw a mask on a human face; inpainting with `SetLatentNoiseMask` on the face region worked best, painting a mask on afterwards looked bad).
- Raw image: `sources/skeleton_final_raw.png`. Sprite: `mk2.make(that, "skeleton", 72, True, ncol=16, eye_box=(150,200,310,300))`.
- Game: `"sprite_override"` and `"sprite_scale": 1.8` on `skeleton`.

## Status
All regular enemies and their variants have sprites; Gloomwarden has boss art (`assets/bosses/gloomwarden.png`,
prep image `sources/gloomwarden_prep.png`). Rime Sovereign has boss art (below); Ember Tyrant is still vector art.
The old imp and brute sprites are kept in `sources/`. Hero art (Vixen): `vixen_workflow/VIXEN.md`.

## Lessons
- Prompt for what the body is made of ("whole body is glossy jelly") and ban skin tones; the model drifts to humans in costumes.
- Heavy weights on a feature ("(skull face:1.5)") make the whole image that feature: keep weights at 1.2-1.3.
- Detail above ~72 px is lost in a crowd; one strong colour and a simple silhouette read best.
- Red-eye protection in `mk2.make` must be limited to the face (`eye_box`), or red hair/cloaks turn flat.

## Bat (done)
- Final: option #21 of the 96-image round off #19 (`bat19b.pkl`, prompt base below, seed 20001+7k, inpaint denoise 0.78, source `mrl_bat19.png` full-white mask),
  then the visible wing was mirrored onto the hidden side in post (`sources/bat_final_mirrored.png`). `mk2.make(..., "bat", 64, True, ncol=16, eye_box=(200,215,300,255))`.
  Game row: `sprite_override` bat.png, `sprite_scale` 1.4. Bat is wide (66x46 px).
- Prompt: "pixel art, bat monster girl, young adult woman, stylized chibi-ish proportions, about four heads tall, slim figure, whole body in frame centered with empty white margin on all sides, flying through the air, knees tucked up, legs bent, feet off the ground, three-quarter front view, two large red bat wings, one wing visible on each side of her ... angry shouting ... purple boots ... plain white background".
  Negative adds: tail, shadow, text/symbols, standing, kneeling, one wing, cleavage, nsfw.
- Lessons: the user wants young-adult Vixen/Rizzi proportions (about 4 heads), not big-head chibi; no tail; both wings visible; shadow lines and anger marks appear in most gens (cut them out).
  img2img (`inpaint` with a full-white mask and denoise 0.65-0.88) keeps the pose, so a one-wing pose stays one-wing: fix by mirroring the wing in post.
  Small-figure trick: paste the source smaller on a larger white canvas before img2img to keep her in frame.

## Wraith (done, "ghost mommy")
- Concept from the user: one wraith per pack that summons small ghosts (gameplay not built yet; prototype in Test Lab only). Mature, clearly adult, low-cut top with cleavage (clothed, no nudity), long cyan hair, small ghosts beside her.
- Pipeline: text round (mature adult, ~5 heads, plunging neckline, 3 small ghosts) -> pick #54 (`wraith3.pkl`) -> 96 iterations via `inpaint` denoise 0.72 -> pick #14 (`wraith54.pkl`).
  A full-body pass (`wraith14.pkl`) lost the bust and still drew human legs, so the sprite is bust-up: lower body cut into a pointed ghost tail in post.
- Post (see `sources/wraith_14_faded.png`): flood-fill the white background, tint the pale ghost bodies (205,232,245) so the cutout keeps them, taper everything below y=450 into a point.
  `mk2.make(..., "wraith", 72, False, ncol=16)`; game row `sprite_scale` 1.6.
- Lessons: pale ghosts get erased by the white-background cut unless tinted first. The model draws human legs under any skirt, so fade or taper the body in post. Smaller full-body figures lose the face and bust.
- Colour: cyan/teal wraith sits close to the teal slime girl in a crowd. Consider shifting the wraith's hue (purple/violet) if they blur together.

## Brute (done, oni girl)
- Round 1: 96 text options (oni girl, adult, ~5 heads, red skin, black horns, wrap top with plunging neckline, short skirt, spiked mace). Picked #7 (`brute1.pkl`).
- Iteration (done by me, not the user): 48 inpaint variants of #7 at denoise 0.6 with a "bright red skin, one huge round grey spiked mace" prompt -> #13 (`brute7.pkl`);
  24 polish variants at denoise 0.4 (`brute13.pkl`) -> #10 (red eyes, clean mace).
- Post: remove the grey ground shadow (low saturation, below y=470), boost skin saturation, tint pale non-background skin highlights (min 200-246) so the cutout keeps them (the forearm went white otherwise); leave pure-white (>=247) enclosed gaps alone and use `key=True` so the gap between arm and torso stays transparent,
  `mk2.make(..., "brute", 100, False, ncol=28, key=True)` (no eye protection: red skin turns the face flat). Game row `sprite_scale` 1.15.
- Lessons: the model drifts to tan skin and random weapons; naming one weapon and "bright red skin all over" in the negative of tan/orange/brown helps. Img2img at 0.4 gives near-identical variants, good for polishing.

## Variants (recolours, done)
`tools/enemy_art/recolour.py` recolours a finished sprite (hue target, keep fraction of the original hue spread, saturation/value multipliers, tint for grey/white pixels) and keeps the red eyes. (The 1 px magenta rim was removed from all sprites: it looked like a leftover pink matte. Originals with the rim are in sources/with_rim/.)
Variants: ember_slime/frost_slime (slime), imp/snow_wisp (bat), ash_knight/rime_archer (skeleton), magma_brute/yeti (brute), flame_wraith/ice_wraith (wraith). Re-run `python recolour.py` after changing a base sprite.
`sprite_scale` matches the base: bat 1.4, skeleton 1.8, brute 1.15, wraith 1.6, slime default. Weaker ones: snow_wisp and yeti read pale and lose face detail; ash_knight is dark.

## Contrast pass (lifted shadows, temporary)
`ash_knight`, `skeleton`, `rime_archer`, `bat`, `imp`, `brute` have brightened shadows (HSV value v + 0.30*(1-v)^2 above v 0.14, eyes untouched).
Originals: `sources/before_contrast/` (copy back over `assets/enemies/` to undo, then reimport).
Re-running `recolour.py` overwrites `ash_knight`, `rime_archer`, `imp` from the lifted bases (and would change `magma_brute`, `yeti` too).

## Rime Sovereign (done) -> assets/bosses/rime_sovereign.png, 115x147. First art on the new recipe (Vixen's setup)
- Models: IVFurryF NoobAI + xlyphon pixel LoRA, no character LoRAs; 30 steps, CFG 5, euler_ancestral, 832x1216, grey background. Script: `vixen_workflow/scripts/furry.py`.
- furry.NEG minus "human, human skin, human ears", "background", "big head"; plus no-furry, no-childlike and no-cartoon terms (thick lips, lipstick, wide grin, toon, comic book).
- 1) txt2img (tall proportions, picked #11 of 48, "ice burst" prompt, seed 41015). 2) `reshape(im,355,180,505,335,525, head_k=1.55, torso_k=0.85, leg_k=0.62)`.
- 3) img2img with anime prompt ("anime style, japanese anime, anime face, detailed anime eyes, small nose, small mouth"), pixel LoRA 0.5, denoise 0.68, seed 62004,
  then a face redraw (crop 320 px at 250,170, upscale to 1024, masked, denoise 0.55). Picked #13 of that round.
- 4) `cutout.py` at 147 px (2.9 x radius 50). Source: `sources/rime_sovereign_prep.png`.
- 5) Eyes brightened by hand on the finished sprite (cyan irises with a white glint around (50,29) and (57,29)); re-cutting loses this.

## Moonlit Meadow (Test Lab only)
Ground option 2 (greener short grass), decor B with a few of C, then the park pass: winding path, lamps, flat litter.
Art: `assets/stages/meadow/`, built by `python tools/stage_art/meadow.py` and `python tools/stage_art/park.py` from `tools/stage_art/sources/`. Drawn by `scripts/run/background.gd` `_draw_meadow_chunk`. Nothing on it has collision.
