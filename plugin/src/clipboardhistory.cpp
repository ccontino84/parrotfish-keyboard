// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "clipboardhistory.h"

#include <QClipboard>
#include <QFile>
#include <QGuiApplication>
#include <QMimeData>
#include <QVariantMap>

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

} // namespace

ClipboardHistory::ClipboardHistory(QObject *parent)
    : QObject(parent)
    , m_clipboard(QGuiApplication::clipboard())
{
    m_marked = m_leftSecret = !markPath().isEmpty() && QFile::exists(markPath());
    connect(this, &ClipboardHistory::changed, this, &ClipboardHistory::keepMark);
    connect(m_clipboard, &QClipboard::dataChanged, this, &ClipboardHistory::clipboardChanged);
    clipboardChanged();
}

QString ClipboardHistory::preview() const
{
    return m_onClipboard ? label(m_items.first().text, m_items.first().secret) : QString();
}

QVariantList ClipboardHistory::older() const
{
    QVariantList out;
    for (int i = m_onClipboard ? 1 : 0; i < m_items.size(); ++i) {
        QVariantMap entry;
        entry.insert(QStringLiteral("id"), m_items.at(i).id);
        entry.insert(QStringLiteral("label"), label(m_items.at(i).text, m_items.at(i).secret));
        out << entry;
    }
    return out;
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
    if (index < 0)
        return QString();
    m_items.move(index, 0);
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
    m_onClipboard = false;
    emit changed();
    m_clipboard->clear();
}

void ClipboardHistory::copied(const QString &text, bool secret)
{
    for (int i = 0; i < m_items.size(); ++i) {
        if (m_items.at(i).text == text) {
            secret = secret || m_items.at(i).secret;
            m_items.removeAt(i);
            break;
        }
    }
    m_items.prepend({ text, secret, m_nextId++ });
    while (m_items.size() > MaxItems)
        m_items.removeLast();
    m_onClipboard = true;
    m_reused = false;
    emit changed();
}

void ClipboardHistory::cleared()
{
    if (!m_onClipboard)
        return;
    m_items.removeFirst();
    m_onClipboard = false;
    emit changed();
}

void ClipboardHistory::otherData()
{
    if (!m_onClipboard)
        return;
    m_onClipboard = false;
    emit changed();
}

void ClipboardHistory::keepMark()
{
    m_leftSecret = false;
    const bool secret = m_onClipboard && m_items.first().secret;
    if (secret == m_marked || markPath().isEmpty())
        return;
    QFile mark(markPath());
    m_marked = secret ? mark.open(QIODevice::WriteOnly) : !mark.remove();
}

void ClipboardHistory::clipboardChanged()
{
    const QMimeData *data = m_clipboard->mimeData();
    const QString text = data ? data->text() : QString();
    if (!text.isEmpty()) {
        // Wayland repeats a change: no new copy, not made secret by the field.
        if (!m_onClipboard || text != m_items.first().text)
            copied(text, m_secretField || m_leftSecret);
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
