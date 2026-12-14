#!/bin/zsh
set -eu
cd "${0:A:h}/game"
engine=/Applications/Godot.app/Contents/MacOS/Godot
if [[ ! -x "$engine" ]]; then
    engine=$(command -v godot) || { echo "Godot 4.8 could not be found."; exit 1; }
fi
# A new checkout needs Godot's import cache before running from the command line.
if [[ ! -d .godot/imported || character/Towlie.glb -nt .godot/editor/filesystem_cache10 ]]; then
    "$engine" --headless --path . --import
fi
exec "$engine" --path . "$@"
