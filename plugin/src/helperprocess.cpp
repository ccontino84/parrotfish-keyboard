// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "helperprocess.h"

#include "protocol.h"

#include <QDir>
#include <QStandardPaths>

namespace {

// A helper that can't run here (its data is missing) exits with this.
const int CannotRun = 2;
const qint64 CrashWindow = 60000;
const int CrashesToGiveUp = 3;
const qint64 RetryAfter = 30000;

QStringList toQt(const helper::Fields &fields)
{
    QStringList out;
    for (const std::string &f : fields)
        out << QString::fromStdString(f);
    return out;
}

} // namespace

HelperProcess::HelperProcess(const QString &program, const QStringList &arguments, const QString &logName,
                             QObject *parent)
    : QObject(parent), m_program(program), m_arguments(arguments), m_logName(logName)
{
    m_clock.start();
    m_watchdog.setInterval(250);
    connect(&m_watchdog, &QTimer::timeout, this, &HelperProcess::checkReplies);
    m_restartTimer.setSingleShot(true);
    connect(&m_restartTimer, &QTimer::timeout, this, &HelperProcess::start);
}

HelperProcess::~HelperProcess()
{
    // Its signals would reach a parent whose members are gone.
    QObject::disconnect(this, nullptr, nullptr, nullptr);
    if (m_process && m_process->state() != QProcess::NotRunning) {
        m_stopping = true;
        m_process->closeWriteChannel();
        if (!m_process->waitForFinished(500))
            m_process->kill();
        m_process->waitForFinished(500);
    }
}

void HelperProcess::setTimings(int replyTimeoutMs, const QList<int> &restartDelaysMs)
{
    m_replyTimeout = replyTimeoutMs;
    m_restartDelays = restartDelaysMs;
}

// Ready for requests; if not, starts the helper unless it's starting or
// given up.
bool HelperProcess::ensureReady()
{
    if (m_failed) {
        if (m_clock.elapsed() - m_failedAt < RetryAfter)
            return false;
        m_failed = false;
        m_crashes.clear();
    }
    if (!m_ready) {
        const bool starting = m_process && m_process->state() != QProcess::NotRunning;
        if (!starting && !m_restartTimer.isActive())
            start();
        else if (starting && (m_byeSeen || m_stopping))
            m_startAfterExit = true;   // it's quitting: start it again then
        return false;
    }
    return true;
}

quint32 HelperProcess::request(const QStringList &fields)
{
    return ensureReady() ? write(fields) : 0;
}

quint32 HelperProcess::write(const QStringList &fields)
{
    helper::Fields line = {std::to_string(m_session), std::to_string(++m_seq)};
    for (const QString &f : fields)
        line.push_back(f.toStdString());
    m_process->write(QByteArray::fromStdString(helper::join(line) + '\n'));
    m_pending.insert(m_seq, m_clock.elapsed());
    if (!m_watchdog.isActive())
        m_watchdog.start();
    return m_seq;
}

bool HelperProcess::waitReady(int timeoutMs)
{
    if (ensureReady())
        return true;
    QElapsedTimer waited;
    waited.start();
    // Quitting (idle, or stop()): its exit, then the start finished() queued, now.
    if (m_startAfterExit && m_process->state() != QProcess::NotRunning
            && !m_process->waitForFinished(timeoutMs))
        return false;
    if (m_restartTimer.isActive() && m_restartTimer.interval() == 0) {
        m_restartTimer.stop();
        start();
    }
    if (!m_process || m_process->state() == QProcess::NotRunning)
        return false;
    if (m_process->state() == QProcess::Starting && !m_process->waitForStarted(timeoutMs))
        return false;
    return waitFor(m_ready, timeoutMs - waited.elapsed());
}

// Reads the helper's replies until `done` is set (by readLines) or time is up.
bool HelperProcess::waitFor(const bool &done, qint64 timeoutMs)
{
    QElapsedTimer waited;
    waited.start();
    while (!done && m_process->state() == QProcess::Running) {
        const qint64 left = timeoutMs - waited.elapsed();
        if (left <= 0 || !m_process->waitForReadyRead(static_cast<int>(left)))
            break;
        readLines();   // also run by readyRead during the wait: nothing left then
    }
    return done;
}

QList<QStringList> HelperProcess::call(const QStringList &fields, int timeoutMs, bool *ok)
{
    *ok = false;
    if (!ensureReady())
        return {};
    m_callSeq = write(fields);
    m_callDone = false;
    m_callReplies.clear();
    waitFor(m_callDone, timeoutMs);
    m_callSeq = 0;
    if (!m_callDone) {
        if (m_process->state() == QProcess::Running) {
            m_killReason = QStringLiteral("no reply");
            m_process->kill();
        }
        return {};
    }
    *ok = true;
    return m_callReplies;
}

