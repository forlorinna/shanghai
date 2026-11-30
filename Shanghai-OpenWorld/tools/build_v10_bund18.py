"""Rebuild the Chartered Bank's documented river elevation at Bund 18."""
import json
import math
import sys
from pathlib import Path

from mathutils import Vector
from mathutils.geometry import tessellate_polygon

from blender_landmarks import PALETTE, save_landmark

ROOT = Path(__file__).resolve().parents[1]
CONTROLS = ROOT / "assets/source_dossiers/B018-bund18/elevation-controls.json"
BUND18_PALETTE = {
    "AshlarEdge": ("b9b3a8", 0.0, .73),
    "DressedGranite": ("a49f92", 0.0, .82),
    "Bund18Relief": ("b5ab95", 0.0, .74),
    "BronzeGate": ("2d3434", .42, .45),
}


class Wall:
    """U grows northward on the river facade; D grows outward."""

    def __init__(self, mesh, a, b):
        self.mesh = mesh
        self.a, self.b = a, b
        self.w = math.dist(a, b)
        self.t = tuple((q - p) / self.w for p, q in zip(a, b))
        self.n = (self.t[1], -self.t[0])

    def point(self, u, y, d=0.0):
        return self.a[0] + u * self.t[0] + d * self.n[0], y, self.a[1] + u * self.t[1] + d * self.n[1]

    def face(self, mat, *points):
        self.mesh.face(mat, *(self.point(*v) for v in points))

    def panel(self, mat, u0, u1, y0, y1, depth=0.0):
        if u1 > u0 + 1e-5 and y1 > y0 + 1e-5:
            self.face(mat, (u0, y0, depth), (u1, y0, depth), (u1, y1, depth), (u0, y1, depth))

    def rail(self, mat, u0, u1, y, profile):
        """Moulding profile through ordered (rise, setback) pairs."""
        for (h, old), (hh, new) in zip(profile, profile[1:]):
            self.face(mat, (u0, y + h, old), (u1, y + h, old), (u1, y + hh, new), (u0, y + hh, new))
        for u in (u0, u1):
            self.face(mat, *((u, y + h, d) for h, d in profile))

    def beam(self, mat, a, b, radius, sides=4):
        self.mesh.beam(mat, self.point(*a), self.point(*b), radius, sides)

    def band(self, mat, start, end, bottom, top, openings, depth=0.0, seams=False):
        """Partition each stone row around real openings, with independent reveals."""
        heights = sorted({bottom, top, *(v for u, y0, y1, w in openings for v in (y0, y1))})
        if seams:
            steps = math.ceil((top - bottom) / .48)
            heights = sorted({*heights, *(bottom + (top - bottom) * i / steps for i in range(1, steps))})
        for lo, hi in zip(heights, heights[1:]):
            visible = start
            bevel = .020 if seams and self.mesh.close and lo > bottom else 0.0
            def stone(first, last):
                self.panel(mat, first, last, lo + bevel, hi, depth)
                if bevel:
                    self.panel(mat, first, last, lo, lo + bevel, depth - .035)

            for center, y0, y1, width in sorted(openings):
                if lo + 1e-5 >= y0 and hi - 1e-5 <= y1:
                    stone(visible, center - width / 2)
                    visible = center + width / 2
            stone(visible, end)

    def window(self, center, y0, y1, width, outer=0.0, reveal=.24, cols=3, rows=2, glass="GlassDark"):
        left, right = center - width / 2, center + width / 2
        inner = outer - reveal
        for u in (left, right):
            self.face("AshlarEdge", (u, y0, inner), (u, y0, outer), (u, y1, outer), (u, y1, inner))
        for h in (y0, y1):
            self.face("AshlarEdge", (left, h, inner), (left, h, outer), (right, h, outer), (right, h, inner))
        self.panel("Steel", left, right, y0, y1, inner)
        bar = .035 if self.mesh.close else .065
        for column in range(cols):
            u0 = left + width * column / cols
            u1 = left + width * (column + 1) / cols
            for row in range(rows):
                v0, v1 = y0 + (y1 - y0) * row / rows, y0 + (y1 - y0) * (row + 1) / rows
                self.panel(glass, u0 + bar, u1 - bar, v0 + bar, v1 - bar, inner + .013)
        if self.mesh.close:
            for column in range(cols + 1):
                u = left + width * column / cols
                self.beam("Steel", (u, y0, inner+.025), (u, y1, inner+.025), bar)
            for row in range(rows + 1):
                y = y0 + (y1 - y0) * row / rows
                self.beam("Steel", (left, y, inner+.025), (right, y, inner+.025), bar)

    def pediment(self, center, half, y, rise, depth):
        self.face("Limestone", (center-half, y, depth), (center+half, y, depth),
                  (center, y+rise, depth))
        self.rail("AshlarEdge", center-half, center+half, y, [(-.19,depth-.18), (-.10,depth+.07), (.025,depth+.07)])
        for sign in (-1, 1):
            for lift, projection, radius in [(0.,.07,.095),(.097,.08,.064),(.143,.11,.034)]:
                self.beam("AshlarEdge", (center+sign*half,y+lift,depth+projection),
                          (center,y+rise+lift,depth+projection),radius,6 if self.mesh.close else 4)

    def dentils(self, y, depth, interval=.233):
        count = round(self.w / interval)
        for index in range(1, count):
            u = index * self.w / count
            self.rail("AshlarEdge",u-.051,u+.051,y,[(0,depth-.10),(.03,depth),(.14,depth),(.15,depth-.10)])

    def coil(self, center, height, depth, radius):
        points = 25 if self.mesh.close else 11
        last = None
        for index in range(points + 1):
            t = index / points
            angle = t * 2.25 * math.tau
            r = radius * (1 - t * .80)
            p = center + math.cos(angle) * r, height + math.sin(angle) * r, depth
            if last is not None:
                self.beam("Bund18Relief", last, p, .026 if self.mesh.close else .045,6 if self.mesh.close else 4)
            last = p


