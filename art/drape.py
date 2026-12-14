"""Rest shapes of the two folded sheets. All distances are in metres."""
from math import exp, sin, cos, pi

CROWN = 1.551
HEM = .226

def smooth(t):
    t = min(1,max(0,t))
    return t*t*(3-2*t)

def width(z):
    # Ease over the shoulders and let the free corners splay out a little.
    return .388 + .008*cos(5.1*z+.4) + .006*sin(9*z) + .026*smooth((.58-z)/.35)

def rise(u,z):
    hem = smooth((.81-z)/.52)
    top = smooth((z-1.13)/.42)
    return (.022*hem-.012*top)*u*u + .006*sin(u*4+z*2.4) + .003*cos(u*8-z*3) + hem*.006*sin(u*12+1.1)

def panel(x,z,back=False):
    """Big folds support the finer flutes, which wander with the cloth grain."""
    u = x/width(z)
    free = smooth((.84-z)/.61)
    side = abs(u)
    around_face = exp(-((z-1.21)/.291)**6-(x/.246)**6) if not back else 0.
    # Break up the straight vertical channels with gathers at the hem and arm roots.
    shoulder = exp(-((z-.94)/.18)**2)
    tension = .011*sin(4.6*z+7*x)+.007*sin(9*z-4*x)+.015*shoulder*u
    s = x + tension + .005*free*sin(18*x-5*z)
    depth = .009*sin(22*s+2*z)+.004*sin(47*s-2*z)+.003*cos(75*s+.9*z)
    depth += free*(.012*sin(25*s+1)+.006*cos(40*s+2*z))
    depth -= .018*shoulder*exp(-((side-.79)/.125)**2)
    depth += .008*exp(-((z-.85-.13*side)/.07)**2)*side**2
    # The small ribs flatten in the woven band, and around the eye sockets.
    plain = 1-smooth((abs(z-.46)-.047)/.014)
    phase = 2*pi*43*(x+.38*tension)+.57*sin(59*x-3*z)
    ribs = (.0044+.0013*sin(12*z+20*x))*(1-.82*plain)*sin(phase)
    curve = .162+.032*free**2-.017*sin(pi*(CROWN-z)/(CROWN-HEM))**2
    curve -= (.024-.01*free)*side**3
    return curve+(depth+ribs)*(1-.86*around_face)-.004*plain

def inner_radius(x,z,back):
    """A second sheet doubles back on itself.

    At the selvedge its front and back pinch together above the arm. Farther in,
    the sheet follows the outside towel, then curls inward to meet its opposite
    face. This closes the line of sight across the top without a solid insert.
    """
    t = abs(x)
    crown = exp(-((z-CROWN)/.109)**2)
    arm = exp(-((z-.887)/.168)**2)
    free = smooth((.67-z)/.407)
    edge = .017+.080*crown+.047*arm+.061*free
    # The sewn edge sits proud of the compressed terry immediately behind it.
    edge -= .050*crown*smooth((.368-t)/.044)
    edge += .003*sin(13*z+4*x)+.004*sin(21*z+3*x)*free
    # The hidden ridge touches the underside of the outer towel. The lip of
    # the inner fold stays visible when looking along the crown.
    under = panel(x,z,back)-.028
    shoulder = smooth((.322-t)/.091)
    curve = edge*(1-shoulder) + under*shoulder
    tuck = smooth((.235-t)/.205)
    centre = .0122 + .026*smooth((.39-z)/.125)
    return curve*(1-tuck) + centre*tuck

def cloth_point(u,z,a,inner,side,w,fullness):
    back = a==pi
    x = u*(width(z)-(.013 if inner else 0))
    if inner:
        r = inner_radius(x,z,back)
    else:
        r = panel(x,z,back)+.0065
        if side<0:
            w += .011*fullness
            if a==0:
                # Leave room behind the smile pocket for the back of the towel.
                w += .020*exp(-(x/.106)**6-((z-1.048)/.074)**6)
    r += side*w
    if inner and side<0 and a not in (0,pi):
        r = max(.0001,r)
    h = z+rise(u,z)+sin(a)*r
    if inner:
        # A slight inset and a longer inside turn keep the two leaves pressed
        # together. Only the bottom ends hang apart.
        h += .017*sin(a)*smooth((abs(x)-.325)/.045)
        h += .008*smooth((z-1.16)/.38)*smooth((.33-abs(x))/.09)
    # A single continuous bias avoids a kink where each hanging leaf turns.
    drift = .005*sin(z*4.3) + .004*u*sin(z*6)
    return (x,drift-cos(a)*r,h)
