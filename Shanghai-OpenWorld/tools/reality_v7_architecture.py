"""Meter-scale reference reconstructions for four OSM-registered landmarks."""
import math

from bund_v5_geometry import deck, stone_window, wall_tools


def projected_course(mesh, p, y, profile, a=0.0, b=1.0, material="AshlarEdge"):
    for (dy0, off0), (dy1, off1) in zip(profile,profile[1:]):
        mesh.face(material,p(a,y+dy0,off0),p(b,y+dy0,off0),
                  p(b,y+dy1,off1),p(a,y+dy1,off1))


def cupola(mesh, x, z, roof):
    sides = 24 if mesh.close else 12
    mesh.lathe("AshlarEdge",x,z,[(roof,2.05),(roof+.32,2.05),(roof+.52,1.62),
                                (roof+2.76,1.61),(roof+3.04,1.94)],sides)
    for index in range(8):
        alpha=index*math.tau/8
        dx,dz=math.cos(alpha),math.sin(alpha)
        mesh.beam("AshlarEdge",(x+dx*1.59,roof+.58,z+dz*1.59),
                  (x+dx*1.64,roof+2.91,z+dz*1.64),.119,8 if mesh.close else 4)
    mesh.lathe("BlueTile",x,z,[(roof+3.04,1.94),(roof+3.37,1.86),
                              (roof+3.92,1.60),(roof+4.40,1.14),
                              (roof+4.71,.50),(roof+4.89,.12)],sides)
    mesh.lathe("AshlarEdge",x,z,[(roof+4.82,.20),(roof+5.09,.17),(roof+5.55,.018)],10)


def news17(mesh, ring, height):
    """The 1921–24 North China Daily News building, with twin riverside cupolas."""
    roof=height-5.6
    riverside=[]
    for a,b in zip(ring,ring[1:]+ring[:1]):
        p,strip,width,nx,nz=wall_tools(mesh,a,b)
        front=nx>.48 and width>8.0
        bays=5 if front else max(1,round(width/3.25))
        strip("Plinth",0,1,0,.68,.20)
        for elevation in (5.1,9.2,25.15,roof-1.55):
            projected_course(mesh,p,elevation,[(0,.11),(.13,.22),(.29,.43),(.50,.43),(.57,.19)])
        for floor in range(9):
            base=.68+(roof-1.95-.68)*floor/9
            top=.68+(roof-1.95-.68)*(floor+1)/9
            for bay in range(bays):
                u,v=bay/bays,(bay+1)/bays
                stone_window(mesh,p,strip,u,v,base,top,"GlassDark",front and floor in (0,6),floor<5)
                if front and floor in (2,3,4,5):
                    strip("AshlarEdge",u,u+(v-u)*.07,base,top,.20)
        if front:
            riverside.append((width,p))
            for u in (.12,.305,.50,.695,.88):
                x,_,z=p(u,0,.40)
                mesh.lathe("AshlarEdge",x,z,[(10.03,.50),(10.40,.45),(10.63,.34),
                    (23.20,.27),(23.39,.42),(23.61,.46),(23.88,.65)],20 if mesh.close else 10)
                if mesh.close:
                    for alpha in [i*math.tau/14 for i in range(14)]:
                        dx,dz=math.cos(alpha),math.sin(alpha)
                        mesh.beam("AshlarEdge",(x+dx*.341,10.67,z+dz*.341),
                                  (x+dx*.275,23.18,z+dz*.275),.020,4)
            projected_course(mesh,p,23.87,[(0,.12),(.28,.52),(.43,.69),(.66,.68),(.81,.14)])
            strip("BalconyPlaster",.28,.72,roof-1.95,roof-.27,.10)
        strip("Limestone",0,1,roof-1.43,roof,.09)
        projected_course(mesh,p,roof-.33,[(0,.13),(.10,.28),(.41,.29),(.52,.12)])
    deck(mesh,ring,roof,"Roof")
    if riverside:
        _,p=max(riverside,key=lambda x:x[0])
        for u in (.145,.855):
            x,_,z=p(u,0,-2.6)
            cupola(mesh,x,z,roof)
    mesh.box("Plinth",(-2.5,roof+.77,1.6),4.4,1.54,3.05)