def ionic(front, x, base):
    mesh = front.mesh
    for lift, profile in [(0.,[(0,.16),(.11,.42),(.24,.45),(.27,.18)]),
                          (.36,[(0,.20),(.09,.42),(.16,.32),(.21,.22)])]:
        front.rail("AshlarEdge",x-.78,x+.78,base+lift,profile)
    px, _, pz = front.point(x, 0, .15)
    shaft_y = [base+.53, base+.72, 6.29, 9.75, 13.72, 14.11]
    radii = [.64,.60,.58,.52,.44,.43]
    sides = 96 if mesh.close else 32

    def profile(y, angle):
        radius = radii[shaft_y.index(y)]
        # Shallow 24-flute shaft fades into the collars.
        if base + .72 < y < 14.11:
            radius -= (.014 if mesh.close else .007) * (1 - math.cos(24 * angle))
        return px + radius * math.cos(angle), y, pz + radius * math.sin(angle)

    mesh.loft(shaft_y, profile, sides, "Limestone", True)
    mesh.lathe("AshlarEdge",px,pz,[(14.11,.46),(14.23,.52),(14.32,.63),(14.39,.66)],36 if mesh.close else 16)
    front.rail("AshlarEdge",x-.98,x+.98,14.35,[(0,.36),(.10,.78),(.35,.81),(.43,.42),(.52,.31)])
    for offset in (-.67,.67):
        front.coil(x+offset,14.57,.838,.245)
    front.rail("Bund18Relief",x-.34,x+.34,14.47,[(0,.818),(.08,.862),(.15,.850),(.18,.818)])


