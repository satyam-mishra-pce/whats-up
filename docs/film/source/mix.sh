#!/bin/bash
set -eo pipefail
# Master is intra-frame 4:2:2 with 24-bit linear PCM; distribution files are 4:2:0.
ffmpeg -v error -y -i ../work/final.mov -i ../work/master.wav -map 0:v -map 1:a -c:v copy -c:a pcm_s24le -metadata title='WhatsUp — Quiet. Without quitting.' ../WhatsUp-4K.mov
ffmpeg -v error -stats -y -i ../WhatsUp-4K.mov -vf 'scale=1920:1080:flags=lanczos,format=yuv420p' -c:v libx264 -preset fast -crf 15 -g 120 -profile:v high -color_primaries bt709 -color_trc bt709 -colorspace bt709 -c:a aac -b:a 256k -movflags +faststart ../WhatsUp-Web.mp4
ffmpeg -v error -y -i ../work/portrait.mp4 -i ../work/social.wav -map 0:v -map 1:a -c:v copy -c:a aac -b:a 256k -movflags +faststart ../WhatsUp-Social.mp4
