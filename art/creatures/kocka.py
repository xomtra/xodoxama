# Kočka (the cat): MD's own drawing of a slim white cat standing on her hind legs, a pink bow on her
# neck and a long tail curling up behind her. Built for the game: arms and legs on the sh/el/hip/kn
# joints swing while walking, the `tail` joint wags (Shared/Logic/Gait).
# python -I kocka.py -- out.png   renders the preview on a meadow
import bpy, math, random, mathutils, sys, os
random.seed(5)
OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else '/tmp/art/kocka.png'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
order = []; names = {}; edges = []
def v(n, co, r): names[n] = len(order); order.append((co, r))
def e(a, b): edges.append((names[a], names[b]))
v('pelvis', (0, 0, 0.95), (.24, .2)); v('belly', (0, -0.02, 1.25), (.26, .22)); v('chest', (0, 0.0, 1.55), (.22, .19))
v('neck', (0, -0.03, 1.8), (.13, .12))
e('pelvis', 'belly'); e('belly', 'chest'); e('chest', 'neck')
for s, k in ((1, 'L'), (-1, 'R')):
    v('hip'+k, (0.14*s, 0, 0.88), (.16, .15)); v('kn'+k, (0.16*s, -0.04, 0.47), (.1, .1))
    v('ft'+k, (0.17*s, 0.0, 0.1), (.08, .08)); v('to'+k, (0.18*s, -0.16, 0.05), (.09, .06))
    e('pelvis', 'hip'+k); e('hip'+k, 'kn'+k); e('kn'+k, 'ft'+k); e('ft'+k, 'to'+k)
    v('sh'+k, (0.2*s, 0, 1.6), (.09, .09)); v('el'+k, (0.3*s, -0.04, 1.3), (.07, .07))
    v('wr'+k, (0.32*s, -0.12, 1.05), (.065, .065)); v('pa'+k, (0.31*s, -0.17, 0.96), (.075, .06))
    e('chest', 'sh'+k); e('sh'+k, 'el'+k); e('el'+k, 'wr'+k); e('wr'+k, 'pa'+k)
# long tail: down behind her, then curving up; wags from its root
v('tail', (0, 0.22, 0.85), (.06, .06)); v('t2', (-0.05, 0.5, 0.6), (.055, .055)); v('t3', (-0.12, 0.78, 0.75), (.05, .05))
v('t4', (-0.15, 0.92, 1.15), (.05, .05)); v('t5', (-0.12, 0.85, 1.5), (.05, .05)); v('t6', (-0.05, 0.7, 1.62), (.05, .05))
e('pelvis', 'tail'); e('tail', 't2'); e('t2', 't3'); e('t3', 't4'); e('t4', 't5'); e('t5', 't6')
me = bpy.data.meshes.new('kocka'); me.from_pydata([o[0] for o in order], edges, [])
body = bpy.data.objects.new('Kocka', me); scene.collection.objects.link(body)
body.modifiers.new('skin', 'SKIN')
for i, (co, r) in enumerate(order): body.data.skin_vertices[0].data[i].radius = r
body.data.skin_vertices[0].data[0].use_root = True
s = body.modifiers.new('s', 'SUBSURF'); s.levels = s.render_levels = 2
for p in body.data.polygons: p.use_smooth = True
def mat(n, c, ro=0.5, sheen=0.0):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = c; b.inputs['Roughness'].default_value = ro; b.inputs['Sheen Weight'].default_value = sheen
    return m
white = mat('cat', (0.92, 0.92, 0.9, 1), 0.55, 0.3); body.data.materials.append(white)
pink = mat('bow', (0.95, 0.25, 0.75, 1), 0.4); black = mat('black', (0.01, 0.01, 0.01, 1), 0.25)
shine = mat('shine', (0.95, 0.95, 0.93, 1), 0.3); rosy = mat('ear', (0.95, 0.6, 0.65, 1), 0.6)
def add(prim, m, loc, scale=(1, 1, 1), rot=(0, 0, 0), **kw):
    getattr(bpy.ops.mesh, 'primitive_' + prim + '_add')(location=loc, **kw)
    o = bpy.context.object; o.scale = scale; o.rotation_euler = rot; o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = True
    return o
# round head, short muzzle, pointy ears, big dark eyes and a smile
add('uv_sphere', white, (0, -0.04, 2.02), (0.24, 0.24, 0.22), segments=32, ring_count=16)
add('uv_sphere', white, (0, -0.22, 1.96), (0.11, 0.09, 0.08), segments=24, ring_count=12)
add('uv_sphere', pink, (0, -0.31, 1.99), (0.025, 0.02, 0.018), segments=16, ring_count=8)
for s in (1, -1):
    add('cone', white, (0.13*s, 0.0, 2.24), (1, 0.6, 1), (math.radians(-5), math.radians(18*s), 0), vertices=24, radius1=0.09, depth=0.2)
    add('cone', rosy, (0.13*s, -0.035, 2.22), (1, 0.4, 1), (math.radians(-5), math.radians(18*s), 0), vertices=24, radius1=0.06, depth=0.14)
    add('uv_sphere', black, (0.085*s, -0.255, 2.07), (0.032, 0.02, 0.048), segments=16, ring_count=8)
    add('uv_sphere', shine, (0.078*s, -0.272, 2.085), (0.011, 0.006, 0.013), segments=12, ring_count=6)
add('torus', black, (0, -0.29, 1.93), (0.3, 0.3, 0.21), (math.radians(80), 0, 0), major_radius=0.05, minor_radius=0.01, major_segments=24, minor_segments=6)
# pink bow on the neck
add('torus', pink, (0, -0.03, 1.8), (1, 1, 0.8), major_radius=0.13, minor_radius=0.035)
for s in (1, -1):
    add('uv_sphere', pink, (0.1*s, -0.19, 1.79), (0.11, 0.04, 0.075), (0, math.radians(15*s), 0), segments=24, ring_count=12)
    add('uv_sphere', pink, (0.06*s, -0.18, 1.7), (0.03, 0.03, 0.09), (0, math.radians(-25*s), 0), segments=16, ring_count=8)
add('uv_sphere', pink, (0, -0.2, 1.79), (0.045, 0.04, 0.045), segments=16, ring_count=8)
# floor (export.py stops here): meadow and lights for the preview only
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'meadow.py')).read())
meadow(OUT, target=(0, 0, 1.2), cam=(1.2, -4.8, 1.6))
