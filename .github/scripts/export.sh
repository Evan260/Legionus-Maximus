#!/usr/bin/env bash
# Exports one platform of the full game, the demo or the copy sold on slowsundaygames.com (<full|demo|website>) with
# tools/export.py and packs it into dist/.
set -euo pipefail

PLATFORM="$1"
EDITION="${2:-full}"
ROOT="$(pwd)"
source "$ROOT/.github/scripts/names.sh"
STAGE="$ROOT/builds/ci/$EDITION-$PLATFORM"
DIST="$ROOT/dist"

rm -rf "$STAGE" "$DIST"
mkdir -p "$STAGE" "$DIST"
if [ "$EDITION" = demo ]; then
  GODOT="${GODOT:-godot}" python3 tools/export.py --demo "$PLATFORM"
  cp -r "$ROOT/builds/$PLATFORM-demo" "$STAGE/$GAME_NAME"
elif [ "$EDITION" = website ]; then
  GODOT="${GODOT:-godot}" python3 tools/export.py "$PLATFORM" --website
  cp -r "$ROOT/builds/website/$PLATFORM" "$STAGE/$GAME_NAME"
else
  GODOT="${GODOT:-godot}" python3 tools/export.py "$PLATFORM"
  cp -r "$ROOT/builds/$PLATFORM" "$STAGE/$GAME_NAME"
fi

case "$PLATFORM" in
  windows)
    (cd "$STAGE" && zip -q -r -9 "$DIST/$SLUG-$LABEL-windows.zip" "$GAME_NAME")
    ;;
  linux)
    chmod 644 "$STAGE/$GAME_NAME/"*
    chmod 755 "$STAGE/$GAME_NAME/"*.x86_64 "$STAGE/$GAME_NAME/"*.so
    tar -czf "$DIST/$SLUG-$LABEL-linux.tar.gz" -C "$STAGE" "$GAME_NAME"
    ;;
  macos)
    cp "$STAGE/$GAME_NAME/"* "$DIST/"
    ;;
esac
ls -l "$DIST"
