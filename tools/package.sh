#!/bin/sh
# Builds dist/PetMentor-<version>.zip for upload (CurseForge, WoWInterface): a single top-level PetMentor/ folder with
# only the files the game and the user need. The version is read from PetMentor.toc.
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=$(sed -n 's/^## Version: *//p' "$ROOT/PetMentor.toc" | tr -d '\r')
[ -n "$VERSION" ] || { echo "no ## Version in PetMentor.toc" >&2; exit 1; }

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/PetMentor" "$ROOT/dist"

rsync -a \
  --exclude tools --exclude dist --exclude PLAN.md --exclude TESTING.md --exclude CURSEFORGE.md --exclude media --exclude tests \
  --exclude '.*' \
  "$ROOT/" "$STAGE/PetMentor/"

OUT="$ROOT/dist/PetMentor-$VERSION.zip"
rm -f "$OUT"
(cd "$STAGE" && zip -qrX "$OUT" PetMentor)
echo "$OUT"
