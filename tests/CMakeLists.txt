# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later

add_executable(typo-bench bench/typo-bench.cpp)
target_link_libraries(typo-bench PRIVATE parrotfish-engine)

add_executable(lang-bench bench/lang-bench.cpp)
target_link_libraries(lang-bench PRIVATE parrotfish-engine)

add_executable(sentence-bench bench/sentence-bench.cpp)
target_link_libraries(sentence-bench PRIVATE parrotfish-engine)

add_executable(nextword-bench bench/nextword-bench.cpp)
target_link_libraries(nextword-bench PRIVATE parrotfish-engine)

# Tiny Greek and Russian dictionaries (unit/scripts) for engine-test; xx is
# the Russian list without its rules.
set(script_dir ${CMAKE_CURRENT_SOURCE_DIR}/unit/scripts)
file(MAKE_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/scripts)
set(script_dicts)
foreach(entry el:el ru:ru xx:ru)
    string(REPLACE ":" ";" parts ${entry})
    list(GET parts 0 lang)
    list(GET parts 1 src)
    set(out ${CMAKE_CURRENT_BINARY_DIR}/scripts/${lang}.pfd)
    add_custom_command(
        OUTPUT ${out}
        COMMAND ${Python3_EXECUTABLE} -I ${PROJECT_SOURCE_DIR}/tools/data/build-dict.py
                ${lang} ${script_dir}/${src}_wordlist.combined ${script_dir} ${out}
        DEPENDS ${PROJECT_SOURCE_DIR}/tools/data/build-dict.py ${PROJECT_SOURCE_DIR}/tools/data/corpustext.py
                ${script_dir}/${src}_wordlist.combined ${script_dir}/el.rules ${script_dir}/ru.rules
        COMMENT "Building the ${lang} test dictionary"
        VERBATIM)
    list(APPEND script_dicts ${out})
endforeach()
add_custom_target(test-dictionaries DEPENDS ${script_dicts})

add_executable(engine-test unit/engine-test.cpp)
target_link_libraries(engine-test PRIVATE parrotfish-engine)
add_dependencies(engine-test dictionaries test-dictionaries)
add_test(NAME engine COMMAND engine-test ${PROJECT_BINARY_DIR}/data ${PROJECT_SOURCE_DIR}/data/layouts
                             ${CMAKE_CURRENT_BINARY_DIR}/scripts ${CMAKE_CURRENT_SOURCE_DIR}/data/telex.tsv)
# sentence-bench -W: real misspellings typed after a few words of context.
add_test(NAME sentence-bench-misspellings
         COMMAND sentence-bench -l ${PROJECT_SOURCE_DIR}/data/layouts/phone-qwerty.layout
                 -t ${CMAKE_CURRENT_SOURCE_DIR}/data/tatoeba-en.txt -d ${PROJECT_BINARY_DIR}/data/en.pfd
                 -n 20 -r 0 -W ${CMAKE_CURRENT_SOURCE_DIR}/data/misspellings-smoke.tsv -A)
set_tests_properties(sentence-bench-misspellings PROPERTIES
                     PASS_REGULAR_EXPRESSION "misspelling +4 typed, 0 words in some language, of the rest fixed")
# bench::typedWords(): a final apostrophe stays only on dictionary words (po').
add_test(NAME bench-final-apostrophes
         COMMAND sentence-bench -l ${PROJECT_SOURCE_DIR}/data/layouts/phone-qwerty.layout
                 -t ${CMAKE_CURRENT_SOURCE_DIR}/data/apostrophes.txt -d ${PROJECT_BINARY_DIR}/data/it.pfd
                 -d ${PROJECT_BINARY_DIR}/data/en.pfd -E)
set_tests_properties(bench-final-apostrophes PROPERTIES
                     PASS_REGULAR_EXPRESSION "un \\| po' \\| di.*girls' \\| room.*boys \\| toys.*said \\| hello \\| to.*casa \\| de \\| nonni"
                     FAIL_REGULAR_EXPRESSION "hello'|boys'|de'")

# The helpers' network block (helper-common/sandbox.cpp).
add_executable(helper-sandbox-test unit/helper-sandbox-test.cpp)
target_link_libraries(helper-sandbox-test PRIVATE parrotfish-helper-common)
add_test(NAME helper-sandbox COMMAND helper-sandbox-test)
add_executable(helper-protocol-test unit/helper-protocol-test.cpp)
target_link_libraries(helper-protocol-test PRIVATE parrotfish-helper-common)
add_test(NAME helper-protocol COMMAND helper-protocol-test)

