#!/bin/sh
# togif.sh in.webm out.gif [start_s] [end_s] [crop w:h:x:y]
# 8 fps, 800 px wide, palette pass. Keep each GIF under ~2 MB: trim, crop, or lower max_colors.
in=$1; out=$2; ss=${3:-0}; to=${4:-999}; crop=${5:+crop=$5,}
ffmpeg -loglevel error -y -ss "$ss" -to "$to" -i "$in" \
  -vf "${crop}fps=8,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=64:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" "$out" || exit 1
printf "%s %s KB, %ss\n" "$out" "$(( $(wc -c < "$out") / 1024 ))" "$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$out")"
