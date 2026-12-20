#!/bin/bash
set -eo pipefail
mkdir -p ../work
swiftc -O Film.swift -o ../work/camera
../work/camera thumb 1 0
cp ../work/thumb0.png ../Thumbnail.png
raw=(-hide_banner -loglevel error -stats -y -f rawvideo -pix_fmt bgra -r 60)
col=(-color_primaries bt709 -color_trc bt709 -colorspace bt709)
../work/camera main 2 | ffmpeg "${raw[@]}" -s 3840x2160 -i - -vf 'scale=out_color_matrix=bt709:out_range=tv,format=uyvy422' -c:v prores_videotoolbox -profile:v hq "${col[@]}" ../work/final.mov
../work/camera social 1 | ffmpeg "${raw[@]}" -s 1080x1920 -i - -vf 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' -c:v libx264 -preset fast -crf 15 "${col[@]}" ../work/portrait.mp4
