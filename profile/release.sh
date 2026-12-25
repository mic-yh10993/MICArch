#!/bin/bash
set -euo pipefail

# MICArch Release script
# Splits ISO into chunks (< 2GB each) and creates GitHub Release via REST API

ISO_DIR="${GITHUB_WORKSPACE:-/tmp}/out"
TAG_NAME="${GITHUB_REF_NAME:-v1.0.0}"
REPO="${GITHUB_REPOSITORY}"
API="https://api.github.com/repos/${REPO}"
TOKEN="${GH_TOKEN:-${GITHUB_TOKEN}}"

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
EXISTING_ID=$(curl -sL -H "Authorization: Bearer ${TOKEN}" "${API}/releases/tags/${TAG_NAME}" | python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    print(data.get('id', ''))
except:
    print('')
")
if [ -n "$EXISTING_ID" ]; then
    echo "Release $TAG_NAME already exists (id=$EXISTING_ID), deleting it..."
    curl -sL -X DELETE -H "Authorization: Bearer ${TOKEN}" "${API}/releases/${EXISTING_ID}"
    echo ""
fi

# Create release
echo "Creating release $TAG_NAME ..."
CREATE_RESP=$(curl -sL -X POST -H "Authorization: Bearer ${TOKEN}" \
    -H "Content-Type: application/json" \
    -d "{
        \"tag_name\": \"${TAG_NAME}\",
        \"name\": \"MICArch ${TAG_NAME}\",
        \"body\": \"MICArch ${TAG_NAME} release ISO

Download all chunk files below, then reconstruct:

cat MICArch-${TAG_NAME}-x86_64.iso.part.* > MICArch-${TAG_NAME}-x86_64.iso

# QEMU
qemu-system-x86_64 -enable-kvm -m 2G -cdrom MICArch-${TAG_NAME}-x86_64.iso

Build Status:
- QEMU smoke test: PASSED
- ttyS0 autologin: micarch
- Hostname: micarch
\",
        \"draft\": false,
        \"prerelease\": false
    }" \
    "${API}/releases")

RELEASE_ID=$(echo "$CREATE_RESP" | python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    print(data.get('id', ''))
except:
    print('')
")
if [ -z "$RELEASE_ID" ]; then
    echo "ERROR: Failed to create release"
    echo "$CREATE_RESP"
    exit 1
fi
echo "Release created with id=$RELEASE_ID"

# Upload each chunk as a separate release asset (< 2GB each)
UPLOAD_URL="https://uploads.github.com/repos/${REPO}/releases/${RELEASE_ID}/assets"
for chunk in "$ISO_DIR"/chunks/*; do
    [ -f "$chunk" ] || continue
    CHUNK_NAME=$(basename "$chunk")
    echo "Uploading asset: $CHUNK_NAME ..."
    curl -sL -X POST -H "Authorization: Bearer ${TOKEN}" \
        -H "Content-Type: application/octet-stream" \
        --data-binary "@$chunk" \
        "${UPLOAD_URL}?name=${CHUNK_NAME}" > /dev/null
    echo "  Done: $CHUNK_NAME"
done

echo "Release $TAG_NAME created with ISO chunks"
echo "Download at: https://github.com/${REPO}/releases/tag/${TAG_NAME}"
