"""Synthesize original offline next-stop announcements using eSpeak NG and FFmpeg."""
import argparse
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--espeak", default="espeak-ng")
    parser.add_argument("--data-parent", help="Directory containing espeak-ng-data")
    args = parser.parse_args()
    project = Path(__file__).resolve().parents[1]
    output = project / "assets/audio/metro"
    output.mkdir(exist_ok=True)
    stops = json.loads((project/"maps/transport_v9.json").read_text())["stations"]
    base = [args.espeak]
    if args.data_parent:
        base.append("--path="+args.data_parent)
    with TemporaryDirectory() as tmp:
        wav = Path(tmp) / "voice.wav"
        for stop, data in stops.items():
            for lang, voice, prefix, suffix in [("zh","cmn","下一站，","。"),("en","en-us","Next stop, ",".")]:
                message = prefix+data[lang].split(" · ")[0]+suffix
                subprocess.run(base+["-v",voice,"-s","152","-w",str(wav),message],check=True)
                subprocess.run(["ffmpeg","-nostdin","-loglevel","error","-y","-i",str(wav),"-af",
                                "highpass=f=170,lowpass=f=3900","-c:a","libvorbis","-q:a","3",
                                str(output/f"{stop}_{lang}.ogg")],check=True)

if __name__ == "__main__":
    main()
