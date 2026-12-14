"""Continuous topology for the cloth rim, inside wall and bowl of the smile."""
from math import sin

def mouth_patch(us,heights):
    # Cut only the front surface. Keep the back of the sheet intact.
    i = next(i for i,u in enumerate(us) if u >= .313)
    j0 = next(j for j,z in enumerate(heights) if z >= .953)
    j1 = next(j for j,z in enumerate(heights) if z >= 1.128)
    return len(us)-1-i,i,j0,j1

def sew_smile(verts,uv,faces,indices,stride,patch):
    x0,x1,z0,z1 = patch
    loop = []
    shape = []
    # Follow the rectangular cut in counterclockwise order. Each side maps
    # to a cubic Bezier so the corners are rounded even in a close-up.
    def curve(start,end,p,q,r,s):
        n = abs(end[0]-start[0])+abs(end[1]-start[1])
        for j in range(n):
            t = j/n
            a,b = 1-t,t
            loop.append(round(a*start[0]+b*end[0])+stride*round(a*start[1]+b*end[1]))
            shape.append(tuple(a**3*p[k]+3*a*a*b*q[k]+3*a*b*b*r[k]+b**3*s[k] for k in (0,1)))
    # Split the bottom for a broad, curved laugh. The top dips in the middle.
    xm = (x0+x1)//2
    curve((x0,z0),(xm,z0),(-.067,1.052),(-.053,1.025),(-.033,1.001),(0,1.001))
    curve((xm,z0),(x1,z0),(0,1.001),(.033,1.001),(.053,1.025),(.067,1.052))
    curve((x1,z0),(x1,z1),(.067,1.052),(.079,1.073),(.088,1.099),(.065,1.09))
    curve((x1,z1),(x0,z1),(.065,1.09),(.027,1.075),(-.027,1.075),(-.065,1.09))
    curve((x0,z1),(x0,z0),(-.065,1.09),(-.088,1.099),(-.079,1.073),(-.067,1.052))

    start = [verts[i] for i in loop]
    start_uv = [uv[i] for i in loop]
    def ring(scale,depth,mat,blend=1.):
        nonlocal loop
        new = []
        for i,(sx,sz) in enumerate(shape):
            px,py,pz = start[i]
            x = sx*scale
            z = 1.048+(sz-1.048)*scale
            y = -depth+.005*(sx/.08)**2+.002*sin(31*sx+10*sz)
            new.append(len(verts))
            verts.append((px+(x-px)*blend,py+(y-py)*blend,pz+(z-pz)*blend))
            u,v = start_uv[i]
            # Unroll the short return around the rim to avoid stretched loops.
            tuck = max(0,.176-depth)*blend
            uv.append((u+(x-u)*blend-tuck*sx/.08,v+(z-v)*blend-tuck*(sz-1.048)/.045))
        for i in range(len(loop)):
            faces.append((loop[i-1],loop[i],new[i],new[i-1]))
            indices.append(mat)
        loop = new

    for i in range(1,7):
        ring(1.22,.172,0,i/6)
    ring(1.11,.178,0)
    ring(1.035,.177,0)
    ring(1,.172,0)
    # The facing rolls into a velvet-lined pocket, ending in a concave floor.
    ring(.986,.168,0)
    ring(.972,.163,5)
    ring(.94,.149,5)
    ring(.83,.137,5)
    ring(.63,.131,5)
    ring(.36,.128,5)
    cap = len(verts)
    verts.append((0,-.127,1.048))
    uv.append((0,1.048))
    for i in range(len(loop)):
        faces.append((loop[i-1],loop[i],cap))
        indices.append(5)
