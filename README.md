# Towlie’s Adventure

Towlie has taken a break from drying Charlie and headed off to Desert Dunes. In this first prototype he can explore a small stretch of sand, jump and wave.

![Towlie in the playable Godot scene](previews/dunes.png)

## Play on macOS

Double-click **Play Towlie.command** in Finder. The launcher uses the installed copy of Godot 4.8 and imports the assets on first launch. Alternatively, import `game/project.godot` in Godot and press **F5**. Blender is only needed for editing the model.

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move | WASD or arrow keys | Left stick |
| Run | Hold Shift while moving | Left shoulder |
| Jump | Space | A |
| Wave | E | Y |
| Look around | Click the game and move the mouse, or pan with two fingers | Right stick |
| Zoom | Scroll wheel | |
| Reset position and camera | R | Back / View |
| Release the mouse | Escape | |

Move towards the camera to see Towlie’s face. The sand continues into the distance beyond a 36 metre playable radius. There are no objectives, enemies or hazards in this test.

## Desert Dunes

[Watch Towlie leave a trail in the sand](previews/sand.mp4). Each step leaves a rounded footprint that fades over 14 seconds. Running kicks grains back from the heels and landing sends a small puff out from both feet. Press **R** to clear the trail.

The [sand shader](game/sand.gdshader) adds wind ripples, patches of fine grains and scattered flecks. The [trail](game/sand_trail.gd) projects shaded prints onto the dunes without changing collision geometry and reuses a fixed pool of [sand particles](game/sand_spray.gdshader).

## Character

![Front, angled, side and rear views of the Blender model](previews/turnaround.png)

- [Blender master](art/Towlie.blend) contains the character, 44-bone rig, packed textures and separate portrait studio. Render with F12 to see the fine cotton tufts. The tufts are disabled in the editing viewport.
- [Game model](game/character/Towlie.glb) contains the skinned meshes and embedded textures. Godot extracts the textures on import. The [outer and inner towels](art/drape.py) have their own stitched edges. The inner towel doubles back beneath the crown and opens out around the arms and at the lower hem. The rig controls the drape during movement.
- [Towlie’s smile](art/smile.py) is a recess in the outer cloth with a curved lining and a separate domed tongue. It holds a fixed expression. See the [in-game close-up](previews/smile.png).
- [Godot’s cotton material](game/character/terry.gdshader) uses a [yarn relief map](game/character/pile.png) and thin layers of raised pile on the animated meshes. [The material setup](game/character/cloth.gd) keeps the stitched edges and woven band free of fluff. Open the [Godot project](game/project.godot) to see this effect in motion.
- [Animation](game/character/pose.gd) drives the rig in Godot. The GLB contains the rest pose without baked animation clips.
- [Watch the hem in motion](previews/motion.mp4). The [cloth animation](game/character/hem_motion.gd) uses 30 joints across the front and back panels. Each step lifts the cloth near the moving leg. The corners trail through turns, flare on descent and settle after landing. Joint limits approximate contact with the legs.
- [Studio portrait](previews/portrait.png) and [wave](previews/hello.png) show the Blender render. [Wave](previews/wave.png) and [run](previews/run.png) show the real-time version. See the [cotton close-up](previews/fabric.png), [side view](previews/profile.png) and [stitched fold](previews/seam.png) for detail.
- The [game pitch](GAME_PITCH.md) covers the broader story and planned abilities.

## Development

Run these commands from the repository root. Remove `--headless` on the playtest and fabric commands to refresh the game screenshots.

- The Blender test checks the geometry for open edges and samples lines of sight across the upper folds from both sides.
- The playtest checks the starting position, a run, a jump, a landing on a dune and a reset.
- The fabric test checks the cotton, stitched edges, mouth depth and tongue in the imported game model.
- The hem test measures corner movement at a walk, a run and during a standing jump, then checks that the cloth settles.
- The sand test checks footfalls on slopes, spray during runs and landings, gaps during jumps, fading, pool reuse and reset.

```sh
blender -b art/Towlie.blend --python-exit-code 1 -P art/check_folds.py
godot --headless --path game --import
godot --headless --path game --fixed-fps 60 --script res://tests/playtest.gd --quit-after 400
godot --headless --path game --fixed-fps 60 --script res://tests/fabric.gd --quit-after 120
godot --headless --path game --fixed-fps 60 --script res://tests/hem.gd --quit-after 120
godot --headless --path game --fixed-fps 60 --script res://tests/sand.gd --quit-after 400
```

The Blender generator uses Blender 5.3.1 and its bundled Python packages. **Rebuilding overwrites the Blender master, game model, yarn relief map and selected renders.** Save any hand edits separately first. Keep the turnaround last because it rearranges the studio after saving the model.

```sh
VIEWS=hello,portrait,turnaround SIZE=1120 SAMPLES=14 blender -b --factory-startup --python-exit-code 1 --python art/build.py
```
