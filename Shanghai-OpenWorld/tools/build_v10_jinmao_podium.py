"""Jin Mao podium and entrance envelopes from published photography and OSM."""
import math

from blender_landmarks import PALETTE
from build_v92_trinity import blend, ring

PALETTE.update({
    "JinMaoGranite": ("8b8b7f", 0.0, .68),
    "JinMaoShadow": ("202725", 0.0, .72),
    "JinMaoBronze": ("8c6b44", .53, .40),
    "JinMaoCanopy": ("747e7a", .25, .37),
    "JinMaoPaving": ("a2a097", 0.0, .78),
    "JinMaoGroundGlazing": ("50646b", 0.0, .34),
})


def shaft_base(mesh, low, high):
    """Façade detail photographed close to the Jin Mao tower entrance."""
    for index, a in enumerate(low):
        next_index = (index+1)%len(low)
        b, c, d = low[next_index], high[next_index], high[index]
        plain = index%2 != 0
        mesh.face("JinMaoGranite" if plain else "JinMaoGroundGlazing", a,b,c,d)
        if not mesh.close:
            continue
        dx, dz = b[0]-a[0], b[2]-a[2]
        width = math.hypot(dx,dz)

        def front(p, offset):
            return (p[0]+dz/width*offset,p[1],p[2]-dx/width*offset)

        count = max(2,round(width/1.34))
        if not plain:
            for col in range(1,count):
                t = col/count
                start, end = front(blend(a,b,t),.10), front(blend(d,c,t),.10)
                mesh.beam("JinMaoTrim",start,end,.055,4)
        for row in (3.5,5.0,6.6,8.3,10.15,12.03,13.95,15.88):
            t = (row-a[1])/(d[1]-a[1])
            start, end = front(blend(a,d,t),.31), front(blend(b,c,t),.31)
            mesh.beam("JinMaoCanopy",start,end,.092 if plain else .14,4)


def panel(mesh, material, a, b, low, high):
    mesh.face(material, (a[0], low, a[1]), (b[0], low, b[1]),
              (b[0], high, b[1]), (a[0], high, a[1]))


def west_podium(mesh, outline, control):
    levels = control["floor_bands_m"]
    for i, a in enumerate(outline):
        b = outline[(i+1) % len(outline)]
        width = math.dist(a, b)
        nx, nz = (b[1]-a[1])/width, (a[0]-b[0])/width

        def outward(point, distance):
            return (point[0] + nx*distance, point[1] + nz*distance)

        panel(mesh, "JinMaoGranite", a, b, 0, .45)
        panel(mesh, "JinMaoShadow", a, b, .45, levels[-1])
        bays = max(1, round(width/2.52))
        for floor, (low, high) in enumerate(zip(levels, levels[1:])):
            lower_band = .27 if floor == 0 else .68
            skin_a, skin_b = outward(a, .08), outward(b, .08)
            panel(mesh, "JinMaoGranite", skin_a, skin_b, low+.08, low+lower_band)
            panel(mesh, "JinMaoGranite", skin_a, skin_b, high-.18, high)
            for division in range(bays):
                left = (division+.075)/bays
                right = (division+.925)/bays
                start, end = blend(skin_a, skin_b, left), blend(skin_a, skin_b, right)
                material = "Glazing" if (division+2*floor+i) % 7 in (1, 2) else "GlassDark"
                panel(mesh, material, start, end, low+lower_band, high-.18)
            if mesh.close:
                for division in range(1, bays):
                    x, z = outward(blend(a, b, division/bays), .14)
                    mesh.beam("JinMaoTrim", (x,low+.1,z), (x,high,z), .047, 4)
                if floor > 0:
                    for dy in (.15, .47, .79):
                        aa, bb = outward(a,.27), outward(b,.27)
                        mesh.beam("JinMaoCanopy",(aa[0], low+dy, aa[1]),
                                  (bb[0], low+dy, bb[1]), .095, 4)
        top = levels[-1]
        fascia_a, fascia_b = outward(a, .24), outward(b,.24)
        panel(mesh, "JinMaoCanopy", fascia_a, fascia_b, top-.13, top+.46)
        if mesh.close:
            for division in range(1, bays, 2):
                x, z = outward(blend(a, b, division/bays), .17)
                mesh.beam("Silver", (x,top+.13,z), (x,top+.47,z), .028, 4)
    mesh.face("Roof", *((x,levels[-1]+.07,z) for x,z in outline))
    x, z, width, depth, eave, rise = control["roof_lantern_m"]
    vault(mesh, 0, x, z-depth/2, z+depth/2, width, eave, rise, True)


