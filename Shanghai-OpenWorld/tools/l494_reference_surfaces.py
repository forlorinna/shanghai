"""2015 L494 HSE exterior loft from registered rescue and brochure sections.

Distances are metres and Blender axes are front +X, driver's side +Y, up +Z.
Section surface depths are reconstructed from photo cues. The alignment
quantities and the inferred cross-section curves are kept separately.
"""
from math import cos, pi, sin, sqrt

import bpy

from build_r24_l494 import controls
from build_v10_l494 import surface

WHEELBASE = 2.92354
LENGTH = 4.85140
TIPS = LENGTH * .5
FRONT_AXLE = 1.609
REAR_AXLE = FRONT_AXLE - WHEELBASE

# Jaguar Land Rover rescue sheet raster at 1062x1340. Wheel centres were
# digitized from the wheel openings, then fixed to the MY2015 brochure axles.
# The hybrid rescue diagram contributes only the common upper body exterior.
def station(pixel):
    return FRONT_AXLE - (pixel - 201) * WHEELBASE / (807 - 201)


def elevation(pixel):
    return (947 - pixel) * 1.78054 / (947 - 573)


# Positive half-width longitudinal curves. Bound the end points with the
# brochure bumper extent instead of the diffuse shadow of the rescue plate.
# Pixel, outer half width, belt edge half width, belt edge y, lower sill y.
SIDE_SECTIONS = [
    (32, .854,.831,758,878),(56,.913,.874,731,884),
    (92,.960,.909,720,889),(141,.982,.926,709,893),
    (201,.989,.940,706,896),(254,.987,.945,706,895),
    (302,.982,.939,704,895),(380,.975,.934,701,893),
    (476,.977,.933,699,893),(583,.979,.937,698,893),
    (690,.986,.945,695,895),(752,.990,.951,692,895),
    (807,.991,.954,691,895),(864,.988,.949,691,895),
    (918,.975,.940,693,891),(965,.953,.920,696,885),
    (998,.922,.888,700,875),(1029,.854,.820,712,858),
]
# Roof crown plus falloff at the upper window seal. y values are vertical
# positions in the rescue image and widths follow the top-view inset.
ROOF_SECTIONS = [
    (453,.670,594,585),(477,.729,588,578),(514,.747,584,574),
    (575,.759,583,573),(652,.761,584,574),(732,.757,586,576),
    (801,.747,589,580),(852,.730,593,584),(888,.708,599,589),
    (921,.677,603,591),(942,.654,605,594),
]
# Bonnet ridge line runs into the windshield scuttle.
HOOD_SECTIONS = [
    (49,.849,735,728),(68,.878,728,716),(100,.903,720,705),
    (147,.923,712,698),(201,.926,708,692),(260,.915,705,687),
    (294,.891,705,690),(317,.854,704,696),
]


def scaled(rows):
    return list(reversed([(station(x),w,*[elevation(v) for v in z]) for x,w,*z in rows]))


SIDE = list(reversed([(station(x),width,belt,elevation(zhi),elevation(zlo))
                      for x,width,belt,zhi,zlo in SIDE_SECTIONS]))
ROOF = scaled(ROOF_SECTIONS)
HOOD = scaled(HOOD_SECTIONS)


def belt_profile(x):
    shoulder,belt,z,_=controls(SIDE,x)
    return shoulder-.077,shoulder,belt,z


def roof_profile(x):
    return controls(ROOF,x)


def wheel_opening(x):
    # Digitized top clearance over the 255/55R20 production tire.
    arch_centre_z=.255
    radius_x=.438
    radius_z=.553
    distance=min(abs(x-FRONT_AXLE),abs(x-REAR_AXLE))
    _,_,_,sill_z=controls(SIDE,x)
    if distance>=radius_x:
        return sill_z
    return max(sill_z,arch_centre_z+radius_z*sqrt(1-(distance/radius_x)**2))


def door_station(x,z):
    # Rear door follows the forward half of the rear wheel well.
    influence=max(0.,1.-abs(x-station(744))/.61)
    offset,=controls([(.23,.211),(.46,.185),(.70,.112),(.86,.029),
                      (1.02,-.033),(1.21,-.085)],z)
    return x+offset*influence


def side_position(x,z,side,face):
    sill,shoulder,belt,belt_z=belt_profile(x)
    # z, half-width. These cross sections are lofted across the wheel arches
    # rather than making the arches thinner on a flat extruded side.
    at=sorted([(.225,sill-.047),(.305,sill),(.438,sill+.003),
               (.565,sill+.019),(.709,shoulder-.036),(.834,shoulder-.014),
               (.937,shoulder), (belt_z-.044,shoulder-.004),(belt_z,belt)])
    width,=controls(at,z)
    if x>2.08 or x<-2.08:
        end=TIPS if x>0 else -TIPS
        rear=x<0
        wrapped=face(side*width,z,rear)[0]
        blend=min(1.,abs((x-(2.08 if x>0 else -2.08))/(end-(2.08 if x>0 else -2.08))))**2
        x+=(wrapped-end)*blend
    return (x,side*width,z)


