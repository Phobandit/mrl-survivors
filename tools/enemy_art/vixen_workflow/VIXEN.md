# Vixen Voss pixel art: how it was made

Status (2026-12-30): **good for now**, to be cleaned up later. In game (Test Lab only):
`assets/heroes/vixen_voss_c.png`, 92 px tall (`cutout.py ... 92`). Full size: `vixen_corrected_sprite_full.png`.
Rizzi gets the same pipeline later (waiting on the doll and clothed photos).

## Design (do not drift from this)
- Adult anthro fox woman. White/lavender fur; bare furry legs fading white -> pink -> magenta -> deep purple toward
  the knees (not pants or stockings). Dark purple paws, dark-tipped ears, lavender-to-magenta hair with ahoge,
  violet eyes, short muzzle (animal features toned back, cute), big lavender tail with a dark purple tip.
- Open cropped black leather jacket; white knit top with collar, black buckled chest strap, cleavage, arched midriff
  opening. White knit panties. Long white cable-knit leg warmers from just below the knee. Pistol. No handcuffs.
- **Straps:** two, from the hem of the top, under the panties, down each thigh through a black buckle, hooked to
  pointed tabs on the warmers. **No garter belt.** Buckles tilt with their strap.
- Reference: the 3D sheet and doll head photos (the user's files; ask where they are, never modify them).
- Clothed and non-explicit, adult proportions. Train only on clothed, non-sexualised images.

## Models (in E:\Comfy-Desktop\ComfyUI-Shared\models)
| What | File |
|---|---|
| Checkpoint | `IVFurryF_NoobAI_V035-fp16.safetensors` |
| Pixel LoRA, 0.7 | `[Ilu] xlyphon_pixel_art_15ep (s1, xlyphon_style, pixel art).safetensors` |
| Character LoRA, 0.9, trigger `vixenvoss` | `vixenvoss_1200.safetensors` (use this) |
| Face LoRA, 0.5 full body / 0.9 head repair, trigger `vixenface` | `vixenface.safetensors` |
| Pose ControlNet, 0.8, end 0.8 | `controlnet-union-sdxl-promax.safetensors` (openpose) |

`vixenvoss_v2` (16 images, 2 of them corrected) made no useful difference. 30 steps, CFG 5, euler_ancestral, CLIP skip -2.
The checkpoint and xlyphon LoRA are listed on Civitai as not for selling generated images: check licences before
distributing anything.

## Scripts (`scripts/`, need ComfyUI Desktop open; they use `../../gen.py`)
- `wf.py`: main two-pass graph (pose + full body, then head crop redrawn large and pasted back). `graph()`, `run()`, `sheet()`.
  Importing it rewrites `mrl_headmask.png` in ComfyUI's input folder.
- `pose.py`: stick-figure poses (`aim_right`, `aim_up`, `recoil`, `run_right`, `crouch`, `idle`).
- `furry.py`: txt2img/img2img helper and negative prompt. `train.py`: `python train.py <steps> loras/<name> 1e-4 <folder> bf16 0`.
  512x768 runs about 1.2 it/s; 768x768 with checkpointing is many times slower. Datasets are in ComfyUI's input folder
  (`vixen_train_512`, `vixen_face`). Copy the finished file from `output/loras` to `models/loras`.
- `reshape.py`: compact build (bigger head, shorter legs), then img2img at ~0.45. Shrinking the pose skeleton does not work.
- `paint_straps_example.py`: the one-off hand paint of the straps and leg fade. Coordinates fit that one image only;
  use it as a template.
- `cutout.py source.png sprite.png 116`: background removal and downscale.
- `../vixen_*_api.json`: the tall-build graphs for pose up / right / recoil. Drag-and-drop into the ComfyUI window is untested.

## Lessons
- The models do not draw the straps or buckles, from prompts or LoRA. Paint them on a finished sprite.
- "clips" in a prompt gives hair clips and a waist belt.
- Small repair regions smear: crop, upscale to 1024, redraw, area-downscale.
- Read head position off each generated image; the pose skeleton does not tell you where the head landed.
