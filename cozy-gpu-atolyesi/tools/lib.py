"""Shared helpers for the workshop scene (Blender 5 / bpy). Z up, +Y is the back wall."""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix

KAY = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                   'assets/kaykit/addons/kaykit_furniture_bits/Assets/gltf/')
random.seed(7)


def srgb(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4) for x in c) + (1,)


_mats = {}


def mat(name, col, rough=.7, metal=0., var=.12, scale=6., stretch=(1, 1, 1), wear=.0,
        wear_col=None, bump=.15, emit=0., grain=0., col2=None, spec=.4):
    """Painted / wooden / metal material: colour drift, worn edges and fine surface relief."""
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    b = N.get('Principled BSDF')
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    b.inputs['Specular IOR Level'].default_value = spec
    tc = N.new('ShaderNodeAttribute')
    tc.attribute_name = 'oc'
    mp = N.new('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = stretch
    L.new(tc.outputs['Vector'], mp.inputs['Vector'])
    n = N.new('ShaderNodeTexNoise')
    n.inputs['Scale'].default_value = scale
    n.inputs['Detail'].default_value = 6
    n.inputs['Roughness'].default_value = .6
    n.inputs['Distortion'].default_value = grain
    L.new(mp.outputs[0], n.inputs['Vector'])
    ramp = N.new('ShaderNodeValToRGB')
    c = srgb(col)
    d = srgb(col2) if col2 else tuple(x * (1 - var * 2.2) for x in c[:3]) + (1,)
    e = tuple(min(1, x * (1 + var)) for x in c[:3]) + (1,)
    ramp.color_ramp.elements[0].position = .32
    ramp.color_ramp.elements[1].position = .68
    ramp.color_ramp.elements[0].color = d
    ramp.color_ramp.elements[1].color = e
    L.new(n.outputs[0], ramp.inputs[0])
    out = ramp.outputs[0]
    if wear > 0:
        bv = N.new('ShaderNodeBevel')
        bv.inputs['Radius'].default_value = .035
        bv.samples = 6
        geo = N.new('ShaderNodeNewGeometry')
        dot = N.new('ShaderNodeVectorMath')
        dot.operation = 'DOT_PRODUCT'
        L.new(bv.outputs[0], dot.inputs[0])
        L.new(geo.outputs['Normal'], dot.inputs[1])
        inv = N.new('ShaderNodeMath')
        inv.operation = 'SUBTRACT'
        inv.inputs[0].default_value = 1
        L.new(dot.outputs['Value'], inv.inputs[1])
        n2 = N.new('ShaderNodeTexNoise')
        n2.inputs['Scale'].default_value = 9
        n2.inputs['Detail'].default_value = 8
        L.new(tc.outputs['Vector'], n2.inputs['Vector'])
        mul = N.new('ShaderNodeMath')
        mul.operation = 'MULTIPLY'
        L.new(inv.outputs[0], mul.inputs[0])
        L.new(n2.outputs[0], mul.inputs[1])
        r2 = N.new('ShaderNodeMapRange')
        r2.inputs['From Min'].default_value = .02
        r2.inputs['From Max'].default_value = .10
        r2.inputs['To Max'].default_value = wear
        L.new(mul.outputs[0], r2.inputs[0])
        mx = N.new('ShaderNodeMix')
        mx.data_type = 'RGBA'
        L.new(r2.outputs[0], mx.inputs['Factor'])
        L.new(out, mx.inputs['A'])
        mx.inputs['B'].default_value = srgb(wear_col) if wear_col else tuple(min(1, x * 1.9 + .06) for x in c[:3]) + (1,)
        out = mx.outputs['Result']
    L.new(out, b.inputs['Base Color'])
    if bump:
        bp = N.new('ShaderNodeBump')
        bp.inputs['Strength'].default_value = bump
        bp.inputs['Distance'].default_value = .02
        L.new(n.outputs[0], bp.inputs['Height'])
        L.new(bp.outputs[0], b.inputs['Normal'])
    if emit:
        b.inputs['Emission Color'].default_value = c
        b.inputs['Emission Strength'].default_value = emit
    _mats[name] = m
    return m


def wood(name, col, dark, axis='x', scale=3.2, wear=.35, rough=.62):
    st = {'x': (.35, 5, 5), 'y': (5, .35, 5), 'z': (5, 5, .35)}[axis]
    return mat(name, col, rough, col2=dark, scale=scale, stretch=st, grain=1.1, wear=wear, bump=.3)


def link(o):
    if o.name not in bpy.context.scene.collection.all_objects:
        bpy.context.scene.collection.objects.link(o)
    return o


def finish(bm, name, m, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0., seg=2, smooth=True, parent=None):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    link(o)
    o.location = loc
    o.rotation_euler = [math.radians(a) for a in rot]
    if m:
        me.materials.append(m)
    if bevel:
        md = o.modifiers.new('b', 'BEVEL')
        md.width = bevel
        md.segments = seg
        md.limit_method = 'ANGLE'
        md.angle_limit = math.radians(40)
        md.harden_normals = True
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=math.radians(42))
    if parent:
        o.parent = parent
    return o


