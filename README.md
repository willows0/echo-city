# ECHO CITY — I segreti della metropoli

**Versione 0.1.3 · prototipo 3D narrativo per Android, offline**

Un messaggio sconosciuto conduce il protagonista alla scoperta di un archivio urbano dimenticato. Il gioco è privo di armi, combattimenti e violenza. La progressione avviene attraverso esplorazione, dialoghi e un enigma.

## Avvio in Godot

1. Installa Godot 4.4.1 o una versione 4.x compatibile (edizione standard, non .NET).
2. Estrai l'intera cartella, quindi importa `project.godot` dal Project Manager.
3. Premi F6 con la scena `scenes/main.tscn` aperta, oppure F5 per avviare il progetto.

### Comandi

- Android, orizzontale: trascina nella zona inferiore sinistra per camminare, trascina a destra per ruotare la visuale. Tocca Corri, Telefono e Interagisci. Il simbolo dorato indica la missione; la barra indica distanza e direzione.
- Desktop: WASD o frecce; Shift per correre; tasto destro del mouse e trascinamento per la visuale; E per interagire; M per il telefono.
- L'avanzamento viene salvato in `user://echo_city_v1.json` dopo ciascuna missione e periodicamente, nonché alla sospensione/chiusura. Per azzerare la demo, cancella i dati dell'app o quel file.

## Esportazione Android

In Godot installa i template di esportazione della stessa versione del motore. Configura Android SDK e OpenJDK compatibili in Editor Settings > Export > Android, seguendo la documentazione della versione utilizzata. Aggiungi un preset Android in Project > Export; imposta un package ID univoco (ad esempio `it.echocity.game`, provvisorio), usa orientamento orizzontale e genera un APK debug per il primo test. Per Google Play usa AAB release, firma di produzione e verifica i requisiti Play correnti. Non inserire chiavi o password nel repository.

Documentazione: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html

## Contenuto della demo

- Un quartiere urbano 3D generato dal codice, geometrie procedurali provvisorie, facciate con finestre, asfalto, marciapiedi e collisioni.
- Personaggio in terza persona, movimento, corsa e camera orbitale.
- Quattro missioni sequenziali: Il messaggio misterioso, La fotografia, Una città dimenticata, Il codice Aurora.
- Tre interlocutori e un terminale con enigma, telefono virtuale, indicatore della missione, salvataggio locale e ciclo luminoso giorno/notte.
- Esplorazione libera dopo il capitolo 1. Nessun server o servizio esterno.

## Limiti attuali e prossimi passi

La grafica è provvisoria, gli NPC sono statici e i personaggi sono modelli procedurali provvisori, non fotorealistici e gli edifici non hanno interni. Non sono ancora implementati traffico, veicoli guidabili, trasporti, audio, animazioni scheletriche, arredamento, meteo o l'intera storia. Non è stato eseguito il motore Godot in questo ambiente: la compilazione, i controlli multitouch e le prestazioni su Android devono essere verificati. Non è incluso un APK.

Prossimo obiettivo: test su Android, sostituzione delle geometrie provvisorie con asset originali/appropriatamente licenziati, NPC animati, stazione esplorabile e secondo capitolo.

## Struttura

- `project.godot`: configurazione del motore.
- `scenes/main.tscn`: scena principale.
- `scripts/city.gd`: ambiente, missioni, HUD e salvataggio.
- `scripts/player.gd`: personaggio, camera e controlli.
- `icon.svg`: icona provvisoria originale.

## Direzione artistica realistica
Vedi `ART_DIRECTION.md`. Questa revisione introduce cielo procedurale, materiali differenziati, finestre in MultiMesh, figure con proporzioni umane e movimento rudimentale delle gambe e braccia. Il realismo finale richiede modelli e texture di produzione. `scripts/human.gd` contiene la figura procedurale condivisa.

## V0.1.3
Camera esplicita con controllo delle collisioni, recupero caduta, rendering web semplificato (senza ombre dinamiche), formato adattivo, veicoli parcheggiati e arredo urbano. Non ancora verificato su Android; asset ancora procedurali.

