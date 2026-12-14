"""Rebuild the editable Towlie character, GLB and reference renders with Blender."""
import bpy, sys, os
from pathlib import Path
from math import cos, sin, pi, sqrt, exp
from mathutils import Vector
HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0,str(HERE))
from smile import mouth_patch, sew_smile
from drape import HEM, CROWN, panel, cloth_point
from materials import material, terry, trim, iris, hem, game_pile

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
game_pile(ROOT/"game/character/pile.png")
model = bpy.data.collections.new("Towlie")
scene.collection.children.link(model)
studio = bpy.data.collections.new("Portrait studio")
scene.collection.children.link(studio)
pile, plush, binding, band = terry(True), terry(False), trim(False), trim(True)
stitch = hem()
sclera = material('Porcelain',(.96,.93,.88),.43)
brown = material('Embroidered umber',(.041,.012,.012),.79)
lip = material('Velvet smile',(.054,.006,.015),.94)
pink = material('Rose',(.84,.124,.19),.72)
chestnut = iris()
sparkle = material('Catchlight',(1,1,.99),.18,glow=.65)
parts = {}

def mesh(name, verts, faces, mats, uv=None, indices=None):
    geo = bpy.data.meshes.new(name)
    geo.from_pydata(verts,[],faces)
    geo.update()
    obj = bpy.data.objects.new(name,geo)
    model.objects.link(obj)
    for m in mats:
        geo.materials.append(m)
    if uv:
        layer = geo.uv_layers.new()
        layer.data.foreach_set('uv',[t for p in geo.loops for t in uv[p.vertex_index]])
    geo.polygons.foreach_set('use_smooth',[True]*len(faces))
    if indices:
        geo.polygons.foreach_set('material_index',indices)
    parts[obj.name] = obj
    return obj

def grid(name, rows, mat, reverse=False):
    n = len(rows[0])
    faces = [(i,i+1,i+1+n,i+n) for i in range(n*(len(rows)-1)) if i%n!=n-1]
    if reverse:
        faces = [f[::-1] for f in faces]
    xyz,uv = zip(*(t for row in rows for t in row))
    return mesh(name,xyz,faces,[mat],uv)

def active(obj):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

def finish(obj, kind, **settings):
    active(obj)
    mod = obj.modifiers.new(kind,kind)
    for k,v in settings.items():
        setattr(mod,k,v)
    bpy.ops.object.modifier_apply(modifier=mod.name)

