#!/bin/sh
# Encode one unchanged run from the Apple2js capture. No extra layers, post
# effects, title cards, or external soundtrack. Pixels are nearest-neighbour.
set -eu
out=${1:-build/replay}
mkdir -p "$out"
gzip -dc build/movie.rgb.gz | ffmpeg -hide_banner -loglevel warning -n \
    -f rawvideo -pixel_format rgb24 -video_size 280x192 -framerate 30 -i pipe:0 \
    -f s16le -ar 48000 -ac 1 -i build/speaker.pcm \
    -vf 'scale=1120:840:flags=neighbor,setsar=1,format=yuv420p' \
    -c:v libx264 -crf 15 -preset fast -tune animation -threads 4 \
    -c:a aac -b:a 144k -movflags +faststart -shortest \
    -metadata title='Afterglow — Apple II' "$out/Afterglow.mp4"
ffmpeg -hide_banner -loglevel error -n -i "$out/Afterglow.mp4" \
    -vf "select='eq(n,80)+eq(n,340)+eq(n,566)+eq(n,912)+eq(n,1225)+eq(n,1490)',scale=448:336:flags=area,tile=3x2:padding=5:color=black" \
    -frames:v 1 "$out/Afterglow.png"
