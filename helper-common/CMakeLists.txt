# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later

# What the helper processes share (voice, Chinese input), and the line
# protocol the plugin speaks with them: no Qt, so both sides can link it.
add_library(parrotfish-helper-common STATIC protocol.cpp sandbox.cpp)
target_include_directories(parrotfish-helper-common PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
set_target_properties(parrotfish-helper-common PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_compile_options(parrotfish-helper-common PRIVATE -Wall -Wextra)
