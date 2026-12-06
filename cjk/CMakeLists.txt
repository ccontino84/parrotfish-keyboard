# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later

# Chinese input: libime and fcitx5's utility library, built by
# cjk/build-deps.sh into PARROTFISH_CJK_PREFIX and installed in a private
# folder. The pinyin data is downloaded from the settings. Without them
# (PARROTFISH_CJK_UI, the emulator), a stand-in with a few words.
function(parrotfish_cjk_standin name)
    add_executable(${name} helper/main.cpp helper/fakesession.cpp)
    target_compile_features(${name} PRIVATE cxx_std_20)
    target_link_libraries(${name} PRIVATE parrotfish-helper-common)
    target_compile_options(${name} PRIVATE -Wall -Wextra)
endfunction()

if(NOT PARROTFISH_CJK)
    parrotfish_cjk_standin(parrotfish-cjk)
    install(TARGETS parrotfish-cjk DESTINATION ${CMAKE_INSTALL_LIBEXECDIR}/parrotfish-keyboard)
    return()
endif()

set(PARROTFISH_CJK_LIB_DIR ${CMAKE_INSTALL_FULL_LIBDIR}/parrotfish-keyboard-cjk)

if(POLICY CMP0167)
    cmake_policy(SET CMP0167 NEW)   # Boost through its own CMake config, as libime does
endif()
# Its config finds LibIMECore and Fcitx5Utils through CMAKE_PREFIX_PATH.
list(PREPEND CMAKE_PREFIX_PATH ${PARROTFISH_CJK_PREFIX})
find_package(LibIMEPinyin REQUIRED CONFIG)

install(DIRECTORY ${PARROTFISH_CJK_PREFIX}/lib/ DESTINATION ${PARROTFISH_CJK_LIB_DIR}
        FILES_MATCHING PATTERN "libFcitx5Utils.so.*" PATTERN "libIMECore.so.*" PATTERN "libIMEPinyin.so.*"
        PATTERN "cmake" EXCLUDE PATTERN "pkgconfig" EXCLUDE)

add_executable(parrotfish-cjk helper/main.cpp helper/pinyinsession.cpp)
target_compile_features(parrotfish-cjk PRIVATE cxx_std_20)
target_link_libraries(parrotfish-cjk PRIVATE parrotfish-helper-common LibIME::Pinyin)
target_compile_options(parrotfish-cjk PRIVATE -Wall -Wextra)
set_target_properties(parrotfish-cjk PROPERTIES INSTALL_RPATH ${PARROTFISH_CJK_LIB_DIR})
install(TARGETS parrotfish-cjk DESTINATION ${CMAKE_INSTALL_LIBEXECDIR}/parrotfish-keyboard)

# Compiled here too, so that host builds catch the stand-in's breaks.
if(PARROTFISH_TESTS)
    parrotfish_cjk_standin(parrotfish-cjk-standin)
endif()