# The voice panel's text and edits (plugin/src/voicetext.cpp).
if(PARROTFISH_PLUGIN)
    find_package(Qt5 REQUIRED COMPONENTS Core)
    add_executable(voicetext-test unit/voicetext-test.cpp ${PROJECT_SOURCE_DIR}/plugin/src/voicetext.cpp)
    target_include_directories(voicetext-test PRIVATE ${PROJECT_SOURCE_DIR}/plugin/src)
    target_compile_definitions(voicetext-test PRIVATE QT_NO_CAST_FROM_ASCII)
    target_link_libraries(voicetext-test PRIVATE Qt5::Core)
    add_test(NAME voicetext COMMAND voicetext-test)
endif()

# Packaged and downloaded dictionaries (plugin/src/languages.cpp).
if(PARROTFISH_PLUGIN)
    find_package(Qt5 REQUIRED COMPONENTS Core)
    add_executable(languages-test unit/languages-test.cpp ${PROJECT_SOURCE_DIR}/plugin/src/languages.cpp
                                  ${PROJECT_SOURCE_DIR}/plugin/src/languages.h)
    set_target_properties(languages-test PROPERTIES AUTOMOC ON)
    target_include_directories(languages-test PRIVATE ${PROJECT_SOURCE_DIR}/plugin/src)
    target_compile_definitions(languages-test PRIVATE QT_NO_CAST_FROM_ASCII PARROTFISH_DATA_DIR="/nonexistent"
                                                      PARROTFISH_LIBEXEC_DIR="/nonexistent")
    target_link_libraries(languages-test PRIVATE Qt5::Core)
    add_test(NAME languages COMMAND languages-test)
endif()
# Dictionary downloads as the settings see them (plugin/src/languagedownloads.cpp).
if(PARROTFISH_PLUGIN)
    find_package(PkgConfig REQUIRED)
    pkg_check_modules(DCONF REQUIRED IMPORTED_TARGET dconf)
    set(downloads_src)
    foreach(name languagedownloads downloadjob languages)
        list(APPEND downloads_src ${PROJECT_SOURCE_DIR}/plugin/src/${name}.cpp ${PROJECT_SOURCE_DIR}/plugin/src/${name}.h)
    endforeach()
    add_executable(languagedownloads-test unit/languagedownloads-test.cpp ${downloads_src})
    set_target_properties(languagedownloads-test PROPERTIES AUTOMOC ON)
    target_include_directories(languagedownloads-test PRIVATE ${PROJECT_SOURCE_DIR}/plugin/src)
    target_compile_definitions(languagedownloads-test PRIVATE QT_NO_CAST_FROM_ASCII PARROTFISH_DATA_DIR="/nonexistent"
                                                              PARROTFISH_LIBEXEC_DIR="/nonexistent")
    target_link_libraries(languagedownloads-test PRIVATE Qt5::Core PkgConfig::DCONF)
    add_test(NAME languagedownloads COMMAND languagedownloads-test)
endif()
# The clipboard's history (plugin/src/clipboardhistory.cpp).
if(PARROTFISH_PLUGIN)
    find_package(Qt5 REQUIRED COMPONENTS Core Gui)
    add_executable(clipboardhistory-test unit/clipboardhistory-test.cpp
                                         ${PROJECT_SOURCE_DIR}/plugin/src/clipboardhistory.cpp
                                         ${PROJECT_SOURCE_DIR}/plugin/src/clipboardhistory.h)
    set_target_properties(clipboardhistory-test PROPERTIES AUTOMOC ON)
    target_include_directories(clipboardhistory-test PRIVATE ${PROJECT_SOURCE_DIR}/plugin/src)
    target_compile_definitions(clipboardhistory-test PRIVATE QT_NO_CAST_FROM_ASCII)
    target_link_libraries(clipboardhistory-test PRIVATE Qt5::Core Qt5::Gui)
    add_test(NAME clipboardhistory COMMAND clipboardhistory-test)
