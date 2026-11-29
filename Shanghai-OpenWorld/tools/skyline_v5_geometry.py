"""Blender reference geometry for Jin Mao and Shanghai Tower, in local metres."""

import math

TAU = math.tau


def octagon(radius, cut):
    """A square with deeply chamfered legs, expressed as eight ordered corners."""
    r, c = radius, radius * cut
    return [(-c,-r),(c,-r),(r,-c),(r,c),(c,r),(-c,r),(-r,c),(-r,-c)]


def profile(mesh, levels, outline, material, caps=True):
    vertex = lambda height, p: (p[0],height,p[1])
    for (low,a),(high,b) in zip(levels,levels[1:]):
        lower, upper = outline(a), outline(b)
        for i in range(len(lower)):
            j = (i+1)%len(lower)
            mesh.face(material,vertex(low,lower[i]),vertex(low,lower[j]),
                      vertex(high,upper[j]),vertex(high,upper[i]))
    if caps:
        y,r = levels[-1]
        mesh.face(material,*(vertex(y,p) for p in reversed(outline(r))))


def jin_mao(mesh):
    # SOM's eight-sided tower; successive tiers diminish towards the exposed crown.
    outline = lambda r: octagon(r,.67)
    profile(mesh,[(0,27.75),(.8,27.75),(1.25,26.9),(5.3,26.9)],outline,"Plinth")
    profile(mesh,[(5.3,26.4),(24.4,26.4),(29.0,24.0),(33.0,23.6)],outline,"Glazing")
    tiers = [(32,71,23.55),(71,110,23.08),(110,148,22.61),(148,184,21.91),
             (184,215,21.05),(215,243,19.98),(243,268,18.82),(268,290,17.47),
             (290,308,16.14),(308,324,14.75),(324,339,13.28),(339,352,11.95),
             (352,364,10.63),(364,375,9.12),(375,385,7.54),(385,394,5.95)]
    for number,(low,high,radius) in enumerate(tiers):
        trim = .54 if number < 9 else .32
        levels = [(low,radius),(high-2.35,radius*.991),(high-1.47,radius+.31),(high,radius+.12)]
        profile(mesh,levels,outline,"Glazing")
        profile(mesh,[(high-1.46,radius+.34),(high-.83,radius+.42),(high-.70,radius+.02)],
                outline,"JinMaoTrim",False)
        profile(mesh,[(high-.19,radius+.22),(high+.10,radius+.07)],
                outline,"Silver",False)
        base, top = outline(radius),outline(radius*.991)
        for side,(a,b) in enumerate(zip(base,base[1:]+base[:1])):
            qa,qb = top[side],top[(side+1)%len(top)]
            nx,nz = b[1]-a[1],a[0]-b[0]
            length = math.hypot(nx,nz)
            nx,nz=nx/length,nz/length
            def pos(u, y, offset):
                t=(y-low)/(high-low)
                x=(a[0]+(b[0]-a[0])*u)*(1-t)+(qa[0]+(qb[0]-qa[0])*u)*t
                z=(a[1]+(b[1]-a[1])*u)*(1-t)+(qa[1]+(qb[1]-qa[1])*u)*t
                return (x+nx*offset,y,z+nz*offset)
            if side%2==0 or mesh.close:
                # The broad wing ends are pronounced metal fins; chamfers read as separate bays.
                columns = (6 if side%2==0 else 4) if mesh.close else 2
                for bay in range(columns+1):
                    u=bay/columns
                    fin=trim if bay in (0,columns) else (.108 if mesh.close else .21)
                    mesh.beam("JinMaoTrim",pos(u,low+.09,.18),pos(u,high-1.43,.22),fin,4)
                if mesh.close:
                    for j in range(1,round((high-low)/3.9)):
                        y=low+j*3.9
                        mesh.beam("Steel",pos(.025,y,.12),pos(.975,y,.12),.042,4)
                if number in (5,10,13):
                    mesh.beam("NightWarm",pos(.06,high-1.65,.27),pos(.94,high-1.65,.27),.078,4)
    for height,r in [(394,5.75),(398,4.25),(402,3.5),(405.4,2.39)]:
        profile(mesh,[(height-.9,r*.95),(height,r),(height+.35,r*.78)],outline,"JinMaoTrim")
    mesh.lathe("Silver",0,0,[(398,2.6),(408,2.3),(416,1.0),(420.5,.10)],20)
    if mesh.close:
        for angle in [.28+i*TAU/8 for i in range(8)]:
            dx,dz=math.cos(angle),math.sin(angle)
            mesh.beam("Silver",(dx*4.9,389,dz*4.9),(dx*2.04,406,dz*2.04),.17,6)
        for x,z in [(13,11),(-12,8),(-10,-12)]:
            mesh.box("Steel",(x,28.4,z),4.0,1.6,2.6)
            mesh.box("Roof",(x,29.28,z),4.25,.16,2.8)


def shanghai_tower(mesh):
    # Rounded triangular outer skin rotates by 120 degrees about a constant datum.
    # The nine internal mechanical/refuge bands sit below a continuous exterior.
    rows, sides = (114,88) if mesh.close else (60,42)
    def wall(t, a, offset=0.0):
        angle = a+t*TAU/3
        phase = a+.18
        r = (43.8-17.5*t-2.85*t*t)*(1+.123*math.cos(3*phase)+.026*math.cos(6*phase))
        h = 632*t-14*max(0.0,(t-.944)/.056)*(.50+.50*math.sin(a+.25))
        return ((r+offset)*math.cos(angle),h,(r+offset)*math.sin(angle))
    mesh.loft([j/rows for j in range(rows+1)],wall,sides,"TowerSkin",True)
    def band(height,width,mat):
        for sector in range(sides):
            a,b=[TAU*j/sides for j in (sector,sector+1)]
            mesh.face(mat,wall(height-width,a,.115),wall(height-width,b,.115),
                      wall(height+width,b,.115),wall(height+width,a,.115))
    for floor in range(1,9):
        band(floor/9,.00109,"TowerBelt")
    if mesh.close:
        for row in range(1,rows-1):
            band(row/rows,.000075,"TowerBelt")
        for sector in range(0,sides,2):
            a=sector*TAU/sides
            for row in range(1,rows-1):
                t=(row+.085)/rows
                nxt=(row+1.0)/rows
                mesh.face("TowerBelt",wall(t,a,.102),wall(t,a+.00246,.102),
                          wall(nxt,a+.00246,.102),wall(nxt,a,.102))
    for layer, r in ((1.2,40.4),(5.7,38.5),(10.4,36.1)):
        mesh.lathe("Silver",0,0,[(layer-.14,r),(layer+.18,r)],64 if mesh.close else 27)
    mesh.lathe("Plinth",0,0,[(0,39),(2.1,39),(8.0,35),(16.4,32)],46)
    roof=614.9
    mesh.lathe("Roof",0,0,[(roof,14.5),(roof+.20,14.5)],32)
    for i in range(8 if mesh.close else 4):
        a=TAU*i/8
        x,z=math.cos(a),math.sin(a)
        mesh.beam("TowerBelt",(x*8,616.0,z*8),(x*17.6,619.0,z*17.6),.128,6)
        mesh.box("NightRose",(x*6.4,620.,z*6.4),.19,.16,.19)
