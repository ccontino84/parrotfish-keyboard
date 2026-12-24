# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later

# QML module Parrotfish.Keyboard, loaded by the handler inside maliit-server.
# Qt 5.6 on Sailfish OS: keep to its API.
find_package(Qt5 REQUIRED COMPONENTS Core Gui Qml Quick)
find_package(PkgConfig REQUIRED)
find_package(Threads REQUIRED)
pkg_check_modules(SQLITE3 REQUIRED IMPORTED_TARGET sqlite3)
pkg_check_modules(DCONF REQUIRED IMPORTED_TARGET dconf)
# Colour emoji (EmojiImageProvider): cairo draws COLRv1 and SVG glyphs.
pkg_check_modules(EMOJI REQUIRED IMPORTED_TARGET cairo freetype2 harfbuzz fontconfig)
set(CMAKE_AUTOMOC ON)

add_library(parrotfishkeyboard MODULE
    src/clipboardhistory.cpp
    src/compositionengine.cpp
    src/datadownload.cpp
    src/downloadjob.cpp
    src/emojiimageprovider.cpp
    src/helperprocess.cpp
    src/keyboardinfo.cpp
    src/languagedownloads.cpp
    src/languages.cpp
    src/learnedwords.cpp
    src/learningstore.cpp
    src/plugin.cpp
    src/predictionengine.cpp
    src/storewriter.cpp
    src/swipetrail.cpp
    src/voiceinput.cpp
    src/voicemodel.cpp
    src/chinesedata.cpp
    src/voicetext.cpp
    src/voicewave.cpp
)
# The Chinese helper's learning file names (cjk/helper/learningfiles.h).
target_include_directories(parrotfishkeyboard PRIVATE ${PROJECT_SOURCE_DIR}/cjk)
target_link_libraries(parrotfishkeyboard PRIVATE parrotfish-engine parrotfish-helper-common Qt5::Core Qt5::Gui Qt5::Qml Qt5::Quick PkgConfig::SQLITE3 PkgConfig::DCONF PkgConfig::EMOJI Threads::Threads)
target_compile_definitions(parrotfishkeyboard PRIVATE
    PARROTFISH_DATA_DIR="${PARROTFISH_DATA_DIR}"
    PARROTFISH_VERSION="${PARROTFISH_VERSION}"
    PARROTFISH_TRANSLATIONS_DIR="${CMAKE_INSTALL_FULL_DATADIR}/translations"
    PARROTFISH_LIBEXEC_DIR="${CMAKE_INSTALL_FULL_LIBEXECDIR}/parrotfish-keyboard"
    PARROTFISH_VOICE_LIBEXEC_DIR="${CMAKE_INSTALL_FULL_LIBEXECDIR}/parrotfish-keyboard-voice"
    QT_NO_CAST_FROM_ASCII)
target_compile_options(parrotfishkeyboard PRIVATE -Wall -Wextra)

install(TARGETS parrotfishkeyboard DESTINATION ${PARROTFISH_QML_DIR}/Parrotfish/Keyboard)
install(FILES qmldir emoji/emojiutil.js emoji/emoticons.js qml/clock.js qml/fieldtext.js qml/keysettings.js qml/EmojiBarButton.qml qml/BarHint.qml qml/CandidateGrid.qml qml/GridButton.qml qml/FieldWriter.qml
        qml/DeleteDrag.qml qml/DeleteBar.qml qml/DeleteColumn.qml qml/DeleteLines.qml qml/DeleteOffer.qml qml/DeletedText.qml qml/PredictionItem.qml qml/BarDivider.qml qml/BarArrow.qml qml/PredictionDelegate.qml qml/PredictionColumnDelegate.qml qml/MiddleColumn.qml qml/ClipboardButton.qml
        qml/ClipboardItems.qml qml/SecretTime.qml qml/SuggestionList.qml qml/SwipeSettings.qml
        DESTINATION ${PARROTFISH_QML_DIR}/Parrotfish/Keyboard)