endif()
# learning.db (plugin/src/learningstore.cpp).
if(PARROTFISH_PLUGIN)
    find_package(PkgConfig REQUIRED)
    pkg_check_modules(SQLITE3 REQUIRED IMPORTED_TARGET sqlite3)
    add_executable(learningstore-test unit/learningstore-test.cpp ${PROJECT_SOURCE_DIR}/plugin/src/learningstore.cpp)
    target_include_directories(learningstore-test PRIVATE ${PROJECT_SOURCE_DIR}/plugin/src)
    target_compile_definitions(learningstore-test PRIVATE QT_NO_CAST_FROM_ASCII)
    target_link_libraries(learningstore-test PRIVATE parrotfish-engine Qt5::Core PkgConfig::SQLITE3)
    add_test(NAME learningstore COMMAND learningstore-test)
endif()
if(PARROTFISH_PLUGIN)
    add_executable(fake-helper unit/fake-helper.cpp)
    target_link_libraries(fake-helper PRIVATE parrotfish-helper-common)
    add_executable(helperprocess-test unit/helperprocess-test.cpp ${PROJECT_SOURCE_DIR}/plugin/src/helperprocess.cpp
                                      ${PROJECT_SOURCE_DIR}/plugin/src/helperprocess.h)
    set_target_properties(helperprocess-test PROPERTIES AUTOMOC ON)
    target_include_directories(helperprocess-test PRIVATE ${PROJECT_SOURCE_DIR}/plugin/src)
    target_compile_definitions(helperprocess-test PRIVATE QT_NO_CAST_FROM_ASCII)
    target_link_libraries(helperprocess-test PRIVATE parrotfish-helper-common Qt5::Core)
    add_test(NAME helperprocess COMMAND helperprocess-test $<TARGET_FILE:fake-helper>)
endif()
# The voice helper's protocol and recording logic, with its stand-in.
if(TARGET parrotfish-voice-standin)
    add_test(NAME voice-helper COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/voice/test-helper.py
                                       $<TARGET_FILE:parrotfish-voice-standin>)
    # VoiceInput on HelperProcess, with the stand-in.
    add_executable(voiceinput-test unit/voiceinput-test.cpp
                   ${PROJECT_SOURCE_DIR}/plugin/src/voiceinput.cpp ${PROJECT_SOURCE_DIR}/plugin/src/voiceinput.h
                   ${PROJECT_SOURCE_DIR}/plugin/src/voicetext.cpp
                   ${PROJECT_SOURCE_DIR}/plugin/src/helperprocess.cpp ${PROJECT_SOURCE_DIR}/plugin/src/helperprocess.h)
    set_target_properties(voiceinput-test PROPERTIES AUTOMOC ON)
    target_include_directories(voiceinput-test PRIVATE ${PROJECT_SOURCE_DIR}/plugin/src)
    target_compile_definitions(voiceinput-test PRIVATE QT_NO_CAST_FROM_ASCII PARROTFISH_VOICE_LIBEXEC_DIR="/nonexistent")
    target_link_libraries(voiceinput-test PRIVATE parrotfish-helper-common Qt5::Core)
    add_test(NAME voiceinput COMMAND voiceinput-test $<TARGET_FILE:parrotfish-voice-standin>)
endif()
# The Chinese helper with the real pinyin data, when a PC build has both
# (cjk/build-deps.sh, tools/data/build-chinese.sh).
set(PARROTFISH_CJK_TEST_DATA "" CACHE PATH "Chinese data for the cjk-helper test")
if(PARROTFISH_PLUGIN AND PARROTFISH_CJK AND PARROTFISH_CJK_TEST_DATA)
    add_test(NAME cjk-helper COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/cjk/test-helper.py
                                     $<TARGET_FILE:parrotfish-cjk> ${PARROTFISH_CJK_TEST_DATA})
    find_program(QMLTESTRUNNER_CJK NAMES qmltestrunner-qt5 qmltestrunner)
    if(QMLTESTRUNNER_CJK)
        add_test(NAME qml-cjk COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/qml/run-cjk.sh ${PROJECT_BINARY_DIR}
                                      $<TARGET_FILE:parrotfish-cjk> ${PARROTFISH_CJK_TEST_DATA})
        set_tests_properties(qml-cjk PROPERTIES ENVIRONMENT "QMLTESTRUNNER=${QMLTESTRUNNER_CJK}")
    endif()
    # That data is the published one (data/chinese.json).
    add_test(NAME chinese-pinned COMMAND ${Python3_EXECUTABLE} -I
             ${PROJECT_SOURCE_DIR}/tools/data/chinese-release.py check
             ${PARROTFISH_CJK_TEST_DATA} ${PROJECT_SOURCE_DIR}/data/chinese.json)
