import bpy, math, random, mathutils
random.seed(3)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
order=[]; names={}; edges=[]
def v(n,co,r): names[n]=len(order); order.append((co,r))
def e(a,b): edges.append((names[a],names[b]))
# hulking hunched brute, head sunk between huge shoulders
v('pelvis',(0,0.1,0.95),(.55,.45)); v('belly',(0,-0.05,1.35),(.75,.62)); v('chest',(0,-0.05,1.85),(.85,.6))
v('head',(0.05,-0.6,2.25),(.42,.4)); v('jaw',(0.05,-0.75,2.0),(.36,.3))
e('pelvis','belly'); e('belly','chest'); e('chest','head'); e('head','jaw')
for s,k in ((1,'L'),(-1,'R')):
    big = 1.0 if k=='L' else 0.85
    v('sh'+k,(0.85*s,-0.05,2.05),(.42*big,.38*big)); v('el'+k,(1.15*s,-0.35,1.35),(.3*big,.28*big))
    if k=='L': v('wr'+k,(1.05*s,-0.7,0.75),(.26*big,.24*big)); v('fi'+k,(0.95*s,-0.95,0.45),(.2*big,.15*big))
    else: v('wr'+k,(-1.05,-0.95,1.75),(.26*big,.24*big)); v('fi'+k,(-0.95,-1.05,2.05),(.2*big,.15*big))  # right fist up: holds the club on the shoulder
    e('chest','sh'+k); e('sh'+k,'el'+k); e('el'+k,'wr'+k); e('wr'+k,'fi'+k)
    v('hip'+k,(0.4*s,0.1,0.85),(.33,.3)); v('kn'+k,(0.5*s,-0.2,0.45),(.25,.24)); v('ft'+k,(0.55*s,-0.35,0.12),(.22,.14))
    e('pelvis','hip'+k); e('hip'+k,'kn'+k); e('kn'+k,'ft'+k)
mesh=bpy.data.meshes.new('b'); mesh.from_pydata([o[0] for o in order],edges,[])
body=bpy.data.objects.new('Brute',mesh); scene.collection.objects.link(body)
body.modifiers.new('skin','SKIN')
for i,(co,r) in enumerate(order): body.data.skin_vertices[0].data[i].radius=r
body.data.skin_vertices[0].data[0].use_root=True
s=body.modifiers.new('s','SUBSURF'); s.levels=s.render_levels=2
t=bpy.data.textures.new('fur','CLOUDS'); t.noise_scale=0.12; t.noise_depth=3
d=body.modifiers.new('d','DISPLACE'); d.texture=t; d.strength=0.06
s2=body.modifiers.new('s2','SUBSURF'); s2.levels=s2.render_levels=1
bpy.context.view_layer.objects.active=body; body.select_set(True); bpy.ops.object.shade_smooth()
def skin():
    m=bpy.data.materials.new('hide'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
    n=nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=40; n.inputs['Detail'].default_value=15
    r=nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].color=(0.004,0.0035,0.003,1); r.color_ramp.elements[1].color=(0.02,0.015,0.012,1)
    nt.links.new(n.outputs['Fac'],r.inputs['Fac']); nt.links.new(r.outputs['Color'],b.inputs['Base Color'])
    bu=nt.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=0.6; nt.links.new(n.outputs['Fac'],bu.inputs['Height']); nt.links.new(bu.outputs['Normal'],b.inputs['Normal'])
    b.inputs['Roughness'].default_value=0.75; b.inputs['Sheen Weight'].default_value=0.0; b.inputs['Specular IOR Level'].default_value=0.3; b.inputs['Sheen Tint'].default_value=(0.5,0.4,0.3,1)
    return m
body.data.materials.append(skin())
def mat(n,c,ro=0.3,metal=0,em=None,st=0):
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=c; b.inputs['Roughness'].default_value=ro; b.inputs['Metallic'].default_value=metal
    if em: b.inputs['Emission Color'].default_value=em; b.inputs['Emission Strength'].default_value=st
    return m
