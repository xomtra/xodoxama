import json, sys
src, dst, SCALE, title, blend = sys.argv[1], sys.argv[2], float(sys.argv[3]), sys.argv[4], sys.argv[5]
d = json.load(open(src))
# Blender (x, y back, z up; face toward -y) -> Roblox (-x, z, y): face toward -Z; a rotation, so winding stays.
def conv(x, y, z): return (-x * SCALE, z * SCALE, y * SCALE)
P = [conv(*p) for p in d["v"]]
mn = [min(p[i] for p in P) for i in range(3)]; mx = [max(p[i] for p in P) for i in range(3)]
c = [(mn[i] + mx[i]) / 2 for i in range(3)]; size = [mx[i] - mn[i] for i in range(3)]
q = lambda f: str(int(round(f * 100)))
verts = " ".join(" ".join(q(p[i] - c[i]) for i in range(3)) for p in P)
pal, idx = [], []
for col in d["c"]:
    k = tuple(min(255, int(round(x * 255 / 6) * 6)) for x in col)
    if k not in pal: pal.append(k)
    idx.append(pal.index(k))
tris = " ".join(f"{a} {b} {e}" for a, b, e in d["t"])
# Skeleton: bone pivots in the same centred stud space; skin = "first second weight" per vertex,
# 0-based bone indices and the first bone's weight in percent (the second gets the rest).
bones = []
for b in d["bones"]:
    p = conv(*b["pivot"])
    bones.append(f'\t\t{{ name = "{b["name"]}", pivot = Vector3.new({p[0]-c[0]:.2f}, {p[1]-c[1]:.2f}, {p[2]-c[2]:.2f}) }},')
skin = " ".join(f"{a} {b} {int(round(w * 100))}" for a, b, w in d["s"])
glows = []
for g in d["glows"]:
    p = conv(*g["center"]); sx, sy, sz = g["size"]
    col = tuple(int(x * 255) for x in g["color"])
    glows.append(
        f"\t\t{{\n\t\t\toffset = Vector3.new({p[0]-c[0]:.2f}, {p[1]-c[1]:.2f}, {p[2]-c[2]:.2f}),\n"
        f"\t\t\tsize = Vector3.new({sx*SCALE:.2f}, {sz*SCALE:.2f}, {sy*SCALE:.2f}),\n"
        f"\t\t\tcolor = Color3.fromRGB({col[0]}, {col[1]}, {col[2]}),\n\t\t\tbone = {g['bone']},\n\t\t}},")
palette = "\n".join(f"\t\tColor3.fromRGB({a}, {b}, {e})," for a, b, e in pal)
glow_block = ("\tglows = {\n" + "\n".join(glows) + "\n\t},\n") if glows else "\tglows = {},\n"
out = f'''--!strict
-- GENERATED from art/creatures/{blend} by art/creatures/export.py and tolua.py. Do not edit by hand.
-- {title}: smooth body as raw mesh data, built into an EditableMesh on the client (client/Creatures.luau).
-- Units are studs, centred on the bounding box, -Z is the front. verts: "x y z" in hundredths of a stud;
-- tris: 0-based vertex indices, counterclockwise; colors: 0-based palette index per vertex;
-- bones: joints the arms and legs swing around (client/CreatureRig.luau); skin: "bone bone weight%" per vertex.
local MeshTypes = require(script.Parent.MeshTypes)

local data: MeshTypes.MeshData = {{
	size = Vector3.new({size[0]:.2f}, {size[1]:.2f}, {size[2]:.2f}),
	palette = {{
{palette}
	}},
{glow_block}	bones = {{
{chr(10).join(bones)}
	}},
	verts = "{verts}",
	colors = "{" ".join(map(str, idx))}",
	tris = "{tris}",
	skin = "{skin}",
}}

return data
'''
open(dst, "w").write(out)
print(title, "size", [round(x, 1) for x in size], "pal", len(pal), "KB", len(out) // 1024)
