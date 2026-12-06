#!/bin/sh
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# Builds fcitx5's utility library and libime (with kenlm) from cjk/deps/src
# (cjk/fetch-deps.sh) into BUILD_DIR/prefix, for a build with
# -DPARROTFISH_CJK=ON -DPARROTFISH_CJK_PREFIX=BUILD_DIR/prefix. libime's data
# tools land in BUILD_DIR/libime/bin (tools/data/build-chinese.sh), the
# third-party notices to ship in BUILD_DIR/licenses.
#   cjk/build-deps.sh BUILD_DIR
# Env: JOBS (parallel jobs), BOOST_STATIC=ON (find Boost's static libraries:
# Sailfish OS has no boost-iostreams; libime uses only its header parts).
set -eu

here=$(cd "$(dirname "$0")" && pwd)
B=$(mkdir -p "$1" && cd "$1" && pwd)
JOBS=${JOBS:-$(nproc)}
BOOST_STATIC=${BOOST_STATIC:-OFF}
fcitx_src=$here/deps/src/fcitx5-5.1.23
libime_src=$here/deps/src/libime-1.1.17
pfx=$B/prefix
# rpmbuild's flags have -g and nothing strips these: strip when linking.
strip="-DCMAKE_SHARED_LINKER_FLAGS=-s -DCMAKE_EXE_LINKER_FLAGS=-s"

if [ ! -d "$fcitx_src" ] || [ ! -d "$libime_src" ]; then
    echo "cjk/deps/src is missing: run cjk/fetch-deps.sh" >&2
    exit 1
fi

# Only fcitx-utils: no input method framework, no D-Bus, no event loop.
cmake -S "$fcitx_src" -B "$B/fcitx5" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$pfx" -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_RPATH= \
    -DENABLE_TESTING_ADDONS=OFF -DENABLE_TEST=OFF -DENABLE_ENCHANT=OFF \
    -DENABLE_X11=OFF -DENABLE_WAYLAND=OFF -DENABLE_DBUS=OFF -DENABLE_SERVER=OFF \
    -DENABLE_KEYBOARD=OFF -DEVENT_LOOP_BACKEND=none -DUSE_SYSTEMD=OFF \
    -DENABLE_XDGAUTOSTART=OFF -DENABLE_EMOJI=OFF -DENABLE_LIBUUID=OFF \
    -DBUILD_SPELL_DICT=OFF $strip
cmake --build "$B/fcitx5" --target Fcitx5Utils -j "$JOBS"
cmake -P "$B/fcitx5/src/lib/fcitx-utils/cmake_install.cmake"

cmake -S "$libime_src" -B "$B/libime" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$pfx" -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_PREFIX_PATH="$pfx" \
    -DCMAKE_INSTALL_RPATH='$ORIGIN' -DBoost_USE_STATIC_LIBS="$BOOST_STATIC" \
    -DENABLE_TEST=OFF -DENABLE_DATA=OFF -DENABLE_TOOLS=ON $strip
cmake --build "$B/libime" -j "$JOBS"
cmake --install "$B/libime"

mkdir -p "$B/licenses"
cp "$libime_src/src/libime/core/kenlm/LICENSE" "$B/licenses/kenlm-LICENSE"
cp "$libime_src/src/libime/core/kenlm/util/double-conversion/LICENSE" \
    "$B/licenses/kenlm-double-conversion-LICENSE"
echo "fcitx5-utils and libime in $pfx"
