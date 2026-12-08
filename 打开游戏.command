#!/bin/bash
set -eu

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"

if command -v godot >/dev/null 2>&1; then
	GODOT_BIN="$(command -v godot)"
elif [ -x "/Applications/Godot.app/Contents/MacOS/Godot" ]; then
	GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
else
	echo "找不到 Godot。请安装 Godot 4.3+，并将 godot 加入 PATH，或安装到 /Applications/Godot.app。"
	exit 1
fi

exec "$GODOT_BIN" --path "$PROJECT_DIR"
