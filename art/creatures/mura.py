# Můra – létající stínová postava (podle kresby MD, 2026-12-19)
# Render: python mura.py -- [let|nese] [vystup.png] [model.glb]   (Blender's bpy 5.x)
# Game mesh: python -I export.py mura.py /tmp/mura.json (export.py runs this up to the floor marker)
#   let  = letí s roztaženými drápy (výchozí)
#   nese = drží v drápech hráče (kostičková figurka jen pro ukázku)
import bpy, math, random, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
POSE = argv[0] if len(argv) > 0 else 'let'
OUT = argv[1] if len(argv) > 1 else '/tmp/mura.png'
GLB = argv[2] if len(argv) > 2 else ''
CARRY = POSE == 'nese'
GAME = __name__ == 'build'  # run by export.py: lighter strands so the game mesh stays small

random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
col = scene.collection

# ---------------- materiály ----------------
def shadow_mat():
    m = bpy.data.materials.new('stin'); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    noise = nt.nodes.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value = 6
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (0.004, 0.004, 0.007, 1)
    ramp.color_ramp.elements[1].color = (0.022, 0.02, 0.035, 1)
    nt.links.new(noise.outputs['Fac'], ramp.inputs['Fac'])
    nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 0.5
    b.inputs['Coat Weight'].default_value = 0.35
    b.inputs['Coat Roughness'].default_value = 0.25
    b.inputs['Sheen Weight'].default_value = 0.35
    b.inputs['Sheen Tint'].default_value = (0.45, 0.55, 0.9, 1)
    return m

def mat(name, color, rough=0.4, emit=None, strength=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = color
    b.inputs['Roughness'].default_value = rough
    if emit:
        b.inputs['Emission Color'].default_value = emit
        b.inputs['Emission Strength'].default_value = strength
    return m

SHADOW = shadow_mat()
CLAW = mat('drap', (0.05, 0.045, 0.04, 1), 0.25)
EYE = mat('oko', (0.6, 0.8, 1, 1), 0.2, (0.55, 0.8, 1.0, 1), 25)

def smooth(o):
    for p in o.data.polygons: p.use_smooth = True

# ---------------- tělo (Skin modifier) ----------------
def skin_object(name, pts, edges, sub_levels=2):
    me = bpy.data.meshes.new(name)
    me.from_pydata([p[0] for p in pts], edges, [])
    o = bpy.data.objects.new(name, me); col.objects.link(o)
    o.modifiers.new('skin', 'SKIN')
    for i, (_, r) in enumerate(pts):
        o.data.skin_vertices[0].data[i].radius = r
    o.data.skin_vertices[0].data[0].use_root = True
    s = o.modifiers.new('sub', 'SUBSURF'); s.levels = sub_levels; s.render_levels = sub_levels
    o.data.materials.append(SHADOW)
    return o

class Skel:
    def __init__(self): self.pts = []; self.idx = {}; self.edges = []
    def v(self, n, co, r):
        self.idx[n] = len(self.pts); self.pts.append((co, (r, r) if isinstance(r, float) else r))
    def e(self, a, b): self.edges.append((self.idx[a], self.idx[b]))

# vpřed = -Y, nahoru = +Z. Tělo je skloněné, hlava vpředu dole jako na kresbě.
S = Skel()
S.v('pelvis', (0, 0.75, 1.55), 0.34)
S.v('belly', (0, 0.25, 1.68), 0.42)
S.v('chest', (0, -0.25, 1.92), 0.46)
S.v('hump', (0, -0.15, 2.3), 0.36)
S.v('neck', (0, -0.62, 2.05), 0.3)
S.v('head', (0, -0.95, 2.05), 0.3)
S.v('hood', (0, -0.82, 2.38), 0.33)
S.v('tail', (0, 1.25, 1.62), 0.2)
S.v('tail2', (0, 1.7, 1.8), 0.07)
for a, b in [('pelvis', 'belly'), ('belly', 'chest'), ('chest', 'hump'), ('chest', 'neck'),
             ('neck', 'head'), ('head', 'hood'), ('pelvis', 'tail'), ('tail', 'tail2')]:
    S.e(a, b)

# nohy: chlupatá stehna, tenké ptačí běháky, drápy dopředu dolů
claw_roots = []
for sx, k in ((1, 'L'), (-1, 'R')):
    if CARRY:
        thigh, knee, ankle, foot = (0.24*sx, 0.1, 1.38), (0.3*sx, -0.1, 0.95), (0.3*sx, -0.2, 0.5), (0.3*sx, -0.22, 0.36)
    else:
        thigh, knee, ankle, foot = (0.24*sx, 0.15, 1.38), (0.28*sx, -0.2, 1.05), (0.27*sx, -0.48, 0.72), (0.27*sx, -0.62, 0.62)
    S.v('hip'+k, thigh, 0.2); S.v('kn'+k, knee, 0.12); S.v('an'+k, ankle, 0.065); S.v('ft'+k, foot, 0.075)
    S.e('belly', 'hip'+k); S.e('hip'+k, 'kn'+k); S.e('kn'+k, 'an'+k); S.e('an'+k, 'ft'+k)
    claw_roots.append((k, sx, Vector(foot)))

body = skin_object('Creature', S.pts, S.edges)  # export.py treats 'Creature' as the skinned body
tex = bpy.data.textures.new('hrboly', 'CLOUDS'); tex.noise_scale = 0.18
d = body.modifiers.new('dis', 'DISPLACE'); d.texture = tex; d.strength = 0.05

# zobák: dlouhý, zahnutý dolů, z boku zploštělý
B = Skel()
B.v('b0', (0, -1.1, 2.08), 0.15); B.v('b1', (0, -1.38, 2.0), 0.1)
B.v('b2', (0, -1.62, 1.86), 0.06); B.v('b3', (0, -1.78, 1.66), 0.025); B.v('b4', (0, -1.8, 1.55), 0.008)
for a, b in [('b0', 'b1'), ('b1', 'b2'), ('b2', 'b3'), ('b3', 'b4')]: B.e(a, b)
beak = skin_object('Mura_zobak', B.pts, B.edges)
beak.scale = (0.6, 1, 1)
# hřeben kápě nad očima
bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=(0, -1.0, 2.24), segments=24, ring_count=12)
brow = bpy.context.object; brow.name = 'Mura_kape'; brow.scale = (0.36, 0.22, 0.12)
brow.rotation_euler = (math.radians(-20), 0, 0); brow.data.materials.append(SHADOW); smooth(brow)

