import bpy, math, random, mathutils
random.seed(5)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
order=[];names={};edges=[]
def v(n,co,r): names[n]=len(order); order.append((co,r))
def e(a,b): edges.append((names[a],names[b]))
v('pelvis',(0,0.05,1.1),(.24,.2)); v('spine',(0,0.08,1.55),(.27,.22)); v('chest',(0,0,2.0),(.36,.27))
v('neck',(0,-0.12,2.35),(.15,.15)); v('head',(0,-0.15,2.7),(.34,.32)); v('crown',(0,-0.08,3.05),(.3,.28)); v('chin',(0,-0.3,2.35),(.2,.17))
e('pelvis','spine'); e('spine','chest'); e('chest','neck'); e('neck','head'); e('head','crown'); e('head','chin')
v('shL',(0.42,0,2.1),(.13,.12)); v('elL',(0.62,-0.15,1.55),(.09,.09)); v('wrL',(0.55,-0.45,1.15),(.07,.06)); e('chest','shL'); e('shL','elL'); e('elL','wrL')
v('shR',(-0.42,0,2.1),(.13,.12)); v('elR',(-0.7,-0.35,2.0),(.09,.09)); v('wrR',(-0.5,-0.62,2.5),(.07,.06)); e('chest','shR'); e('shR','elR'); e('elR','wrR')
for k,w,dirs in (('L','wrL',[(0.06,-0.1,-0.4),(0.0,-0.18,-0.38),(-0.06,-0.2,-0.33),(-0.1,-0.15,-0.28)]),('R','wrR',[(0.05,-0.12,0.38),(-0.02,-0.15,0.42),(-0.09,-0.14,0.38),(-0.15,-0.1,0.3),(0.12,-0.15,0.15)])):
    wp=mathutils.Vector(order[names[w]][0])
    for i,d in enumerate(dirs):
        a=f'f{k}{i}a'; b=f'f{k}{i}b'; dd=mathutils.Vector(d)
        v(a,tuple(wp+dd*0.5),(.025,.025)); v(b,tuple(wp+dd),(.012,.012)); e(w,a); e(a,b)
for s,k in ((1,'L'),(-1,'R')):
    v('hip'+k,(0.15*s,0.05,1.0),(.14,.13)); v('kn'+k,(0.2*s,-0.12,0.55),(.1,.1)); v('ft'+k,(0.22*s,0.0,0.08),(.08,.06)); v('to'+k,(0.25*s,-0.25,0.04),(.05,.04))
    e('pelvis','hip'+k); e('hip'+k,'kn'+k); e('kn'+k,'ft'+k); e('ft'+k,'to'+k)
