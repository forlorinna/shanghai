"""Audit and apply WGS84 control points for the three Lujiazui tower anchors."""
import argparse
import hashlib
import json
from pathlib import Path
import math
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[1]
CONTROL={
    "jinmao": ("188377486", "mapped tower body, separate from the podium outline"),
    "swfc": ("10691100", "mapped shaft footprint"),
    "shanghai": ("1573412415", "mapped lower shaft section, as opposed to the full site polygon"),
}
def centroid(points):
    if points[0]==points[-1]:
        points=points[:-1]
    ox,oy=points[0]
    point=[(x-ox,y-oy) for x,y in points]
    edges=list(zip(point,point[1:]+point[:1]))
    signed=sum(x*v-u*y for (x,y),(u,v) in edges)
    return tuple(origin+sum((a[i]+b[i])*(a[0]*b[1]-b[0]*a[1]) for a,b in edges)/(3*signed)
                 for i,origin in enumerate((ox,oy)))

def controls(source):
    osm=ET.parse(source).getroot()
    nodes={e.get("id"):(float(e.get("lon")),float(e.get("lat"))) for e in osm.findall("node")}
    ways={e.get("id"):e for e in osm.findall("way")}
    return {name: {"way":ident,"basis":basis,"wgs84":centroid([nodes[e.get("ref")] for e in ways[ident].findall("nd")])}
            for name,(ident,basis) in CONTROL.items()}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply",action="store_true")
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    source=ROOT/"maps/source/shanghai.osm"
    control=controls(source)
    crs=json.loads((ROOT/"maps/transport_v9.json").read_text())["crs"]
    lon0,lat0=crs["origin_lonlat"]
    city_path=ROOT/"maps/city.json"
    city=json.loads(city_path.read_text())
    for item in city["landmarks"]:
        if item[0] not in control:
            continue
        point=control[item[0]]
        lon,lat=point["wgs84"]
        point["prior_local"]=item[3]
        point["next_local"]=[round((lon-lon0)*crs["x_m_per_degree"],2),round((lat0-lat)*crs["negative_z_m_per_degree"],2)]
        point["shift_game_m"]=round(math.dist(point["prior_local"],point["next_local"]),2)
        point["real_survey_residual_m"]=None
        if args.apply:
            item[3]=point["next_local"]
    if args.apply:
        city_path.write_text(json.dumps(city,ensure_ascii=False,separators=(",",":"))+"\n")
    args.output.write_text(json.dumps({"osm_sha256":hashlib.sha256(source.read_bytes()).hexdigest(),
                                       "crs":crs,"control":control},indent=2,ensure_ascii=False)+"\n")

if __name__=="__main__":
    main()
