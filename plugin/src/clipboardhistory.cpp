// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "clipboardhistory.h"

#include <QClipboard>
#include <QFile>
#include <QGuiApplication>
#include <QMimeData>
#include <QVariantMap>
#include <sys/stat.h>
#include <time.h>
#include <utime.h>

namespace {

QString label(const QString &text, bool secret)
{
    if (secret)
        return QString(8, QChar(0x2022));   // always as many: the length is secret too
    QString out = text.left(ClipboardHistory::MaxLabel);
    for (QChar &c : out) {
        if (c == QLatin1Char('\n') || c == QLatin1Char('\r') || c == QLatin1Char('\t'))
            c = QLatin1Char(' ');
    }
    return out;
}

// In the session's runtime folder (memory, gone at a reboot); "": none.
QString markPath()
{
    const QByteArray dir = qgetenv("XDG_RUNTIME_DIR");
    return dir.isEmpty() ? QString() : QFile::decodeName(dir) + QStringLiteral("/parrotfish-clipboard-secret");
}

// Goes on while the phone sleeps.
qint64 bootTime()
{
    timespec t;
    clock_gettime(CLOCK_BOOTTIME, &t);
    return qint64(t.tv_sec) * 1000 + t.tv_nsec / 1000000;
}

} // namespace

ClipboardHistory::ClipboardHistory(QObject *parent, int secretTime)
    : QObject(parent)
    , m_secretTime(secretTime)
    , m_now(bootTime())
    , m_clipboard(QGuiApplication::clipboard())
{
    struct stat mark;
    if (!markPath().isEmpty() && stat(QFile::encodeName(markPath()).constData(), &mark) == 0) {
        const qint64 age = qMax<qint64>(0, qint64(time(nullptr)) - mark.st_mtime) * 1000;
        m_marked = m_leftSecret = qMax<qint64>(1, m_now + m_secretTime - age);
    }
    m_tick.setInterval(qMin(1000, m_secretTime / 10));
    connect(&m_tick, &QTimer::timeout, this, &ClipboardHistory::tick);
    connect(this, &ClipboardHistory::changed, this, &ClipboardHistory::keepMark);
    connect(m_clipboard, &QClipboard::dataChanged, this, &ClipboardHistory::clipboardChanged);
    clipboardChanged();
}

QString ClipboardHistory::preview() const
{
    return m_onClipboard && !m_lapsed ? label(m_items.first().text, m_items.first().secret) : QString();
}

qreal ClipboardHistory::until() const
{
    return m_onClipboard && !m_lapsed ? m_items.first().until : 0;
}

QVariantList ClipboardHistory::older() const
{
    QVariantList out;
    for (int i = m_onClipboard ? 1 : 0; i < m_items.size(); ++i) {
        QVariantMap entry;
        entry.insert(QStringLiteral("id"), m_items.at(i).id);
        entry.insert(QStringLiteral("label"), label(m_items.at(i).text, m_items.at(i).secret));
        entry.insert(QStringLiteral("until"), qreal(m_items.at(i).until));
        out << entry;
    }
    return out;
}

void ClipboardHistory::setKeepsOlder(bool on)
{
    if (m_keepsOlder == on)
        return;
    m_keepsOlder = on;
    emit keepsOlderChanged();
    if (dropOlder())
        emit changed();
}

bool ClipboardHistory::dropOlder()
{
    const int most = m_keepsOlder ? MaxItems : m_onClipboard ? 1 : 0;
    const bool any = m_items.size() > most;
    while (m_items.size() > most)
        m_items.removeLast();
    return any;
}

void ClipboardHistory::setSecretField(bool on)
{
    if (m_secretField == on)
        return;
    m_secretField = on;
    emit secretFieldChanged();
}

int ClipboardHistory::indexOf(int id) const
{
    for (int i = 0; i < m_items.size(); ++i) {
        if (m_items.at(i).id == id)
            return i;
    }
    return -1;
}

