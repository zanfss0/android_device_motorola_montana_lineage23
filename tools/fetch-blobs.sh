#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: 2026 zanfss0
# SPDX-License-Identifier: GPL-3.0-only
#
# Builds vendor/motorola/montana for this tree. Run from device/motorola/montana
# inside a synced LineageOS 23.2 source.
#
# The blobs are proprietary (Motorola/Qualcomm/FPC), so they are not part of this
# repository. The ones listed in tools/stock-blobs.sha1 are the originals of the
# stock RETBR firmware, downloaded from a public dump and verified. The others are
# collected from the two public vendor repositories below, pinned to the commits
# this tree was checked against. extract-files.py then patches what needs it.
#
# To take the stock blobs from your own extracted firmware instead, set STOCK_DUMP
# to the folder that contains the "system" folder of the system image.

set -euo pipefail
cd "$(dirname "$0")/.."

MONTANA_REPO=${MONTANA_REPO:-https://github.com/mthlma/proprietary_vendor_motorola}
MONTANA_REV=ffadfde1a3340b116de9026e84f81ba9c5a609f5
COMMON_REPO=${COMMON_REPO:-https://github.com/Sanders-Revived/vendor_motorola_sanders}
COMMON_REV=934b85913c606ca77fc280ccc7263c391a95ae1a

STOCK_URL=https://dumps.tadiphone.dev/dumps/motorola/montana/plain
STOCK_REV=8de80c98355aab22cca10904bde356e67854baa5

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

fetch() { # repo rev dir [paths...]
    local repo=$1 rev=$2 dir=$3; shift 3
    git init -q "$dir"
    git -C "$dir" remote add origin "$repo"
    git -C "$dir" fetch -q --depth 1 --filter=blob:none origin "$rev"
    git -C "$dir" checkout -q FETCH_HEAD -- "$@"
}

echo "Fetching common blobs..."
fetch "$COMMON_REPO" "$COMMON_REV" "$WORK/common" proprietary
echo "Fetching montana blobs..."
fetch "$MONTANA_REPO" "$MONTANA_REV" "$WORK/montana" montana msm8937-common

fetch_stock() { # sha1 path [stock path]
    local sha1=$1 file=$2 src=system/${3:-$2} out=$WORK/stock/$2
    mkdir -p "$(dirname "$out")"
    if [ -n "${STOCK_DUMP:-}" ]; then
        cp -L "$STOCK_DUMP/$src" "$out"
    else
        curl -fsS --retry 5 --retry-all-errors --max-time 300 -o "$out" "$STOCK_URL/$src?id=$STOCK_REV"
    fi
    echo "$sha1  $out" | sha1sum --quiet -c -
}
export -f fetch_stock
export WORK STOCK_URL STOCK_REV STOCK_DUMP

echo "Fetching the original stock blobs..."
grep -v '^#' tools/stock-blobs.sha1 | xargs -P 6 -L 1 bash -c 'fetch_stock "$@" || exit 255' _

mkdir "$WORK/dump"
cp -a "$WORK/common/proprietary/." "$WORK/dump/"

# Everything between "## montana" and "## common" comes from the montana side
sed -n '/^## montana/,/^## common/p' proprietary-files.txt | grep -v '^#' | grep -v '^$' |
while IFS= read -r line; do
    file=${line#-}; file=${file%%[;|:]*}
    if [ -f "$WORK/stock/$file" ]; then
        mkdir -p "$WORK/dump/$(dirname "$file")"
        cp -af "$WORK/stock/$file" "$WORK/dump/$file"
        continue
    fi
    for d in montana msm8937-common; do
        if [ -f "$WORK/montana/$d/proprietary/$file" ]; then
            mkdir -p "$WORK/dump/$(dirname "$file")"
            cp -af "$WORK/montana/$d/proprietary/$file" "$WORK/dump/$file"
            continue 2
        fi
    done
    echo "missing blob: $file" >&2
    exit 1
done

./extract-files.py "$WORK/dump"
echo "Done: vendor/motorola/montana"
