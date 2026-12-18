import bpy, math, random, mathutils
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---- skeleton for the Skin modifier ----
verts = {}
order = []
edges = []
def v(name, co, r):
    verts[name] = (len(order), r); order.append((co, r))
def e(a, b): edges.append((verts[a][0], verts[b][0]))

v('pelvis',(0,0.05,1.0),(.36,.3))
v('spine',(0,0.0,1.4),(.42,.36))
v('chest',(0.05,-0.12,1.82),(.6,.48))
v('hump',(0.12,0.12,2.05),(.4,.35))
v('neck',(0.02,-0.42,1.95),(.24,.22))
v('head',(0.0,-0.66,1.9),(.27,.25))
v('snout',(0.0,-0.9,1.8),(.15,.12))
e('pelvis','spine'); e('spine','chest'); e('chest','hump'); e('chest','neck'); e('neck','head'); e('head','snout')
# big left arm with heavy claw
v('shL',(0.62,-0.05,1.86),(.32,.3)); v('elL',(1.0,-0.28,1.32),(.27,.25)); v('wrL',(1.05,-0.52,0.8),(.24,.22))
e('chest','shL'); e('shL','elL'); e('elL','wrL')
for i,(dx,dy,dz) in enumerate([(0.05,-0.32,-0.38),(-0.13,-0.3,-0.3),(0.2,-0.2,-0.32)]):
    a=f'cl{i}a'; b=f'cl{i}b'
    v(a,(1.05+dx*0.5,-0.52+dy*0.5,0.8+dz*0.5),(.07,.07)); v(b,(1.05+dx,-0.52+dy,0.8+dz),(.015,.015))
    e('wrL',a); e(a,b)
# thin long right arm
v('shR',(-0.55,-0.08,1.8),(.19,.18)); v('elR',(-0.88,-0.4,1.38),(.12,.12)); v('wrR',(-0.82,-0.82,1.05),(.09,.09))
e('chest','shR'); e('shR','elR'); e('elR','wrR')
for i,(dx,dy,dz) in enumerate([(0.05,-0.38,-0.12),(-0.08,-0.33,-0.2)]):
    a=f'fr{i}a'; b=f'fr{i}b'
    v(a,(-0.82+dx*0.5,-0.82+dy*0.5,1.05+dz*0.5),(.035,.035)); v(b,(-0.82+dx,-0.82+dy,1.05+dz),(.01,.01))
    e('wrR',a); e(a,b)
# digitigrade legs
for s,k in ((1,'L'),(-1,'R')):
    j=0.04 if k=='L' else -0.03
    v('hip'+k,(0.32*s,0.02,0.95),(.26,.24)); v('kn'+k,(0.46*s,-0.38+j,0.58),(.2,.19))
    v('an'+k,(0.44*s,0.08,0.22+j),(.12,.11)); v('to'+k,(0.5*s,-0.32,0.03),(.08,.06))
    e('pelvis','hip'+k); e('hip'+k,'kn'+k); e('kn'+k,'an'+k); e('an'+k,'to'+k)
# tail stub
v('tail',(0,0.55,0.7),(.14,.12)); v('tail2',(0.1,0.95,0.35),(.04,.04)); e('pelvis','tail'); e('tail','tail2')

mesh = bpy.data.meshes.new('body')
mesh.from_pydata([o[0] for o in order], edges, [])
body = bpy.data.objects.new('Creature', mesh)
scene.collection.objects.link(body)
skin = body.modifiers.new('skin','SKIN')
for i,(co,r) in enumerate(order):
    body.data.skin_vertices[0].data[i].radius = r
body.data.skin_vertices[0].data[0].use_root = True
sub = body.modifiers.new('sub','SUBSURF'); sub.levels = 2; sub.render_levels = 2
tex = bpy.data.textures.new('lumps','CLOUDS'); tex.noise_scale = 0.22; tex.noise_depth = 2
dis = body.modifiers.new('dis','DISPLACE'); dis.texture = tex; dis.strength = 0.07; dis.mid_level = 0.5
sub2 = body.modifiers.new('sub2','SUBSURF'); sub2.levels = 2; sub2.render_levels = 2
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active = body
body.select_set(True)
bpy.ops.object.shade_smooth()

