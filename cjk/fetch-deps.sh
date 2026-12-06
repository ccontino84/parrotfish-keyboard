#!/bin/sh
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# Downloads the sources of Chinese input's engine, pinned by version and
# SHA-256, into cjk/deps/ (not in the repository) and unpacks them with
# cjk/patches/ applied. Needed before an aarch64 RPM build, and before a PC
# build with PARROTFISH_CJK. libime's tarball holds kenlm (a submodule).
set -eu

here=$(cd "$(dirname "$0")" && pwd)
deps=$here/deps
fcitx5=fcitx5-5.1.23
libime=libime-1.1.17
mkdir -p "$deps/downloads"

fetch() { # url sha256
    f=$deps/downloads/${1##*/}
    if ! echo "$2  $f" | sha256sum -c --status - 2>/dev/null; then
        curl -fsSL --retry 3 -o "$f.part" "$1"
        echo "$2  $f.part" | sha256sum -c --quiet -
        mv "$f.part" "$f"
    fi
}

fetch https://download.fcitx-im.org/fcitx5/fcitx5/$fcitx5.tar.zst \
    d287119db9dc3113bb3a2b0e78ce8670e064b744c14d3aaec69799374aadb00b
fetch https://download.fcitx-im.org/fcitx5/libime/$libime.tar.zst \
    03909f574093a4a7f41a6a036ccd4d622f8861eaee4dd0c54cb29026b9885e8d

rm -rf "$deps/src"
mkdir -p "$deps/src"
for t in $fcitx5 $libime; do
    zstd -dcq "$deps/downloads/$t.tar.zst" | tar -xf - -C "$deps/src"
done
for p in "$here"/patches/fcitx5-*.patch; do
    patch -s -d "$deps/src/$fcitx5" -p1 < "$p"
done
echo "Chinese input's sources in $deps/src"
