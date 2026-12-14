#!/bin/sh
# Fetch pinned sources into the disposable build tree. Only the disk check
# needs firmware. Neither the player nor the floppy includes system ROMs.
set -eu
root=${APPLE2JS:-build/apple2js}
rev=ee0aed25f73c69d0245e86a2a5fccb3324c3056c
if [ ! -d "$root/.git" ]; then
    git clone --quiet --no-checkout https://github.com/whscullin/apple2js.git "$root"
    git -C "$root" checkout --quiet --detach "$rev"
    git -C "$root" submodule update --init --depth=1 submodules/cpu6502
fi
[ "$(git -C "$root" rev-parse HEAD)" = "$rev" ]
[ "$(git -C "$root/submodules/cpu6502" rev-parse HEAD)" = dca469ab95e38a3fa1a63e95be2f65aa155dc86d ]
root=$(cd "$root" && pwd)
npx --yes esbuild@0.25.12 --bundle --alias:apple2js="$root" \
    --alias:@whscullin/cpu6502="$root/submodules/cpu6502/js/index.ts" "$@"
