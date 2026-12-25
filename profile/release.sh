#!/bin/bash
set -euo pipefail

# MICArch Release script
# Creates GitHub Release with ISO chunks (< 2GB each)

TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
if [ -z "$TOKEN" ]; then
    echo "ERROR: No GitHub token found"
    exit 1
fi

# gh CLI auto-reads GH_TOKEN from environment
export GH_TOKEN="${TOKEN}"

ISO_DIR="${GITHUB_WORKSPACE:-/tmp}/out"
TAG_NAME="${GITHUB_REF_NAME:-v1.0.0}"
REPO="${GITHUB_REPOSITORY}"

echo "=== Release script debug ==="
echo "TAG_NAME=$TAG_NAME"
echo "REPO=$REPO"
echo "GH_TOKEN set: yes"
which gh || { echo "ERROR: gh CLI not found"; exit 1; }
gh --version 2>&1 | head -1 || { echo "ERROR: gh version failed"; exit 1; }

# Verify gh authentication
echo "Verifying gh authentication ..."
gh auth status 2>&1 || { echo "ERROR: gh not authenticated"; exit 1; }

ISO_FILE=$(find "$ISO_DIR" -name "*.iso" -type f | head -1)
if [ -z "$ISO_FILE" ]; then
    echo "ERROR: No ISO found"
    exit 1
fi

echo "Found ISO: $ISO_FILE ($(du -h "$ISO_FILE" | cut -f1))"

# Split ISO into <= 1500MB chunks
mkdir -p "$ISO_DIR/chunks"
split -b 1500m "$ISO_FILE" "$ISO_DIR/chunks/MICArch-${TAG_NAME}-x86_64.iso.part."
echo "ISO chunks:"
ls -lh "$ISO_DIR/chunks/"

# Check existing release
echo "Checking existing release $TAG_NAME ..."
if gh release view "$TAG_NAME" >/dev/null 2>&1; then
    echo "Release exists, deleting..."
    gh release delete "$TAG_NAME" --yes || { echo "ERROR: Delete failed"; exit 1; }
fi

# Create release
echo "Creating release $TAG_NAME ..."
gh release create "$TAG_NAME" \
    --title "MICArch $TAG_NAME" \
    --notes "MICArch $TAG_NAME release ISO

Download all chunk files below, then reconstruct:

cat MICArch-${TAG_NAME}-x86_64.iso.part.* > MICArch-${TAG_NAME}-x86_64.iso

# QEMU
qemu-system-x86_64 -enable-kvm -m 2G -cdrom MICArch-${TAG_NAME}-x86_64.iso" \
    --draft=false --prerelease=false || { echo "ERROR: Release create failed"; exit 1; }

# Upload chunks
for chunk in "$ISO_DIR"/chunks/*; do
    [ -f "$chunk" ] || continue
    CHUNK_NAME=$(basename "$chunk")
    echo "Uploading asset: $CHUNK_NAME ..."
    gh release upload "$TAG_NAME" "$chunk" || { echo "ERROR: Upload failed: $CHUNK_NAME"; exit 1; }
done

echo "Release $TAG_NAME done"
echo "Download at: https://github.com/${REPO}/releases/tag/${TAG_NAME}"