iron=mat('iron',(0.7,0.74,0.8,1),0.3,1)
eyew=mat('eyew',(0.8,0.62,0.25,1),0.25,0,(1,0.6,0.1,1),1.5)
pupil=mat('pupil',(0.01,0.01,0.01,1),0.2)
mouth=mat('mouth',(0.6,0.15,0.02,1),0.5,0,(1,0.3,0.05,1),6)
tooth=mat('tooth',(0.75,0.7,0.55,1),0.4)
def sm(o,m): o.data.materials.append(m); bpy.context.view_layer.objects.active=o; bpy.ops.object.shade_smooth()
# shoulder spikes and wrist cuffs (iron)
for s_,k in ((1,'L'),(-1,'R')):
    for i in range(5):
        a=i/4*math.pi*0.9-0.2
        p=mathutils.Vector((0.85*s_+0.25*math.cos(a)*s_,-0.05+0.25*math.sin(a)*0.6+0.15,2.35+0.08*math.sin(a)))
        bpy.ops.mesh.primitive_cone_add(vertices=12,radius1=0.07,depth=0.32+random.uniform(0,0.12),location=p)
        c=bpy.context.object; c.rotation_euler=(math.radians(-15+random.uniform(-10,10)),math.radians(30*s_*math.cos(a)),0); sm(c,iron)
    wy,wz,tilt=(-0.7,0.8,70) if k=='L' else (-0.95,1.8,20)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.2,minor_radius=0.05,location=(1.05*s_,wy,wz))
    tc=bpy.context.object; tc.rotation_euler=(math.radians(tilt),math.radians(-15*s_),0); sm(tc,iron)
    for j in range(5):
        a=j/5*2*math.pi
        loc=mathutils.Vector((1.05*s_+0.24*math.cos(a),wy+0.08*math.sin(a),wz+0.24*math.sin(a)*0.35))
        bpy.ops.mesh.primitive_cone_add(vertices=8,radius1=0.04,depth=0.14,location=loc); cc=bpy.context.object
        cc.rotation_euler=(0,math.pi/2*(1 if math.cos(a)>0 else -1),0); sm(cc,iron)
# face: bulging uneven eyes, wide grimace
for (x,z,r,px) in [(0.22,2.38,0.12,0.03),(-0.12,2.34,0.09,0.0)]:
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r*0.8,location=(x,-0.95,z)); sm(bpy.context.object,eyew)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r*0.4,location=(x+px,-0.95-r*0.72,z)); sm(bpy.context.object,pupil)
bpy.ops.mesh.primitive_uv_sphere_add(radius=1,location=(0.05,-1.05,2.04)); mo=bpy.context.object; mo.scale=(0.26,0.06,0.11); sm(mo,mouth)
for i in range(9):
    x=0.05-0.22+i*0.055
    for zz,rot in ((1.92,math.pi),(1.8,0)):
        bpy.ops.mesh.primitive_cone_add(vertices=6,radius1=0.022,depth=0.06+random.uniform(0,0.03),location=(x,-1.1,zz+0.18)); c=bpy.context.object; c.rotation_euler=(rot,0,0); sm(c,tooth)
for sx in (1,-1):
    bpy.ops.mesh.primitive_cone_add(vertices=12,radius1=0.07,depth=0.35,location=(0.25*sx+0.05,-0.75,2.6)); c=bpy.context.object; c.rotation_euler=(math.radians(-30),math.radians(35*sx),0); sm(c,iron)
# giant wooden club in the right fist, resting on his shoulder with the knobbly head up behind it (MD 2026-12-19:
# "hromotluk at ma v ruce obri palici"). Cartoon, no spikes: round iron studs and a leather grip.
def wood():
    m=bpy.data.materials.new('wood'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
    w=nt.nodes.new('ShaderNodeTexWave'); w.inputs['Scale'].default_value=3; w.inputs['Distortion'].default_value=6; w.inputs['Detail'].default_value=4
    r=nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].color=(0.09,0.045,0.018,1); r.color_ramp.elements[1].color=(0.3,0.16,0.07,1)
    nt.links.new(w.outputs['Fac'],r.inputs['Fac']); nt.links.new(r.outputs['Color'],b.inputs['Base Color'])
    bu=nt.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=0.4; nt.links.new(w.outputs['Fac'],bu.inputs['Height']); nt.links.new(bu.outputs['Normal'],b.inputs['Normal'])
    b.inputs['Roughness'].default_value=0.8
    return m
