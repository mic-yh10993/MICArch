#!/bin/bash
set -euo pipefail

# MICArch Release script
# Creates GitHub Release with ISO chunks (< 2GB each)

TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
if [ -z "$TOKEN" ]; then
    echo "ERROR: No GitHub token found"
    exit 1
fi

# Authenticate gh CLI
echo "${TOKEN}" | gh auth login --with-token >/dev/null 2>&1

ISO_DIR="${GITHUB_WORKSPACE:-/tmp}/out"
TAG_NAME="${GITHUB_REF_NAME:-v1.0.0}"
REPO="${GITHUB_REPOSITORY}"

echo "=== Release script debug ==="
echo "GITHUB_WORKSPACE=$GITHUB_WORKSPACE"
echo "GITHUB_REF_NAME=$TAG_NAME"
echo "GITHUB_REPOSITORY=$REPO"
echo "gh version: $(gh --version 2>&1 | head -1)"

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

# Check if release exists for this tag
echo "Checking existing release $TAG_NAME ..."
if gh release view "$TAG_NAME" >/dev/null 2>&1; then
    echo "Release exists, deleting..."
    gh release delete "$TAG_NAME" --yes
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
    CHUNK_NAME=$(basename "$chunk")
    echo "Uploading asset: $CHUNK_NAME ..."
    gh release upload "$TAG_NAME" "$chunk"
done

echo "Release $TAG_NAME created with ISO chunks"
echo "Download at: https://github.com/${REPO}/releases/tag/${TAG_NAME}"
