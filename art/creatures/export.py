# usage: python export.py build_script.py out.json  (run with Blender's bpy)
# Builds the creature with the build script (up to its floor/lights), then dumps a game-ready mesh:
# triangles, per-vertex colours (procedural skins get noise between two colours), glowing parts and a
# simple skeleton for swinging arms and legs (bones + per-vertex skin weights, see skeleton() below).
import sys, json, math, random, bpy, mathutils
import bmesh
src, out = sys.argv[1], sys.argv[2]
s = open(src).read()
for marker in ("# floor", "bpy.ops.mesh.primitive_plane_add(size=20"):
    if marker in s:
        s = s[: s.index(marker)]
        break
ns = {"__name__": "build"}
exec(compile(s, src, "exec"), ns)
scene = bpy.context.scene
PROC = {  # procedural materials -> (dark, light, noise stretch) in sRGB 0..1
    "skin": ((0.16, 0.17, 0.16), (0.33, 0.35, 0.29), (6, 6, 6)),
    "hide": ((0.12, 0.09, 0.08), (0.25, 0.2, 0.16), (14, 14, 14)),
    "bark": ((0.17, 0.16, 0.07), (0.45, 0.42, 0.22), (14, 14, 2.5)),
    "stin": ((0.03, 0.03, 0.05), (0.11, 0.11, 0.17), (6, 6, 6)),  # Můra's shadow
    "wood": ((0.2, 0.11, 0.05), (0.45, 0.27, 0.13), (3, 3, 12)),  # Hromotluk's club
    "fur": ((0.42, 0.17, 0.05), (0.66, 0.32, 0.12), (18, 18, 6)),  # the dog's shaggy coat
}
BODY_TRIS, PART_TRIS = 2600, 160
BODIES = ("Creature", "Brute", "Hejkal", "Pes", "Kocka")  # the Skin-modifier body object of each build script
def srgb(c):
    return tuple(max(0.0, min(1.0, x)) ** (1 / 2.2) for x in c[:3])
def base_color(m):
    b = m.node_tree.nodes.get("Principled BSDF")
    return srgb(b.inputs["Base Color"].default_value), b.inputs["Emission Strength"].default_value


# ---- skeleton ----
# The build scripts shape each body with a Skin modifier over a graph of named joints
# (sh/el/wr = shoulder/elbow/wrist, hip/kn = hip/knee, suffix L/R). Every graph edge belongs to one bone:
# an edge leaving a shoulder is the upper arm, one leaving an elbow the forearm (hand and fingers come
# along), hip = thigh, knee = shin (foot and toes come along); the rest is the body.
def skeleton():
    raw = ns.get("names") or {k: v[0] for k, v in ns["verts"].items()}
    joints = {i: n for n, i in raw.items()}
    order, edges = ns["order"], ns["edges"]
    kinds = (("sh", "upperArm"), ("el", "lowerArm"), ("hip", "upperLeg"), ("kn", "lowerLeg"),
             ("mn", "mane"), ("wg", "wing"))  # mane/wing: strands of a flyer (mura.py)
    bones = [{"name": "body", "pivot": list(order[raw["pelvis"]][0])}]
    def bone_of(joint):
        n = joints[joint]
        if n == "tail":  # one bone for the whole tail, wagged from its root (pes.py, kocka.py)
            for i, b in enumerate(bones):
                if b["name"] == "tail":
                    return i
            bones.append({"name": "tail", "pivot": list(order[joint][0])})
            return len(bones) - 1
        for prefix, kind in kinds:
            if n.startswith(prefix) and n[-1] in "LR" and n[len(prefix):-1] == "":
                name = kind + n[-1]
                for i, b in enumerate(bones):
                    if b["name"] == name:
                        return i
                bones.append({"name": name, "pivot": list(order[joint][0])})
                return len(bones) - 1
        return None
    adj = {}
    for a, b in edges:
        adj.setdefault(a, []).append(b); adj.setdefault(b, []).append(a)
    segs, seen, stack = [], {raw["pelvis"]}, [(raw["pelvis"], 0)]
    while stack:  # walk out from the pelvis; a bone starts at its joint and carries on downstream
        a, owner = stack.pop()
        own = bone_of(a)
        owner = own if own is not None else owner
        for b in adj.get(a, []):
            if b not in seen:
                seen.add(b)
                segs.append((order[a][0], order[b][0], max(order[a][1]), max(order[b][1]), owner))
                stack.append((b, owner))
    return bones, segs
BONES, SEGS = skeleton()
SEG_A = [mathutils.Vector(s[0]) for s in SEGS]
SEG_B = [mathutils.Vector(s[1]) for s in SEGS]
def bone_scores(p):
    """Distance to each bone's nearest segment, in units of the local skin radius."""
    best = {}
    for i, (a, b) in enumerate(zip(SEG_A, SEG_B)):
        ab = b - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
        r = SEGS[i][2] + (SEGS[i][3] - SEGS[i][2]) * t
        d = (p - (a + ab * t)).length / max(r, 0.02)
        o = SEGS[i][4]
        if o not in best or d < best[o]:
            best[o] = d
    return best
def skin_weights(p):
    """Two bones and the first one's weight: smooth blend near joints, one bone elsewhere."""
    sc = sorted(bone_scores(p).items(), key=lambda kv: kv[1])
    if len(sc) == 1:
        return (sc[0][0], sc[0][0], 1.0)
    (b1, d1), (b2, d2) = sc[0], sc[1]
    w2 = math.exp(-(d2 - d1) * 5.0)  # equal distance -> half and half
    return (b1, b2, 1.0 / (1.0 + w2))
def nearest_bone(p):
    sc = bone_scores(p)
    return min(sc, key=sc.get)

V, C, T, S, glows = [], [], [], [], []
random.seed(11)
dg = bpy.context.evaluated_depsgraph_get()
for o in [o for o in scene.objects if o.type == "MESH"]:
    m = o.data.materials[0] if o.data.materials else None
    name = m.name if m else ""
    if m and name not in PROC:
        col, emit = base_color(m)
        if emit > 0.5:
            c0 = o.matrix_world.translation
            glows.append({"center": list(c0), "size": list(o.dimensions), "color": col, "bone": nearest_bone(c0)})
            continue
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    me.transform(o.matrix_world)
    target = BODY_TRIS if o.name in BODIES else PART_TRIS
    tmp = bpy.data.objects.new("tmp", me)
    scene.collection.objects.link(tmp)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    if len(me.polygons) > target:
        dm = tmp.modifiers.new("dec", "DECIMATE"); dm.ratio = target / len(me.polygons)
        me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces)
    base = len(V)
    body_part = o.name in BODIES
    if not body_part:  # a stuck-on part (spike, cuff, beard strand) moves whole with the bone most of it is on
        votes = {}
        for vv in bm.verts:
            k = nearest_bone(vv.co.copy()); votes[k] = votes.get(k, 0) + 1
        rigid = max(votes, key=votes.get)
        if o.get("bone"):  # the build script pins a held prop to a bone (Hromotluk's club: lowerArmR)
            rigid = [b["name"] for b in BONES].index(o["bone"])
    for vv in bm.verts:
        p = vv.co
        V.append((p.x, p.y, p.z))
        S.append(skin_weights(p.copy()) if body_part else (rigid, rigid, 1.0))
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
print("V", len(V), "T", len(T), "glows", len(glows), "bones", [b["name"] for b in BONES])
json.dump({"v": V, "c": C, "t": T, "s": S, "bones": BONES, "glows": glows}, open(out, "w"))
