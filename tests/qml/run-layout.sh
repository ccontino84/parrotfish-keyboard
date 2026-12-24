#!/bin/bash
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# The layout's pure parts on a PC (ctest: qml-layout): tst_layout.qml with
# layouts/parrotfish next to it. No plugin, no stand-ins; any QML warning
# fails it. Needs qmltestrunner (Qt 5).
# usage: tests/qml/run-layout.sh
set -eo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$(dirname "$(dirname "$HERE")")
RUNNER=${QMLTESTRUNNER:-$(command -v qmltestrunner-qt5 || command -v qmltestrunner)}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
ln -s "$SRC/layouts/parrotfish" "$TMP/parrotfish"
cp "$HERE/tst_layout.qml" "$TMP/"
cat "$SRC"/data/rules/*.language > "$TMP/languages.txt"
cd "$TMP"
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 60 "$RUNNER" -input tst_layout.qml 2>&1 | tee "$TMP/log"
# not Qt 5.15's about the Connections syntax Qt 5.6 needs
if grep -E '\.(qml|js):[0-9]+(:[0-9]+)?: ' "$TMP/log" | grep -v 'Implicitly defined onFoo'; then
    echo "FAIL!  : QML warnings above"
    exit 1
fi
