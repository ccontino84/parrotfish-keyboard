# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later

cmake_minimum_required(VERSION 3.16)
project(parrotfish-keyboard VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE RelWithDebInfo)
endif()

include(GNUInstallDirs)

option(PARROTFISH_TESTS "Build the host tests and benchmarks" ON)
option(PARROTFISH_PLUGIN "Build the QML plugin and install the handler (needs Qt 5)" ON)
option(PARROTFISH_DEVTOOLS "Install pf-query and the benchmarks (test builds)" OFF)
set(PARROTFISH_DATA_DIR "${CMAKE_INSTALL_FULL_DATADIR}/parrotfish-keyboard"
    CACHE PATH "Dictionaries and layouts")
# The package version, for the debug logs (the spec passes %{version}).
set(PARROTFISH_VERSION "dev" CACHE STRING "Package version")
set(PARROTFISH_QML_DIR "${CMAKE_INSTALL_FULL_LIBDIR}/qt5/qml" CACHE PATH "Qt 5 QML import path")
set(PARROTFISH_HANDLER_DIR "${CMAKE_INSTALL_FULL_DATADIR}/maliit/plugins/com/jolla/handlers"
    CACHE PATH "jolla-keyboard handlers")
# Sailfish OS before 5.2 loads handlers from the plugin directory itself.
set(PARROTFISH_OLD_HANDLER_DIR "${CMAKE_INSTALL_FULL_DATADIR}/maliit/plugins/com/jolla"
    CACHE PATH "jolla-keyboard handlers before Sailfish OS 5.2")
set(PARROTFISH_LAYOUT_DIR "${CMAKE_INSTALL_FULL_DATADIR}/maliit/plugins/com/jolla/layouts"
    CACHE PATH "jolla-keyboard layouts")

find_package(Python3 REQUIRED COMPONENTS Interpreter)

add_subdirectory(engine)
add_subdirectory(data)
add_subdirectory(helper-common)
if(PARROTFISH_PLUGIN)
    add_subdirectory(plugin)
    add_subdirectory(cli)
    add_subdirectory(translations)
    install(FILES handler/ParrotfishHandler.qml handler/parrotfish-keyboard.conf
            DESTINATION ${PARROTFISH_HANDLER_DIR})
    # One package for all versions: each loads the copy in its own directory.
    install(FILES handler/ParrotfishHandler.qml DESTINATION ${PARROTFISH_OLD_HANDLER_DIR})
    # The layouts import it ("../.."); on 5.1 InputHandler resolves only there.
    install(FILES handler/ParrotfishPlainHandler.qml DESTINATION ${PARROTFISH_OLD_HANDLER_DIR})
    install(FILES layouts/parrotfish.qml layouts/parrotfish_qwertz.qml layouts/parrotfish_azerty.qml
                  layouts/parrotfish_jcuken.qml layouts/parrotfish_greek.qml
                  layouts/layouts_parrotfish.conf
            DESTINATION ${PARROTFISH_LAYOUT_DIR})
    install(DIRECTORY layouts/parrotfish DESTINATION ${PARROTFISH_LAYOUT_DIR})
    # the .conf files name this path for Settings > Text input
    install(FILES settings/ParrotfishSettings.qml settings/ParrotfishTyping.qml settings/ParrotfishTypingAids.qml
                  settings/ParrotfishGestures.qml settings/SettingFlag.qml
                  settings/ParrotfishLayout.qml settings/ParrotfishAppearance.qml
                  settings/ParrotfishDiagnostics.qml settings/ParrotfishLanguages.qml
                  settings/ParrotfishLearned.qml settings/SettingCombo.qml settings/SettingSwitch.qml
                  settings/SettingSlider.qml settings/KeyboardPreview.qml
                  settings/ParrotfishVoice.qml settings/ParrotfishMobileData.qml settings/LanguageGetItem.qml
                  settings/ChineseGetItem.qml settings/DownloadRow.qml settings/InstalledRow.qml
                  settings/TypingLanguages.qml settings/LanguageOption.qml settings/languageoptions.js
            DESTINATION ${PARROTFISH_DATA_DIR}/settings)
endif()

if(PARROTFISH_PLUGIN)
    add_subdirectory(downloader)
endif()

