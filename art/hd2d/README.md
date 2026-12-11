# Beltbreaker HD-2D art pipeline

Blender (the pip `bpy` module, 5.3, Cycles on the CPU) builds every HD-2D
sprite procedurally from Python. The game lights the sprites in real time from
their normal maps, so they can rotate freely and respond to mining lasers,
engine glow and furnace light.

```
art/hd2d/
  concepts/      concept art (visual benchmark)
  pipeline/      generator scripts; common.py = scene, materials, render, maps
  source/        saved .blend files, one per asset family (editable)
  previews/      lit previews and contact sheets for review
  tmp/           raw supersampled renders (git-ignored)
godot/assets/hd2d/   the maps and manifests the game loads
```

Regenerate everything: `python3 art/hd2d/pipeline/build_all.py`
(or a single family, e.g. `python3 art/hd2d/pipeline/asteroids.py`).

## Map contract (read by `godot/shaders/hd2d_lit.gdshader`)

| File | Contents |
|---|---|
| `<name>_albedo.png` | Base colour with ambient occlusion and edge wear baked in. **No direct light** (the game supplies it). Hard alpha, 1 px dark outline. sRGB. |
| `<name>_normal.png` | Camera-space normal, `0.5 + 0.5 * n`: R = +x (right), G = +y (up the image), B = toward the camera. Flat = (128,128,255). |
| `<name>_emit.png` | Emissive colour: windows, engine bells, lamps, furnace mouths. Black elsewhere. |
| `<name>_glow.png` | Optional. Blurred emission, padded by `glow_pad` px on every side, drawn additively for bloom. |
| `<name>_mask.png` | Optional, asteroids: R = mineral vein, G = crystal, B = fracture order (see asteroids.py). |
| `<name>.json` | `w`, `h`, `files`, `anchors` (named point lists in sprite-local px, game axes: +x right, +y down, origin at the sprite centre), `pivots`/`parts` for animated pieces. |

Scale: 1 sprite pixel = 1 game world unit. Ships and vehicles face +x.
Light in previews comes from the top left, as in the game.

## Art direction (from the brief and the concepts)

Cinematic industrial sci-fi, seen from above: white and orange hulls over
gunmetal and steel machinery, dense layered greebles (see
`concepts/concept_topdown_capitals.png`), amber industrial lamps, electric-blue
engines, turquoise tractor beams, multicoloured crystals and mineral veins,
deep blue and black space, huge lit planets. Pixel art stays visible: hard
silhouettes, outlines, quantised colour and banded light.