me=bpy.data.meshes.new('h'); me.from_pydata([o[0] for o in order],edges,[])
body=bpy.data.objects.new('Hejkal',me); scene.collection.objects.link(body)
body.modifiers.new('skin','SKIN')
for i,(co,r) in enumerate(order): body.data.skin_vertices[0].data[i].radius=r
body.data.skin_vertices[0].data[0].use_root=True
s=body.modifiers.new('s','SUBSURF'); s.levels=s.render_levels=2
t=bpy.data.textures.new('bark','STUCCI'); t.noise_scale=0.08
d=body.modifiers.new('d','DISPLACE'); d.texture=t; d.strength=0.03
s2=body.modifiers.new('s2','SUBSURF'); s2.levels=s2.render_levels=1
bpy.context.view_layer.objects.active=body; body.select_set(True); bpy.ops.object.shade_smooth()
def bark():
    m=bpy.data.materials.new('bark'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
    tc=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(9,9,2.2)
    nt.links.new(tc.outputs['Object'],mp.inputs['Vector'])
    w=nt.nodes.new('ShaderNodeTexWave'); w.wave_type='BANDS'; w.bands_direction='X'; w.inputs['Distortion'].default_value=9; w.inputs['Detail'].default_value=6; w.inputs['Scale'].default_value=1.5
    nt.links.new(mp.outputs['Vector'],w.inputs['Vector'])
    r=nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=0.0; r.color_ramp.elements[0].color=(0.008,0.008,0.004,1)
    r.color_ramp.elements[1].position=0.25; r.color_ramp.elements[1].color=(0.07,0.065,0.025,1)
    nt.links.new(w.outputs['Fac'],r.inputs['Fac']); nt.links.new(r.outputs['Color'],b.inputs['Base Color'])
    bu=nt.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=0.8; bu.inputs['Distance'].default_value=0.02
    nt.links.new(w.outputs['Fac'],bu.inputs['Height']); nt.links.new(bu.outputs['Normal'],b.inputs['Normal'])
    b.inputs['Roughness'].default_value=0.8
    return m
BARK=bark(); body.data.materials.append(BARK)
def mat(n,c,ro=0.5,em=None,st=0):
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=c; b.inputs['Roughness'].default_value=ro
    if em: b.inputs['Emission Color'].default_value=em; b.inputs['Emission Strength'].default_value=st
    return m
def sm(o,m): o.data.materials.append(m); bpy.context.view_layer.objects.active=o; bpy.ops.object.shade_smooth()
moss=mat('moss',(0.09,0.095,0.085,1),0.95); hair=mat('hair',(0.02,0.022,0.025,1),0.7)
white=mat('white',(0.85,0.85,0.8,1),0.2); black=mat('black',(0.0,0.0,0.0,1),0.3)
hole=mat('hole',(0.0,0.0,0.0,1),1.0); hole.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value=0
# brow ridge and long nose
bpy.ops.mesh.primitive_uv_sphere_add(radius=1,location=(0,-0.44,2.87)); o=bpy.context.object; o.scale=(0.2,0.06,0.04); o.rotation_euler=(0,0,0); sm(o,BARK)
bpy.ops.mesh.primitive_cone_add(vertices=16,radius1=0.07,radius2=0.03,depth=0.32,location=(0,-0.52,2.72)); o=bpy.context.object; o.rotation_euler=(math.radians(-15),0,0); sm(o,BARK)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.05,location=(0,-0.57,2.57)); sm(bpy.context.object,BARK)
# eyes (one a bit higher), deep under brow
for x,z in ((0.13,2.81),(-0.13,2.79)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1,location=(x,-0.46,z)); o=bpy.context.object; o.scale=(0.075,0.03,0.035); sm(o,white)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.022,location=(x-0.01*math.copysign(1,x),-0.49,z)); sm(bpy.context.object,black)
# long screaming mouth: dark hole with bark lips
bpy.ops.mesh.primitive_uv_sphere_add(radius=1,location=(0,-0.43,2.36)); o=bpy.context.object; o.scale=(0.085,0.06,0.17); sm(o,hole)
bpy.ops.mesh.primitive_torus_add(major_radius=1,minor_radius=0.18,location=(0,-0.44,2.36)); o=bpy.context.object; o.rotation_euler=(math.radians(90),0,0); o.scale=(0.1,0.19,0.1); sm(o,BARK)
# beard: many hanging moss strands
for i in range(120):
    a=random.uniform(-1.3,1.3)
    x=math.sin(a)*0.25; y=-0.33+ (1-math.cos(a))*0.2; z=random.uniform(2.25,2.6) if abs(a)>0.45 else random.uniform(2.15,2.22)
    L=random.uniform(0.6,1.4)
    bpy.ops.mesh.primitive_cone_add(vertices=6,radius1=random.uniform(0.012,0.03),radius2=0.002,depth=L,location=(x,y-0.02,z-L/2))
    o=bpy.context.object; o.rotation_euler=(math.radians(random.uniform(-8,4)),math.radians(random.uniform(-6,6)),0); sm(o,moss)
# tangled hair
for i in range(80):
    a=random.uniform(0,2*math.pi); el=random.uniform(0.2,1.2)
    p=mathutils.Vector((0,-0.15,2.85))+mathutils.Vector((math.cos(a)*math.cos(el)*0.3,math.sin(a)*math.cos(el)*0.28+0.05,math.sin(el)*0.3))
    L=random.uniform(0.3,0.7)
    bpy.ops.mesh.primitive_cone_add(vertices=6,radius1=0.03,radius2=0.004,depth=L,location=p)
    o=bpy.context.object; dirv=(p-mathutils.Vector((0,-0.1,2.8))).normalized()*0.5+mathutils.Vector((0,0.5,-1.0)); o.rotation_euler=dirv.to_track_quat('Z','Y').to_euler(); sm(o,hair)
bpy.ops.mesh.primitive_plane_add(size=20); fl=bpy.context.object; fm=mat('floor',(0.004,0.006,0.004,1),1.0); sm(fl,fm)
def light(loc,en,col,size,tg=(0,-0.3,2.4)):
    L=bpy.data.lights.new('a','AREA'); L.energy=en; L.color=col; L.size=size
    o=bpy.data.objects.new('a',L); o.location=loc; scene.collection.objects.link(o)
    o.rotation_euler=(mathutils.Vector(tg)-mathutils.Vector(loc)).to_track_quat('-Z','Y').to_euler()
light((0.3,-2.2,1.2),90,(0.8,0.95,0.6),0.8)   # sickly key from below
light((-2.5,2.0,3.5),700,(0.4,0.55,1.0),2); light((2.4,2.0,3.0),500,(0.45,0.6,1.0),1.5)
w=bpy.data.worlds.new('w'); scene.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs['Color'].default_value=(0.004,0.006,0.012,1)
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=1
cam=bpy.data.cameras.new('c'); cam.lens=50; co=bpy.data.objects.new('c',cam); co.location=(0.9,-4.4,2.3); scene.collection.objects.link(co)
co.rotation_euler=(mathutils.Vector((0,-0.3,1.85))-co.location).to_track_quat('-Z','Y').to_euler(); scene.camera=co
scene.render.engine='CYCLES'; scene.cycles.device='CPU'; scene.cycles.samples=64; scene.cycles.use_denoising=True
scene.render.resolution_x=800; scene.render.resolution_y=1000
scene.view_settings.view_transform='AgX'; scene.view_settings.look='AgX - Medium High Contrast'
scene.render.filepath='/tmp/blend3/hejkal.png'; bpy.ops.render.render(write_still=True)
