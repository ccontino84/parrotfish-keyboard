// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include <string>

// UTF-16 units of the UTF-8 text's first `bytes` bytes (QML counts those).
inline int utf16Length(const std::string &text, size_t bytes = std::string::npos)
{
    int units = 0;
    for (size_t i = 0; i < bytes && i < text.size(); ++i) {
        const unsigned char c = static_cast<unsigned char>(text[i]);
        if ((c & 0xC0) != 0x80)
            units += c >= 0xF0 ? 2 : 1;
    }
    return units;
}
