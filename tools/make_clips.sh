#!/bin/zsh
# Makes the 5 song moments from "We're Grand" and adds the fuzzy "in her head" sound.
#
# Each clip is cut to EXACTLY the length of the video it plays under (videos/moment-N.mp4),
# so the picture and the music start and finish together - no slow motion, no frozen frame.
# Four of the clips run 4 seconds, the last one runs 8.
#
# Starts were chosen by measuring the song's loudness every 10ms and looking for a point
# that has a breath in front of it and a word landing right after, so a moment opens on a
# word instead of halfway through one. See tools/pick_cuts.py for how they were found.
# Where the chorus is wall-to-wall and has no gap at all (moments 3 and 5), the fade-out
# does the work - this is meant to sound like music leaking out of her headphones anyway.
#
# Run:  zsh tools/make_clips.sh        (from the inside-her-head folder)
# Clips land in audio/  (moment-1.mp3 ... moment-6.mp3; moment 4 is the interference)

SONG="$HOME/Library/Mobile Documents/com~apple~CloudDocs/Downloads Archive/We're Grand.mp3"
OUT="$(cd "$(dirname "$0")/.." && pwd)/audio"
mkdir -p "$OUT"

# ---- How fuzzy it sounds (turn these to taste) ----
LOW_CUT=480        # Hz: cuts the deep bass (higher = thinner, more "through a wall")
HIGH_CUT=2200      # Hz: cuts the sparkle (lower = more muffled)
DRIVE=3.5          # crunch amount (1 = none, 3 = gritty)
HISS=0.024         # tape hiss underneath (0 = none, 0.02 = lots)
WOBBLE=0.13        # cassette wobble depth (0 = none, 0.15 = seasick)
ROOM=0.40          # small-room echo inside her head (0 = dry)

FADE_IN=0.12
FADE_OUT=0.35

# moment | start in the song | length (= its video's length) | what you hear
CLIPS=(
  "1|1.530|4.000|opening line, first words in  -  under 'girl sits still'"
  "2|26.580|4.000|'the stereo spins...'          -  under 'swaying gently'"
  "3|65.190|4.000|'...win it with your love'     -  under 'swaying longingly'"
  "5|157.760|4.000|'I don't care what the world is made of' - under 'swaying gently'"
  "6|202.230|8.000|'and that's by design' + the song's real ending - under the 8s clip"
)

for row in "${CLIPS[@]}"; do
  IFS='|' read -r n a len words <<< "$row"
  fos=$(echo "$len - $FADE_OUT" | bc)
  ffmpeg -v error -y \
    -ss "$a" -t "$len" -i "$SONG" \
    -f lavfi -t "$len" -i "anoisesrc=color=pink:amplitude=$HISS:sample_rate=44100" \
    -filter_complex "
      [0:a]aresample=44100,aformat=channel_layouts=mono,
           highpass=f=$LOW_CUT,lowpass=f=$HIGH_CUT,
           volume=$DRIVE,asoftclip=type=tanh,
           vibrato=f=0.7:d=$WOBBLE,
           aecho=0.85:0.6:23|41:$ROOM|$(echo "$ROOM * 0.6" | bc)[v];
      [1:a]highpass=f=1500,lowpass=f=6000[h];
      [v][h]amix=inputs=2:duration=first:normalize=0,
           loudnorm=I=-17:TP=-1.5:LRA=11,
           afade=t=in:d=$FADE_IN,afade=t=out:st=${fos}:d=$FADE_OUT,
           atrim=0:$len,asetpts=N/SR/TB" \
    -map_metadata -1 -ac 1 -ar 44100 -b:a 160k "$OUT/moment-$n.mp3" \
  && echo "moment $n: ${len}s  —  $words"
done
