#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")/.."
mkdir -p work
for f in WhatsUp-4K.mov WhatsUp-Web.mp4 WhatsUp-Social.mp4; do
 ffprobe -v error -show_entries stream=codec_name,profile,width,height,pix_fmt,r_frame_rate,nb_frames,duration,sample_rate,channels,color_space -of compact "$f"
 ffmpeg -hide_banner -i "$f" -vn -af ebur128=peak=true -f null - 2>&1 | tail -13
done
for mode in Web Social;do
 shape='384:216'; tile='4x5'; [[ $mode = Social ]] && { shape='216:384'; tile='5x4'; }
 ffmpeg -v error -y -i WhatsUp-$mode.mp4 -an -vf "scale=$shape,signalstats,metadata=print:key=lavfi.signalstats.YAVG:file=work/$mode-luma,select='eq(mod(n,60),29)',tile=$tile" -fps_mode vfr -q:v 2 work/$mode-%d.jpg
 awk -F= '/YAVG/{if(NR==2||$2<m){m=$2;i=NR/2-1}}END{print "Darkest frame:",i,"YAVG",m,"frames:",NR/2}' work/$mode-luma
done
