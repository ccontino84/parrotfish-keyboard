#!/bin/bash
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# The settings pages on a PC (ctest: settings): every page loaded with
# stand-ins for Silica (stubs/ over tests/qml/stubs) and the real plugin,
# checked for what they show for a few dconf states (tst_settings.qml).
# The pages' dconf is the stub's; KeyboardInfo's the real one, in a private
# D-Bus session. Any QML warning fails the run. Silica's real behaviour is
# not tested.
# usage: tests/settings/run.sh BUILD_DIR
set -eo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$(dirname "$(dirname "$HERE")")
BUILD=$(cd "${1:?usage: run.sh BUILD_DIR}" && pwd)
RUNNER=${QMLTESTRUNNER:-$(command -v qmltestrunner-qt5 || command -v qmltestrunner)}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/imports/Parrotfish/Keyboard" "$TMP/home/.local/share/parrotfish-keyboard"
cp -r "$SRC/tests/qml/stubs/." "$TMP/imports/"
# Ours over the handler test's; new Silica types join its qmldir.
for f in "$HERE"/stubs/Sailfish/Silica/*.qml; do
    n=$(basename "$f" .qml)
    if ! grep -q "^\(singleton \)\?$n " "$TMP/imports/Sailfish/Silica/qmldir"; then
        if head -1 "$f" | grep -q Singleton; then
            echo "singleton $n 1.0 $n.qml" >> "$TMP/imports/Sailfish/Silica/qmldir"
        else
            echo "$n 1.0 $n.qml" >> "$TMP/imports/Sailfish/Silica/qmldir"
        fi
    fi
done
cp -r "$HERE/stubs/." "$TMP/imports/"
cp "$SRC/plugin/qmldir" "$BUILD/plugin/libparrotfishkeyboard.so" "$TMP/imports/Parrotfish/Keyboard/"
cp "$SRC"/plugin/qml/*.qml "$SRC"/plugin/qml/*.js "$TMP/imports/Parrotfish/Keyboard/"
cp "$SRC"/plugin/emoji/*.js "$TMP/imports/Parrotfish/Keyboard/"
# The build's dictionaries but fr, uk, bg and el (to download), and a
# downloaded de that is not this release's (an update).
mkdir "$TMP/data" "$TMP/home/.local/share/parrotfish-keyboard/dictionaries"
for f in "$BUILD"/data/*; do
    case $(basename "$f") in fr.pfd|uk.pfd|bg.pfd|el.pfd) ;; *) ln -s "$f" "$TMP/data/" ;; esac
done
echo "not this release's" > "$TMP/home/.local/share/parrotfish-keyboard/dictionaries/de.pfd"
sha256sum "$TMP/home/.local/share/parrotfish-keyboard/dictionaries/de.pfd" | cut -c1-64 \
    > "$TMP/home/.local/share/parrotfish-keyboard/dictionaries/de.pfd.sha256"
# Chinese input installed: its download's pins, a helper that runs; the
# download's folder, for a test to write an old download's version file.
cp "$SRC/data/chinese.json" "$TMP/data/"
mkdir -p "$TMP/home/.local/share/parrotfish-keyboard/dictionaries/zh-Hans"
export PARROTFISH_CJK_HELPER=/bin/true
export PARROTFISH_TEST_CHINESE="$TMP/home/.local/share/parrotfish-keyboard/dictionaries/zh-Hans"
# A downloader that only leaves the version file: chinese DIR; a language's never ends.
printf '#!/bin/sh\nif [ $1 = language ]; then echo "progress 1 2"; exec sleep 60; fi\nmkdir -p "$2" && echo chinese-test > "$2/version"\n' > "$TMP/downloader"
chmod +x "$TMP/downloader"
export PARROTFISH_DOWNLOADER="$TMP/downloader"
# What the Chinese helper would have learned: its count.
mkdir -p "$TMP/home/.local/share/parrotfish-keyboard/learning-zh-Hans"
echo 3 > "$TMP/home/.local/share/parrotfish-keyboard/learning-zh-Hans/count"
cp -r "$SRC/settings" "$TMP/settings"
cp "$HERE/tst_settings.qml" "$HERE/tst_chinesedownload.qml" "$SRC"/layouts/parrotfish/{arrangements,keydata}.js "$TMP/settings/"
cd "$TMP/settings"
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/home/.config" XDG_RUNTIME_DIR="$TMP/run"
mkdir -p "$XDG_RUNTIME_DIR" && chmod 700 "$XDG_RUNTIME_DIR"
export PARROTFISH_DATA_DIR="$TMP/data" QML2_IMPORT_PATH="$TMP/imports" RUNNER TMP
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 QML_XHR_ALLOW_FILE_WRITE=1
dbus-run-session -- bash -c '
    set -eo pipefail
    dconf write /apps/parrotfish-keyboard/autocorrect "'"'"'normal'"'"'"
    dconf write /apps/parrotfish-keyboard/languages "'"'"'en it -Hans'"'"'"
    dconf write /apps/parrotfish-keyboard/number-row false
    dconf write /apps/parrotfish-keyboard/sticky-key "'"'"'@'"'"'"
    dconf write /apps/parrotfish-keyboard/key-tuning "'"'"'dwell=300'"'"'"
    timeout 120 "$RUNNER" -input tst_settings.qml 2>&1 | tee "$TMP/log"
    left=$(dconf dump /apps/parrotfish-keyboard/)
    if [ -n "$left" ]; then echo "FAIL!  : keys left after Reset:"; echo "$left"; exit 1; fi
    echo "PASS   : nothing left under /apps/parrotfish-keyboard/ after Reset"
    # LearnedWords tells the keyboard through the real dconf (the stand-in
    # cannot see it): clearing Chinese again, alone, then reading the key.
    echo 3 > "$HOME/.local/share/parrotfish-keyboard/learning-zh-Hans/count"
    timeout 60 "$RUNNER" -input tst_settings.qml Settings::test_learnedChinese 2>&1 | tee -a "$TMP/log"
    # New pinyin data turns Chinese on, an update leaves it as it is.
    for want in "en" "en -Hans"; do
        dconf write /apps/parrotfish-keyboard/languages "'"'"'en -Hans'"'"'"
        timeout 60 "$RUNNER" -input tst_chinesedownload.qml 2>&1 | tee -a "$TMP/log"
        got=$(dconf read /apps/parrotfish-keyboard/languages | tr -d "\047")
        if [ "$got" != "$want" ]; then echo "FAIL!  : after a pinyin download: languages \"$got\", not \"$want\""; exit 1; fi
        echo "PASS   : after a pinyin download: languages \"$got\""
        echo "chinese-0" > "$PARROTFISH_TEST_CHINESE/version"
    done
    change=$(dconf read /apps/parrotfish-keyboard/learning-changed)
    case "$change" in
        *\"clear\":\"zh-Hans\"*) echo "PASS   : the keyboard is told (learning-changed $change)" ;;
        *) echo "FAIL!  : the keyboard is not told: learning-changed \"$change\""; exit 1 ;;
    esac'
# QML warnings (a TypeError in a binding, a missing property) fail it too;
# not Qt 5.15's about the Connections syntax Qt 5.6 needs.
if grep -E '\.qml:[0-9]+(:[0-9]+)?: ' "$TMP/log" | grep -v 'Implicitly defined onFoo'; then
    echo "FAIL!  : QML warnings above"
    exit 1
fi
