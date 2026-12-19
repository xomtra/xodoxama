# Pes (the dog): MD's own drawing of a shaggy brown dog standing on his hind legs, long snout with
# a little beard, a big floppy ear, tail up and a white spot on his hip. Built for the game: arms and
# legs on the sh/el/hip/kn joints swing while walking, the `tail` joint wags (Shared/Logic/Gait).
# python -I pes.py -- out.png   renders the preview on a meadow (with real fur)
import bpy, math, random, mathutils, sys, os
random.seed(5)
OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else '/tmp/art/pes.png'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = mathutils.Vector
order = []; names = {}; edges = []
def v(n, co, r): names[n] = len(order); order.append((co, r))
def e(a, b): edges.append((names[a], names[b]))
v('pelvis', (0, 0.05, 0.9), (.27, .24)); v('belly', (0, 0.05, 1.2), (.27, .24)); v('chest', (0, 0.0, 1.5), (.25, .22))
v('neck', (0, -0.05, 1.85), (.15, .14)); v('neck2', (0, -0.05, 2.1), (.13, .13))
e('pelvis', 'belly'); e('belly', 'chest'); e('chest', 'neck'); e('neck', 'neck2')
for s, k in ((1, 'L'), (-1, 'R')):
    v('hip'+k, (0.15*s, 0.05, 0.85), (.17, .16)); v('kn'+k, (0.2*s, -0.05, 0.45), (.11, .11))
    v('ft'+k, (0.22*s, 0.05, 0.1), (.09, .09)); v('to'+k, (0.24*s, -0.15, 0.06), (.1, .07))
    e('pelvis', 'hip'+k); e('hip'+k, 'kn'+k); e('kn'+k, 'ft'+k); e('ft'+k, 'to'+k)
    v('sh'+k, (0.24*s, 0, 1.62), (.1, .1)); v('el'+k, (0.36*s, -0.05, 1.28), (.08, .08))
    v('wr'+k, (0.38*s, -0.15, 1.0), (.07, .07)); v('pa'+k, (0.37*s, -0.2, 0.9), (.08, .06))
    e('chest', 'sh'+k); e('sh'+k, 'el'+k); e('el'+k, 'wr'+k); e('wr'+k, 'pa'+k)
# tail sticks up from behind and wags from its root
v('tail', (0, 0.3, 0.95), (.09, .09)); v('t2', (0.0, 0.55, 1.2), (.085, .085)); v('t3', (0.0, 0.68, 1.55), (.08, .08)); v('t4', (0.0, 0.62, 1.8), (.08, .08))
e('pelvis', 'tail'); e('tail', 't2'); e('t2', 't3'); e('t3', 't4')
me = bpy.data.meshes.new('pes'); me.from_pydata([o[0] for o in order], edges, [])
body = bpy.data.objects.new('Pes', me); scene.collection.objects.link(body)
body.modifiers.new('skin', 'SKIN')
for i, (co, r) in enumerate(order): body.data.skin_vertices[0].data[i].radius = r
body.data.skin_vertices[0].data[0].use_root = True
s = body.modifiers.new('s', 'SUBSURF'); s.levels = s.render_levels = 2
t = bpy.data.textures.new('shag', 'CLOUDS'); t.noise_scale = 0.05; t.noise_depth = 2
d = body.modifiers.new('d', 'DISPLACE'); d.texture = t; d.strength = 0.05; d.mid_level = 0.3
for p in body.data.polygons: p.use_smooth = True
def mat(n, c, ro=0.5, sheen=0.0):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = c; b.inputs['Roughness'].default_value = ro; b.inputs['Sheen Weight'].default_value = sheen
    return m
