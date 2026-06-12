#!/usr/bin/env bash
# exit on error
set -o errexit

# 1. Install Python packages
pip install -r requirements.txt

# 2. Download and unpack FFmpeg static binary
echo "Downloading FFmpeg static build..."
mkdir -p ffmpeg
cd ffmpeg
curl -L https://johnvansickle.com/ffmpeg/releases/ffmpeg-release-amd64-static.tar.xz | tar -xJ --strip-components=1
cd ..

echo "FFmpeg installed successfully in ./ffmpeg directory!"
