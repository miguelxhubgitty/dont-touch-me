#!/bin/sh
# Private staging only. Never commit the generated library.
set -eu
cd "$(dirname "$0")"
godot_bin=$(command -v "${1:-godot}")
case "$("$godot_bin" --version)" in
    4.7.2.stable.*) ;;
    *) echo 'Godot 4.7.2 stable required' >&2; exit 1 ;;
esac
scratch=$(mktemp -d)
(cd "$scratch" && "$godot_bin" --headless --dump-gdextension-interface)
xcrun clang -arch x86_64 -arch arm64 -mmacosx-version-min=11.0 -dynamiclib \
    -Os -Wall -Wextra -Werror -Wno-cast-function-type-mismatch -I"$scratch" \
    -install_name @rpath/profile_lock.dylib -o "$scratch/profile_lock.dylib" profile_lock.c
xcrun lipo "$scratch/profile_lock.dylib" -verify_arch x86_64 arm64
mv "$scratch/profile_lock.dylib" profile_lock.dylib
