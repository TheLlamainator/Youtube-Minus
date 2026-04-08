#!/bin/bash
# YouTube Minus — Setup Script
# Downloads the yt-dlp binary required for the app to function.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
RESOURCES_DIR="$PROJECT_DIR/YouTubeMinus/Resources"

echo "=== YouTube Minus Setup ==="
echo ""

# Check if binary already exists
if [ -f "$RESOURCES_DIR/yt-dlp" ]; then
    echo "yt-dlp binary already exists at $RESOURCES_DIR/yt-dlp"
    echo "Current version:"
    "$RESOURCES_DIR/yt-dlp" --version 2>/dev/null || echo "  (unable to determine version)"
    echo ""
    read -p "Do you want to re-download? (y/N): " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "Setup complete (no changes)."
        exit 0
    fi
fi

echo "Downloading yt-dlp arm64 binary..."
echo ""

# Download the latest yt-dlp binary for Linux ARM64
# Note: This binary works on jailbroken/sideloaded iOS devices
curl -L "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_linux_aarch64" \
    -o "$RESOURCES_DIR/yt-dlp"

# Make it executable
chmod +x "$RESOURCES_DIR/yt-dlp"

echo ""
echo "yt-dlp binary downloaded to: $RESOURCES_DIR/yt-dlp"
echo ""

# Try to get the version
echo "Version:"
"$RESOURCES_DIR/yt-dlp" --version 2>/dev/null || echo "  (binary downloaded but cannot run on this platform — this is expected on macOS)"

echo ""
echo "=== Setup complete! ==="
echo ""
echo "You can now open YouTubeMinus.xcodeproj in Xcode and build the project."
echo "Make sure to set your development team in the Signing & Capabilities tab."