# oči: malé, studeně svítící
for sx in (1, -1):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.035, location=(0.19*sx, -1.12, 2.13), segments=12, ring_count=8)
    o = bpy.context.object; o.name = 'Mura_oko'; o.data.materials.append(EYE); smooth(o)
    l = bpy.data.lights.new('svit', 'POINT'); l.energy = 1.5; l.color = (0.6, 0.8, 1); l.shadow_soft_size = 0.02
    lo = bpy.data.objects.new('svit', l); lo.location = (0.24*sx, -1.2, 2.13); col.objects.link(lo)

# drápy: 3 dopředu, 1 dozadu; otevřené při letu, sevřené při nesení
def tube(name, pts, r0, r1, material, res=3):
    if GAME:
        res = 0
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'
    cu.bevel_depth = 1.0; cu.bevel_resolution = res; cu.use_fill_caps = True
    sp = cu.splines.new('POLY'); sp.points.add(len(pts) - 1)
    n = len(pts)
    for i, p in enumerate(pts):
        t = i / (n - 1)
        sp.points[i].co = (p.x, p.y, p.z, 1)
        sp.points[i].radius = r0 + (r1 - r0) * t
    o = bpy.data.objects.new(name, cu); col.objects.link(o)
    cu.materials.append(material)
    return o

def toe(root, direction, length, curl, side):
    # prst: segmenty s postupným ohybem dolů/dovnitř, na konci tmavý dráp
    pts = [root.copy()]; dirv = direction.normalized(); p = root.copy()
    axis = dirv.cross(Vector((0, 0, 1))).normalized() if abs(dirv.z) < 0.95 else Vector((1, 0, 0))
    for i in range(8):
        ang = curl * (i / 7)
        from mathutils import Matrix
        dv = (Matrix.Rotation(ang, 3, axis) @ dirv)
        p = p + dv * (length / 8); pts.append(p.copy())
    finger = tube('Mura_prst', pts[:6], 0.04, 0.025, SHADOW)
    claw = tube('Mura_drap', pts[5:], 0.026, 0.002, CLAW)
    return finger, claw

