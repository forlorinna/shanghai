#!/usr/bin/env python3
"""Index surveyed/map footprints, source classes and the three Reality World areas."""
import csv
import json
from pathlib import Path
from xml.etree import ElementTree

ROOT=Path(__file__).resolve().parents[1]
PLACES={
    "178410323":("asia_bund1","亚细亚大楼"),
    "178410325":("shanghai_club_bund2","上海总会大楼"),
    "1196704497":("news17","外滩17号（原字林西报大楼）"),
    "177993356":("bank24","外滩24号（原横滨正金银行）"),
    "520990202":("citigroup","花旗集团大厦"),
    "135635393":("taiping","太平金融大厦"),
    "177995050":("bank23","中国银行大楼"),
    "1196704498":("bund18","外滩18号（原麦加利银行）"),
    "177998982":("palace","和平饭店南楼（原汇中饭店）"),
    "164970992":("aurora","震旦国际大楼"),
    "164968674":("ifc_south","上海国金中心南塔"),
    "423304682":("ifc_north","上海国金中心北塔"),
    "526005642":("ifc_mall","上海国金中心商场"),
    "40779113":("super_brand_mall","正大广场"),
}
SITES={
    "pearl_ring":[-438,-760,-83,-403],
    "financial_towers":[173,-296,541,166],
    "bund":[-1295,-663,-1020,-190],
}
def main(output_root=ROOT):
    source=ROOT/"maps/source"
    osm=ElementTree.parse(source/"shanghai.osm")
    way_tags={
        way.attrib["id"]:{tag.attrib["k"]:tag.attrib["v"] for tag in way.findall("tag")}
        for way in osm.findall("way")
    }
    variations=set()
    buildings={}
    total=0
    with (output_root/"LEGACY_ASSET_AUDIT.csv").open("w",encoding="utf-8-sig",newline="") as f:
        audit=csv.writer(f)
        audit.writerow(["osm_way","name","tile","x_m","z_m","height_m","height_basis","legacy_geometry","reality_replacement","collision"])
        for path in sorted((source/"chunks").glob("*.json")):
            chunk=json.loads(path.read_text())
            tile=path.stem
            tx,tz=(int(v)*256 for v in tile.split("_"))
            if any(tx<r and tx+256>l and tz<b and tz+256>t for l,t,r,b in SITES.values()):
                variations.add(tile)
            for record in chunk.get("buildings",[]):
                ident,height,_,rings,_=record
                t=way_tags.get(ident,{})
                shell=rings[0]
                x=round(sum(p[0] for p in shell)/len(shell),3)
                z=round(sum(p[1] for p in shell)/len(shell),3)
                accuracy="mapped height" if t.get("height") else ("mapped levels estimate" if t.get("building:levels") else "inferred")
                replacement=""
                if ident in PLACES:
                    key,name=PLACES[ident]
                    replacement=key
                    variations.add(tile)
                    buildings[ident]={"key":key,"name":name,"tile":tile,"center":[x,z],"height":{"asia_bund1":27.4,"shanghai_club_bund2":26.1,"palace":30.5,"bank23":63.0,"bund18":25.0,"news17":40.5,"bank24":24.8,"citigroup":180.0}.get(key,height),"rings":rings}
                audit.writerow([ident,t.get("name") or t.get("name:en") or "",tile,x,z,height,accuracy,
                                "C" if accuracy!="inferred" else "D",replacement,"existing footprint shell"])
                total+=1
    assert buildings.keys()==PLACES.keys()
    out=output_root/"maps/reality"
    out.mkdir(parents=True,exist_ok=True)
    (out/"index.json").write_text(json.dumps({"tiles":sorted(variations),"sites":SITES,"buildings":buildings,"extruded_records":total},
                                           ensure_ascii=False,indent=2)+"\n")
    print(f"{total} mapped building records, {len(variations)} variant tiles, {len(buildings)} curated replacements")

if __name__=="__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--output-root", type=Path, default=ROOT)
    main(parser.parse_args().output_root)
