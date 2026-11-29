"""Generate an original, periodic wind-pressure loop from filtered noise."""
from math import pi, sin
from pathlib import Path
from random import Random
import struct
import wave

random = Random(72)
rate = 22050
length = rate * 4
white = [random.uniform(-1, 1) for _ in range(length)]
low, mid, audio = 0.0, 0.0, []
for value in white * 2:
    low += (value-low) * .014
    mid += (value-mid) * .105
    audio.append((low*.73+(mid-low)*.32+value*.024))
target = Path(__file__).resolve().parents[1] / "assets/audio/flight_wind.wav"
with wave.open(str(target), 'wb') as output:
    output.setparams((1,2,rate,length,'NONE','not compressed'))
    output.writeframes(b''.join(struct.pack('<h',round(sample*(22000+3000*sin(i*pi*2/length))))
                                 for i,sample in enumerate(audio[length:])))