club_before=set(bpy.data.objects)
WOOD=wood(); leather=mat('leather',(0.12,0.06,0.03,1),0.6)
grip=mathutils.Vector((-0.95,-1.12,1.85)); tip=mathutils.Vector((-2.0,1.1,3.25))
axis=(tip-grip).normalized(); L=(tip-grip).length; rot=axis.to_track_quat('Z','Y').to_euler()
def along(t): return grip+axis*(L*t)
bpy.ops.mesh.primitive_cone_add(vertices=24,radius1=0.1,radius2=0.42,depth=L*1.15,location=along(0.48)); c=bpy.context.object; c.rotation_euler=rot; sm(c,WOOD)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5,location=along(0.97)); c=bpy.context.object; c.rotation_euler=rot; c.scale=(1,1,0.9); sm(c,WOOD)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.12,location=along(-0.1)); sm(bpy.context.object,WOOD)
for i in range(3):  # leather wrap over the grip
    bpy.ops.mesh.primitive_torus_add(major_segments=12,minor_segments=4,major_radius=0.12+0.015*i,minor_radius=0.035,location=along(0.03+i*0.07)); c=bpy.context.object; c.rotation_euler=rot; sm(c,leather)
bpy.ops.mesh.primitive_torus_add(major_radius=0.38,minor_radius=0.05,location=along(0.78)); c=bpy.context.object; c.rotation_euler=rot; sm(c,iron)
for t_,n_,rr in ((0.7,6,0.36),(0.95,8,0.47)):  # knobbly head: wooden knots and round studs
    for j in range(n_):
        a=j/n_*2*math.pi+t_*3
        q=mathutils.Quaternion(axis,a)
        side=(q@axis.orthogonal().normalized())
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8,ring_count=5,radius=0.08 if j%2 else 0.13,location=along(t_)+side*rr)
        sm(bpy.context.object,iron if j%2 else WOOD)
for o in set(bpy.data.objects)-club_before: o['bone']='lowerArmR'  # export.py: the club moves with the right forearm
l=bpy.data.lights.new('mg','POINT'); l.energy=4; l.color=(1,0.45,0.1); lo=bpy.data.objects.new('mg',l); lo.location=(0.05,-1.2,2.04); scene.collection.objects.link(lo)
bpy.ops.mesh.primitive_plane_add(size=20,location=(0,0,-0.02)); fl=bpy.context.object; fm=mat('floor',(0.006,0.005,0.004,1),1.0); fm.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value=0.05; sm(fl,fm)
def light(loc,en,col,size):
    L=bpy.data.lights.new('a','AREA'); L.energy=en; L.color=col; L.size=size
    o=bpy.data.objects.new('a',L); o.location=loc; scene.collection.objects.link(o)
    o.rotation_euler=(mathutils.Vector((0,-0.3,1.4))-mathutils.Vector(loc)).to_track_quat('-Z','Y').to_euler()
light((-2.8,2.5,3.5),1100,(0.5,0.65,1),2); light((3,2.2,2.5),800,(0.55,0.7,1),1.5); light((1.2,-3.5,1.2),220,(1,0.6,0.3),1.5)
w=bpy.data.worlds.new('w'); scene.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs['Color'].default_value=(0.01,0.007,0.005,1)
cam=bpy.data.cameras.new('c'); cam.lens=40; co=bpy.data.objects.new('c',cam); co.location=(0.6,-5.9,1.9); scene.collection.objects.link(co)
co.rotation_euler=(mathutils.Vector((-0.2,-0.3,1.75))-co.location).to_track_quat('-Z','Y').to_euler(); scene.camera=co
scene.render.engine='CYCLES'; scene.cycles.device='CPU'; scene.cycles.samples=64; scene.cycles.use_denoising=True
scene.render.resolution_x=800; scene.render.resolution_y=1000
scene.view_settings.view_transform='AgX'; scene.view_settings.look='AgX - Medium High Contrast'
dg=bpy.context.evaluated_depsgraph_get(); ev=body.evaluated_get(dg)
mz=min((ev.matrix_world@vv.co).z for vv in ev.data.vertices); print('MINZ',mz)
for o in scene.objects:
    if o.type in ('MESH','LIGHT') and o.name not in ('Plane',) and not o.name.startswith('a'): o.location.z-=mz
import sys; scene.render.filepath=(sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else '/tmp/blend2/brute.png'); bpy.ops.render.render(write_still=True)
