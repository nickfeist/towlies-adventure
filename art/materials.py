"""Packed, tileable PBR materials for the Blender master and glTF."""
import bpy
import numpy as np
import tempfile
from pathlib import Path

def texture(name, pixels, data=False):
    height, width = pixels.shape[:2]
    img = bpy.data.images.new(name, width, height, alpha=False)
    if data:
        img.colorspace_settings.name = 'Non-Color'
    rgba = np.ones((height,width,4), dtype='f')
    rgba[:,:,:3] = pixels
    img.pixels.foreach_set(rgba.ravel())
    with tempfile.TemporaryDirectory() as directory:
        img.filepath_raw = str(Path(directory) / (name+'.png'))
        img.file_format = 'PNG'
        img.save()
        img.pack()
    img.filepath_raw = '//' + name + '.png'
    return img

def material(name, rgb, rough=.8, normal=None, sheen=0, glow=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    tree = m.node_tree
    shader = tree.nodes.get('Principled BSDF')
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Sheen Weight'].default_value = sheen
    def sampler(image, loc):
        node = tree.nodes.new('ShaderNodeTexImage')
        node.image = image
        node.location = loc
        return node.outputs[0]
    if isinstance(rgb,bpy.types.Image):
        tree.links.new(sampler(rgb,(-590,260)), shader.inputs['Base Color'])
    else:
        m.diffuse_color = (*rgb,1)
        shader.inputs['Base Color'].default_value = (*rgb,1)
    if glow:
        shader.inputs['Emission Color'].default_value = (1,1,1,1)
        shader.inputs['Emission Strength'].default_value = glow
    if normal:
        mapper = tree.nodes.new('ShaderNodeNormalMap')
        mapper.location = (-300,-110)
        tree.links.new(sampler(normal,(-590,-110)),mapper.inputs['Color'])
        tree.links.new(mapper.outputs[0],shader.inputs['Normal'])
    return m

def fabric(name, h, tone, step=1):
    # Height is in texels. Bake the tangent-space gradients for real-time use.
    dy,dx = [(np.roll(h,1,i)-np.roll(h,-1,i))*.5 for i in (0,1)]
    normal = np.stack((dx,dy*step,np.ones_like(dx)),axis=-1)
    normal /= np.linalg.norm(normal,axis=-1,keepdims=True)
    color = tone[:,:,None]*np.array([.973,.958,.933])
    return material(name,texture(name+' Cotton',color),.91,
                    texture(name+' Loops',normal*.5+.5,True),.24)

def terry(ribbed):
    rng = np.random.default_rng(508)
    y,x = np.indices((1024,1024),dtype='f')/1024
    tau = 2*np.pi
    def noise(n,m):
        grid = rng.standard_normal((n,m)).astype('f')
        u,v = x*m,y*n
        i,j = u.astype(int),v.astype(int)
        a,b = u-i,v-j
        left = grid[j,i]*(1-a)+grid[j,(i+1)%m]*a
        right = grid[(j+1)%n,i]*(1-a)+grid[(j+1)%n,(i+1)%m]*a
        return left*(1-b)+right*b
    warp = x+.002*noise(8,14)+.0009*noise(37,61)
    ribs = (.5+.5*np.cos(tau*warp*12))**2 if ribbed else 0
    # Three staggered sets of curled yarn, with irregular loop size and spacing.
    piles = []
    for k in range(3):
        u = warp*56+.19*noise(56,56)+k*.41
        v = y*72+.22*noise(57,73)+.24*np.sin(u*3.14159)+k*.39
        r = np.sqrt((u%1-.5)**2+((v%1-.5)*.89)**2)
        loop = np.exp(-((r-.19)/.20)**2)
        piles.append(loop*(1+.23*noise(66,54)))
    pile = np.maximum.reduce(piles)+.14*sum(piles)
    fine = noise(350,395)
    h = 5.4*pile+5.5*ribs+.64*fine+noise(156,127)
    tone = np.clip(.78+.29*(pile-1.19)+.131*ribs+.048*fine,.4,1)
    return fabric('Ribbed terry' if ribbed else 'Plush terry',h,tone)

def trim(diamond):
    y,x = np.indices((512,512),dtype='f')/512
    a,b = (x+y)*2*np.pi,(x-y)*2*np.pi
    fine = .23*np.sin(73*a)+.19*np.sin(71*b)
    h = fine
    if diamond:
        h = h+2.6*(np.cos(6*a)+np.cos(6*b))
        h -= 1.9*((.5+.5*np.cos(6*a))**8+(.5+.5*np.cos(6*b))**8)
    return fabric('Diamond weave' if diamond else 'Bound edge',h,.864+.023*h)

def iris():
    y,x = (np.indices((512,512),dtype='f')-255.5)/255.5
    r = np.hypot(x,y)
    a = np.arctan2(y,x)+.017*np.sin(r*19)
    streaks = .08*np.sin(a*109)+.14*np.cos(73*a+3*r)+.14*np.sin(141*a-7*r)+.09*np.sin(39*a)
    amber = np.clip((1-r)*7,0,1)*np.clip((r-.49)*8,0,1)
    amber *= (.58-.47*y+streaks)*(.84+.16*np.sin(r*36))
    rgb = np.array([.082,.046,.043])+amber[:,:,None]*np.array([.58,.315,.145])
    rgb[r<.54] = [.023,.017,.034]
    rgb += (np.clip(y,0,1)**2)[:,:,None]*[.044,.059,.084]
    return material('Chestnut',texture('Iris',np.clip(rgb,0,1)),.32)

def hem():
    # One perpendicular section of binding, repeated every eight lockstitches.
    y,x = np.indices((1024,256),dtype='f')
    y,x = y/1024,x/256
    angle = 2*np.pi
    weave = np.sin(angle*19*x)*np.cos(angle*81*y)
    thread = np.zeros_like(x)
    channel = np.zeros_like(x)
    for pos in (.24,.75):
        u = (x-pos+.013*np.sin(angle*8*y))
        v = (y*8)%1-.5
        channel += np.exp(-(u/.108)**2)*(.65+.4*np.cos(angle*v)**4)
        thread += np.exp(-(u/.051)**2-(v/.405)**8)
    height = .68*weave + 7.5*thread - 4.7*channel + 1.8*np.sin(angle*x)**2
    shade = .853 + .047*weave + .456*thread - .39*channel
    return fabric('Lockstitch',height,np.clip(shade,.44,1.0))

def game_pile(path):
    """Bake a seamless tile of yarn curls. RG encodes tangent slope and B is height."""
    rng = np.random.default_rng(179)
    y,x = np.indices((512,512),dtype='f')/512
    field = np.zeros_like(x)
    for count in (31,38,53):
        # The highest yarn wins where neighbouring loops overlap.
        shift,scale,high = rng.random((3,2,count,count)).astype('f')
        for i in (-1,0,1):
            for j in (-1,0,1):
                ix,iy = (x*count).astype(int)+i, (y*count).astype(int)+j
                cell = (slice(None),iy%count,ix%count)
                dx,dy = (np.array([x*count-ix,y*count-iy])-.5-.82*(shift[cell]-.5))*(.76+.52*scale[cell])
                r = np.sqrt(dx**2+dy**2)
                height = (.64+.34*high[cell][0]) * np.exp(-((r-.168)/.236)**2)
                field = np.maximum(field, height)
    field = np.clip(field+.033*rng.standard_normal(x.shape),0,1)
    dy,dx = [(np.roll(field,1,i)-np.roll(field,-1,i))*2.7 for i in (0,1)]
    norm = np.sqrt(dx**2+dy**2+1)
    image = texture('Pile relief',np.stack((.5+.5*dx/norm,.5+.5*dy/norm,field),axis=-1),True)
    image.filepath_raw = str(path)
    image.save()
    bpy.data.images.remove(image)
