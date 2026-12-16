# Texture credits and licences

## CC0 PBR sets (1K, from ambientCG)

All sets below are **CC0 1.0 Universal (public domain dedication)**: no attribution required, commercial use and modification allowed. Credit is given anyway.

Licence verification (done 2026-12-16, by reading the source metadata, not from memory):
- Source of the files: the Hugging Face dataset `nyuuzyou/ambientcg` (https://huggingface.co/datasets/nyuuzyou/ambientcg), a mirror of https://ambientcg.com (the site itself is not reachable from the build container). Its dataset card front matter says `license: cc0-1.0`, and its text states all images are CC0 "public domain, no attribution required".
- The mirror's `metadata.jsonl.zst` lists every asset with its original `download_url` on ambientcg.com (quoted per set below). ambientCG publishes all of its assets under CC0 1.0 (https://docs.ambientcg.com/license/).
- Only the sets listed here were taken; nothing from the dataset that is not listed is in the repo.

| Game texture(s) | ambientCG asset | Original URL (from the mirror's metadata) |
|---|---|---|
| `marble_white_{a,n,r}.jpg` | Marble001 | ambientcg.com/a/Marble001 (https://ambientcg.com/get?file=Marble001_1K-JPG.zip) |
| `marble_black_{a,n,r}.jpg` | Marble006 | ambientcg.com/a/Marble006 (https://ambientcg.com/get?file=Marble006_1K-JPG.zip) |
| `marble_tile_{a,n,r}.jpg` | Marble001 + Marble006 (composited checker) | ambientcg.com/a/Marble001 (https://ambientcg.com/get?file=Marble001_1K-JPG.zip) |
| `asphalt_wet_{a,n,r}.jpg` | Asphalt028C | ambientcg.com/a/Asphalt028C (https://ambientcg.com/get?file=Asphalt028C_1K-JPG.zip) |
| `brick_{a,n,r}.jpg` | Bricks059 | ambientcg.com/a/Bricks059 (https://ambientcg.com/get?file=Bricks059_1K-JPG.zip) |
| `wood_panel_{a,n,r}.jpg` | Planks019 | ambientcg.com/a/Planks019 (https://ambientcg.com/get?file=Planks019_1K-JPG.zip) |
| `plaster_{a,n,r}.jpg` | Plaster001 | ambientcg.com/a/Plaster001 (https://ambientcg.com/get?file=Plaster001_1K-JPG.zip) |
| `concrete_{a,n,r}.jpg` | Concrete023 | ambientcg.com/a/Concrete023 (https://ambientcg.com/get?file=Concrete023_1K-JPG.zip) |
| `kerb_{a,n,r}.jpg` | Concrete008 | ambientcg.com/a/Concrete008 (https://ambientcg.com/get?file=Concrete008_1K-JPG.zip) |
| `sidewalk_{a,n,r}.jpg` | PavingStones029 | ambientcg.com/a/PavingStones029 (https://ambientcg.com/get?file=PavingStones029_1K-JPG.zip) |
| `limestone_{a,n,r}.jpg` | Bricks024 | ambientcg.com/a/Bricks024 (https://ambientcg.com/get?file=Bricks024_1K-JPG.zip) |
| `terrazzo_{a,n,r}.jpg` | Terrazzo002 | ambientcg.com/a/Terrazzo002 (https://ambientcg.com/get?file=Terrazzo002_1K-JPG.zip) |
| `gravel_{a,n,r}.jpg` | Gravel016 | ambientcg.com/a/Gravel016 (https://ambientcg.com/get?file=Gravel016_1K-JPG.zip) |
| `carpet_{a,n,r}.jpg` | Carpet016 | ambientcg.com/a/Carpet016 (https://ambientcg.com/get?file=Carpet016_1K-JPG.zip) |
| `velvet_{a,n,r}.jpg` | Fabric016 | ambientcg.com/a/Fabric016 (https://ambientcg.com/get?file=Fabric016_1K-JPG.zip) |

Maps: `_a` = Color, `_n` = NormalGL (OpenGL, +Y up), `_r` = Roughness; 1024 px JPG. `marble_tile` is a derived work: a 2 x 2 checker of tiles cut from Marble001 and Marble006 with grout lines, built by `tools/art/fetch_cc0.py`.
Reproduce: `python3 tools/art/fetch_cc0.py` (needs network access to huggingface.co, Pillow, numpy).

## Still generated in this repo (no third-party source)

`brass`, `steel`, `painted_metal`, `wallpaper`, `decal_atlas` and any `*.png` here come from `tools/art/gen_textures.py` / `gen_decals.py` (original work).

## Poly Haven CC0 sets (1K), added in the surfaces pass

CC0 1.0 (public domain). Source: Poly Haven (https://polyhaven.com), fetched from the CC0 GitHub mirror `zuujis-cc0/polyhaven-textures-*` (polyhaven.com itself is not reachable from the build container). Maps used: diffuse (with ambient occlusion baked in at 55 %), OpenGL normal, roughness; 1024 px JPG.

| Game texture(s) | Poly Haven asset | Mirror repo |
|---|---|---|
| `parquet_{a,n,r}.jpg` | herringbone_parquet | polyhaven-textures-wood-2 |
| `panelwood_{a,n,r}.jpg` | dark_paneled_wood | polyhaven-textures-wood |
| `door_planks_{a,n,r}.jpg` | black_painted_planks | polyhaven-textures-wood |
| `plaster_wall_{a,n,r}.jpg` | painted_plaster_wall | polyhaven-textures-concrete-2 |
| `carpet_dirty_{a,n,r}.jpg` | dirty_carpet | polyhaven-textures-textiles-and-leather |
| `concrete_floor_{a,n,r}.jpg` | smooth_concrete_floor | polyhaven-textures-concrete-3 |
| `tar_gravel_{a,n,r}.jpg` | tarred_gravel | polyhaven-textures-asphalt-and-bitumen |

`grime_detail.jpg` is an original tileable low-frequency noise (generated here, CC0) used as the macro-variation multiply layer.
