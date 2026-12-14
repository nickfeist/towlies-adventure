"""Bind the meshes in build.py to a compact, animation-ready deformation rig."""
skeleton = bpy.data.armatures.new('Towlie')
rig = bpy.data.objects.new('TowlieRig',skeleton)
model.objects.link(rig)
active(rig)
bpy.ops.object.mode_set(mode='EDIT')

def bone(name,head,tail,parent=None):
    b = skeleton.edit_bones.new(name)
    b.head,b.tail = head,tail
    if parent:
        b.parent = skeleton.edit_bones[parent]

bone('Body',(0,0,.27),(0,0,.91))
bone('Crown',(0,0,.91),(0,0,1.66),'Body')
# Five vertical strips per panel, with hinges above the band, at the band
# and just above the free hem. All hinges share one rest orientation.
columns = (-.39, -.195, 0., .195, .39)
levels = (.725, .505, .35, .218)
for panel_name, y in [('Front',-.126), ('Back',.126)]:
    for col,x in enumerate(columns):
        parent = 'Body'
        for row,(top,bottom) in enumerate(zip(levels,levels[1:])):
            name = f'{panel_name}_{col}_{row}'
            bone(name,(x,y,top),(x,y,bottom),parent)
            parent = name

for side,tag in [(-1,'.R'),(1,'.L')]:
    shoulder = (.364*side,0,.964)
    elbow = (.49*side,-.036,.818)
    wrist = (.536*side,-.096,.67)
    bone('UpperArm'+tag,shoulder,elbow,'Crown')
    bone('Forearm'+tag,elbow,wrist,'UpperArm'+tag)
    bone('Hand'+tag,wrist,(.55*side,-.118,.523),'Forearm'+tag)
    bone('Leg'+tag,(.15*side,0,.295),(.15*side,0,.077),'Body')
    bone('Sole'+tag,(.15*side,0,.077),(.17*side,-.16,.05),'Leg'+tag)
    bone('Lid'+tag,(.112*side,-.162,1.24),(.112*side,-.162,1.36),'Crown')
bpy.ops.object.mode_set(mode='OBJECT')
rig.show_in_front=True
skeleton.display_type='STICK'

def smooth(t):
    t = max(0,min(1,t))
    return t*t*(3-2*t)

def cloth_weights(x,z,front):
    # Use a common deformation field for the nested sheets and all their trim.
    # Blend across the two nearest strips and rows to stay within four weights.
    if z >= .725:
        neck = smooth((z-.725)/.225)
        return {'Body':1-neck, 'Crown':neck}
    across = max(0.,min(4.,(x-columns[0])/.195))
    left = min(3,int(across))
    mix = across-left
    mix = .6*mix + .4*smooth(mix)
    if z > .605:
        row,t = -1,smooth((.725-z)/.12)
    elif z > .423:
        row,t = 0,smooth((.605-z)/.182)
    else:
        row,t = 1,smooth((.423-z)/.146)
    panel_name = 'Front' if front else 'Back'
    result = {}
    for j,w in [(row,1-t),(row+1,t)]:
        if j < 0:
            result['Body'] = w
        else:
            result[f'{panel_name}_{left}_{j}'] = w*(1-mix)
            result[f'{panel_name}_{left+1}_{j}'] = w*mix
    return result

def weights(name,position):
    x,y,z = position
    tag = name[-2:]
    if name.startswith('Sleeve'):
        upper = smooth((z-.753)/.129)
        hand = smooth((.723-z)/.105)
        return {'UpperArm'+tag:upper,'Forearm'+tag:1-upper-hand,'Hand'+tag:hand}
    if name.startswith('Foot'):
        ankle = smooth((.134-z)/.063)
        hip = smooth((z-.29)/.125)
        return {'Body':hip,'Leg'+tag:1-ankle-hip,'Sole'+tag:ankle}
    if name.startswith(('Eye','Iris','Gleam')):
        return {'Lid'+tag:1}
    return {'Crown':1}

for name,ob in parts.items():
    groups = {}
    front = ob.data.attributes.get('front_leaf')
    for vert in ob.data.vertices:
        mapping = (cloth_weights(vert.co.x,vert.co.z,front.data[vert.index].value)
                   if front else weights(name,vert.co))
        for joint,weight in mapping.items():
            if weight<1.e-6:
                continue
            if joint not in groups:
                groups[joint]=ob.vertex_groups.new(name=joint)
            groups[joint].add([vert.index],weight,'REPLACE')
    if front:
        ob.data.attributes.remove(front)
    ob.parent = rig
    ob.modifiers.new('Towlie skeleton','ARMATURE').object = rig
    ob.select_set(True)

bpy.ops.export_scene.gltf(filepath=str(ROOT/'game/character/Towlie.glb'),
                          use_selection=True,export_format='GLB',export_animations=False,
                          export_tangents=False,export_yup=True)
