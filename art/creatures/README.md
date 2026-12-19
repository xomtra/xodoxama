# Creature source models

Own designs, built by script in Blender (Python `bpy` 5.x).

- `stinozrout.py`, `hromotluk.py`, `hejkal.py` build the creature and render a preview
  (the approved renders are in the project files, `navrhy/postavy/`). They write the render to `/tmp/...`; change `scene.render.filepath` if needed.
- `export.py` runs a build script up to its floor/lights and dumps a game mesh as JSON:
  decimated triangles, per-vertex colours (procedural skins become noise between two colours)
  and glowing parts (eyes, mouth) as separate spheres.
  It also writes a skeleton for the walk animation: the joints named `sh`/`el` (shoulder, elbow) and
  `hip`/`kn` (hip, knee) with suffix `L`/`R` in the build script's Skin graph become the bones
  `upperArmL`, `lowerArmL`, `upperLegL`, `lowerLegL`, … plus `body`. Each body vertex is weighted to its
  nearest one or two bones (blended near joints); stuck-on parts (spikes, beard strands) move whole
  with the bone most of their vertices are near. A new creature gets limbs just by using those names.
- `tolua.py` turns the JSON into `src/shared/Visuals/Creatures/<Name>Mesh.luau`.

```sh
python -I export.py stinozrout.py /tmp/stinozrout.json
python3 tolua.py /tmp/stinozrout.json ../../src/shared/Visuals/Creatures/StinozroutMesh.luau 3.6 Stínožrout stinozrout.py
stylua ../../src/shared/Visuals/Creatures
```

To check a pose without the game: `python preview_pose.py /tmp/hejkal.json /tmp/walk.png` (needs numpy and
matplotlib) draws the creature from the side and the front in four moments of the walk. The walk itself
is `src/shared/Logic/Gait.luau`; the client side is `src/client/CreatureRig.luau`.

Scales used: Stínožrout 3.6, Hromotluk 3.2, Hejkal 3.0, Můra 3.2, Pes 3.0, Kočka 3.0 (studs per Blender unit).

`pes.py` and `kocka.py` (the dog and the cat, MD's own drawing) render their preview on a sunny meadow
with black outlines from `meadow.py`: `python -I pes.py -- out.png`. A joint named exactly `tail`
becomes one `tail` bone for the whole tail, which `Gait.pose` wags side to side.

`mura.py` (Můra, the flyer) also renders the presentation images on its own:
`python mura.py -- let out.png [model.glb]` or `-- nese out.png` (holding a blocky player). Run by
`export.py` it makes lighter strands for the game and adds `mn`/`wg` joints (mane, wings) that only
steer the strands; they become the bones `maneL/R` and `wingL/R` flapped by `Gait.fly`.