## V0.1.4
Andatura procedurale con ginocchia, caviglie e gomiti articolati, fase guidata dalla distanza percorsa, transizioni graduali e NPC in movimento. Superfici procedurali con shader per asfalto, pavimentazione e facciate; vetrine, semafori, cordoli e arredo urbano. Non sono ancora asset umani acquisiti da motion capture né modelli fotorealistici. Collaudo visivo Android necessario.

## V0.1.5 — asset 3D
Prima di importare il progetto in Godot eseguire `python fetch_assets.py`. La build web lo fa automaticamente. Modelli GLB con rig e clip Idle/Walk/Run e facciate texturizzate vengono integrati se disponibili. La demo conserva le geometrie precedenti come fallback se la fonte non risponde. Crediti nel telefono e in ASSET_CREDITS.md. Clip fornite dall'autore, non motion capture verificato. Prestazioni e resa su Android da verificare.

## V0.1.6
Camera più vicina e smorzata, correzione orientamento osservata nella foto, NPC missione ai bordi e con collisioni, pedoni che si fermano davanti al giocatore, più edifici texturizzati, tre auto parcheggiate dettagliate, alberi GLB, cielo con nuvole e ombre di contatto. Risorse scaricate durante la build; nessuna guida o traffico dinamico in questa revisione. Da verificare visivamente e per prestazioni su Android.

## V0.1.7 — PBR urban materials
Added optional ambientCG CC0 surface maps (1K JPG) for asphalt, paving and stone. The build downloads them with `python fetch_surfaces.py`; procedural fallback remains if unavailable. Added batched distant facades, roof structures, garden plaza and road hardware, adjusted lighting and camera. Browser remains Compatibility renderer; native Android and high-detail characters require separate testing and production assets.

## V0.1.8 — character pipeline and rendering refinement
Optional realistic civilian hero generation via pinned Ara3D CLI (`python generate_hero.py`, requires Node 20+ and network). GLB validation checks the mesh, rig, locomotion clips and absence of weapon meshes. Fallback preserves the earlier hero. Added camera recenter button, initial rear view, smoother follow behavior, filtered surface textures and reduced normal strength. No changes to mission progress or saved game schema. Visual quality and generated avatar orientation still need device validation.

## V0.1.9
Movement refinement: joystick dead zone, slower walking speed, progressive starts/stops, animation hysteresis and distance-based playback rate. Optional SkeletonModifier3D narrows excessively wide ankle positions while preserving leg lengths; it activates only if both leg chains are recognized (ECHO_STANCE_CHAINS log). Added two slow decorative civilian cars that stop for pedestrians; no damage or driving interaction. Kept the original character outfit except removed optional carry accessory. Visible version label; gait and visuals require device testing.

## V0.2.0
Civilian female protagonist with everyday outfit, no weapons or props, high-detail mesh attempted first, medium-detail fallback. Ankle yaw correction uses toe/ball bone direction, independent from stance width, preserves heel lift and segment lengths. Logs report recognized toe chains and generated detail. Visual and performance tests on Android remain necessary.

## V0.2.1
Male Man in Hoodie model (Vinish.dev CC BY 4.0), optional Ara3D locomotion retargeting with the unmodified male model as fallback. Knee pole correction and ankle yaw correction; toggle run mode, increased running speed; reversed traffic-model heading based on user feedback. Device visual validation required; no weapons or combat.

## V0.2.2 — stabilization
Original male hoodie GLB and original clips restored, retarget and experimental IK disabled for that model (no verified toe bones), extended terrain beneath skyline, daylight, limited camera tilt. Build must exercise walking and running via a headless integration test. Test verifies transitions and speeds, not visual fidelity. Photorealistic male hoodie asset remains unresolved.

