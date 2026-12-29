#!/bin/zsh
# Makes the 5 song moments from "We're Grand" and adds the fuzzy "in her head" sound.
#
# Each clip is cut to EXACTLY the length of the video it plays under (videos/moment-N.mp4),
# so the picture and the music start and finish together - no slow motion, no frozen frame.
# Four of the clips run 4 seconds, the last one runs 8.
#
# Every clip opens on the first word of a line, never halfway through one. The line starts
# are the same ones this file has always used; tools/pick_cuts.py finds them by isolating
# the middle of the mix (where the voice sits) in the 250-3000Hz band and looking for the
# singer breathing. The two chorus moments have no breath in them anywhere, so there the
# line start comes from the old table rather than from a gap.
#
# What a four second clip cannot do is also END on a word - a sung line runs longer than
# that. The fade-out is what carries it away, which suits a song leaking out of someone
# else's headphones anyway.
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
  "1|0.000|4.000|'We've been through fire, we've been through...'  - she sits still"
  "2|25.460|4.000|'A little smoke, the stereo spins'               - swaying gently"
  "3|60.350|4.000|'I don't know what the world's made of...'       - swaying longingly"
  "5|157.650|4.000|'I don't care what the world is made of'         - swaying gently"
  "6|202.000|8.000|the last line into the song's own ending         - the 8s clip"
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