def fold(inner):
    base = HEM+(.028 if inner else 0)
    radius = .096 if inner else .162
    half = .0125
    # Cross-section of the folded binding, from the rolled lip to the pile.
    # The two valleys on each face are the sewn channels in the hem texture.
    rim = [(0,.0013),(.0012,.0032),(.003,.0041),(.004,.00355),(.0065,.00415),
           (.009,.0041),(.011,.00355),(.0125,.0042),(.014,.0038),(.016,.0044),
           (.019,.0075),(.023,half*.84)]
    heights = sorted({*[base+d for d,w in rim],base+.028,
                      *[.398+i*.004 for i in range(32)],
                      *[base+.034+(CROWN-base-.034)*i/73 for i in range(74)]})
    heights = [z for z in heights if abs(z-.46)>.066 or z in [.398+i*.004 for i in range(32)]]
    path = [(z,0) for z in heights]+[(CROWN,i*pi/28) for i in range(1,28)]+[(z,pi) for z in reversed(heights)]
    verts,uv,faces,indices = [],[],[],[]
    N = 68 if inner else 140
    left = [-1+d/.4 for d,w in rim]
    us = left + [.93*(2*i/N-1) for i in range(N+1)] + [-u for u in reversed(left)]
    M = len(us)-1
    for side in (1,-1):
        for j,(z,a) in enumerate(path):
            for i,u in enumerate(us):
                edge = min(z-base,(1-abs(u))*.4)
                w = next((h for d,h in rim if edge < d+.0001),half)
                # Ease the cloth into the hem. Keep the face in its original plane.
                fullness = max(0,min(1,(edge-.016)/.03))
                ridge = .0035 if abs(abs(z-.46)-.042)<.0025 else 0
                if .42<z<.5:
                    ridge -= .002
                xyz = cloth_point(u,z,a,inner,side,w+ridge*fullness,fullness)
                verts.append(xyz)
                x = xyz[0]
                v = z if a==0 else 2*CROWN-z+radius*a
                uv.append((x,v))
    stride = M+1
    L = stride*len(path)
    x0,x1,z0,z1 = patch = mouth_patch(us,heights)
    # Keep separate UV scales for the diamond embroidery and for the pile.
    for j in range(len(path)-1):
        z = (path[j][0]+path[j+1][0])/2
        for i in range(M):
            k = j*stride+i
            mid = (us[i]+us[i+1])*.5
            m = 0
            if .427<=z<=.493:
                m = 2
            if (1-abs(mid))*.4 < .016:
                m = 3
            elif z<base+.016:
                m = 4
            elif .409<z<.511 and m==0:
                m = 1
            face = (k,k+1,k+1+stride,k+stride)
            if inner or not (x0<=i<x1 and z0<=j<z1):
                faces.append(face)
                indices.append(m)
            faces.append(tuple(t+L for t in reversed(face)))
            indices.append(m)
        for k,sign in ((j*stride,1),(j*stride+M,-1)):
            faces.append((k,k+stride,k+stride+L,k+L)[::sign])
            indices.append(1)
    for k,sign in ((0,1),(L-stride,-1)):
        for i in range(k,k+M):
            faces.append((i,i+L,i+L+1,i+1)[::sign])
            indices.append(1)
    materials = [pile,binding,band,stitch]
    if not inner:
        sew_smile(verts,uv,faces,indices,stride,patch)
        materials.append(lip)
    # Indices 3 and 4 share the binding material, with perpendicular UVs.
    obj = mesh("Inner pleat" if inner else "Outer fold",verts,faces,materials,None,
               [m if m<4 else m-1 for m in indices])
    layer = obj.data.uv_layers.new()
    coords = []
    for face,m in zip(faces,indices):
        scale = [.25,.098,.138,.016,.016,.25][m]
        for k in face:
            x,v = uv[k]
            if m==3:
                coords.extend(((1-abs(us[k%stride]))*.4/scale,v/.073))
                continue
            if m==4:
                coords.extend(((path[(k%L)//stride][0]-base)/scale,x/.073))
                continue
            if m==1 and k>=L and max(face)>=L and min(face)<L:
                if k%stride in (0,M) and max(face)-min(face)>L+1:
                    x += .0026
                else:
                    v += .0026
            coords.extend((x/scale,v/scale))
    layer.data.foreach_set('uv',coords)
    # Near the centre the inner pleat closes tightly enough that the leaves
    # can cross the local origin. Preserve their path identity for skinning.
    front = obj.data.attributes.new('front_leaf','BOOLEAN','POINT')
    front.data.foreach_set("value", [path[(i%L)//stride][1] < pi/2 if i<2*L else True
                                     for i in range(len(verts))])
    if not inner:
        # Remove unused vertices from the cut, keeping the rim welded.
        active(obj)
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.delete_loose(use_verts=True,use_edges=False,use_faces=False)
        bpy.ops.object.mode_set(mode='OBJECT')
    return obj

fold(False)
fold(True)

def ellipsoid(name,center,radii,mat,segments=36,rings=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,location=center)
    ob = bpy.context.object
    ob.name = name
    ob.scale = radii
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    ob.data.materials.append(mat)
    for p in ob.data.polygons:
        p.use_smooth = True
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    model.objects.link(ob)
    parts[name] = ob
    return ob

def tube(name, controls, mat, steps=5, n=14):
    # Sweep a variable-radius circular section along a Catmull-Rom curve.
    points = [Vector(p) for p in controls]
    samples = []
    for i in range(len(points)-1):
        a,b,c,d = [points[max(0,min(len(points)-1,i+k))] for k in (-1,0,1,2)]
        for j in range(steps):
            t = j/steps
            samples.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    samples.append(points[-1])
    rows = []
    v = Vector((0,1,0))
    length = 0
    for i,p in enumerate(samples):
        axis = (samples[min(i+1,len(samples)-1)].xyz-samples[max(0,i-1)].xyz).normalized()
        u = v.cross(axis).normalized()
        v = axis.cross(u).normalized()
        if i:
            length += (p.xyz-samples[i-1].xyz).length
        rows.append([(p.xyz+p.w*(u*cos(j*2*pi/n)+v*sin(j*2*pi/n)),(j/n,length/.25)) for j in range(n+1)])
    ob = grid(name,rows,mat)
    active(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.remove_doubles(threshold=.00001)
    bpy.ops.mesh.fill_holes(sides=n+1)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob

def unwrap_plush(ob):
    active(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(island_margin=.007)
    bpy.ops.object.mode_set(mode='OBJECT')
    scale = sqrt(sum(p.area for p in ob.data.polygons)/.52)/.24
    for item in ob.data.uv_layers.active.data:
        item.uv *= scale


def face():
    for s,tag in [(-1,'R'),(1,'L')]:
        x,y,z = s*.112,-.168,1.24
        ellipsoid('Eye.'+tag,(x,y,z),(.088,.053,.119),sclera,48,32)
        def lens(a,b):
            return (x+a-.004*s,y-.053*sqrt(1-((a-.004*s)/.088)**2-(b/.119)**2)-.0017,z+b)
        rows = []
        for i in range(14):
            r = max(.0001,i/13)
            rows.append([(lens(.042*r*cos(t*pi/32),.058*r*sin(t*pi/32)),
                         (.5+.5*r*cos(t*pi/32),.5+.5*r*sin(t*pi/32))) for t in range(65)])
        grid('Iris.'+tag,rows,chestnut,True)
        ellipsoid('Gleam.'+tag,lens(.014,.029),(.011,.004,.013),sparkle,24,16)
        tube('Brow.'+tag,[(s*a,-panel(s*a,h)-.028,h,r) for a,h,r in [
             (.049,1.419,.001),(.054,1.421,.007),(.078,1.422,.009),
             (.116,1.410,.0088),(.144,1.390,.007),(.153,1.381,.004),(.154,1.38,.001)]],brown)
    # A small domed tongue is tucked behind the rolled lower edge.
    tongue = ellipsoid('Tongue',(-.005,-.149,1.011),(.046,.015,.022),pink,48,24)
    for v in tongue.data.vertices:
        v.co.z += .0018*(v.co.x/.045)**2-.002*exp(-((v.co.x+.005)/.007)**2)

face()

def fuse(name,objects,voxel):
    # Seamless wrists and ankles. Preserve a consistent yarn scale per UV island.
    active(objects[0])
    for obj in objects:
        obj.select_set(True)
        parts.pop(obj.name)
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = name
    parts[name] = ob
    ob.data.remesh_voxel_size = voxel
    bpy.ops.object.voxel_remesh()
    finish(ob,'SMOOTH',iterations=5,factor=.78)
    finish(ob,'DECIMATE',ratio=min(1,9200/len(ob.data.polygons)/2))
    ob.data.materials.clear()
    ob.data.materials.append(plush)
    unwrap_plush(ob)
    for p in ob.data.polygons:
        p.use_smooth = True

for s,tag in [(-1,'R'),(1,'L')]:
    arm = tube('Arm',[(s*x,y,z,r) for x,y,z,r in [
         (.283,.0,.991,.061),(.401,.0,.946,.052),(.45,-.012,.888,.049),
         (.489,-.036,.818,.046),(.517,-.065,.743,.043),
         (.536,-.096,.67,.041),(.541,-.106,.619,.043)]],plush)
    hand = [arm,ellipsoid('Palm',(s*.543,-.111,.606),(.057,.061,.077),plush)]
    for k in [-1,0,1]:
        z = .473+.024*abs(k)
        hand.append(tube('Finger',[(s*x,y+(.034+max(0,.592-h)*.253)*k,h,r) for x,y,h,r in [
            (.553,-.111,.608,.025),(.565,-.113,.559,.021),
            (.557,-.121,z+.027,.019),(.546,-.127,z+.008,.016),(.542,-.128,z,.006)]],plush))
    hand.append(tube('Thumb',[(s*x,y,z,r) for x,y,z,r in [
        (.533,-.136,.627,.034),(.501,-.151,.6,.028),(.478,-.18,.562,.022),
        (.464,-.193,.549,.008)]],plush))
    fuse('Sleeve.'+tag,hand,.005)
    leg = tube('Calf',[(s*.15,0,z,r) for z,r in [(.51,.035),(.46,.056),(.31,.051),(.22,.049),(.115,.045),(.058,.052)]],plush)
    foot = ellipsoid('Foot',(s*.164,-.057,.053),(.081,.136,.068),plush)
    for p in foot.data.vertices:
        p.co.x += s*(-p.co.y-.025)*.22
        p.co.z = max(.001,p.co.z*(1.+1.41*p.co.y)-.012)
    fuse('Foot.'+tag,[leg,foot],.005)

# Rig and export are independent of the portrait studio.
exec((HERE/'rig.py').read_text())
exec((HERE/'tufts.py').read_text())

def aim(obj,at):
    obj.rotation_euler = (Vector(at)-obj.location).to_track_quat('-Z','Y').to_euler()

def light(name,loc,power,size,color):
    bulb = bpy.data.lights.new(name,'AREA')
    bulb.energy = power
    bulb.shape = 'DISK'
    bulb.size = size
    bulb.color = color
    obj = bpy.data.objects.new(name,bulb)
    studio.objects.link(obj)
    obj.location = loc
    aim(obj,(0,0,.94))

def camera(angle,scale=2.04):
    cam.location = (sin(angle)*6,-cos(angle)*6,1.44)
    aim(cam,(0,0,.857))
    cam.data.ortho_scale = scale

bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.001))
ground = bpy.context.object
ground.name = 'Seamless sand backdrop'
ground.data.materials.append(material('Linen',(.82,.72,.603)))
scene.collection.objects.unlink(ground)
studio.objects.link(ground)
scene.world = bpy.data.worlds.new('Softbox')
scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.74,.78,.9,1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value=.52
light('Softbox',(4.1,-1.9,4.2),645,2.0,(1,.92,.81))
light('Skylight',(-3,-1,2.7),103,3.4,(.77,.84,1))
light('Rim',(1.1,2.3,3.4),330,2,(1,.96,.85))
cam = bpy.data.objects.new('Portrait',bpy.data.cameras.new('Portrait'))
studio.objects.link(cam)
scene.camera=cam
cam.data.type='ORTHO'
camera(.31)
scene.render.engine = 'CYCLES'
scene.cycles.samples = int(os.getenv('SAMPLES','6'))
scene.cycles.max_bounces = 4
scene.cycles.use_denoising = True
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.render.resolution_x = scene.render.resolution_y = int(os.getenv('SIZE','832'))
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGB'
bpy.context.preferences.filepaths.save_version = 0
active(parts['Outer fold'])
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        space = area.spaces.active
        space.region_3d.view_distance = 3.2
        space.region_3d.view_location=(0,0,.86)
        space.region_3d.view_rotation=cam.rotation_euler.to_quaternion()
        space.overlay.show_overlays=False
        space.shading.color_type='MATERIAL'
studio.hide_select = True
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Towlie.blend'))
def wave_pose():
    # Static portrait using the same joints as the game's procedural wave.
    from mathutils import Matrix
    def tilt(name, angle, axis='Y'):
        joint = rig.pose.bones[name]
        frame = joint.bone.matrix_local.to_3x3()
        joint.rotation_quaternion = (frame.inverted() @ Matrix.Rotation(angle,3,axis) @ frame).to_quaternion()
    tilt('Crown',-.101)
    tilt('UpperArm.L',-1.08)
    tilt('Forearm.L',-1.18)
    hand = rig.pose.bones['Hand.L']
    frame = hand.bone.matrix_local.to_3x3()
    hand.rotation_quaternion = (frame.inverted() @ Matrix.Rotation(-.47,3,'Y') @ Matrix.Rotation(1.45,3,'Z') @ frame).to_quaternion()

(ROOT/'previews').mkdir(exist_ok=True)
for view in os.getenv('VIEWS','portrait').split(','):
    for joint in rig.pose.bones:
        joint.rotation_quaternion.identity()
    if not view:
        continue
    if view == 'hello':
        wave_pose()
        camera(-.18)
    elif view == 'turnaround':
        # One studio, four linked copies for direct comparison at matched scale.
        scene.render.resolution_x = round(scene.render.resolution_y*2.85)
        camera(0,5.56)
        for index,angle in enumerate((0,.78,pi/2,pi)):
            dupe = bpy.data.objects.new('View',None)
            studio.objects.link(dupe)
            dupe.instance_type = 'COLLECTION'
            dupe.instance_collection = model
            dupe.location.x = [-2.011,-.58,.65,1.889][index]
            dupe.rotation_euler.z = angle
        scene.collection.children.unlink(model)
    else:
        camera({'portrait':.31,'front':0,'side':pi/2,'back':pi,'quarter':-.85}[view])
    scene.render.filepath = str(ROOT/'previews'/(view+'.png'))
    bpy.ops.render.render(write_still=True)
