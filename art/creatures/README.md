# Creature source models

Own designs, built by script in Blender (Python `bpy` 5.x).

- `stinozrout.py`, `hromotluk.py`, `hejkal.py` build the creature and render a preview
  (the approved renders are in the project files, `navrhy/postavy/`). They write the render to `/tmp/...`; change `scene.render.filepath` if needed.
- `export.py` runs a build script up to its floor/lights and dumps a game mesh as JSON:
  decimated triangles, per-vertex colours (procedural skins become noise between two colours)
  and glowing parts (eyes, mouth) as separate spheres.
- `tolua.py` turns the JSON into `src/shared/Visuals/Creatures/<Name>Mesh.luau`.

```sh
python -I export.py stinozrout.py /tmp/stinozrout.json
python3 tolua.py /tmp/stinozrout.json ../../src/shared/Visuals/Creatures/StinozroutMesh.luau 3.6 Stínožrout stinozrout.py
stylua ../../src/shared/Visuals/Creatures
```

Scales used: Stínožrout 3.6, Hromotluk 3.2, Hejkal 3.0 (studs per Blender unit).
