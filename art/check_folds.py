"""Run with blender -b art/Towlie.blend --python-exit-code 1 -P art/check_folds.py."""
import bpy, bmesh
from mathutils.bvhtree import BVHTree
from mathutils import Vector

# Test just the actual folded fabric, with all other geometry excluded.
cloth = bmesh.new()
for name in ('Outer fold','Inner pleat'):
    cloth.from_mesh(bpy.data.objects[name].data)
assert 'Core' not in bpy.data.objects
assert not any(not e.is_manifold for e in cloth.edges), 'An open edge in the towel'
tree = BVHTree.FromBMesh(cloth)
cloth.free()

# Parallel rays across the upper profile. Any stretch of daylight between hits
# on a scanline indicates a through-hole. Ignore grazing rays at the boundary.
gaps = []
tested = 0
for side in (-1,1):
    for angle in (-.12,0,.12):
        direction = Vector((-side,angle,0)).normalized()
        for row in range(215):
            z = 1.080+row*.003
            hits = []
            for col in range(-80,81):
                origin = (side*.5,col*.003-.5*angle,z)
                hit = tree.ray_cast(origin,direction,1.1)[0]
                if hit is not None:
                    hits.append(col)
                tested += 1
            if hits and (hits[-1]-hits[0]+1 != len(hits)):
                gaps.append((side,angle,z,set(range(hits[0],hits[-1]+1)).difference(hits)))
print('Profile rays:',tested,'gaps:',len(gaps),gaps[:4])
assert not gaps
# The smile is recessed into the cloth. Trace from the front to the lining.
obj = bpy.data.objects['Outer fold']
def depth(z):
    hit,position,normal,idx = obj.ray_cast((0,-.4,z),(0,1,0))
    assert hit
    return position.y,obj.data.materials[obj.data.polygons[idx].material_index].name
cavity,material = depth(1.046)
rim,_ = depth(1.087)
print('Smile depth:',cavity-rim,'m')
assert material == 'Velvet smile' and cavity-rim > .030
assert bpy.data.objects['Tongue'].dimensions.y > .02
