#!/bin/bash
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# The Chinese handler's QML test on a PC (ctest: qml-cjk): the handler with
# the plugin, the real helper and the pinyin data, Sailfish OS's modules
# replaced by the stand-ins in stubs/. A home of its own (learning); every
# candidate shown, whatever fonts the PC has; the helper idles out after 3 s.
# usage: tests/qml/run-cjk.sh BUILD_DIR HELPER DATA_DIR
set -eo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$(dirname "$(dirname "$HERE")")
BUILD=$(cd "${1:?usage: run-cjk.sh BUILD_DIR HELPER DATA_DIR}" && pwd)
RUNNER=${QMLTESTRUNNER:-$(command -v qmltestrunner-qt5 || command -v qmltestrunner)}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/imports/Parrotfish/Keyboard" "$TMP/handlers" "$TMP/home/.local/share/parrotfish-keyboard"
cp -r "$HERE/stubs/." "$TMP/imports/"
cp "$SRC/plugin/qmldir" "$BUILD/plugin/libparrotfishkeyboard.so" "$TMP/imports/Parrotfish/Keyboard/"
cp "$SRC/plugin/emoji/emojiutil.js" "$SRC/plugin/emoji/emoticons.js" "$TMP/imports/Parrotfish/Keyboard/"
cp "$SRC"/plugin/qml/*.qml "$TMP/imports/Parrotfish/Keyboard/"
ln -s "$SRC/handler/ParrotfishCjkHandler.qml" "$TMP/handlers/ParrotfishCjkHandler.qml"
cp "$HERE/tst_cjkhandler.qml" "$TMP/"
# The data through a folder of its own: the test writes its version file
# (a new download).
mkdir "$TMP/data"
ln -s "$(cd "$3" && pwd)"/* "$TMP/data/"
cd "$TMP"
HOME="$TMP/home" XDG_DATA_HOME="$TMP/home/.local/share" XDG_CACHE_HOME="$TMP/home/.cache" \
    PARROTFISH_CJK_HELPER="$2" PARROTFISH_CJK_DATA="$TMP/data" QML_XHR_ALLOW_FILE_WRITE=1 PARROTFISH_CJK_GLYPHS=all PARROTFISH_CJK_IDLE=3 PARROTFISH_DATA_DIR="$BUILD/data" \
    QML2_IMPORT_PATH="$TMP/imports" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
    timeout 120 "$RUNNER" -input tst_cjkhandler.qml
