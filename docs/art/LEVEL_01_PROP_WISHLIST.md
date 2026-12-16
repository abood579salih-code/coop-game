# Level 01 prop wishlist (realistic GLBs for the story props)

The story props in `game/art/props/story_*.gd` are procedural stand-ins (boxes, lathes, blobs, vertex colour) so every room is dressed today.
Each id below can be replaced by a delivered glb with no code change: drop `game/assets/models/env/level01_story/<id>.glb` (or
`<id>_<variant>.glb`) plus `<id>.meta.json` and `StoryProps.mesh()` picks it up first (EnvAssets, same rule as `PropFactory`).
Rules are the ones in `docs/ART_DIRECTION_V2.md` section 4: metres, Y up, front faces +Z, pivot at floor centre (wall pieces: bottom centre of the back
plane), under 3k tris each, bevelled, one albedo/normal/ORM set per room kit, **no collision meshes** (the story props carry no collision).
Licence note for every row: must be original work or CC0 (Kenney, Quaternius, Poly Haven), never ripped from a game or a real brand/hero.

Size is W x H x D in metres. "Joke" is what the texture or label must say (Label3D text is added in code, leave the plate blank).

| id | size (m) | description | joke / story beat | room |
|---|---|---|---|---|
| artifact_shield | 0.9 x 1.0 x 0.2 | round hero shield on a black stand, scratched, red/white/blue rings | label: "borrowed (no return date)" | gallery, vault |
| artifact_cape_mannequin | 0.5 x 1.3 x 0.4 | shop mannequin torso with a crumpled red cape and gold clasp | "her suit, worn once by a mannequin" | gallery, vault |
| artifact_helmet | 0.5 x 0.8 x 0.5 | blue dented helmet on a stand, gold fin, dark visor | "real dent!" | gallery, vault |
| artifact_boots | 0.45 x 0.55 x 0.4 | pair of gold hero boots, oversized | "size: enormous" | gallery |
| artifact_bolt | 0.4 x 1.0 x 0.2 | yellow lightning-bolt trophy on a plinth cap | "still warm" | gallery |
| artifact_goggles | 0.5 x 0.3 x 0.3 | brass goggles with blue lenses and a pair of gloves on red felt | "lent by force" | gallery |
| artifact_gauntlet | 0.4 x 0.7 x 0.4 | big gold fist | "thumbs not included" | gallery |
| artifact_crown | 0.5 x 0.45 x 0.4 | gold crown with red gems on a burgundy cushion | "the Collector's own crown (not borrowed)" | gallery |
| banner (self-portrait) | 1.6 x 2.8 x 0.05 | hanging cloth banner, navy and gold, painted portrait of a smug man with crown and moustache, tassels, brass rod | "self-portrait no. 7 (flattering)" | atrium |
| rail_banner | 1.8 x 1.4 x 0.03 | shorter hanging banner for a balcony rail, gold trim | "100% borrowed" | mezzanine |
| forklift | 1.15 x 2.1 x 2.5 | small warehouse forklift, yellow, scuffed, hard hat on the seat | a coffee cup on the roof guard | dock |
| pallet_stack | 1.2 x 2.0 x 1.0 | pallet with shrink-wrapped crates, stencil area left blank | "FRAGILE (his ego)", "TOTALLY NOT STOLEN" | dock |
| tarp_pile | 1.6 x 1.1 x 1.0 | blue tarp over a lump, orange rope, red cape corner peeking out | "DO NOT OPEN. NOT CAPES" | dock |
| steel_rack | 1.8 x 2.0 x 0.5 | blue and orange steel shelving loaded with cartons | a lonely gold trophy on top | dock |
| hand_truck | 0.5 x 1.25 x 0.5 | red sack truck | none | dock |
| donation_box | 0.45 x 1.25 x 0.45 | acrylic box on a navy stand with gold coins | "donate to the Collector (for his collection)" | atrium |
| info_kiosk | 0.9 x 1.9 x 0.5 | navy totem kiosk with a tilted screen and leaflet shelf, brass "i" | "ask the Collector" | atrium |
| buffet_table | 3.0 x 1.6 x 0.9 | gala buffet under a white cloth with chafing dishes, punch bowl, fruit, melting ice sculpture of a man in a crown | "free canapes* (*not free)" | lobby |
| coat_rack | 2.4 x 1.7 x 0.5 | long coat-check rail with ten coats and two hats | "your cape too: $2" | lobby |
| reception_set | 1.4 x 0.5 x 0.5 | brass bell, name plate, phone, desk lamp, stamp pad | "Desk Darlene (talk to me)" | lobby |
| spinner_rack | 0.5 x 1.75 x 0.5 | postcard spinner, three rings | "postcards $4 (he took the photos from your phone)" | gift shop |
| cutout_collector | 0.8 x 1.8 x 0.4 | life-size cardboard standee of the villain waving, stand on the back | "selfie with the Collector $20 (he insists)" | gift shop |
| plush_set | 0.3 x 0.35 x 0.2 each | three plush toys: bear, caped hero doll, tiny crowned Collector doll | sold out of heroes | gift shop |
| shop_till | 1.0 x 0.45 x 0.4 | cash register with drawer, bell, card reader | "cards accepted if signed by the Collector" | gift shop |
| bunk_bed | 2.0 x 1.75 x 0.9 | steel two-tier bunk, thin mattresses, blanket | tally marks on the wall (texture decal) | cells |
| cell_toilet | 1.0 x 0.8 x 0.5 | steel toilet and basin combo | none | cells |
| monitor_desk | 3.4 x 1.5 x 0.8 | guard desk with six monitors, headset, donut tower | "world's okayest security guard" mug | security |
| vending_machine | 0.9 x 1.85 x 0.8 | snack vending machine with a stuck packet | "snacks $1 (Mo owes $212)" | security |
| lockers | 1.8 x 1.9 x 0.45 | six blue steel lockers, one ajar with a cape in it | "no capes. no, really." | security |
| kitchenette | 1.8 x 1.4 x 0.6 | counter with sink, drip coffee machine, mugs, kettle | "coffee: 1 token (Mo has 40)" | security |
| laser_housing | 0.3 x 2.0 x 0.2 | wall emitter column with three lenses, hazard-stripe base | warning plates blank | laser hall |
| guard_hat | 0.3 x 0.2 x 0.35 | dropped peaked cap on its side | "lost: 1 hat" | laser hall |
| deposit_wall | 3.0 x 2.4 x 0.3 | safe-deposit wall, 80 drawers, two hanging open with gold | "all contents borrowed" | vault |
| cash_crate | 0.9 x 0.5 x 0.6 | wooden crate with banknote bundles, lid ajar | "contributions (voluntary)" | vault |
| money_sack | 0.5 x 0.5 x 0.45 | burlap sack with gold dollar patch | none | vault |
| gold_stack | 1.0 x 0.4 x 0.3 | pyramid of ten gold ingots | "totally not stolen gold" | vault |
| patio_set | 0.9 x 0.75 x 0.9 | round bistro table with cloth, candle, two glasses + 2-3 green metal chairs | the after-party | terrace |
| parasol | 2.6 x 2.7 x 2.6 | red/white and navy/gold parasol | none | terrace |
| gala_cake | 0.7 x 0.55 x 0.7 | three-tier cake on a stand, a wedge missing, fork stuck in the top | "opening night (he ate half)" | terrace |
| patio_heater | 0.7 x 2.4 x 0.7 | gas mushroom heater | none | terrace |
| festoon_lights | 6.0 x 0.4 x 0.05 | string of warm bulbs, tileable per 2 m | none | terrace |
| ac_unit_roof | 1.3 x 1.1 x 0.9 | rooftop AC unit with fan grille | open panel, bird nest | roof |
| roof_antenna | 1.3 x 5.0 x 1.3 | TV mast with guy wires and red tip lamp | none | roof |
| water_tank_roof | 1.9 x 3.6 x 1.9 | wooden roof water tank on a steel stand with ladder | none | roof |
| deck_chair | 0.6 x 0.9 x 1.0 | striped canvas deck chair + newspaper | "guards only, this never happened" | roof |
| bus_shelter | 2.7 x 2.5 x 1.3 | glass and steel shelter with lit ad panel and bench | gala ad | street |
| poster_pillar | 1.2 x 3.0 x 1.2 | Morris column plastered with flyers | gala / MISSING hero / WANTED fun | street |
| food_cart | 1.6 x 2.2 x 1.0 | hot-dog cart with striped awning | "hot dogs $9 (borrowed sausages)" | street |
| facade_posters | 0.6 x 0.9 each | six flyer textures (gala, missing hero, wanted fun) | see text in `level01_story_street.gd` | street |
| searchlight | 0.8 x 2.0 x 0.8 | tripod searchlight | none | street |
| red_carpet | 2.4 x 0.02 x 4.0 | red runner with gold edge | none | street |

Priority for the first GPT batch: forklift, buffet_table, banner, bunk_bed, deposit_wall, monitor_desk, food_cart, bus_shelter, patio_set, gala_cake.
