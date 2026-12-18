# usage: python export.py build_script.py out.json  (run with Blender's bpy)
# Builds the creature with the build script (up to its floor/lights), then dumps a game-ready mesh:
# triangles, per-vertex colours (procedural skins get noise between two colours) and glowing parts.
import sys, json, math, random, bpy, mathutils
import bmesh
src, out = sys.argv[1], sys.argv[2]
s = open(src).read()
for marker in ("# floor", "bpy.ops.mesh.primitive_plane_add(size=20"):
    if marker in s:
        s = s[: s.index(marker)]
        break
exec(compile(s, src, "exec"), {"__name__": "build"})
scene = bpy.context.scene
PROC = {  # procedural materials -> (dark, light, noise stretch) in sRGB 0..1
    "skin": ((0.16, 0.17, 0.16), (0.33, 0.35, 0.29), (6, 6, 6)),
    "hide": ((0.12, 0.09, 0.08), (0.25, 0.2, 0.16), (14, 14, 14)),
    "bark": ((0.17, 0.16, 0.07), (0.45, 0.42, 0.22), (14, 14, 2.5)),
}
BODY_TRIS, PART_TRIS = 2600, 160
def srgb(c):
    return tuple(max(0.0, min(1.0, x)) ** (1 / 2.2) for x in c[:3])
def base_color(m):
    b = m.node_tree.nodes.get("Principled BSDF")
    return srgb(b.inputs["Base Color"].default_value), b.inputs["Emission Strength"].default_value
V, C, T, glows = [], [], [], []
random.seed(11)
dg = bpy.context.evaluated_depsgraph_get()
for o in [o for o in scene.objects if o.type == "MESH"]:
    m = o.data.materials[0] if o.data.materials else None
    name = m.name if m else ""
    if m and name not in PROC:
        col, emit = base_color(m)
        if emit > 0.5:
            glows.append({"center": list(o.matrix_world.translation), "size": list(o.dimensions), "color": col})
            continue
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    me.transform(o.matrix_world)
    target = BODY_TRIS if o.name in ("Creature", "Brute", "Hejkal") else PART_TRIS
    tmp = bpy.data.objects.new("tmp", me)
    scene.collection.objects.link(tmp)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    if len(me.polygons) > target:
        dm = tmp.modifiers.new("dec", "DECIMATE"); dm.ratio = target / len(me.polygons)
        me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces)
    base = len(V)
    for vv in bm.verts:
        p = vv.co
        V.append((p.x, p.y, p.z))
        if name in PROC:
            dark, light, st = PROC[name]
            q = mathutils.Vector((p.x * st[0], p.y * st[1], p.z * st[2]))
            n = mathutils.noise.noise(q) * 0.5 + 0.5
            n2 = mathutils.noise.noise(q * 2.7) * 0.5 + 0.5
            t = max(0.0, min(1.0, (n * 0.7 + n2 * 0.3 - 0.3) / 0.45))
            C.append(tuple(dark[i] + (light[i] - dark[i]) * t for i in range(3)))
        else:
            col = base_color(m)[0] if m else (0.5, 0.5, 0.5)
            k = 0.85 + 0.15 * random.random()
            C.append(tuple(x * k for x in col))
    for f in bm.faces:
        T.append(tuple(base + v.index for v in f.verts))
    bm.free()
print("V", len(V), "T", len(T), "glows", len(glows))
json.dump({"v": V, "c": C, "t": T, "glows": glows}, open(out, "w"))
