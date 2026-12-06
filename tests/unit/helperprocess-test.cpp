// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// HelperProcess with tests/unit/fake-helper.cpp: start on demand, replies
// of the current session only, restart after a crash or a hang, giving up,
// a helper that can't run, idle exit, waitReady.
//   helperprocess-test FAKE_HELPER

#include "helperprocess.h"

#include <QCoreApplication>
#include <QElapsedTimer>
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

// Runs the event loop until the condition holds or the time is up.
bool waitFor(const std::function<bool()> &condition, int ms = 3000)
{
    QElapsedTimer t;
    t.start();
    while (!condition() && t.elapsed() < ms)
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
    return condition();
}

struct Client
{
    HelperProcess *process;
    int starts = 0;
    QList<QStringList> replies;
    QString failure;

    Client(HelperProcess *p) : process(p)
    {
        QObject::connect(p, &HelperProcess::started, [this] { ++starts; });
        QObject::connect(p, &HelperProcess::reply, [this](quint32, const QStringList &f) { replies << f; });
        QObject::connect(p, &HelperProcess::failed, [this](const QString &r) { failure = r; });
    }
    // Sends once the helper runs (as a client does after started()).
    quint32 send(const QStringList &fields)
    {
        quint32 seq = process->request(fields);
        if (seq == 0 && waitFor([this] { return process->isReady() || process->hasFailed(); }))
            seq = process->request(fields);
        return seq;
    }
};

} // namespace

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QTemporaryDir cache;
    qputenv("XDG_CACHE_HOME", cache.path().toUtf8());
    const QString fake = QString::fromLocal8Bit(argv[1]);

    {
        HelperProcess p(fake, {QStringLiteral("0")}, QStringLiteral("fake.log"));
        p.setTimings(500, {0, 0, 0});
        Client c(&p);
        check(p.request({QStringLiteral("echo")}) == 0, "not ready: not sent, the helper starts");
        check(waitFor([&] { return c.starts == 1; }), "started");
        const QString tricky = QStringLiteral("a\tb\\n 测hao");
        check(c.send({QStringLiteral("echo"), tricky}) > 0, "sent");
        check(waitFor([&] { return c.replies.size() == 1; }), "reply");
        check(c.replies.value(0) == QStringList({QStringLiteral("echo"), tricky}), "fields kept",
              c.replies.value(0).join(QLatin1Char('|')));

        // call() waits for all the replies of its request, not signalled.
        bool ok = false;
        const int before = c.replies.size();
        const QList<QStringList> got = p.call({QStringLiteral("echo"), QStringLiteral("now")}, 1000, &ok);
        check(ok && got.size() == 1 && got.value(0).value(1) == QStringLiteral("now"), "call's reply",
              got.value(0).join(QLatin1Char('|')));
        waitFor([] { return false; }, 100);
        check(c.replies.size() == before, "a call's reply isn't signalled");
        // An async reply arriving during a call is still signalled.
        c.send({QStringLiteral("sleep"), QStringLiteral("50")});
        p.call({QStringLiteral("echo"), QStringLiteral("x")}, 1000, &ok);
        check(waitFor([&] { return c.replies.size() == before + 1; }), "the other reply signalled");

        // A reply of an old session is dropped.
        const int earlier = c.replies.size();
        c.send({QStringLiteral("sleep"), QStringLiteral("100")});
        p.newSession();
        c.send({QStringLiteral("echo"), QStringLiteral("new")});
        check(waitFor([&] { return c.replies.size() >= earlier + 1; }), "the new session's reply");
        waitFor([] { return false; }, 200);
        check(c.replies.size() == earlier + 1 && c.replies.last().value(1) == QStringLiteral("new"),
              "the old session's reply dropped", QString::number(c.replies.size()));

        // A crash: restarted, started() again.
        c.send({QStringLiteral("crash")});
        check(waitFor([&] { return c.starts == 2; }), "restarted after a crash");
        // A call that times out: killed and restarted.
        p.call({QStringLiteral("sleep"), QStringLiteral("5000")}, 200, &ok);
        check(!ok, "a call that timed out");
        check(waitFor([&] { return c.starts == 3; }), "restarted after a call timed out");
        // A hang, the third failure within a minute: killed after the
        // reply timeout, and given up.
        c.send({QStringLiteral("sleep"), QStringLiteral("5000")});
        check(waitFor([&] { return !c.failure.isEmpty(); }), "gave up", c.failure);
        check(c.failure == QStringLiteral("no reply"), "after no reply", c.failure);
        check(p.hasFailed() && p.request({QStringLiteral("echo")}) == 0, "no requests after giving up");
    }
    {
        HelperProcess p(fake, {QStringLiteral("0"), QStringLiteral("cannot-run")}, QStringLiteral("fake.log"));
        p.setTimings(500, {0, 0, 0});
        Client c(&p);
        p.request({QStringLiteral("echo")});
        check(waitFor([&] { return !c.failure.isEmpty(); }), "can't run: gives up at once", c.failure);
        check(c.starts == 0, "never started");
    }
    {
        HelperProcess p(QStringLiteral("/nonexistent/helper"), {}, QStringLiteral("fake.log"));
        Client c(&p);
        p.request({QStringLiteral("echo")});
        check(waitFor([&] { return !c.failure.isEmpty(); }), "missing program", c.failure);
    }
    {
        // Idle for 1 s: it says bye and exits; the next request starts it
        // again, which is no crash.
        HelperProcess p(fake, {QStringLiteral("1")}, QStringLiteral("fake.log"));
        p.setTimings(500, {0, 0, 0});
        Client c(&p);
        c.send({QStringLiteral("echo")});
        check(waitFor([&] { return !p.isReady(); }, 3000), "exited when idle");
        check(c.send({QStringLiteral("echo"), QStringLiteral("again")}) > 0, "started again");
        check(c.starts == 2 && c.failure.isEmpty(), "no failure", c.failure);
    }
    {
        // A request between "bye" and the exit: not sent, and the helper
        // starts again once it has exited.
        HelperProcess p(fake, {QStringLiteral("1"), QStringLiteral("slow-exit")}, QStringLiteral("fake.log"));
        p.setTimings(500, {0, 0, 0});
        Client c(&p);
        bool restartOnExit = false;
        QObject::connect(&p, &HelperProcess::exited, [&] { restartOnExit = p.restartPending(); });
        c.send({QStringLiteral("echo")});
        check(waitFor([&] { return !p.isReady(); }, 3000), "said bye");
        check(p.request({QStringLiteral("echo")}) == 0, "not sent while quitting");
        check(waitFor([&] { return c.starts == 2; }), "started again after the exit");
        check(restartOnExit, "restart pending when exited is emitted");
    }
    {
        // stop(): not ready at once; a request meanwhile starts it again.
        HelperProcess p(fake, {}, QStringLiteral("fake.log"));
        p.setTimings(500, {0, 0, 0});
        Client c(&p);
        c.send({QStringLiteral("echo")});
        p.stop();
        check(!p.isReady(), "not ready once stopping");
        check(p.request({QStringLiteral("echo")}) == 0, "not sent while stopping");
        check(waitFor([&] { return c.starts == 2; }), "started again after the stop");
        check(c.failure.isEmpty(), "no failure after the stop", c.failure);
    }
    {
        // waitReady across a stop: the exit, then a new start within the call.
        HelperProcess p(fake, {}, QStringLiteral("fake.log"));
        p.setTimings(500, {0, 0, 0});
        Client c(&p);
        c.send({QStringLiteral("echo")});
        p.stop();
        p.request({QStringLiteral("echo")});
        check(p.waitReady(3000), "ready again within waitReady");
        check(c.starts == 2, "started once more", QString::number(c.starts));
    }
    {
        // waitReady: started and ready within the call, so the next call is answered.
        HelperProcess p(fake, {}, QStringLiteral("fake.log"));
        Client c(&p);
        check(!p.isReady(), "not started yet");
        check(p.waitReady(3000), "ready after waitReady");
        check(c.starts == 1, "started once", QString::number(c.starts));
        bool ok = false;
        p.call({QStringLiteral("echo"), QStringLiteral("x")}, 1000, &ok);
        check(ok, "answered at once");
        check(p.waitReady(3000), "already ready");
    }

    {
        // A costly helper: its own messages passed on; after a crash, exited
        // and not started again until the next request.
        HelperProcess p(fake, {}, QStringLiteral("fake.log"));
        p.setTimings(500, {0, 0, 0});
        p.setRestartAfterCrash(false);
        Client c(&p);
        QList<QStringList> notices;
        int exits = 0;
        QObject::connect(&p, &HelperProcess::notice, [&](const QStringList &f) { notices << f; });
        QObject::connect(&p, &HelperProcess::exited, [&] { ++exits; });
        p.prepare();
        check(waitFor([&] { return p.isReady(); }), "prepare starts it");
        c.send({QStringLiteral("notice"), QStringLiteral("model"), QStringLiteral("ready")});
        check(waitFor([&] { return !notices.isEmpty(); }), "notice");
        check(notices.value(0) == QStringList({QStringLiteral("note"), QStringLiteral("model"), QStringLiteral("ready")}),
              "notice's fields", notices.value(0).join(QLatin1Char(' ')));
        check(c.replies.isEmpty(), "not a reply");
        c.send({QStringLiteral("crash")});
        check(waitFor([&] { return exits == 1; }), "exited after the crash");
        waitFor([] { return false; }, 300);
        check(c.starts == 1 && !p.isReady(), "not restarted", QString::number(c.starts));
        check(c.send({QStringLiteral("echo")}) > 0 && c.starts == 2, "started by the next request");
    }

    if (failures)
        return 1;
    std::printf("helper process: all checks passed\n");
    return 0;
}
