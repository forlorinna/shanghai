"""Compare orthographic model silhouettes with documented MY2015 references.

The reference vectors below were marked on the actual source images. Datum
registration is fixed before comparing models. Both brochure views and the
small independent right-side raster have perspective/raster limitations.
"""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

# name, source, source coordinates of model origin, signed metres per
# source pixel, Blender camera aim height, Blender orthographic width, trace.
# The origin is XY ground datum for the vertical views and the vehicle
# midpoint in plan. Front/rear width uses the printed road-wheel track and the
# calibrated side uses the hub spacing. Floor shadows are excluded.
VIEWS = {
    "left": ("factory-p62.png",(385.96,425),(.009523,.010005),.88,5.61,
        [(134,354),(145,328),(161,316),(200,310),(272,305),(285,300),
         (316,278),(345,257),(359,252),(392,251),(477,252),(530,254),
         (539,252),(541,255),(587,261),(591,265),(578,268),(603,287),
         (620,301),(622,317),(626,330),(627,355),(627,385),(622,395),
         (577,399),(569,399),(562,413),(555,422),(547,425),(503,425),
         (488,417),(478,404),(461,405),(275,404),(263,405),(251,418),
         (241,423),(191,425),(180,420),(167,408),(158,403),(144,400),
         (135,392),(133,376)]),
    "right": ("orthos.png",(269.9,208),(.008915,.00886),.88,5.61,
        [(3,122),(13,120),(12,94),(13,77),(18,69),(54,28),(57,22),(51,17),
         (52,14),(67,11),(106,8),(114,4),(123,4),(134,7),(270,7),(292,9),
         (302,12),(324,23),(362,47),(385,68),(406,70),(447,74),(485,80),
         (505,86),(513,91),(519,101),(525,117),(535,125),(536,145),
         (530,152),(530,161),(515,171),(505,174),(493,178),(488,189),
         (474,202),(453,208),(429,203),(416,192),(404,178),(353,174),
         (183,175),(166,176),(157,190),(140,203),(122,208),(102,205),
         (87,195),(79,182),(75,173),(44,166),(17,156),(6,148)]),
    "front": ("factory-p62.png",(875.5,428),(1.68910/186,.009889),1.025,3.34,
        [(766,282),(766,279),(772,276),(786,277),(789,281),(789,290),
         (796,292),(811,257),(815,250),(833,246),(884,245),(927,247),
         (938,250),(941,258),(955,290),(960,291),(960,281),(965,277),
         (976,278),(980,282),(978,288),(973,291),(961,292),(971,300),
         (979,322),(983,340),(984,364),(984,418),(981,426),(980,428),
         (953,428),(951,424),(949,404),(928,405),(906,404),(839,405),
         (806,405),(800,402),(800,417),(797,426),(771,428),(765,424),
         (764,374),(765,342),(770,324),(778,303),(785,293),(771,291)]),
    "rear": ("factory-p62.png",(1205.5,430),(1.68402/176,.009825),1.025,3.34,
        [(1097,291),(1097,286),(1103,283),(1116,281),(1120,284),
         (1129,250),(1136,246),(1170,243),(1201,243),(1203,239),
         (1205,239),(1206,243),(1266,246),(1278,249),(1284,258),
         (1290,283),(1294,283),(1303,283),(1308,286),(1311,290),
         (1309,296),(1297,299),(1301,311),(1308,335),(1309,357),
         (1309,404),(1307,428),(1280,429),(1277,426),(1276,404),
         (1257,408),(1238,407),(1176,407),(1155,406),(1136,404),
         (1133,428),(1101,430),(1099,425),(1098,384),(1099,347),
         (1101,334),(1108,315),(1109,308),(1105,301),(1110,299)]),
    "top": ("factory-p62.png",(369,780),(-.010615,.009955),.8,5.61,
        [(141,779),(142,746),(147,724),(155,709),(168,698),(190,691),
         (218,689),(238,684),(247,687),(253,690),(304,689),(309,678),
         (317,670),(329,668),(326,677),(323,690),(356,689),(366,686),
         (377,686),(385,689),(463,691),(507,692),(554,699),(575,704),
         (586,709),(591,717),(594,731),(597,750),(598,779),(597,816),
         (592,837),(586,854),(573,861),(554,866),(509,871),(424,871),
         (386,872),(371,874),(357,872),(326,872),(329,882),(330,891),
         (318,891),(311,886),(306,879),(304,872),(225,872),(216,876),
         (209,881),(204,878),(201,873),(171,866),(162,860),(152,849),
         (145,833),(142,808)]),
}