for k, sx, f in claw_roots:
    spread = [(-0.45, 0.0), (0.0, 0.0), (0.45, 0.0)]
    for a, _ in spread:
        if CARRY:
            dirv = Vector((math.sin(a)*0.8 - 0.35*sx, -0.35, -1)); curl = 1.9
        else:
            dirv = Vector((math.sin(a)*0.9, -math.cos(a), -0.55)); curl = 0.9
        toe(f, dirv, 0.42, curl, sx)
    back = Vector((0.0, 0.8, -0.5)) if not CARRY else Vector((-0.3*sx, 0.2, -1))
    toe(f, back, 0.26, 1.0 if not CARRY else 1.6, sx)

# chlupy na stehnech (krátké rozcuchané pramínky)
def strand(root, direction, length, r0, wobble, curl_end, n=34):
    if GAME:
        n = max(8, n // 2); r0 *= 1.25
    pts = []; dirv = direction.normalized()
    side = dirv.cross(Vector((0, 0, 1)))
    if side.length < 0.1: side = Vector((1, 0, 0))
    side.normalize()
    up = side.cross(dirv).normalized()
    ph = random.uniform(0, 6.28); freq = random.uniform(2.4, 4.0)
    for i in range(n):
        t = i / (n - 1)
        amp = wobble * t
        p = root + dirv * (length * t) + up * (math.sin(ph + t * freq * math.pi) * amp) + side * (math.cos(ph*0.7 + t*freq*2.2) * amp * 0.5)
        pts.append(p)
    # stočený konec
    if curl_end:
        last = pts[-1]; tang = (pts[-1] - pts[-2]).normalized()
        cr = random.uniform(0.05, 0.11); s = 1 if random.random() < 0.5 else -1
        center = last + up * cr * s
        start = math.atan2(-s, 0)
        steps = 5 if GAME else 9
        for j in range(1, steps + 1):
            a = j / steps * math.pi * 1.4
            off = (-(up * s) * math.cos(a) + tang * math.sin(a)) * cr * (1 - j / 14)
            pts.append(center + off)
    return tube('Mura_pramen', pts, r0, 0.004, SHADOW, res=2)

for k, sx, f in claw_roots:
    for i in range(10):
        root = Vector((0.26*sx + random.uniform(-0.08, 0.08), random.uniform(-0.05, 0.3), random.uniform(1.05, 1.4)))
        strand(root, Vector((0.25*sx, 0.6, -0.5)), random.uniform(0.25, 0.45), 0.03, 0.05, False, n=10)

# ---------------- vlající stínové prameny (kápě/křídla) ----------------
count = 0
def mane(nroots, yrange, zrange, xspread, direction, lrange, r0range, wob):
    global count
    for _ in range(nroots // 2 if GAME else nroots):
        x = random.uniform(-xspread, xspread)
        root = Vector((x, random.uniform(*yrange), random.uniform(*zrange)))
        dvec = Vector(direction) + Vector((x * 1.6, random.uniform(-0.1, 0.2), random.uniform(-0.35, 0.45)))
        strand(root, dvec, random.uniform(*lrange), random.uniform(*r0range), wob, random.random() < 0.75)
        count += 1

# hustá hříva z kápě a hřbetu dozadu
mane(30, (-0.95, -0.2), (2.1, 2.6), 0.34, (0, 0.8, 0.7), (1.2, 2.3), (0.1, 0.16), 0.24)
mane(30, (-0.4, 0.5), (1.9, 2.4), 0.36, (0, 1, 0.3), (1.3, 2.6), (0.1, 0.16), 0.26)
# „křídla“ – prameny rozevřené do stran
for sx in (1, -1):
    mane(16, (-0.4, 0.4), (1.9, 2.3), 0.05, (1.1*sx, 1.0, 0.3), (1.2, 2.2), (0.09, 0.14), 0.26)
# kratší kudrny nahoře (rozcuchaný okraj jako na kresbě)
mane(22, (-0.8, 0.3), (2.3, 2.6), 0.28, (0, 0.5, 1), (0.3, 0.7), (0.04, 0.07), 0.12)
# spodní cáry pod břichem
mane(20, (-0.2, 0.9), (1.3, 1.6), 0.32, (0, 0.8, -0.6), (0.5, 1.2), (0.06, 0.1), 0.2)
# prameny kolem obličeje dolů podél zobáku
mane(8, (-1.05, -0.8), (1.9, 2.2), 0.3, (0, 0.2, -1), (0.4, 0.8), (0.03, 0.05), 0.1)

# ---------------- kostra pro hru (export.py) ----------------
# The body's Skin graph plus a few extra joints that only steer the strands: 'mn' = the mane over the
# back, 'wg' = the strands spread to the sides like wings. Their strands flap and ripple in flight
# (Shared/Logic/Gait.luau fly). Hip/knee make the dangling legs swing.
names = dict(S.idx)
order = list(S.pts)
edges = list(S.edges)
def joint(n, co, r, parent):
    names[n] = len(order); order.append((co, (r, r))); edges.append((names[parent], names[n]))
for sx, k in ((1, 'L'), (-1, 'R')):
    joint('mn' + k, (0.16*sx, -0.55, 2.45), 0.2, 'hump'); joint('mnEnd' + k, (0.3*sx, 1.4, 2.9), 0.2, 'mn' + k)
    joint('wg' + k, (0.38*sx, -0.05, 2.15), 0.2, 'hump'); joint('wgEnd' + k, (1.8*sx, 1.2, 2.6), 0.2, 'wg' + k)
if GAME:  # export.py reads mesh objects only
    for o in list(col.objects):
        if o.type == 'CURVE':
            bpy.ops.object.select_all(action='DESELECT')
            o.select_set(True); bpy.context.view_layer.objects.active = o
            bpy.ops.object.convert(target='MESH')

# floor (export.py stops here)

# ---------------- ukázková figurka hráče (jen render „nese“) ----------------
if CARRY:
    shirt = mat('triko', (0.12, 0.35, 0.8, 1), 0.6)
    pants = mat('kalhoty', (0.25, 0.28, 0.3, 1), 0.7)
    skinm = mat('kuze', (0.95, 0.78, 0.2, 1), 0.6)
    def box(name, loc, size, m, rot=(0, 0, 0)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
        o = bpy.context.object; o.name = name; o.scale = size; o.rotation_euler = rot
        bev = o.modifiers.new('bev', 'BEVEL'); bev.width = 0.03; bev.segments = 3
        o.data.materials.append(m); smooth(o)
        return o
    pivot = bpy.data.objects.new('Hrac', None); col.objects.link(pivot)
    pivot.location = (0, -0.2, 0.12)
    parts = [
        box('trup', (0, 0, -0.33), (0.62, 0.32, 0.62), shirt),
        box('hlava', (0, 0, 0.12), (0.36, 0.36, 0.3), skinm),
        box('ruka_l', (0.45, -0.1, -0.33), (0.26, 0.26, 0.62), skinm, (math.radians(-30), math.radians(-8), 0)),
        box('ruka_p', (-0.45, -0.14, -0.3), (0.26, 0.26, 0.62), skinm, (math.radians(-40), math.radians(8), 0)),
        box('noha_l', (0.16, 0.05, -0.95), (0.29, 0.3, 0.64), pants, (math.radians(12), 0, 0)),
        box('noha_p', (-0.16, -0.05, -0.95), (0.29, 0.3, 0.64), pants, (math.radians(-10), 0, 0)),
    ]
    for p in parts: p.parent = pivot
    pivot.rotation_euler = (math.radians(-14), math.radians(4), 0)  # houpe se za letu

# ---------------- scéna: noc, měsíc za postavou ----------------
def light(kind, loc, energy, color, size=1.0, target=(0, 0, 1.8)):
    l = bpy.data.lights.new(kind, kind); l.energy = energy; l.color = color
    if kind == 'AREA': l.size = size
    o = bpy.data.objects.new(kind, l); o.location = loc; col.objects.link(o)
    dvec = Vector(target) - Vector(loc); o.rotation_euler = dvec.to_track_quat('-Z', 'Y').to_euler()
light('AREA', (-4.5, 2.5, 5.0), 2200, (0.62, 0.75, 1.0), 3)     # měsíc zezadu (kontra)
light('AREA', (-3.5, -3.5, 3.5), 700, (0.55, 0.68, 1.0), 2)     # druhá kontra zepředu
light('AREA', (5.0, -2.5, 3.0), 25, (0.5, 0.55, 0.9), 4)      # slabé dosvícení od kamery
light('AREA', (0, 0, 7), 40, (0.5, 0.6, 0.9), 5)

world = bpy.data.worlds.new('noc'); scene.world = world; world.use_nodes = True
nt = world.node_tree; bg = nt.nodes['Background']
grad = nt.nodes.new('ShaderNodeTexGradient'); mapn = nt.nodes.new('ShaderNodeMapping'); tc = nt.nodes.new('ShaderNodeTexCoord')
ramp = nt.nodes.new('ShaderNodeValToRGB')
ramp.color_ramp.elements[0].color = (0.012, 0.016, 0.035, 1)
ramp.color_ramp.elements[1].color = (0.09, 0.13, 0.22, 1)
mapn.inputs['Rotation'].default_value = (0, math.radians(90), 0)
nt.links.new(tc.outputs['Generated'], mapn.inputs['Vector']); nt.links.new(mapn.outputs['Vector'], grad.inputs['Vector'])
nt.links.new(grad.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], bg.inputs['Color'])
bg.inputs['Strength'].default_value = 1.0

# měsíc v pozadí
bpy.ops.mesh.primitive_uv_sphere_add(radius=2.6, location=(-24, 6.0, 11.5), segments=32, ring_count=16)
moon = bpy.context.object; moon.name = 'mesic'
moon.data.materials.append(mat('mesic', (1, 1, 1, 1), 1, (0.85, 0.9, 1.0, 1), 6))
moon.visible_shadow = False

cam = bpy.data.cameras.new('cam'); cam.lens = 50
co = bpy.data.objects.new('cam', cam); col.objects.link(co)
if CARRY:
    co.location = (10.2, -3.3, 0.8); tgt = Vector((0, 0.35, 1.2))
else:
    co.location = (7.6, -2.6, 1.3); tgt = Vector((0, 0.3, 1.75))
co.rotation_euler = (tgt - co.location).to_track_quat('-Z', 'Y').to_euler()
scene.camera = co

scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
import os
scene.cycles.samples = int(os.environ.get('SAMPLES', '48'))
scene.cycles.use_denoising = True
scene.render.resolution_x = 1200; scene.render.resolution_y = 1000
scene.render.resolution_percentage = int(os.environ.get('PCT', '100'))
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.render.filepath = OUT
print('PRAMENU', count)
bpy.ops.render.render(write_still=True)

# ---------------- export modelu (jen postava) ----------------
if GLB:
    for o in list(col.objects):
        if o.type not in {'MESH', 'CURVE'} or o.name.startswith('mesic'):
            bpy.data.objects.remove(o)
    for o in list(col.objects):
        if o.type == 'CURVE':
            o.data.bevel_resolution = 1
    # tělo a zobák s menším vyhlazením, ať se vejdeme do limitů Robloxu
    for o in col.objects:
        for m in o.modifiers:
            if m.type == 'SUBSURF': m.levels = 1
    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.convert(target='MESH')
    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    o = bpy.context.object; o.name = 'Mura'
    dec = o.modifiers.new('dec', 'DECIMATE'); dec.ratio = min(1.0, 19000 / max(1, len(o.data.polygons) * 2))
    bpy.ops.object.modifier_apply(modifier='dec')
    print('TROJUHELNIKY', sum(len(p.vertices) - 2 for p in o.data.polygons))
    bpy.ops.export_scene.gltf(filepath=GLB, export_format='GLB', use_selection=False)
print('hotovo')
