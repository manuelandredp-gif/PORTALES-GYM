ESTADO 2026-10-29: generador esquemático retirado de la entrega móvil.
El usuario eligió grabaciones propias de Portales Gym. Los seis MP4 de
muñecos se retiraron de assets y el manifiesto publicado quedó vacío.
Este código se conserva solo como referencia histórica reproducible.

PORTALES GYM — ORIGINAL SCHEMATIC MOVEMENT LOOPS

Six 6-second chapters: pectoral fly, reverse fly, shoulder press, hip abduction,
hip adduction, preacher-style machine biceps curl. Fixed camera, neutral mannequin,
no audio, no prescribed loads. These are schematic movement demonstrations, not
the exact Active Life model or a certification of equipment condition.

The two provisional squat machines are deliberately absent from the app catalog.
Unused draft squat geometry in movements.js is not rendered: the chapter index
is capped at 5 and the root/timeline duration is 36 seconds.

Recreate in a separate HyperFrames project with CLI 0.8.209:
1. Run npx hyperframes init <empty-output-directory>.
2. Place movements.js and poses.js in assets/ and use index.template as index.html.
3. Download three.module.js and three.core.js from three@0.181.2/build/,
   plus gsap.min.js from gsap@3.14.2/dist/, into assets/.
4. Inline movements.js in the HTML module script before checking; change its
   imports from './three.module.js' and './poses.js' to './assets/three.module.js'
   and './assets/poses.js'.
5. Run hyperframes check --json, inspect snapshots at 1, 3, 8, 14, 20, 26, 32,
   then preview --background and render --quality delivery --output master.mp4.
6. Export six chapters with ffmpeg: seek i*6 seconds, duration 6, scale 720:480,
   libx264 CRF 25, yuv420p, no audio, movflags +faststart. Verify via ffprobe.

App files: portales_gym/assets/videos/machines/*.mp4.
Manifest: RECURSOS_ANIMACIONES_MAQUINAS.json (hashes, dimensions, method).
GIF preview copies are delivery artifacts, not duplicated in the application.
The generated MP4 content is original. Three.js/GSAP/HyperFrames are render tools,
not additional Flutter dependencies. No third-party tutorial footage was copied.

Verification: check_poses.mjs samples 101 phases on both sides of all six loops:
4,848 limb-length invariants, finite joints, no hand crossings. HyperFrames check
passed; start/mid/end decoded delivery frames reviewed. MP4 files total 206,034
bytes. These are movement diagrams, not photorealistic footage or exact models.