def view_masks(name, image, refs):
    file,(cx,cy),(sx,sy),aim,span,outline=VIEWS[name]
    ref_image=Image.open(refs/file)
    trace=Image.new("L",ref_image.size)
    ImageDraw.Draw(trace).polygon(outline,fill=255)
    width,height=image.size
    x=(np.arange(width)+.5-width*.5)*span/width
    y=np.arange(height)+.5-height*.5
    fx=np.rint(cx+x/sx).astype(int)
    fy=np.rint(cy+(0 if name=="top" else -aim/sy)+y*(span/width)/sy).astype(int)
    px=np.clip(fx,0,trace.width-1)
    py=np.clip(fy,0,trace.height-1)
    ref=np.asarray(trace)[py[:,None],px[None,:]]>0
    ref &= ((fx>=0)&(fx<trace.width))[None,:] & ((fy>=0)&(fy<trace.height))[:,None]
    alpha=image.getchannel("A").point(lambda value: 255 if value>127 else 0)
    # Close enclosed wheel-spoke and window holes in the outer silhouette.
    # Background still connected to the edge (e.g. between wheels) is retained.
    ImageDraw.floodfill(alpha,(0,0),127)
    candidate=np.asarray(alpha)!=127
    return ref,candidate


def make_guides(refs, destination):
    destination.mkdir(parents=True,exist_ok=True)
    registration=[]
    for name,(source,(cx,cy),(sx,sy),_,_,outline) in VIEWS.items():
        left=min(x for x,_ in outline)-3
        right=max(x for x,_ in outline)+4
        top=min(y for _,y in outline)-3
        bottom=max(y for _,y in outline)+4
        image=Image.open(refs/source).convert("RGBA")
        clip=Image.new("L",image.size)
        ImageDraw.Draw(clip).polygon(outline,fill=255)
        image.putalpha(clip)
        file=f"guide-{name}.png"
        image.crop((left,top,right,bottom)).save(destination/file)
        registration.append({"view":name,"source":source,"file":file,
                             "origin_px":[cx-left,cy-top],
                             "metres_per_px":[abs(sx),abs(sy)]})
    (destination/"guide-registration.json").write_text(json.dumps(registration,indent=2)+"\n")


def compare(refs, model, destination):
    results={}
    destination.mkdir(parents=True,exist_ok=True)
    for name in VIEWS:
        image=Image.open(model/({"left":"side"}.get(name,name)+".png")).convert("RGBA")
        ref,candidate=view_masks(name,image,refs)
        common=ref&candidate
        union=ref|candidate
        results[name]={"reference":VIEWS[name][0],
                       "intersection_over_union":round(float(common.sum()/union.sum()),4)}
        overlay=np.full((*ref.shape,3),248,dtype=np.uint8)
        overlay[ref&~candidate]=(197,80,48)
        overlay[candidate&~ref]=(66,117,183)
        overlay[common]=(78,92,106)
        Image.fromarray(overlay).save(destination/f"{name}.png")
    (destination/"five-view-screening.json").write_text(json.dumps({
        "target_iou":.98,
        "limitation":"Registration and closed silhouette screening only. Four brochure packshots are not optical orthos and the right raster has a partly interrupted front tyre. No acceptance from IoU alone.",
        "views":results},indent=2)+"\n")
    print(json.dumps(results))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("references",type=Path)
    parser.add_argument("model_renders",type=Path)
    parser.add_argument("destination",type=Path)
    parser.add_argument("--guides",type=Path)
    args=parser.parse_args()
    if args.guides:
        make_guides(args.references,args.guides)
    compare(args.references,args.model_renders,args.destination)
