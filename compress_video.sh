#!/bin/bash

# ─────────────────────────────────────────
# compress_video.sh
# Compresses any video to ~20MB WebM (720p)
# Requires: ffmpeg (install via Homebrew)
# Usage: bash compress_video.sh input.mp4
# ─────────────────────────────────────────

INPUT="$1"

if [ -z "$INPUT" ]; then
  echo "Usage: bash compress_video.sh <input_video_file>"
  exit 1
fi

if [ ! -f "$INPUT" ]; then
  echo "Error: File '$INPUT' not found."
  exit 1
fi

if ! command -v ffmpeg &> /dev/null; then
  echo "ffmpeg not found. Install it with: brew install ffmpeg"
  exit 1
fi

# Output filename
BASENAME=$(basename "$INPUT")
FILENAME="${BASENAME%.*}"
OUTPUT="${FILENAME}_compressed.webm"

# Target size in kilobits (20MB = 20 * 1024 * 8 = 163840 kbits)
TARGET_SIZE_KB=20480   # 20MB in KB
TARGET_SIZE_KBITS=$((TARGET_SIZE_KB * 8))

# Get video duration in seconds
DURATION=$(ffprobe -v error -select_streams v:0 \
  -show_entries format=duration \
  -of default=noprint_wrappers=1:nokey=1 "$INPUT" 2>/dev/null)

if [ -z "$DURATION" ]; then
  echo "Error: Could not read video duration."
  exit 1
fi

DURATION_INT=$(printf "%.0f" "$DURATION")

# Calculate target video bitrate (reserve ~64kbps for audio)
AUDIO_BITRATE=64
VIDEO_BITRATE=$(( (TARGET_SIZE_KBITS / DURATION_INT) - AUDIO_BITRATE ))

if [ "$VIDEO_BITRATE" -lt 100 ]; then
  echo "Warning: Video is very long. Output quality will be very low."
  VIDEO_BITRATE=100
fi

echo ""
echo "Input:          $INPUT"
echo "Duration:       ${DURATION_INT}s"
echo "Video bitrate:  ${VIDEO_BITRATE}kbps"
echo "Audio bitrate:  ${AUDIO_BITRATE}kbps"
echo "Output:         $OUTPUT"
echo ""
echo "Starting two-pass VP9 encode (this will take a while for large files)..."
echo ""

# --- PASS 1 ---
ffmpeg -y -i "$INPUT" \
  -vf "scale=-2:720" \
  -c:v libvpx-vp9 \
  -b:v "${VIDEO_BITRATE}k" \
  -pass 1 \
  -an \
  -f webm /dev/null

# --- PASS 2 ---
ffmpeg -i "$INPUT" \
  -vf "scale=-2:720" \
  -c:v libvpx-vp9 \
  -b:v "${VIDEO_BITRATE}k" \
  -pass 2 \
  -c:a libopus \
  -b:a "${AUDIO_BITRATE}k" \
  -f webm "$OUTPUT"

echo ""
echo "Done! Output saved as: $OUTPUT"
echo "File size: $(du -sh "$OUTPUT" | cut -f1)"