def balcony(front, c, y, width, depth):
    left, right = c-width/2,c+width/2
    front.rail("AshlarEdge",left-.14,right+.14,y-.27,[(0,depth-.30),(.08,depth),(.21,depth+.14),(.28,depth+.10)])
    for offset in (-.34, .34):
        u = c + width*offset
        front.rail("Bund18Relief",u-.11,u+.11,y-.69,[(0,.12),(.1,.23),(.29,depth-.11),(.43,depth+.02)])
    for h in (y+.11,y+.86):
        front.beam("BronzeGate",(left,h,depth),(right,h,depth),.034)
    if front.mesh.close:
        for i in range(11):
            u = left + width * i / 10
            front.beam("BronzeGate",(u,y+.07,depth),(u,y+.91,depth),.023)
            if i % 2 == 1:
                front.coil(u,y+.52,depth+.033,.082)


def plaque(front, x, y, half, material="Bund18Relief", depth=0.0):
    if not front.mesh.close:
        front.panel(material,x-half,x+half,y,y+.58,depth+.078)
        return
    front.rail(material,x-half,x+half,y,[(rise, depth+d) for rise,d in
                    [(0,.05),(.07,.13),(.17,.16),(.24,.13),(.30,.05)]])
    for sign in (-1,1):
        front.coil(x+sign*half*.76,y+.15,depth+.153,.10)
        for i in range(5):
            u = x+sign*(.12+i*.075)
            front.beam(material,(x,y+.19,depth+.103),(u,y+.45+.037*i,depth+.160),.019,5)


