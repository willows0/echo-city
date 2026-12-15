# Asset grafici — Echo City
Tutti i modelli esterni selezionati sono di **vinish.dev** (https://vinish.dev/free-3d-models/), licenza **CC BY 4.0** https://creativecommons.org/licenses/by/4.0/ .
- Man in Hoodie, Woman in Denim Jacket, Older Man in Cardigan: https://vinish.dev/free-3d-models/casual-people
- Apartment Block 01, Apartment Block 02, Fire Hydrant: https://vinish.dev/free-3d-models/city-kit
Gli edifici sono scalati e ruotati per la mappa, le clip hanno velocità adattata. I modelli non sono dichiarati fotorealistici o motion capture. Le risorse sono scaricate al momento della build, con verifica della struttura GLB; in caso di indisponibilità si usa il modello procedurale di riserva. Nessuna risorsa di armi o combattimento.

V0.1.6: Executive Sedan and Hot Hatchback (https://vinish.dev/free-3d-models/realistic-cars), Young Staked Tree (https://vinish.dev/free-3d-models/trees). Vinish.dev, CC BY 4.0; scaled/rotated for the game.

V0.1.7: ambientCG CC0 — Asphalt001, PavingStones011, Concrete012 (https://ambientcg.com/). Maps: color, normal GL, roughness. Skyline and street details original procedural geometry.

V0.1.8: optional civilian protagonist generated using Ara 3D Gen 0.28.0 (MIT; https://github.com/olatunde85/3d-gen), MakeHuman CC0 character data and CMU Graphics Lab motion capture as documented at https://ara3dgen.com/docs/cli/. Only idle, walk and run exported; no weapons or combat. Model generation and animation compatibility must be verified by build logs. Previous protagonist remains as fallback.

V0.2.4: CharacterCreator by Kasper Olesen (https://github.com/kblood/CharacterCreator), pinned e41b9b4368fe923ea2d83e4e635b898ce233d815. Exported art and procedural animations CC0-1.0, MakeHuman/MPFB core assets CC0. Source tools GPL-3.0-or-later are used only during build, not bundled in the game. License notes: https://github.com/kblood/CharacterCreator/blob/e41b9b4368fe923ea2d83e4e635b898ce233d815/LICENSE-NOTES.md.

V0.3.0: CMU Graphics Lab Motion Capture Database, trial 35_17 run/jog; BVH conversion by Bruce Hahne, source https://github.com/una-dinosauria/cmu-mocap/tree/09a07f54f3bbb58797325f009282d0b2048a2871/data/035. The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217. Used as input to hybrid upper-body run animation; not resold as data.

Candidate review (separate from gameplay): Rigged T-Pose Human Male w 50 Face Blendshapes by Mike Alger, CC BY 4.0, https://sketchfab.com/3d-models/rigged-t-pose-human-male-w-50-face-blendshapes-cc7e4596bcd145208a6992c757854c07 . Adapted asset files CEO.gltf, CEO.bin and MikeAlger_Texture.jpg from https://github.com/Eibriel/RobotAnomaly/tree/07509b4b98f9c0ed3fac729672ffdc6beba62d9a/objects (credit Eibriel for adaptation). Repacked GLB and kept only standing source pose; this adaptation does not include original face morphs. CMU 35_01 and 35_17 BVH conversion by Bruce Hahne, same dataset credit above, full-body experimental direction retarget in preview only.

Review face V2: original local eyelid vertex displacement and micro gaze/head animation applied to the adapted Mike Alger scan; does not restore the source facial morphs.

Review V2.2: local anatomical wrist and finger rotations and modest forward torso correction applied to CMU retargeting. The photographic scan is unchanged; preview only, not production foot locking.

Review V2.3: source foot pitch retargeted relative to the neutral photographic shoe pose; limited dorsiflexion and sampled skinned sole grounding. Preview only, not full production foot locking.
