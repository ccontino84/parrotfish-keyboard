#!/bin/bash
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# The QML tests on a PC (ctest: qml): our handler with the engine plugin and
# the dictionaries of BUILD_DIR, Sailfish OS's modules replaced by the
# stand-ins in stubs/ (Jolla's InputHandler, maliit, Silica, dconf, haptics). Keys
# are tapped by calling handleKeyClick(); MInputMethodQuick.committedText
# collects what reached the field. A home of its own: the debug file on
# (slips.log), a fresh learning.db. Needs qmltestrunner (Qt 5); Qt Quick
# draws in software, so no OpenGL is needed (CI containers have none).
# usage: tests/qml/run.sh BUILD_DIR [TEST.qml]   (default: tst_handler.qml)
set -eo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$(dirname "$(dirname "$HERE")")
BUILD=$(cd "${1:?usage: run.sh BUILD_DIR [TEST.qml]}" && pwd)
RUNNER=${QMLTESTRUNNER:-$(command -v qmltestrunner-qt5 || command -v qmltestrunner)}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/imports/Parrotfish/Keyboard" "$TMP/handlers" "$TMP/home/.local/share/parrotfish-keyboard"
cp -r "$HERE/stubs/." "$TMP/imports/"
cp "$SRC/plugin/qmldir" "$BUILD/plugin/libparrotfishkeyboard.so" "$TMP/imports/Parrotfish/Keyboard/"
ln -s "$SRC/handler/ParrotfishHandler.qml" "$TMP/handlers/ParrotfishHandler.qml"
ln -s "$SRC/handler/ParrotfishPlainHandler.qml" "$TMP/handlers/ParrotfishPlainHandler.qml"
cp "$SRC/plugin/emoji/emojiutil.js" "$SRC/plugin/emoji/emoticons.js" "$TMP/imports/Parrotfish/Keyboard/"
cp "$SRC"/plugin/qml/*.qml "$SRC"/plugin/qml/*.js "$TMP/imports/Parrotfish/Keyboard/"
cp "$HERE/clock.js" "$TMP/imports/Parrotfish/Keyboard/"   # a clock the tests move on
touch "$TMP/home/.local/share/parrotfish-keyboard/debug"
# A downloaded en the engine refuses (not a dictionary): every test then
# needs the keyboard to fall back to the package's.
mkdir "$TMP/home/.local/share/parrotfish-keyboard/dictionaries"
echo "not a dictionary" > "$TMP/home/.local/share/parrotfish-keyboard/dictionaries/en.pfd"
sha256sum "$TMP/home/.local/share/parrotfish-keyboard/dictionaries/en.pfd" | cut -c1-64 \
    > "$TMP/home/.local/share/parrotfish-keyboard/dictionaries/en.pfd.sha256"
sed -e "s|HOMEPATH|$TMP/home|" "$HERE/tst_handler.qml" > "$TMP/tst_handler.qml"
cp "$HERE/tst_suggestionlist.qml" "$HERE/tst_gestures.qml" "$TMP/"
ln -s "$SRC/layouts/parrotfish" "$TMP/parrotfish"
cd "$TMP"
HOME="$TMP/home" QML_XHR_ALLOW_FILE_READ=1 PARROTFISH_DATA_DIR="$BUILD/data" \
    QML2_IMPORT_PATH="$TMP/imports" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
    timeout 120 "$RUNNER" -input "${2:-tst_handler.qml}"