## V0.2.3
Restrict player to authored district; migrate out-of-district saved positions without resetting quests; add return-to-plaza phone action. Matte asphalt, shorter midday shadows. Optional `assets/urban/hero_scan.glb` supports a separately supplied licensed rigged photogrammetry asset with in-place idle/walk/run clips, +Y up, -Z forward, and metres. Do not publish a candidate until its appearance, animations, license and mobile performance are verified; no scan is bundled. The prior male hoodie model remains the fallback. The build integration test covers walk/run and district bounds, not photorealism.

## V0.2.4 — MakeHuman/MPFB (free)
Build-time browser export from pinned CharacterCreator e41b9b4368fe923ea2d83e4e635b898ce233d815. Male, charcoal hoodie with hood down, jeans, shoes and short hair. Baked body, hidden skin removed, 60fps idle/walk/run procedural clips, 1K textures, CC0 outputs. No paid API or Mixamo login. Build only adopts the export after GLB outfit/rig/texture checks and Godot walk/run integration test; old model is fallback if export is unavailable. Visual realism and device performance remain unverified.

## V0.2.5 — MakeHuman refinement
Keep the same rig and original authored foot-plant animation. Export textures up to 2048 px (no invented higher-resolution source details); read in-place motion speed from GLB extras and use it to synchronize playback with measured movement, accounting for character scale. Improve fabric/skin material roughness, lower camera, smooth transitions and test walk, run, return to idle. The build rejects missing MakeHuman or animation metadata to keep the current live deployment intact. No paid services. Device visual validation is still required.

## V0.2.6 — stance refinement
Patch pinned CharacterCreator analytic IK before baking: target idle toe span 18–23 cm, inward walk/run stance target, limited toe-yaw correction preserving pitch and toe-off, relaxed elbows. Validate actual idle foot span and yaw in Godot (0.12–0.29 m, <=15 degrees), require walk/run/idle transitions. Slightly darker skin tint and lower daylight exposure; shorten fullscreen label. Free CC0 asset generation, no paid API. Motion and photorealism still require device review. Previous live deployment remains if tests fail.

## V0.2.7 — character detail
Preserve verified MakeHuman stance and rig. Build-only GLB UV projection adds hoodie drawstring and pocket details plus a subtle knitted normal map; export original facial blink morphs and use a lightweight runtime blink. Validate actual texture detail, rig, blink targets, idle foot span and locomotion before deployment. No paid services. Approved photorealistic concept is a visual target, not a delivered photorealistic 3D scan.

## V0.2.8 — adult character
Subtle adult face and body morphs baked on MakeHuman; short04 hairstyle, darker denim and sneakers. Lower-face UV projection for subtle stubble shadow when the geometry matches, optional denim normal detail. Maintain the same rig, foot alignment, blink and locomotion tests. No paid services. Not a photorealistic scan; visual validation on device is required.

## V0.2.9 — relaxed jog
Keep CC0 MakeHuman rig. Bake relaxed finger curl, reduce exaggerated arm swing and heel recovery, smoother body motion, match 3.05 m/s jog to nominal clip, vector acceleration and braking on direction changes. Preserve gait phase on walk/run transitions. Add UV-based cloth relief and strengthen existing hair texture detail while preserving alpha. Existing facial morphs and stubble retained. All free; not motion capture or a photorealistic scan. Validate on device.

## V0.3.0 — hybrid motion capture
Build-time CMU 35_17 run recording, converted by Bruce Hahne, pinned source. Derive a periodic cycle and blend recorded upper arm/forearm/chest directions into the existing fitted MakeHuman run clip. Lower-body foot-contact IK remains procedural. No full-body capture or scan claim. Darker hoodie and back-hood UV relief/seam detail. Build requires real capture samples to be applied and the previous Godot tests to pass. Visual validation still required; no paid services.

## V0.3.1 — captured swing and hood geometry
Blend CMU recorded relative ankle trajectory into the airborne running phase (up to 65% residual, tapered at both contacts), preserving fitted stance IK and toe-off. Stronger recorded upper body blend. Add real outward geometry displacement to folded hood, up to 18 mm, retaining rig and texture UVs; require altered vertices and captured swing sample count before build. Existing face/hair remain MakeHuman assets, not a photorealistic scan. No paid services. Visual quality remains unverified.
