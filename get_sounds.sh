#!/bin/sh
set -e
B=https://d8j0ntlcm91z4.cloudfront.net/user_3NoXBPO7r2uUika3fvXYEw0IPED/hf_20261223_
curl -fsSL -o tracks.mp3 ${B}011358_395ff1e6-04a4-4d5d-81f5-7f88403b669d.mp3
curl -fsSL -o engine.mp3 ${B}011420_72e05315-a34d-4577-b800-6a513c944b8f.mp3
O=https://opengameart.org/sites/default/files
curl -fsSL -o fire.ogg $O/cannon_fire.ogg
curl -fsSL -o hit.ogg $O/cannon_hit_cannon.ogg
curl -fsSL -o a.zip $O/25-CC0-bang-sfx.zip
curl -fsSL -o b.zip $O/100-CC0-wood-metal-SFX.zip
x() { unzip -p $1 "*$2.ogg" > $3.ogg; }
x a.zip bang_09 boom
x a.zip cannon_02 boom2
x a.zip bang_06 boom3
x a.zip shot_01 mg
x b.zip metal_close_01 reload
x b.zip wood_breaking_01 wood
rm a.zip b.zip