def front_elevation(front, control):
    heights = control["river_façade_approximate_m"]
    axes = control["river_façade_normalized_centerlines"]
    w = front.w
    upper = heights["main_cornice_top"]

    ground = [(f*w,.64,3.58,2.15 if index%2==0 else 2.44)
              for index,f in enumerate(axes["five_ground_openings"]) if index != 2]
    gate = (.5*w,.31,4.08,2.30)
    front.band("DressedGranite",0,w,.27,4.43,[*ground,gate],seams=True)
    front.rail("Plinth",0,w,.08,[(0,.02),(.12,.19),(.32,.19),(.39,.06)])
    for x,y0,y1,width in ground:
        front.window(x,y0,y1,width,0,.26,1,1)
        for u in (x-width/2-.14,x+width/2+.14):
            front.beam("AshlarEdge",(u,y0,.11),(u,y1+.13,.11),.071)
        front.rail("AshlarEdge",x-width/2-.17,x+width/2+.17,y1+.01,[(0,0),(.18,.14),(.24,.07)])
    x, y0, y1, width = gate
    front.window(x,y0,y1,width,.14,.64,2,3,"BronzeGate")
    for u in (x-width/2-.41,x+width/2+.41):
        front.rail("AshlarEdge",u-.26,u+.26,.20,[(0,.13),(.19,.68),(3.9,.68),(4.17,.36)])
        front.beam("Bund18Relief",(u,.44,.70),(u,4.02,.70),.051,6)
    front.rail("AshlarEdge",x-1.90,x+1.90,4.08,[(0,.24),(.11,.79),(.28,.83),(.49,.70),(.63,.47)])
    plaque(front,x,4.58,.65)
    for sign in (-1,1):
        u = x+sign*1.48
        front.rail("BronzeGate",u-.105,u+.105,2.74,[(0,.68),(.08,.87),(.28,.87),(.32,.68)])
        front.panel("NightWarm",u-.057,u+.057,2.83,2.98,.876)
    # Stone door surround remains distinct from the cast rail and viewing glass.
    if front.mesh.close:
        for sign in (-1,1):
            for row in range(4):
                front.coil(x + sign*.52, .92 + row*.69, -.478, .183)
        front.rail("Bund18Relief",x-.34,x+.34,3.78,[(0,-.45),(.07,-.39),(.15,-.39),(.19,-.45)])
    front.rail("AshlarEdge",0,w,4.32,[(0,.02),(.08,.25),(.28,.26),(.39,.14),(.43,.04)])

    low, high = 4.75, heights["main_reveal_top"]
    gl, gr = [w*f for f in axes["gallery_edges"]]
    for f, left, right in [(.127,0.,gl),(.873,gr,w)]:
        x = w*f
        windows = [(x,4.96,5.92,1.08),(x,6.69,9.92,1.57),(x,12.16,14.42,1.58)]
        front.band("Limestone",left,right,low,high,windows)
        for u,a,b,c in windows:
            front.window(u,a,b,c,0,.34,2,2)
        front.pediment(x,1.62,10.37,.48,.29)
        balcony(front,x,6.66,2.08,.72)
    # Two storeys and a carved spandrel per bay behind the giants.
    upper_windows = [(w*f,6.24,9.70,2.84) for f in axes["three_central_window_stacks"]]
    upper_windows += [(w*f,11.43,13.93,2.84) for f in axes["three_central_window_stacks"]]
    front.band("BronzeGate",gl,gr,low,high,upper_windows,depth=-.84)
    for x, a,b,c in upper_windows:
        front.window(x,a,b,c,-.84,.13,4,2 if b-a < 3.0 else 3)
    for f in axes["three_central_window_stacks"]:
        x = f*w
        front.rail("BronzeGate",x-1.45,x+1.45,10.36,[(0,-.89),(.07,-.77),(.87,-.77),(.96,-.89)])
        plaque(front,x,10.67,.68,"BronzeGate",-.72)
    for f in axes["two_ionic_shafts"]:
        ionic(front, f*w, heights["ionic_base"])
    for u in (gl,gr):
        front.face("DressedGranite",(u,low,-.84),(u,low,0),(u,high,0),(u,high,-.84))
        front.rail("AshlarEdge",u-.18,u+.18,low,[(0,0),(.14,.225),(high-low-.06,.215),(high-low+.03,0)])
    front.face("DressedGranite",(gl,high,-.84),(gr,high,-.84),(gr,high,0),(gl,high,0))
    balcony(front,(gl+gr)/2,4.80,gr-gl,.14)

    front.band("Limestone",0,w,high,16.77,[])
    front.rail("AshlarEdge",0,w,16.31,[(0,.01),(.08,.24),(.21,.38),(.35,.41),(.46,.17)])
    if front.mesh.close:
        front.dentils(16.36,.35,.28)
    attic_windows = [(w*f,16.95,19.05,1.50) for f in (.127,.334,.5,.666,.873)]
    little = [(w*f,16.95,19.04,.40) for f in (.290,.385,.445,.556,.615,.713)]
    front.band("Limestone",0,w,16.77,19.55,[*attic_windows,*little])
    for x, a,b,c in (*attic_windows,*little):
        front.window(x,a,b,c,0,.20,3 if c>1 else 1,3)
    for f in (.237,.763):
        x=f*w
        front.rail("DressedGranite",x-.46,x+.46,17.10,[(0,.032),(.17,.061),(1.62,.062),(1.70,.031)])
        plaque(front,x,17.51,.42)
    front.rail("AshlarEdge",0,w,19.55,[(0,0),(.12,.30),(.23,.34),(.28,.48),(.55,.63),(.68,.68),
                                               (.79,.71),(1.12,.70),(1.28,.56),(1.49,.33)])
    if front.mesh.close:
        front.dentils(19.81,.49)
    else:
        front.rail("AshlarEdge",0,w,19.83,[(0,.33),(.15,.54),(.20,.52)])
    assert abs(upper-(19.55+1.49)) < .001