void HelperProcess::newSession()
{
    ++m_session;
}

void HelperProcess::stop()
{
    m_restartTimer.stop();
    if (!m_process || m_process->state() == QProcess::NotRunning)
        return;
    m_stopping = true;
    m_ready = false;   // requests from now on would be lost
    m_process->closeWriteChannel();
}

void HelperProcess::retry()
{
    m_failed = false;
    m_crashes.clear();
}

void HelperProcess::start()
{
    if (!m_process) {
        m_process = new QProcess(this);
        const QString cache = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation)
                              + QStringLiteral("/parrotfish-keyboard");
        QDir().mkpath(cache);
        m_process->setStandardErrorFile(cache + QLatin1Char('/') + m_logName, QIODevice::Truncate);
        connect(m_process, &QProcess::readyReadStandardOutput, this, &HelperProcess::readLines);
        connect(m_process, static_cast<void (QProcess::*)(int, QProcess::ExitStatus)>(&QProcess::finished),
                this, &HelperProcess::finished);
        connect(m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
            if (error == QProcess::FailedToStart)
                giveUp(QStringLiteral("not installed"));
        });
    }
    m_buffer.clear();
    m_pending.clear();
    m_ready = false;
    m_byeSeen = false;
    m_stopping = false;
    m_killReason.clear();
    m_process->start(m_program, m_arguments);
}

void HelperProcess::readLines()
{
    m_buffer += m_process->readAllStandardOutput();
    int newline;
    while ((newline = m_buffer.indexOf('\n')) >= 0) {
        const QByteArray line = m_buffer.left(newline);
        m_buffer.remove(0, newline + 1);
        const helper::Fields fields = helper::split(line.toStdString());
        if (fields.size() < 3)
            continue;
        const quint32 session = QByteArray::fromStdString(fields[0]).toUInt();
        const quint32 seq = QByteArray::fromStdString(fields[1]).toUInt();
        if (session == 0) {
            if (fields[2] == "ready") {
                m_ready = true;
                emit started();
            } else if (fields[2] == "bye") {
                m_byeSeen = true;
                m_ready = false;   // requests from now on would be lost
            } else {
                emit notice(toQt(helper::Fields(fields.begin() + 2, fields.end())));
            }
            continue;
        }
        if (fields[2] == ".") {
            m_pending.remove(seq);
            if (seq == m_callSeq && session == m_session)
                m_callDone = true;
            continue;
        }
        if (session != m_session)
            continue;
        const QStringList replyFields = toQt(helper::Fields(fields.begin() + 2, fields.end()));
        if (seq == m_callSeq)
            m_callReplies << replyFields;
        else
            emit reply(seq, replyFields);
    }
    if (m_pending.isEmpty())
        m_watchdog.stop();
}

void HelperProcess::checkReplies()
{
    const qint64 now = m_clock.elapsed();
    for (auto it = m_pending.constBegin(); it != m_pending.constEnd(); ++it) {
        if (now - it.value() > m_replyTimeout) {
            m_killReason = QStringLiteral("no reply");
            m_watchdog.stop();
            m_process->kill();
            return;
        }
    }
}

void HelperProcess::finished(int exitCode, QProcess::ExitStatus status)
{
    m_ready = false;
    m_pending.clear();
    m_watchdog.stop();
    const bool startAgain = m_startAfterExit;
    m_startAfterExit = false;
    if (m_failed) {
        // nothing more
    } else if (m_stopping || (status == QProcess::NormalExit && m_byeSeen)) {
        if (startAgain)
            m_restartTimer.start(0);   // asked for while it was quitting
    } else if (status == QProcess::NormalExit && exitCode == CannotRun) {
        giveUp(QStringLiteral("cannot run"));
    } else {
        crashed(!m_killReason.isEmpty() ? m_killReason
                : status == QProcess::CrashExit ? QStringLiteral("crashed")
                : QStringLiteral("exit %1").arg(exitCode));
    }
    emit exited();   // last: a handler may start it again
}

void HelperProcess::crashed(const QString &reason)
{
    const qint64 now = m_clock.elapsed();
    m_crashes.append(now);
    while (!m_crashes.isEmpty() && now - m_crashes.first() > CrashWindow)
        m_crashes.removeFirst();
    if (m_crashes.size() >= CrashesToGiveUp) {
        giveUp(reason);
        return;
    }
    if (!m_restartAfterCrash)
        return;
    const int delay = m_restartDelays.isEmpty() ? 0
                      : m_restartDelays.value(m_crashes.size() - 1, m_restartDelays.last());
    m_restartTimer.start(delay);
}

void HelperProcess::giveUp(const QString &reason)
{
    m_restartTimer.stop();
    m_ready = false;
    m_failed = true;
    m_failedAt = m_clock.elapsed();
    emit failed(reason);
}
