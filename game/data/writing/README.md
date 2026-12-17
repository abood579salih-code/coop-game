## Pack 014 · Additional lines

Each UTF-8 JSON file contains an array of objects with a unique string `id` and a display-ready `text` string of at most 90 characters. Select by the fields below, then sample a line from that group. IDs are independent of pack 005.

| File | Selection fields | Count |
|---|---|---|
| barks_extra.json | `variant` is patrol, heavy, camera_tech, dog_handler or night_manager. `mood` is idle, alert, search, lose-track or caught-player. | 12 per variant |
| intercom_levels.json | `level` is level_01, level_02 or level_03. | 40, 30, 30 |
| tips.json | No filter. The last seven tips cover later levels. | 20 |
| headlines_extra.json | `outcome` uses clean_win or messy_win for success and wipe for a full crew capture. | 8, 7, 15 |

When mapping runtime events, use lose-track for lost and caught-player for caught. Keep package_left separate from wipe. The extra headlines need no substitutions.
