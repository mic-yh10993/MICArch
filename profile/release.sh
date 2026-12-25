#!/bin/bash
set -uo pipefail

# MICArch Release script
# Splits ISO into chunks (< 2GB each) and creates GitHub Release

ISO_DIR="${GITHUB_WORKSPACE:-/tmp}/out"
TAG_NAME="${GITHUB_REF_NAME:-v1.0.0}"

echo "=== Release script debug ==="
echo "GITHUB_WORKSPACE=$GITHUB_WORKSPACE"
echo "GITHUB_REF_NAME=$TAG_NAME"
echo "GITHUB_REPOSITORY=$GITHUB_REPOSITORY"
echo "GH_TOKEN set: $([ -n "${GH_TOKEN:-}" ] && echo yes || echo no)"
echo "GITHUB_TOKEN set: $([ -n "${GITHUB_TOKEN:-}" ] && echo yes || echo no)"
which gh || echo "gh not found"
gh --version 2>&1 | head -1 || echo "gh version failed"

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

# Check existing release
echo "Checking existing release $TAG_NAME ..."
if gh release view "$TAG_NAME" >/dev/null 2>&1; then
    echo "Release exists, deleting..."
    gh release delete "$TAG_NAME" --yes || echo "Delete failed"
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
    --draft=false --prerelease=false || echo "Release create failed"

# Upload chunks
for chunk in "$ISO_DIR"/chunks/*; do
    [ -f "$chunk" ] || continue
    CHUNK_NAME=$(basename "$chunk")
    echo "Uploading $CHUNK_NAME ..."
    gh release upload "$TAG_NAME" "$chunk" || echo "Upload failed: $CHUNK_NAME"
done

echo "Release $TAG_NAME done"
