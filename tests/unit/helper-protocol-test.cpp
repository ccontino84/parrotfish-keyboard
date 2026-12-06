// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The helpers' line protocol: escaping, fields, reading lines with a
// timeout.

#include "protocol.h"

#include <unistd.h>

#include <cstdio>
#include <string>

namespace {

int failures = 0;

void check(bool ok, const char *what, const std::string &got = std::string())
{
    if (!ok) {
        ++failures;
        std::printf("FAIL %s%s%s\n", what, got.empty() ? "" : ": ", got.c_str());
    }
}

} // namespace

int main()
{
    using namespace helper;

    const std::string tricky = "a\tb\nc\\d \\t 你好";
    check(unescape(escape(tricky)) == tricky, "escape round trip", escape(tricky));
    check(escape(tricky).find('\t') == std::string::npos && escape(tricky).find('\n') == std::string::npos,
          "no tab or newline left", escape(tricky));

    const Fields fields = {"1", "7", "state", tricky, "", "测hao"};
    const Fields back = split(join(fields));
    check(back == fields, "fields round trip", join(back));
    check(split("") == Fields{""}, "an empty line is one empty field");

    int fds[2];
    if (pipe(fds) != 0) {
        std::printf("FAIL pipe\n");
        return 1;
    }
    LineReader reader(fds[0]);
    std::string line;
    check(reader.read(line, 50) == LineReader::Timeout, "timeout without input");
    check(writeLine(fds[1], {"x", "y z"}), "write");
    check(writeLine(fds[1], {"second"}), "write 2");
    check(reader.read(line, 50) == LineReader::Line && split(line) == Fields{"x", "y z"}, "first line", line);
    check(reader.read(line, 50) == LineReader::Line && line == "second", "second line", line);
    check(::write(fds[1], "part", 4) == 4, "write part");
    check(reader.read(line, 50) == LineReader::Timeout, "half a line waits");
    check(::write(fds[1], "ial\n", 4) == 4, "write the rest");
    check(reader.read(line, 50) == LineReader::Line && line == "partial", "the line completed", line);
    close(fds[1]);
    check(reader.read(line, 50) == LineReader::Closed, "closed");
    close(fds[0]);

    if (failures)
        return 1;
    std::printf("helper protocol: all checks passed\n");
    return 0;
}