def box(name, size, loc, m, bevel=.02, rot=(0, 0, 0), wob=0., seg=2, parent=None):
    """Box centred on loc. wob nudges corners so nothing looks machine perfect."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if wob:
            v.co += Vector([random.uniform(-wob, wob) for _ in range(3)])
    return finish(bm, name, m, loc, rot, bevel, seg, parent=parent)


def cyl(name, r, h, loc, m, bevel=.01, rot=(0, 0, 0), r2=None, n=20, parent=None, seg=2):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=h)
    return finish(bm, name, m, loc, rot, bevel, seg, parent=parent)


def ball(name, r, loc, m, scale=(1, 1, 1), rot=(0, 0, 0), n=16, parent=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=n, v_segments=max(6, n * 2 // 3), radius=r)
    for v in bm.verts:
        v.co = Vector([v.co[i] * scale[i] for i in range(3)])
    return finish(bm, name, m, loc, rot, parent=parent)


def lathe(name, prof, loc, m, n=24, rot=(0, 0, 0), parent=None):
    bm = bmesh.new()
    rings = []
    for r, z in prof:
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), z))
                      for i in range(n)] if r > 1e-5 else [bm.verts.new((0, 0, z))])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            f = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
            u = []
            [u.append(v) for v in f if v not in u]
            if len(u) > 2:
                bm.faces.new(u)
    return finish(bm, name, m, loc, rot, parent=parent)


def tube(name, pts, r, m, parent=None, res=3, cyclic=False):
    cu = bpy.data.curves.new(name, 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = r
    cu.bevel_resolution = res
    cu.resolution_u = 6
    s = cu.splines.new('NURBS')
    s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts):
        p.co = (*q, 1)
    s.use_endpoint_u = True
    s.use_cyclic_u = cyclic
    s.order_u = 3
    tmp = bpy.data.objects.new(name + '_c', cu)
    link(tmp)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp)
    o = bpy.data.objects.new(name, me)
    link(o)
    me.materials.clear()
    me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = True
    if parent:
        o.parent = parent
    return o


def kay(fname, loc, rotz=0, scale=1., hue=.522, sat=.8, val=.8):
    """KayKit prop (CC0). hue shift pulls its bright blue / orange into our palette."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=KAY + fname + '.gltf')
    new = [o for o in bpy.data.objects if o not in before]
    r = bpy.data.objects.new(fname, None)
    link(r)
    key = ('kay', hue, sat, val)
    for o in new:
        if o.parent is None:
            o.parent = r
        if o.type != 'MESH':
            continue
        for s in o.material_slots:
            if key not in _mats:
                m = s.material.copy()
                nt = m.node_tree
                b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
                b.inputs['Roughness'].default_value = .72
                src = b.inputs['Base Color'].links[0].from_socket
                uvn = nt.nodes.new('ShaderNodeUVMap')
                uvn.uv_map = 'UVMap'
                nt.links.new(uvn.outputs[0], src.node.inputs['Vector'])
                h = nt.nodes.new('ShaderNodeHueSaturation')
                h.inputs['Hue'].default_value = .5 if hue is None else hue
                h.inputs['Saturation'].default_value = sat
                h.inputs['Value'].default_value = val
                nt.links.new(src, h.inputs['Color'])
                nt.links.new(h.outputs[0], b.inputs['Base Color'])
                _mats[key] = m
            s.material = _mats[key]
    r.location = loc
    r.rotation_euler = (0, 0, math.radians(rotz))
    r.scale = (scale,) * 3
    return r


def text(name, s, size, loc, m, rot=(0, 0, 0), font=None, parent=None, ext=.002):
    cu = bpy.data.curves.new(name, 'FONT')
    cu.body = s
    cu.size = size
    cu.align_x = 'CENTER'
    cu.align_y = 'CENTER'
    cu.extrude = ext
    cu.resolution_u = 3
    if font:
        cu.font = bpy.data.fonts.load(font, check_existing=True)
    t = bpy.data.objects.new(name + '_c', cu)
    link(t)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(t)
    o = bpy.data.objects.new(name, me)
    link(o)
    me.materials.clear()
    me.materials.append(m)
    o.location = loc
    o.rotation_euler = [math.radians(a) for a in rot]
    if parent:
        o.parent = parent
    return o


def freeze(objs):
    """Apply modifiers, stamp object-space coords (+ random offset) so materials survive joining."""
    dg = bpy.context.evaluated_depsgraph_get()
    done = []
    for o in objs:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        done.append((o, me))
    for o, me in done:
        o.modifiers.clear()
        o.data = me
        off = Vector([random.uniform(-40, 40) for _ in range(3)])
        a = me.attributes.new('oc', 'FLOAT_VECTOR', 'POINT')
        s = o.matrix_world.to_scale()
        for v in me.vertices:
            a.data[v.index].vector = Vector([v.co[i] * s[i] for i in range(3)]) + off
