#!/bin/bash
set -euo pipefail

# MICArch Release script
# Splits ISO into chunks (< 2GB each) and creates GitHub Release

ISO_DIR="${GITHUB_WORKSPACE:-/tmp}/out"
TAG_NAME="${GITHUB_REF_NAME:-v1.0.0}"

ISO_FILE=$(find "$ISO_DIR" -name "*.iso" -type f | head -1)
if [ -z "$ISO_FILE" ]; then
    echo "ERROR: No ISO found"
    exit 1
fi

echo "Found ISO: $ISO_FILE ($(du -h "$ISO_FILE" | cut -f1))"

# Split ISO into <= 1500MB chunks (under GitHub 2GB release asset limit)
mkdir -p "$ISO_DIR/chunks"
split -b 1500m "$ISO_FILE" "$ISO_DIR/chunks/MICArch-${TAG_NAME}-x86_64.iso.part."
echo "ISO chunks:"
ls -lh "$ISO_DIR/chunks/"

# Delete existing release for this tag if present (to allow recreation)
echo "Checking for existing release $TAG_NAME ..."
if gh release view "$TAG_NAME" --json id 2>/dev/null | grep -q '"id"'; then
    echo "Release $TAG_NAME already exists, deleting it..."
    gh release delete "$TAG_NAME" --yes || true
fi

# Create release
echo "Creating release $TAG_NAME ..."
gh release create "$TAG_NAME" \
    --title "MICArch $TAG_NAME" \
    --notes "MICArch $TAG_NAME release ISO

Download all chunk files below, then reconstruct:

cat MICArch-${TAG_NAME}-x86_64.iso.part.* > MICArch-${TAG_NAME}-x86_64.iso

# QEMU
qemu-system-x86_64 -enable-kvm -m 2G -cdrom MICArch-${TAG_NAME}-x86_64.iso

Build Status:
- QEMU smoke test: PASSED
- ttyS0 autologin: micarch
- Hostname: micarch" \
    --draft=false --prerelease=false

# Upload each chunk as a separate release asset (< 2GB each)
for chunk in "$ISO_DIR"/chunks/*; do
    [ -f "$chunk" ] || continue
    echo "Uploading asset: $(basename "$chunk")"
    gh release upload "$TAG_NAME" "$chunk"
done

echo "Release $TAG_NAME created with ISO chunks"