def mat_skin():
    m = bpy.data.materials.new('skin'); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    noise = nt.nodes.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value = 9; noise.inputs['Detail'].default_value = 12
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (0.02,0.025,0.03,1); ramp.color_ramp.elements[1].color = (0.12,0.13,0.11,1); ramp.color_ramp.elements[0].position=0.35; ramp.color_ramp.elements[1].position=0.7
    nt.links.new(noise.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
    bump = nt.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 1.0
    vor = nt.nodes.new('ShaderNodeTexVoronoi'); vor.inputs['Scale'].default_value = 25
    nt.links.new(vor.outputs['Distance'], bump.inputs['Height']); nt.links.new(bump.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = 0.5
    b.inputs['Coat Weight'].default_value = 0.15
    return m
body.data.materials.append(mat_skin())

def mat(name, color, rough=0.3, emit=None, strength=0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = color; b.inputs['Roughness'].default_value = rough
    if emit:
        b.inputs['Emission Color'].default_value = emit; b.inputs['Emission Strength'].default_value = strength
    return m
bone = mat('bone',(0.55,0.5,0.4,1),0.45)
eye = mat('eye',(1,0.7,0.1,1),0.2,(1,0.55,0.05,1),18)

# back spikes / bony plates, irregular
for i in range(9):
    t = i/8
    p = mathutils.Vector((0.05+random.uniform(-0.12,0.12), 0.42+0.25*math.sin(t*math.pi)-0.2*t, 1.15+0.95*t))
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.06+random.uniform(0,0.05), depth=0.35+random.uniform(0,0.3), location=p)
    c = bpy.context.object
    c.rotation_euler = (math.radians(-50+random.uniform(-20,20)), math.radians(random.uniform(-25,25)), 0)
    c.data.materials.append(bone); bpy.ops.object.shade_smooth()
for (x,y,z,rx,ry) in [(0.75,-0.05,2.1,-20,35),(0.6,0.1,2.15,-30,20),(1.08,-0.2,1.4,-10,70),(1.12,-0.4,1.05,0,80),(-0.6,0.0,2.0,-20,-30)]:
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.06, depth=0.32, location=(x,y,z))
    c=bpy.context.object; c.rotation_euler=(math.radians(rx), math.radians(ry), 0); c.data.materials.append(bone); bpy.ops.object.shade_smooth()
# eyes: two plus a smaller odd one
for (x,y,z,r) in [(0.1,-0.84,1.95,0.045),(-0.1,-0.83,1.93,0.04),(0.17,-0.74,2.04,0.022)]:
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=(x,y,z)); o=bpy.context.object; o.data.materials.append(eye); bpy.ops.object.shade_smooth()
    l = bpy.data.lights.new('eyeglow','POINT'); l.energy = 3; l.color=(1,0.6,0.1)
    lo = bpy.data.objects.new('eyeglow', l); lo.location=(x,y-0.06,z); scene.collection.objects.link(lo)

for sx in (1,-1):
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.035, depth=0.22, location=(0.07*sx,-0.95,1.72))
    t=bpy.context.object; t.rotation_euler=(math.radians(200), math.radians(15*sx), 0); t.data.materials.append(bone); bpy.ops.object.shade_smooth()
print('BODY MATS', [m.name for m in body.data.materials])
# floor
bpy.ops.mesh.primitive_plane_add(size=20, location=(0,0,0))
fl = bpy.context.object; fl.data.materials.append(mat('floor',(0.02,0.022,0.025,1),0.25))

# lights: cold rim from behind, weak warm key low from front-side, top fill
def light(kind, loc, energy, color, size=1, rot=None):
    l = bpy.data.lights.new(kind, kind); l.energy = energy; l.color = color
    if kind=='AREA': l.size = size
    o = bpy.data.objects.new(kind, l); o.location = loc; scene.collection.objects.link(o)
    tgt = mathutils.Vector((0,-0.2,1.2)); d = tgt - mathutils.Vector(loc)
    o.rotation_euler = d.to_track_quat('-Z','Y').to_euler()
light('AREA',(-2.5,3.0,3.2),900,(0.45,0.6,1.0),2)
light('AREA',(2.8,2.5,2.0),600,(0.5,0.7,1.0),1.5)
light('AREA',(1.6,-3.0,0.6),120,(1.0,0.55,0.3),1.5)
light('AREA',(0,-1,5),60,(0.6,0.7,0.9),3)

world = bpy.data.worlds.new('w'); scene.world = world; world.use_nodes = True
bgn = world.node_tree.nodes['Background']; bgn.inputs['Color'].default_value = (0.006,0.008,0.014,1); bgn.inputs['Strength'].default_value = 1

cam = bpy.data.cameras.new('cam'); cam.lens = 50
co = bpy.data.objects.new('cam', cam); co.location = (1.6,-4.6,1.55); scene.collection.objects.link(co)
d = mathutils.Vector((0.05,-0.2,1.2)) - co.location; co.rotation_euler = d.to_track_quat('-Z','Y').to_euler()
scene.camera = co

scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 64
scene.cycles.use_denoising = True
scene.render.resolution_x = 800; scene.render.resolution_y = 1000
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.render.filepath = '/tmp/blend/creature.png'
bpy.ops.render.render(write_still=True)
# also export a mesh for Roblox import later
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.fbx(filepath='/tmp/blend/creature.fbx', use_selection=False, apply_unit_scale=True, use_mesh_modifiers=True, object_types={'MESH'})
print('done')
