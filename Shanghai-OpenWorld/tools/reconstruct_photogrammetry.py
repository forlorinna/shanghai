#!/usr/bin/env python3
"""Run COLMAP locally on an authorized overlapping image set with explicit provenance."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("permissions_manifest",type=Path)
    cli.add_argument("output",type=Path)
    cli.add_argument("--dense",action="store_true",help="Runs PatchMatch with a COLMAP-compatible CUDA GPU")
    args=cli.parse_args()
    spec=json.loads(args.permissions_manifest.read_text())
    if not spec.get("rights") or not spec.get("source") or len(spec["images"])<8:
        cli.error("Include source, offline reconstruction and redistribution rights, and at least eight overlapping images")
    src=Path(spec["directory"]).resolve()
    for item in spec["images"]:
        path=(src/item["name"]).resolve()
        if src not in path.parents or hashlib.sha256(path.read_bytes()).hexdigest()!=item["sha256"]:
            cli.error(f"Unverified image {item['name']}")
    output=args.output.resolve()
    output.mkdir(parents=True,exist_ok=False)
    (output/"source.json").write_text(json.dumps(spec,indent=2)+"\n")
    image_list=output/"images.txt"
    image_list.write_text("".join(item["name"]+"\n" for item in spec["images"]))
    sparse=output/"sparse"
    sparse.mkdir()
    database=output/"database.db"
    def run(tool,*options):
        subprocess.run(["colmap",tool,*map(str,options)],check=True)
    run("feature_extractor","--database_path",database,"--image_path",src,
        "--image_list_path",image_list,"--FeatureExtraction.use_gpu",0)
    run("exhaustive_matcher","--database_path",database,"--FeatureMatching.use_gpu",0)
    run("mapper","--database_path",database,"--image_path",src,"--output_path",sparse)
    if args.dense:
        dense=output/"dense"
        run("image_undistorter","--image_path",src,"--input_path",sparse/"0","--output_path",dense)
        run("patch_match_stereo","--workspace_path",dense,"--PatchMatchStereo.geom_consistency",1)
        run("stereo_fusion","--workspace_path",dense,"--output_path",dense/"fused.ply")
        run("poisson_mesher","--input_path",dense/"fused.ply","--output_path",dense/"mesh.ply")

if __name__=="__main__":
    main()
