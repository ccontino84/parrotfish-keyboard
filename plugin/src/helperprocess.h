// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include <QElapsedTimer>
#include <QHash>
#include <QObject>
#include <QProcess>
#include <QStringList>
#include <QTimer>

// A helper process (helper-common/protocol.h) on the keyboard's side. It
// starts the helper when a request needs it, sends requests in the current
// session, passes on the replies of that session only, and restarts the
// helper when it crashes or stops answering: after 1, 5 and 30 s (or at the
// next request, setRestartAfterCrash), giving up after three crashes within
// a minute (another try 30 s later). The helper exits by itself when idle.
//
// The client keeps its own state: after started() (the first start and
// every restart), it sends all of it again. Requests that got no reply
// before a restart are lost, and so are those made while the helper isn't
// ready (request() returns 0; started() follows).
class HelperProcess : public QObject
{
    Q_OBJECT

public:
    HelperProcess(const QString &program, const QStringList &arguments, const QString &logName,
                  QObject *parent = nullptr);
    ~HelperProcess() override;

    // For the tests: how long a reply may take, the waits between restarts.
    void setTimings(int replyTimeoutMs, const QList<int> &restartDelaysMs);
    // Off: after a crash the next request starts it (a helper that is
    // costly to keep running); crashes still count towards giving up.
    void setRestartAfterCrash(bool restart) { m_restartAfterCrash = restart; }

    bool isReady() const { return m_ready; }
    bool hasFailed() const { return m_failed; }
    // A request came while it was quitting: it starts again (emits started).
    bool restartPending() const { return m_restartTimer.isActive(); }
    quint32 session() const { return m_session; }

    // The request's sequence number, or 0 if it wasn't sent.
    quint32 request(const QStringList &fields);
    // A request whose replies are waited for (a few ms): they're returned,
    // not signalled. Empty, with *ok false, if the helper isn't ready or
    // didn't answer in time (then it's restarted).
    QList<QStringList> call(const QStringList &fields, int timeoutMs, bool *ok);
    // Starts the helper if it isn't running, without waiting.
    void prepare() { ensureReady(); }
    // Starts the helper if it isn't running (idle exit) and waits until it's
    // ready. False on a timeout, or while a restart waits or it's given up.
    bool waitReady(int timeoutMs);
    // Replies to the requests sent before are dropped from now on.
    void newSession();
    // Asks the helper to quit (it may also just be idle).
    void stop();
    // Forgets a give-up (its data may be there now): the next request starts it.
    void retry();
    // For the next start.
    void setArguments(const QStringList &arguments) { m_arguments = arguments; }

signals:
    // Ready to take requests: the client sends its whole state.
    void started();
    void reply(quint32 seq, const QStringList &fields);
    // Gave up: crashed again and again, or it can't run here (missing
    // program or data). Requests return 0 until the next try.
    void failed(const QString &reason);
    // The helper's own messages (session 0) but ready and bye.
    void notice(const QStringList &fields);
    // It ended, for any reason (idle, quit, crash).
    void exited();

private:
    bool ensureReady();
    bool waitFor(const bool &done, qint64 timeoutMs);
    void start();
    void readLines();
    quint32 write(const QStringList &fields);
    void finished(int exitCode, QProcess::ExitStatus status);
    void crashed(const QString &reason);
    void giveUp(const QString &reason);
    void checkReplies();

    QString m_program;
    QStringList m_arguments;
    QString m_logName;
    QProcess *m_process = nullptr;
    QByteArray m_buffer;
    bool m_ready = false;
    bool m_byeSeen = false;
    bool m_stopping = false;
    bool m_failed = false;
    QString m_killReason;
    quint32 m_session = 1;
    quint32 m_seq = 0;
    QHash<quint32, qint64> m_pending;   // sequence number: when sent
    quint32 m_callSeq = 0;   // the request call() waits for
    bool m_callDone = false;
    QList<QStringList> m_callReplies;
    QElapsedTimer m_clock;
    QTimer m_watchdog;
    QTimer m_restartTimer;
    int m_replyTimeout = 2000;
    QList<int> m_restartDelays = {1000, 5000, 30000};
    bool m_restartAfterCrash = true;
    bool m_startAfterExit = false;   // a request came after its idle bye
    QList<qint64> m_crashes;   // when, within the last minute
    qint64 m_failedAt = 0;
};
