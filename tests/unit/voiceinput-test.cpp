// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// VoiceInput with the voice helper's stand-in (tones heard as alpha,
// bravo, charlie...): a recording and its text, pause and continue,
// cancel, a start right after stop and cancel, a start before the helper
// is ready, a stop before it recorded, a helper that dies (no hidden
// recording when it starts again; a failure reported once it gives up).
//   voiceinput-test STANDIN

#include "voiceinput.h"

#include <QCoreApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QTemporaryDir>

#include <cstdio>
#include <functional>

namespace {

int failures = 0;

void check(bool ok, const char *what, const QString &got = QString())
{
    if (!ok) {
        ++failures;
        std::printf("FAIL %s%s%s\n", what, got.isEmpty() ? "" : ": ", qPrintable(got));
    }
}

bool waitFor(const std::function<bool()> &condition, int ms = 8000)
{
    QElapsedTimer t;
    t.start();
    while (!condition() && t.elapsed() < ms)
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
    return condition();
}

struct Recorded
{
    QStringList finished;
    QStringList failed;

    explicit Recorded(VoiceInput *v)
    {
        QObject::connect(v, &VoiceInput::finished, [this](const QString &t) { finished << t; });
        QObject::connect(v, &VoiceInput::failed, [this](const QString &m) { failed << m; });
    }
};

} // namespace

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QTemporaryDir home;
    qputenv("XDG_DATA_HOME", home.path().toUtf8());
    qputenv("XDG_CACHE_HOME", home.path().toUtf8());
    qputenv("PARROTFISH_VOICE_HELPER", argv[1]);
    const QString model = home.path() + QStringLiteral("/parrotfish-keyboard/voice/parakeet-tdt-0.6b-ultra-int8");
    QDir().mkpath(model);
    QFile revision(model + QStringLiteral("/revision"));
    revision.open(QIODevice::WriteOnly);
    revision.close();

    {
        VoiceInput v;
        Recorded r(&v);
        check(v.available(), "available");
        v.prepare();
        check(waitFor([&] { return v.ready(); }), "the model loads on prepare");

        v.start();
        check(v.state() == QStringLiteral("listening"), "listening", v.state());
        check(waitFor([&] { return v.words().contains(QStringLiteral("alpha")); }), "a phrase fixed",
              v.words().join(QLatin1Char(' ')));
        v.stop();
        check(v.state() == QStringLiteral("finishing"), "finishing", v.state());
        check(waitFor([&] { return !r.finished.isEmpty(); }), "finished");
        check(r.finished.value(0).startsWith(QStringLiteral("alpha bravo")), "its text", r.finished.value(0));
        check(v.state() == QStringLiteral("off") && r.failed.isEmpty(), "off, no failure", r.failed.join(QLatin1Char(',')));

        // Paused, then continued: one text.
        v.start();
        check(waitFor([&] { return !v.openText().isEmpty(); }), "open text");
        v.pause();
        check(waitFor([&] { return v.state() == QStringLiteral("paused"); }), "paused", v.state());
        const QString kept = v.text();
        check(!kept.isEmpty() && v.openText().isEmpty(), "the text kept, nothing open", kept);
        v.start();
        check(v.state() == QStringLiteral("listening"), "continued", v.state());
        check(waitFor([&] { return v.text().size() > kept.size(); }), "more text", v.text());
        v.stop();
        check(waitFor([&] { return r.finished.size() == 2; }), "finished again");
        check(r.finished.value(1).startsWith(kept), "the paused text first", r.finished.value(1));

        // Cancelled: off at once, nothing finished, late events dropped.
        v.start();
        check(waitFor([&] { return !v.openText().isEmpty(); }), "recording again");
        v.cancel();
        check(v.state() == QStringLiteral("off") && v.text().isEmpty(), "cancelled", v.text());
        waitFor([] { return false; }, 2500);
        check(r.finished.size() == 2 && v.text().isEmpty(), "nothing after cancel", v.text());
        check(r.failed.isEmpty(), "no failure", r.failed.join(QLatin1Char(',')));

        // Done, then dismissed while its phrases decode, then again at once.
        v.start();
        check(waitFor([&] { return !v.openText().isEmpty(); }), "recording a third time");
        v.stop();
        v.cancel();
        v.start();
        check(v.state() == QStringLiteral("listening"), "listening again", v.state());
        check(waitFor([&] { return !v.openText().isEmpty(); }), "recording again at once");
        check(r.failed.isEmpty(), "not busy", r.failed.join(QLatin1Char(',')));
        v.cancel();
    }
    {
        // Unused, it quits after its idle time (the model's memory freed).
        qputenv("PARROTFISH_VOICE_IDLE", "2");
        VoiceInput v;
        Recorded r(&v);
        v.prepare();
        check(waitFor([&] { return v.ready(); }), "idle test: ready");
        v.start();
        check(waitFor([&] { return !v.openText().isEmpty(); }), "idle test: recording");
        v.stop();
        check(waitFor([&] { return !r.finished.isEmpty(); }), "idle test: finished");
        check(waitFor([&] { return !v.ready(); }, 6000), "quits when idle");
        qunsetenv("PARROTFISH_VOICE_IDLE");
    }
    {
        // Started before the helper is ready: sent once it is.
        VoiceInput v;
        Recorded r(&v);
        v.start();
        check(v.state() == QStringLiteral("listening"), "listening at once", v.state());
        check(waitFor([&] { return !v.openText().isEmpty(); }), "recording once ready");
        v.cancel();
    }
    {
        // Stopped before the helper recorded anything: finished, empty.
        VoiceInput v;
        Recorded r(&v);
        v.start();
        v.stop();
        check(r.finished == QStringList{QString()} && v.state() == QStringLiteral("off"), "stopped at once",
              r.finished.join(QLatin1Char(',')));
        check(r.failed.isEmpty(), "no failure", r.failed.join(QLatin1Char(',')));
    }
    {
        // A helper that dies before it is ready, then runs: the start that
        // failed isn't sent when it runs again.
        const QString once = home.path() + QStringLiteral("/once.sh");
        QFile script(once);
        script.open(QIODevice::WriteOnly);
        script.write(QStringLiteral("#!/bin/sh\n[ -e \"$0.ran\" ] || { touch \"$0.ran\"; exit 1; }\nexec %1 \"$@\"\n")
                         .arg(QString::fromLocal8Bit(argv[1])).toUtf8());
        script.close();
        script.setPermissions(script.permissions() | QFileDevice::ExeOwner);
        qputenv("PARROTFISH_VOICE_HELPER", once.toUtf8());
        VoiceInput v;
        Recorded r(&v);
        v.start();
        check(waitFor([&] { return !r.failed.isEmpty(); }), "failed");
        check(v.state() == QStringLiteral("off") && r.failed.value(0) == QStringLiteral("stopped"), "stopped",
              v.state() + QLatin1Char(' ') + r.failed.join(QLatin1Char(',')));
        v.prepare();
        check(waitFor([&] { return v.ready(); }), "runs again");
        waitFor([] { return false; }, 2500);
        check(v.level() == 0 && v.text().isEmpty() && v.state() == QStringLiteral("off"), "no hidden recording",
              QString::number(v.level()));
    }
    {
        // A helper that always dies: after three, it gives up, and a start
        // says so at once.
        qputenv("PARROTFISH_VOICE_HELPER", "/bin/false");
        VoiceInput v;
        Recorded r(&v);
        for (int i = 1; i <= 3; ++i) {
            v.start();
            check(waitFor([&] { return r.failed.size() == i; }), "failed", QString::number(i));
        }
        v.start();
        check(r.failed.size() == 4 && v.state() == QStringLiteral("off"), "given up: failed at once",
              QString::number(r.failed.size()));
    }

    if (failures)
        return 1;
    std::printf("voice input: all checks passed\n");
    return 0;
}
