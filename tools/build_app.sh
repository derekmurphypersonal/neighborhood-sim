#!/bin/sh
# Builds the game as an app (P-075). From the repository root:
#
#   tools/build_app.sh            build/The Neighborhood.app, for a Mac
#   tools/build_app.sh Linux      build/linux/, for trying the export in the cloud
#
# Needs Godot 4.7.2 as "godot" (or its path in GODOT) and that version's export
# templates (Godot: Editor > Manage Export Templates).
#
# It works on a copy, because an app must have data/ inside the project and the
# repository keeps it beside it. The version is config/version in
# game/project.godot. The Mac app is signed "ad hoc": it opens on the Mac it was
# built for; anyone who downloads it has to allow it in System Settings.
set -eu
GODOT="${GODOT:-godot}"
PRESET="${1:-macOS}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp -R "$ROOT/game" "$WORK/game"
rm -rf "$WORK/game/.godot"
cp -R "$ROOT/data" "$WORK/game/data"
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/game/project.godot")"
mkdir -p "$ROOT/build"
"$GODOT" --headless --path "$WORK/game" --import
if [ "$PRESET" = "Linux" ]; then
	rm -rf "$ROOT/build/linux"
	mkdir -p "$ROOT/build/linux"
	"$GODOT" --headless --path "$WORK/game" --export-release Linux "$ROOT/build/linux/the_neighborhood"
	echo "Built build/linux/the_neighborhood, version $VERSION"
	exit
fi
ZIP="$ROOT/build/The_Neighborhood_$VERSION.zip"
rm -rf "$ZIP" "$ROOT/build/The Neighborhood.app"
"$GODOT" --headless --path "$WORK/game" --export-release macOS "$ZIP"
unzip -q "$ZIP" -d "$ROOT/build"
echo "Built build/The Neighborhood.app and $(basename "$ZIP"), version $VERSION"