def subdivision_grid(name,sample,nu,nv,material,parent,reverse=False,levels=1):
    verts=[sample(i/nu,j/nv) for i in range(nu+1) for j in range(nv+1)]
    quads=[]
    for i in range(nu):
        for j in range(nv):
            k=i*(nv+1)+j
            quad=(k,k+nv+1,k+nv+2,k+1)
            quads.append(quad[::-1] if reverse else quad)
    mesh=surface(name,verts,quads,material,parent,True)
    mesh["construction"]="registered cross sections, Catmull-Clark"
    if levels:
        creases=mesh.data.attributes.new("crease_edge","FLOAT","EDGE")
        for edge in mesh.data.edges:
            a,b=edge.vertices
            ai,aj=divmod(a,nv+1)
            bi,bj=divmod(b,nv+1)
            if (ai==bi and ai in (0,nu)) or (aj==bj and aj in (0,nv)):
                creases.data[edge.index].value=1.
        sub=mesh.modifiers.new("Editable Catmull-Clark surface","SUBSURF")
        sub.levels=levels
        sub.render_levels=levels
    return mesh


def side_surface(name,x0,x1,side,mat,car,face,detail):
    sections=[x0,x1]
    for axle in (FRONT_AXLE,REAR_AXLE):
        sections.extend(axle+.438*cos(pi*i/19) for i in range(20)
                        if x0<axle+.438*cos(pi*i/19)<x1)
    sections.extend(x0+(x1-x0)*i/detail for i in range(1,detail))
    sections=sorted(set(sections))
    def loft(u,v):
        x=sections[round(u*(len(sections)-1))]
        low=wheel_opening(x)
        high=belt_profile(x)[3]
        x=door_station(x,low+(high-low)*v)
        low=wheel_opening(x)
        high=belt_profile(x)[3]
        return side_position(x,low+(high-low)*v,side,face)
    return subdivision_grid(name,loft,len(sections)-1,8,mat,car,side>0)


def bonnet_point(u,v):
    x=station(317)+(station(49)-station(317))*u
    t=v*2-1
    width,edge,crown=controls(HOOD,x)
    # Forward edge folds backwards onto the headlamp shoulders.
    return x-.119*u**4*abs(t)**2,t*width,edge+(crown-edge)*(1-abs(t)**4)+.004*sin(pi*u)*cos(6*t)


def roof_point(u,v):
    x=ROOF[0][0]+(ROOF[-1][0]-ROOF[0][0])*u
    t=v*2-1
    width,edge,crown=roof_profile(x)
    return x,t*width,edge+(crown-edge)*(1-abs(t)**2.2)


def greenhouse_point(u,v,side):
    belt_x=station(318+(1007-318)*u)
    roof_x=station(453+(912-453)*u)
    _,_,belt_w,belt_z=belt_profile(belt_x)
    top_w,top_z,_=roof_profile(roof_x)
    return (belt_x+(roof_x-belt_x)*v,side*(belt_w+(top_w-belt_w)*v+.012*sin(pi*v)),
            belt_z+(top_z-belt_z)*v)


def windshield_point(u,v,front):
    side=-1 if u<.5 else 1
    x,w,z=greenhouse_point(0 if front else 1,v,side)
    t=u*2-1
    flex=1-t*t
    x+=(.070 if front else -.044)*flex*sin(pi*(.22+.74*v))
    return x,abs(w)*t,z+flex*(.011+.017*v)


def section_curves(car):
    """Editable station curves shown in the master only."""
    collection=bpy.data.collections.new("2015 L494 registered section curves")
    bpy.context.scene.collection.children.link(collection)
    for x,outer,belt,zhi,zlo in SIDE:
        curve=bpy.data.curves.new(f"Station {x:+.3f} m","CURVE")
        curve.dimensions="3D"
        line=curve.splines.new("POLY")
        line.points.add(6)
        coords=[(x,y,z) for y,z in [(-belt,zhi),(-outer,zhi-.14),(-outer+.065,zlo),
                                   (0,zlo),(outer-.065,zlo),(outer,zhi-.14),(belt,zhi)]]
        for p,co in zip(line.points,coords):
            p.co=(*co,1.)
        obj=bpy.data.objects.new(curve.name,curve)
        collection.objects.link(obj)
        obj.parent=car
        obj.hide_render=True
        obj.hide_set(True)
    return collection