def vault(mesh, angle, lateral, start, finish, width, eave, rise, glass):
    # Each rib follows a physical arch. The inner and outer skins give the
    # opaque porch a visible fascia and thickness in upward-facing shots.
    c, s = math.cos(angle), math.sin(angle)
    divisions = 20 if mesh.close else 8

    def point(i, length, shell=0):
        t = 2*i/divisions-1
        u = t*width/2+lateral
        return (c*u+s*length, eave+rise*(1-t*t)+shell, -s*u+c*length)

    side = "GlassDark" if glass else "JinMaoCanopy"
    frames = int(abs(finish-start)/(1.0 if mesh.close else 4.0))+1
    for i in range(divisions):
        mesh.face(side,point(i,start,.13),point(i+1,start,.13),
                  point(i+1,finish,.13),point(i,finish,.13))
        if not glass:
            mesh.face("JinMaoShadow",point(i+1,start),point(i,start),
                      point(i,finish),point(i+1,finish))
        for edge in (start,finish):
            mesh.face("JinMaoCanopy",point(i,edge),point(i+1,edge),
                      point(i+1,edge,.13),point(i,edge,.13))
        for rib in range(frames+1):
            axis = start+(finish-start)*rib/frames
            outer = rib==0 or rib==frames
            radial = .145 if outer else .054
            mesh.beam("JinMaoBronze" if outer and not glass else "Silver",
                      point(i,axis,.15),point(i+1,axis,.15),radial,4)
            if not glass:
                mesh.beam("JinMaoCanopy",point(i,axis,-.04),point(i+1,axis,-.04),radial,4)
        if i%2==0:
            mesh.beam("JinMaoCanopy", point(i,start,.12),point(i,finish,.12),.048,4)
    if not glass and mesh.close:
        for end in range(1,divisions):
            a = point(end,finish-.09, .16)
            mesh.box("NightWarm",(a[0],a[1],a[2]),.22,.12,.18)


def entrance(mesh, outline, way, controls):
    center = [sum(p[k] for p in outline)/len(outline) for k in range(2)]
    angle = math.pi/2 if abs(center[0])>abs(center[1]) else 0.0
    c, s = math.cos(angle), math.sin(angle)
    along = sorted(s*x+c*z for x,z in outline)
    across = sorted(c*x-s*z for x,z in outline)
    lo, hi = (along[0]+along[1])*.5, (along[2]+along[3])*.5
    left, right = (across[0]+across[1])*.5, (across[2]+across[3])*.5
    is_primary = way == controls["circular_portal_way"]
    eave, rise = controls["canopy_eave_and_rise_m"]
    vault(mesh,angle,(left+right)/2,lo,hi,right-left,eave,rise,not is_primary)
    support_height = eave-.06
    for u in (left+.43,right-.43):
        for d in (lo+.8, hi-.85):
            x, z = c*u+s*d, -s*u+c*d
            for group, w in ((0,.88),(1,1.16)):
                y = support_height/2 if group==0 else support_height-.42
                h = support_height if group==0 else .83
                mesh.box("JinMaoGranite",(x,y,z),w,h,w)
        a, b = (c*u+s*lo,support_height,-s*u+c*lo), (c*u+s*hi,support_height,-s*u+c*hi)
        mesh.beam("JinMaoCanopy",a,b,.19,4)
    if is_primary:
        circular_portal(mesh,center[0],lo,hi)


def circular_portal(mesh, x, inner, outer):
    z = inner-.19
    radius, center_y = 3.18, 3.81
    divisions = 40 if mesh.close else 18
    panel(mesh,"GlassDark",(x+5.3,z-.13),(x-5.3,z-.13),.18,7.45)
    for i in range(-4,5):
        panel(mesh,"JinMaoBronze",(x+i*1.06-.032,z-.073),
              (x+i*1.06+.032,z-.073),.17,7.4)
    for y in (2.29,4.31,6.08):
        panel(mesh,"JinMaoBronze",(x-5.3,z-.072),(x+5.3,z-.072),y,y+.09)

    def circle(theta, radii, offset):
        return (x+math.cos(theta)*radii,center_y+math.sin(theta)*radii,z+offset)

    for i in range(divisions):
        a,b = (2*math.pi*i/divisions),(2*math.pi*(i+1)/divisions)
        q0,q1 = circle(a,radius,.27),circle(b,radius,.27)
        q2,q3 = circle(b,radius+.29,.27),circle(a,radius+.29,.27)
        mesh.face("JinMaoBronze",q0,q1,q2,q3)
        mesh.face("JinMaoBronze",q1,q0,circle(a,radius,-.04),circle(b,radius,-.04))
    for direction in (-1, 1):
        dx = x+direction*1.34
        mesh.beam("JinMaoBronze",(dx,.18,z+.18),(dx,2.57,z+.18),.058,4)
        mesh.beam("Silver",(x+direction*.32,.96,z+.25),(x+direction*.32,1.81,z+.25),.028,6)
    mesh.box("JinMaoPaving",(x,.061,(inner+outer)/2),12.6,.122,outer-inner)
    if mesh.close:
        for i in range(-6,7):
            px = x+i*.96
            panel(mesh,"JinMaoShadow",(px-.013,inner),(px+.013,outer),.123,.124)