QString ClipboardHistory::use(int id)
{
    const int index = indexOf(id);
    if (index < 0 || (index == 0 && m_lapsed))
        return QString();
    m_items.move(index, 0);
    if (m_lapsed)
        m_items.removeAt(1);
    m_lapsed = false;
    m_onClipboard = true;
    m_reused = true;
    const QString text = m_items.first().text;
    emit changed();
    m_clipboard->setText(text);
    return text;
}

void ClipboardHistory::remove(int id)
{
    const int index = indexOf(id);
    if (index < 0 || (index == 0 && m_onClipboard))
        return;
    m_items.removeAt(index);
    emit changed();
}

void ClipboardHistory::clear()
{
    m_items.clear();
    m_onClipboard = m_lapsed = false;
    emit changed();
    m_clipboard->clear();
}

void ClipboardHistory::copied(const QString &text, bool secret)
{
    for (int i = 0; i < m_items.size(); ++i) {
        if (m_items.at(i).text == text && m_items.at(i).secret == secret) {
            m_items.removeAt(i);
            m_lapsed = m_lapsed && i > 0;
            break;
        }
    }
    dropLapsed();
    m_now = bootTime();
    m_items.prepend({ text, secret, m_nextId++, !secret ? 0 : m_leftSecret ? m_leftSecret : m_now + m_secretTime });
    m_onClipboard = true;
    dropOlder();
    m_reused = false;
    if (secret && !m_tick.isActive())
        m_tick.start();
    emit changed();
    tick();
}

void ClipboardHistory::dropLapsed()
{
    if (m_lapsed)
        m_items.removeFirst();
    m_lapsed = false;
}

void ClipboardHistory::tick()
{
    m_now = bootTime();
    bool gone = false, left = false;
    for (int i = m_items.size() - 1; i >= (m_lapsed ? 1 : 0); --i) {
        if (!m_items.at(i).secret)
            continue;
        if (m_items.at(i).until > m_now) {
            left = true;
            continue;
        }
        gone = true;
        if (i == 0 && m_onClipboard)
            m_lapsed = true;
        else
            m_items.removeAt(i);
    }
    if (!left)
        m_tick.stop();
    emit ticked();
    if (gone)
        emit changed();
}

void ClipboardHistory::cleared()
{
    if (!m_onClipboard)
        return;
    m_items.removeFirst();
    m_onClipboard = m_lapsed = false;
    emit changed();
}

void ClipboardHistory::otherData()
{
    if (!m_onClipboard) {
        keepMark();   // the last process's secret isn't there any more
        return;
    }
    dropLapsed();
    m_onClipboard = false;
    dropOlder();
    emit changed();
}

void ClipboardHistory::keepMark()
{
    m_leftSecret = 0;
    const qint64 until = m_onClipboard ? m_items.first().until : 0;
    if (until == m_marked || markPath().isEmpty())
        return;
    QFile mark(markPath());
    m_marked = until;
    if (!until) {
        mark.remove();
    } else if (mark.open(QIODevice::WriteOnly)) {
        utimbuf copied;
        copied.actime = copied.modtime = time(nullptr) - (bootTime() + m_secretTime - until) / 1000;
        utime(QFile::encodeName(markPath()).constData(), &copied);
    }
}

void ClipboardHistory::clipboardChanged()
{
    const QMimeData *data = m_clipboard->mimeData();
    const QString text = data ? data->text() : QString();
    if (!text.isEmpty()) {
        const bool same = m_onClipboard && text == m_items.first().text;
        // The same again: another copy, a secret's time starts again; after
        // use() taken for Wayland's echo. The field doesn't make it a secret.
        if (!same || (m_items.first().secret && (!m_reused || m_lapsed)))
            copied(text, same || m_secretField || m_leftSecret);
        return;
    }
    // Emptied: no formats, or an empty text (Wayland sends both, in turn).
    const QStringList formats = data ? data->formats() : QStringList();
    for (const QString &format : formats) {
        if (!format.startsWith(QLatin1String("text/"))) {
            otherData();
            return;
        }
    }
    cleared();
}