# Voice input: aarch64 only, with prebuilt libraries that
# voice/fetch-deps.sh downloads into voice/deps (the spec decides).
option(PARROTFISH_VOICE "Build voice input (aarch64, needs voice/deps)" OFF)
# PARROTFISH_VOICE_UI without it: a stand-in helper (no sherpa-onnx), for
# the emulator.
option(PARROTFISH_VOICE_UI "Install a stand-in voice helper" OFF)
if(PARROTFISH_PLUGIN AND PARROTFISH_VOICE
        AND NOT EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/voice/deps/sherpa-onnx/lib/libsherpa-onnx-c-api.so)
    message(FATAL_ERROR "voice/deps is missing: run voice/fetch-deps.sh")
endif()
if(PARROTFISH_PLUGIN AND (PARROTFISH_VOICE OR PARROTFISH_VOICE_UI OR PARROTFISH_TESTS))
    add_subdirectory(voice)
endif()

# Chinese input: libime and fcitx5-utils, built from source by
# cjk/build-deps.sh (after cjk/fetch-deps.sh) into PARROTFISH_CJK_PREFIX.
option(PARROTFISH_CJK "Build Chinese input (needs cjk/build-deps.sh)" OFF)
set(PARROTFISH_CJK_PREFIX "" CACHE PATH "The prefix cjk/build-deps.sh built")
# PARROTFISH_CJK_UI without it: the layout with a stand-in helper (no
# libime), for the emulator.
option(PARROTFISH_CJK_UI "Install the Chinese layout with a stand-in helper" OFF)
# The pinyin data for the offline package, from cjk/data
# (tools/data/chinese-release.py fetch).
option(PARROTFISH_CJK_PACKAGE_DATA "Install the pinyin data (cjk/data)" OFF)
if(PARROTFISH_PLUGIN AND PARROTFISH_CJK)
    if(NOT EXISTS "${PARROTFISH_CJK_PREFIX}/lib/cmake/LibIMEPinyin")
        message(FATAL_ERROR "PARROTFISH_CJK_PREFIX has no libime: run cjk/fetch-deps.sh and cjk/build-deps.sh")
    endif()
endif()
if(PARROTFISH_PLUGIN AND (PARROTFISH_CJK OR PARROTFISH_CJK_UI))
    add_subdirectory(cjk)
    install(FILES handler/ParrotfishCjkHandler.qml DESTINATION ${PARROTFISH_HANDLER_DIR})
    install(FILES handler/ParrotfishCjkHandler.qml DESTINATION ${PARROTFISH_OLD_HANDLER_DIR})
    install(FILES layouts/parrotfish_pinyin.qml layouts/layouts_parrotfish_cjk.conf
            DESTINATION ${PARROTFISH_LAYOUT_DIR})
    install(FILES data/chinese.json DESTINATION ${PARROTFISH_DATA_DIR})   # the downloads' pins
endif()
if(PARROTFISH_CJK_PACKAGE_DATA)
    # The pinned files (fetched into cjk/data, checked against the pins),
    # and the pins' tag as their version.
    file(READ ${PROJECT_SOURCE_DIR}/data/chinese.json cjk_pins)
    string(REGEX MATCHALL "\"name\": *\"[^\"]+\"" cjk_names "${cjk_pins}")
    set(cjk_data)
    foreach(n ${cjk_names})
        string(REGEX REPLACE "^\"name\": *\"([^\"]+)\"$" "${PROJECT_SOURCE_DIR}/cjk/data/\\1" f "${n}")
        if(NOT EXISTS ${f})
            message(FATAL_ERROR "${f} missing: tools/data/chinese-release.py fetch data/chinese.json cjk/data")
        endif()
        list(APPEND cjk_data ${f})
    endforeach()
    string(REGEX MATCH "\"tag\": *\"([^\"]+)\"" cjk_tag "${cjk_pins}")
    if(NOT cjk_data OR NOT CMAKE_MATCH_1)
        message(FATAL_ERROR "data/chinese.json has no files or no tag")
    endif()
    file(WRITE ${CMAKE_BINARY_DIR}/cjk-version "${CMAKE_MATCH_1}\n")
    install(FILES ${cjk_data} DESTINATION ${PARROTFISH_DATA_DIR}/zh-Hans)
    install(FILES ${CMAKE_BINARY_DIR}/cjk-version DESTINATION ${PARROTFISH_DATA_DIR}/zh-Hans RENAME version)
endif()

if(PARROTFISH_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif()
