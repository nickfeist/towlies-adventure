"""Geometry Nodes adds individual tufts in Cycles close-ups only, after GLB export."""
yarn = material('Ecru yarn',(.88,.838,.773),.93,sheen=.21)

def surface_detail(cloth, density):
    tree = bpy.data.node_groups.new('Tufts on '+cloth.name, 'GeometryNodeTree')
    for mode in ('INPUT','OUTPUT'):
        tree.interface.new_socket(name='Geometry',in_out=mode,socket_type='NodeSocketGeometry')
    def node(kind,x,y):
        n = tree.nodes.new(kind)
        n.location=(x,y)
        return n
    link = tree.links.new
    original = node('NodeGroupInput',-680,150)
    match = node('GeometryNodeMaterialSelection',-680,-40)
    match.inputs[0].default_value=cloth
    scatter = node('GeometryNodeDistributePointsOnFaces',-430,75)
    scatter.inputs['Density'].default_value=density
    link(original.outputs[0],scatter.inputs['Mesh'])
    link(match.outputs[0],scatter.inputs['Selection'])
    loop = node('GeometryNodeMeshIcoSphere',-680,-320)
    loop.inputs['Radius'].default_value=.0026
    loop.inputs['Subdivisions'].default_value=2
    shade = node('GeometryNodeSetShadeSmooth',-450,-320)
    link(loop.outputs[0],shade.inputs[0])
    color = node('GeometryNodeSetMaterial',-215,-320)
    color.inputs['Material'].default_value=yarn
    link(shade.outputs[0],color.inputs[0])
    random = node('FunctionNodeRandomValue',-180,-555)
    random.data_type='FLOAT_VECTOR'
    random.inputs[0].default_value=(.64,.74,.37)
    random.inputs[1].default_value=(1.14,1.42,1.31)
    strands = node('GeometryNodeInstanceOnPoints',60,0)
    link(scatter.outputs['Points'],strands.inputs['Points'])
    link(scatter.outputs['Rotation'],strands.inputs['Rotation'])
    link(color.outputs[0],strands.inputs['Instance'])
    link(random.outputs[0],strands.inputs['Scale'])
    join = node('GeometryNodeJoinGeometry',285,160)
    link(original.outputs[0],join.inputs[0])
    link(strands.outputs[0],join.inputs[0])
    link(join.outputs[0],node('NodeGroupOutput',500,160).inputs[0])
    for ob in parts.values():
        if cloth.name in ob.data.materials and ob.name != 'Inner pleat':
            mod = ob.modifiers.new('Cotton pile (render only)','NODES')
            mod.node_group=tree
            mod.show_viewport=False

surface_detail(pile,38500)
surface_detail(plush,43000)
