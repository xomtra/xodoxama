# Shared preview scene for the dog and the cat (pes.py, kocka.py): a sunny meadow with bushes,
# daisies and clouds, black outlines like a drawing. exec()'d by those scripts after their floor marker.
def meadow(out, target=(0, 0, 1.25), cam=(0, -4.6, 1.5), lens=40, size=(1000, 1000)):
    import bpy, math, random, mathutils
    scene = bpy.context.scene
    rnd = random.Random(7)
    def mat(n, c, ro=0.5, em=None, st=0):
        m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
        b.inputs['Base Color'].default_value = c; b.inputs['Roughness'].default_value = ro
        if em: b.inputs['Emission Color'].default_value = em; b.inputs['Emission Strength'].default_value = st
        return m
    def add(prim, m, loc, scale=(1, 1, 1), rot=(0, 0, 0), **kw):
        getattr(bpy.ops.mesh, 'primitive_' + prim + '_add')(location=loc, **kw)
        o = bpy.context.object; o.scale = scale; o.rotation_euler = rot; o.data.materials.append(m)
        for p in o.data.polygons: p.use_smooth = True
        return o
    # outlines only on the characters, bushes and clouds, not on the grass and daisies
    lined = bpy.data.collections.new('Lined'); scene.collection.children.link(lined)
    for o in list(scene.objects):
        if o.type == 'MESH': lined.objects.link(o)
    bpy.ops.mesh.primitive_plane_add(size=40); g = bpy.context.object; g.data.materials.append(mat('grass', (0.25, 0.6, 0.12, 1), 0.9))
    # Freestyle draws stray lines over a huge two-triangle plane, so split it up
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.subdivide(number_cuts=40); bpy.ops.object.mode_set(mode='OBJECT')
    bush = mat('bush', (0.18, 0.5, 0.1, 1), 0.9)
    for i in range(14):
        sz = 0.75 + rnd.uniform(0, 0.3)
        lined.objects.link(add('uv_sphere', bush, (-4 + i*0.62 + rnd.uniform(-0.2, 0.2), 3.2 + rnd.uniform(-0.3, 0.3), sz*0.85), (0.7, 0.6, sz), segments=24, ring_count=12))
    petal = mat('petal', (0.98, 0.98, 0.98, 1), 0.5); yellow = mat('middle', (1, 0.6, 0.05, 1), 0.5)
    for (x, y) in [(-2.2, -1.2), (2.4, -0.9), (-1.6, 0.6), (-0.2, -1.6), (1.1, -1.9)]:
        for k in range(10):
            a = k/10*2*math.pi
            add('uv_sphere', petal, (x+0.08*math.cos(a), y+0.08*math.sin(a), 0.03), (0.07, 0.025, 0.01), (0, 0, a), segments=12, ring_count=6)
        add('uv_sphere', yellow, (x, y, 0.04), (0.04, 0.04, 0.02), segments=12, ring_count=6)
    cloud = mat('cloud', (1, 1, 1, 1), 1, (0.85, 0.92, 1, 1), 1.2)
    for i in range(4):
        for j in range(4):
            lined.objects.link(add('uv_sphere', cloud, (-2.5+i*1.9+j*0.25, 8, 3.6+rnd.uniform(0, 0.4)+0.15*(j % 2)), (0.4, 0.2, 0.25), segments=16, ring_count=8))
    w = bpy.data.worlds.new('sky'); scene.world = w; w.use_nodes = True
    w.node_tree.nodes['Background'].inputs['Color'].default_value = (0.3, 0.6, 1.0, 1); w.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.9
    sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 3.5; sun.angle = math.radians(8)
    so = bpy.data.objects.new('sun', sun); so.rotation_euler = (math.radians(50), math.radians(-20), math.radians(-30)); scene.collection.objects.link(so)
    c = bpy.data.cameras.new('cam'); c.lens = lens; co = bpy.data.objects.new('cam', c); co.location = cam; scene.collection.objects.link(co)
    co.rotation_euler = (mathutils.Vector(target) - co.location).to_track_quat('-Z', 'Y').to_euler(); scene.camera = co
    scene.render.use_freestyle = True; scene.render.line_thickness = 1.6
    fs = scene.view_layers[0].freestyle_settings
    ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new('outline')
    if ls.linestyle is None: ls.linestyle = bpy.data.linestyles.new('outline')
    ls.select_by_visibility = True; ls.select_by_collection = True; ls.collection = lined
    ls.linestyle.color = (0.02, 0.02, 0.02); ls.select_crease = False; ls.select_silhouette = True; ls.select_border = False
    scene.render.engine = 'CYCLES'; scene.cycles.device = 'CPU'; scene.cycles.samples = 48; scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.view_settings.view_transform = 'Standard'
    scene.render.filepath = out; bpy.ops.render.render(write_still=True)
