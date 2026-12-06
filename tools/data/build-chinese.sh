#!/bin/sh
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# Builds Chinese input's data (simplified, pinyin) from libime's upstream
# data, pinned by SHA-256, with libime's own tools as built by
# cjk/build-deps.sh: sc.dict and extb.dict (the pinyin dictionary),
# zh_CN.lm (the trigram model) and zh_CN.lm.predict (next words). The files
# are the same on any machine and architecture; they are published as a
# download (and fetched into the offline package), not built in the RPM.
#   tools/data/build-chinese.sh CJK_BUILD_DIR OUT_DIR
set -eu

tools=$(cd "$1" && pwd)/libime/bin
out=$(mkdir -p "$2" && cd "$2" && pwd)
dl=$out/downloads
mkdir -p "$dl"

fetch() { # url sha256
    f=$dl/${1##*/}
    if ! echo "$2  $f" | sha256sum -c --status - 2>/dev/null; then
        curl -fsSL --retry 3 -o "$f.part" "$1"
        echo "$2  $f.part" | sha256sum -c --quiet -
        mv "$f.part" "$f"
    fi
}

# The versions and hashes of libime 1.1.17's data/CMakeLists.txt.
fetch https://download.fcitx-im.org/data/dict-20260907.tar.zst \
    fb75a179065e690dfc4559ce1807cbaf4fbe4f0111a5005615be9f435e6b9d76
fetch https://download.fcitx-im.org/data/lm_sc.arpa-20260629.tar.zst \
    06808333b9173e5374cf2cb5afc12d08f5625bf9abb536489cac376fc05f2e7f

tmp=$out/tmp
rm -rf "$tmp"
mkdir -p "$tmp"
zstd -dcq "$dl/dict-20260907.tar.zst" | tar -xf - -C "$tmp" dict_sc.txt dict_extb.txt
zstd -dcq "$dl/lm_sc.arpa-20260629.tar.zst" | tar -xf - -C "$tmp" lm_sc.arpa

"$tools/libime_pinyindict" "$tmp/dict_sc.txt" "$out/sc.dict"
"$tools/libime_pinyindict" "$tmp/dict_extb.txt" "$out/extb.dict"
# The options of libime's data/CMakeLists.txt.
"$tools/libime_slm_build_binary" -s -a 22 -q 4 trie "$tmp/lm_sc.arpa" "$out/zh_CN.lm"
"$tools/libime_prediction" "$out/zh_CN.lm" "$tmp/lm_sc.arpa" "$out/zh_CN.lm.predict"
rm -rf "$tmp"
(cd "$out" && sha256sum sc.dict extb.dict zh_CN.lm zh_CN.lm.predict)