FUR = mat('fur', (0.5, 0.15, 0.03, 1), 0.85, 0.6)  # export.py turns 'fur' into brown noise
body.data.materials.append(FUR)
black = mat('black', (0.01, 0.01, 0.01, 1), 0.25); eyew = mat('white', (0.95, 0.95, 0.93, 1), 0.3)
spot = mat('spot', (0.95, 0.95, 0.93, 1), 0.6)
def add(prim, m, loc, scale=(1, 1, 1), rot=(0, 0, 0), **kw):
    getattr(bpy.ops.mesh, 'primitive_' + prim + '_add')(location=loc, **kw)
    o = bpy.context.object; o.scale = scale; o.rotation_euler = rot; o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = True
    return o
# head with a long snout and a beard
head = add('uv_sphere', FUR, (0, 0.0, 2.3), (0.2, 0.22, 0.19), segments=32, ring_count=16)
add('uv_sphere', FUR, (0, -0.26, 2.26), (0.11, 0.22, 0.1), (math.radians(-8), 0, 0), segments=32, ring_count=16)
add('uv_sphere', black, (0, -0.48, 2.3), (0.06, 0.05, 0.05), segments=24, ring_count=12)
for s in (1, -1):
    add('uv_sphere', eyew, (0.11*s, -0.15, 2.38), (0.05, 0.04, 0.06), segments=24, ring_count=12)
    add('uv_sphere', black, (0.115*s, -0.188, 2.385), (0.02, 0.012, 0.025), segments=16, ring_count=8)
add('torus', black, (0, -0.33, 2.17), (0.42, 0.3, 0.24), (math.radians(70), 0, 0), major_radius=0.06, minor_radius=0.008, major_segments=24, minor_segments=6)
ears = []
for s, ln in ((1, 1.0), (-1, 0.8)):  # big shaggy ears sticking out back and up
    base = V((0.14*s, 0.1, 2.42)); tip = base + V((0.3*s, 0.22, 0.12))*ln
    ears.append(add('uv_sphere', FUR, (base+tip)/2, (0.07, 0.14*ln, 0.2*ln), (math.radians(-50), math.radians(55*s), 0), segments=24, ring_count=12))
    for k in range(7):
        q = base + (tip-base)*random.uniform(0.6, 1.15)
        add('cone', FUR, q, (1, 1, 1), (math.radians(-45+random.uniform(-50, 50)), math.radians(random.uniform(-40, 40)), 0), vertices=8, radius1=0.04, depth=0.18)
for i in range(16):
    a = random.uniform(-1.2, 1.2)
    add('cone', FUR, (0.08*math.sin(a), -0.26+random.uniform(-0.12, 0.1), 2.16), (1, 1, 1),
        (math.radians(180+random.uniform(-15, 15)), math.radians(random.uniform(-20, 20)), 0), vertices=8, radius1=0.035, depth=0.14)
for i in range(10):
    a = random.uniform(0, 2*math.pi)
    add('cone', FUR, (0.12*math.cos(a), 0.05+0.1*math.sin(a), 2.46), (1, 1, 1),
        (math.radians(random.uniform(-40, 40)), math.radians(random.uniform(-40, 40)), 0), vertices=8, radius1=0.04, depth=0.14)
add('uv_sphere', spot, (-0.2, -0.17, 0.95), (0.09, 0.03, 0.08), (math.radians(-20), 0, math.radians(-30)), segments=16, ring_count=8)
# floor (export.py stops here): real fur, a meadow and lights for the preview only
def fur(o, count, length):
    o.modifiers.new('fur', 'PARTICLE_SYSTEM'); ps = o.particle_systems[0].settings
    ps.type = 'HAIR'; ps.count = count; ps.hair_length = length; ps.material = 1
    ps.child_type = 'INTERPOLATED'; ps.rendered_child_count = 20; ps.child_length = 0.9
    ps.roughness_2 = 0.06; ps.roughness_endpoint = 0.03; ps.clump_factor = 0.4
    ps.root_radius = 0.02; ps.tip_radius = 0.0; ps.radius_scale = 0.5
fur(body, 2500, 0.09); fur(head, 600, 0.07)
for u in ears: fur(u, 300, 0.08)

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'meadow.py')).read())
meadow(OUT, target=(0, 0, 1.25), cam=(1.4, -5.2, 1.6))