def roof_and_sides(mesh, ring, front, control):
    heights = control["river_façade_approximate_m"]
    roof = heights["main_cornice_top"]
    for a,b in zip(ring,ring[1:]+ring[:1]):
        if (a,b) == (front.a,front.b):
            continue
        edge = Wall(mesh,a,b)
        corners = max(1,round(edge.w/(4.4 if mesh.close else 6.4)))
        for y, y2, num in [(0.,4.43,0),(4.75,8.95,1),(8.95,12.63,2),(12.63,16.34,3),(16.76,19.58,4)]:
            windows = [(edge.w*(j+.5)/corners,y+.38,y2-.42,min(1.37,edge.w/corners*.54))
                       for j in range(corners) if edge.w > 3.0]
            edge.band("DressedGranite" if num==0 else "Limestone",0,edge.w,y,y2,windows,seams=num==0)
            for x, a2,b2,c in windows:
                edge.window(x,a2,b2,c,0,.24,2,2)
        for lo, hi in [(4.43,4.75),(16.34,16.76),(19.58,roof)]:
            edge.rail("AshlarEdge",0,edge.w,lo,[(0,.02),(.10,.22),(hi-lo-.04,.35),(hi-lo,.12)])
    planar = [Vector((x,z,0.0)) for x,z in ring]
    for triangle in tessellate_polygon([planar]):
        v = [planar[i] if isinstance(i,int) else i for i in triangle]
        mesh.face("Roof",*((p.x,roof-.11,p.y) for p in v[::-1]))
    u0,u1 = [front.w*f for f in control["river_façade_normalized_centerlines"]["top_pediment_edges"]]
    spring, crest = heights["pediment_spring"],heights["pediment_apex"]
    set_back = -2.45
    roof_back = -12.2
    h = roof-.07
    row = [(u0+(u1-u0)*(i+.5)/8,h+.19,h+.92,.71) for i in range(8)]
    front.band("Limestone",u0,u1,h,spring,row,depth=set_back)
    for x, y0,y1,width in row:
        front.window(x,y0,y1,width,set_back,.18,1,1)
    front.pediment((u0+u1)/2,(u1-u0)/2,spring,crest-spring-.20,set_back+.16)
    for u in (u0,u1):
        front.face("Limestone",(u,h,set_back),(u,h,roof_back),(u,spring,roof_back),(u,spring,set_back))
        front.face("Roof",(u,spring,set_back),(u,spring,roof_back),
                   ((u0+u1)/2,crest-.16,roof_back),((u0+u1)/2,crest-.16,set_back))
    front.panel("Limestone",u0,u1,h,spring,roof_back)
    front.face("Limestone",(u0,spring,roof_back),(u1,spring,roof_back),((u0+u1)/2,crest-.16,roof_back))
    front.beam("Steel",((u0+u1)/2,crest-1.0,set_back-2.1),
               ((u0+u1)/2,crest+3.05,set_back-2.1),.052 if mesh.close else .079, 8)


def build(output, reset_scene=True):
    control = json.loads(CONTROLS.read_text())
    index = json.loads((ROOT/"maps/reality/index.json").read_text())
    spec = index["buildings"][control["source_outline_id"]]
    center_x,center_z = spec["center"]
    ring = [(x-center_x,z-center_z) for x,z in spec["rings"][0]]
    if sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(ring,ring[1:]+ring[:1])) < 0:
        ring.reverse()
    a,b = max(zip(ring,ring[1:]+ring[:1]),key=lambda line: sum(p[0] for p in line))
    if abs(math.dist(a,b)-29.963) > .06:
        raise ValueError("The mapped frontage changed; recalibrate controls")

    def make(mesh):
        front = Wall(mesh,a,b)
        front_elevation(front,control)
        roof_and_sides(mesh,ring,front,control)

    previous = PALETTE.copy()
    PALETTE.update(BUND18_PALETTE)
    try:
        for lod in ("near","far"):
            save_landmark("bund18",lod,make,output/"reality",output/"source_blend",reset_scene=reset_scene)
    finally:
        PALETTE.clear()
        PALETTE.update(previous)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--")+1:]
    build(Path(args[0]) if args else ROOT/"assets/models")