def bank24(mesh, ring, height):
    """Yokohama Specie Bank's granite five/six-floor elevation and deep Ionic bays."""
    roof=height-1.0
    for a,b in zip(ring,ring[1:]+ring[:1]):
        p,strip,width,nx,nz=wall_tools(mesh,a,b)
        front=nx>.50 and width>7.0
        bays=3 if front else max(1,round(width/3.35))
        strip("Plinth",0,1,0,.83,.22)
        for elevation,profile in [
            (4.26,[(0,.03),(.23,.33),(.41,.34),(.56,.14)]),
            (8.40,[(0,.06),(.22,.42),(.41,.46),(.52,.21)]),
            (17.72,[(0,.09),(.18,.30),(.41,.64),(.63,.59),(.75,.18)]),
        ]:
            projected_course(mesh,p,elevation,profile)
        for floor,(base,top) in enumerate([(.83,4.26),(4.82,8.4),(8.92,13.15),
                                           (13.15,17.72),(18.47,roof-.21)]):
            for bay in range(bays):
                start,end=bay/bays,(bay+1)/bays
                stone_window(mesh,p,strip,start,end,base,top,"GlassDark",front and floor==1)
        if front:
            for u in [.065,.355,.645,.935]:
                x,_,z=p(u,0,.59)
                mesh.lathe("AshlarEdge",x,z,[(8.88,.45),(9.01,.45),(9.19,.32),
                    (16.90,.25),(17.04,.42),(17.18,.45)],18 if mesh.close else 10)
                if mesh.close:
                    for side in (-1,1):
                        center=p(u+side*.020,17.20,.82)
                        mesh.lathe("AshlarEdge",center[0],center[2],[(17.14,.22),(17.38,.24),(17.57,.19)],12)
            strip("Plinth",.31,.69,.36,4.11,.34)
            strip("GlassDark",.37,.63,.30,3.75,.37)
            for step in range(4):
                strip("AshlarEdge",.31,.69,.16*step,.16*(step+1),.87-.16*step)
        strip("Limestone",0,1,roof-.21,roof+.43,.11)
        projected_course(mesh,p,roof+.30,[(0,.13),(.07,.20),(.36,.18),(.48,.02)])
    deck(mesh,ring,roof,"Roof")
    mesh.box("Plinth",(0,roof+.91,0),5.15,1.82,3.0)
    mesh.box("Roof",(0,roof+1.86,0),5.40,.08,3.25)


def office(mesh, ring, height, key):
    """Separate curtain-wall and roof designs, with independent facade assignments."""
    is_citi=key=="citigroup"
    floors=42 if is_citi else 48
    podium=8.6 if is_citi else 15.0
    cap=height-(3.2 if is_citi else 7.0)
    for a,b in zip(ring,ring[1:]+ring[:1]):
        p,strip,width,nx,nz=wall_tools(mesh,a,b)
        bays=max(1,round(width/(2.1 if mesh.close else 4.5)))
        west=nx<-.45
        strip("Plinth",0,1,0,.55,.13)
        for bay in range(bays):
            u,v=bay/bays,(bay+1)/bays
            finish="Plinth" if bay in (0,bays-1) else "GlassDark"
            strip(finish,u,v,.55,podium,-.25 if finish=="GlassDark" else 0)
            projected_course(mesh,p,podium,[(0,.07),(.22,.36),(.48,.38),(.59,.1)],u,v,"Silver")
            for floor in range(floors):
                low=podium+(cap-podium)*floor/floors
                high=podium+(cap-podium)*(floor+1)/floors
                strip("Glazing",u,v,low+.09,high-.13,-.042)
                strip("Silver",u,v,high-.14,high+.04,.041)
            if mesh.close or bay%2==0:
                offset=.185 if is_citi else (.45 if bay%3==0 else .20)
                mesh.beam("Silver",p(u,podium+.40,offset),p(u,cap,offset),.054,4)
        if is_citi and west and width>18:
            strip("CitiMedia",.06,.94,25.,164.6,.14)
        strip("Silver",0,1,cap,height,.09)
        if not is_citi:
            for i in range(1, max(3,bays)):
                u=i/max(3,bays)
                if i%2==0:
                    mesh.beam("Steel",p(u,cap,.12),p(u,height+.5,.18),.115,4)
            if west:
                projected_course(mesh,p,cap-3.8,[(0,.10),(.3,.4),(.56,.55),(.84,.07)],.08,.92,"Silver")
    deck(mesh,ring,height-.10,"Roof")
    room_dims=(7.2,1.46,7.8) if is_citi else (11.4,2.5,9.0)
    for x,z in [(-5.3,-2.4),(5.3,3.1)]:
        mesh.box("Steel",(x,height+room_dims[1]*.29,z),*room_dims)
        if mesh.close:
            for band in range(8):
                y=height-.16+band*room_dims[1]/8
                mesh.beam("Silver",(x-2.7,y,z+room_dims[2]*.51),(x+2.7,y,z+room_dims[2]*.51),.034,4)