endif()

# parrotfish-download language CODE against a local server.
if(PARROTFISH_PLUGIN)
    add_test(NAME downloader COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/downloader/test-download.py
                                     $<TARGET_FILE:parrotfish-download>)
endif()

# The keyboard itself has no network access (only parrotfish-download).
if(PARROTFISH_PLUGIN)
    add_test(NAME no-network COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/no-network.py
                                     $<TARGET_FILE:parrotfishkeyboard> ${PROJECT_SOURCE_DIR})
endif()

# parrotfish candidates / learned on a small learning.db.
if(PARROTFISH_PLUGIN)
    add_test(NAME cli COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/cli/test-cli.py
                              $<TARGET_FILE:parrotfish-cli>)
endif()

# Where a release's language packages go (ci/language-packages.sh).
add_test(NAME language-packages COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/ci/test-language-packages.py
         ${PROJECT_SOURCE_DIR})

# The data scripts (tools/data) on made-up archives and lists.
add_test(NAME corpus-tools COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/tools/test-corpus-tools.py
         ${PROJECT_SOURCE_DIR})

# The built dictionaries are the published ones (data/dictionaries.json).
add_test(NAME dictionaries-pinned COMMAND ${Python3_EXECUTABLE} -I
         ${PROJECT_SOURCE_DIR}/tools/data/languages-release.py check
         ${PROJECT_BINARY_DIR}/data ${PROJECT_SOURCE_DIR}/data/dictionaries.json)

# The spec's dictformat is the engine's dictionary format (the language
# packages depend on it).
add_test(NAME spec COMMAND ${Python3_EXECUTABLE} -c
         "import re,sys; s=open(sys.argv[1]).read(); h=open(sys.argv[2]).read(); a=re.search(r'%global dictformat (\\d+)', s).group(1); b=re.search(r'FormatVersion = (\\d+)', h).group(1); sys.exit(0 if a==b else f'spec dictformat {a}, engine FormatVersion {b}')"
         ${PROJECT_SOURCE_DIR}/rpm/parrotfish-keyboard.spec
         ${PROJECT_SOURCE_DIR}/engine/include/parrotfish/dictformat.h)

# The QML tests (tests/qml): the handler with the plugin, on the PC.
find_program(QMLTESTRUNNER NAMES qmltestrunner-qt5 qmltestrunner)
if(PARROTFISH_PLUGIN AND QMLTESTRUNNER)
    add_test(NAME qml COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/qml/run.sh ${PROJECT_BINARY_DIR})
    add_test(NAME qml-bar COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/qml/run.sh ${PROJECT_BINARY_DIR} tst_suggestionlist.qml)
    add_test(NAME qml-gestures COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/qml/run.sh ${PROJECT_BINARY_DIR} tst_gestures.qml)
    set_tests_properties(qml qml-bar qml-gestures PROPERTIES ENVIRONMENT "QMLTESTRUNNER=${QMLTESTRUNNER}")
endif()

# The layout's pure parts (arrangements, handler choice): no plugin needed.
if(QMLTESTRUNNER)
    add_test(NAME qml-layout COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/qml/run-layout.sh)
    set_tests_properties(qml-layout PROPERTIES ENVIRONMENT "QMLTESTRUNNER=${QMLTESTRUNNER}")
endif()

# The settings pages (tests/settings), in a private D-Bus session with dconf.
find_program(DBUS_RUN_SESSION dbus-run-session)
find_program(DCONF_TOOL dconf)
if(PARROTFISH_PLUGIN AND QMLTESTRUNNER AND DBUS_RUN_SESSION AND DCONF_TOOL)
    add_test(NAME settings COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/settings/run.sh ${PROJECT_BINARY_DIR})
    set_tests_properties(settings PROPERTIES ENVIRONMENT "QMLTESTRUNNER=${QMLTESTRUNNER}")
endif()

if(PARROTFISH_DEVTOOLS)
    install(TARGETS typo-bench lang-bench sentence-bench nextword-bench DESTINATION ${CMAKE_INSTALL_LIBEXECDIR}/parrotfish-keyboard)
    install(FILES data/sentences-en.txt data/sentences-it.txt data/sentences-de.txt
                  data/tatoeba-en.txt data/tatoeba-it.txt data/tatoeba-de.txt
            DESTINATION ${PARROTFISH_DATA_DIR}/test-data)
endif()
