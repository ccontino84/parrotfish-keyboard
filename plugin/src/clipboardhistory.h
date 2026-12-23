// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QList>
#include <QObject>
#include <QVariantList>

class QClipboard;

// The last texts copied, newest first, in memory only (the keyboard process
// sees every copy, also while it is hidden). A text copied from a password
// field (secretField) is a secret: its label is dots, and it stays one when
// it is copied again elsewhere.
class ClipboardHistory : public QObject
{
    Q_OBJECT
    // The text on the clipboard now, on one line; dots for a secret; "": none.
    Q_PROPERTY(QString preview READ preview NOTIFY changed)
    // The other texts: [{ "id": a number that stays; "label": as preview }].
    Q_PROPERTY(QVariantList older READ older NOTIFY changed)
    // The clipboard's text is an older one, put back by use().
    Q_PROPERTY(bool reused READ reused NOTIFY changed)
    // The focused field is, or was during this focus, a password field.
    Q_PROPERTY(bool secretField READ secretField WRITE setSecretField NOTIFY secretFieldChanged)

public:
    static const int MaxItems = 10;
    static const int MaxLabel = 300;

    // On the application's clipboard.
    explicit ClipboardHistory(QObject *parent = nullptr);

    QString preview() const;
    QVariantList older() const;
    bool reused() const { return m_onClipboard && m_reused; }
    bool secretField() const { return m_secretField; }
    void setSecretField(bool on);

    // Puts an older text back on the clipboard; returns it.
    Q_INVOKABLE QString use(int id);
    Q_INVOKABLE void remove(int id);   // an older one
    // Drops everything, the clipboard too.
    Q_INVOKABLE void clear();

signals:
    void changed();
    void secretFieldChanged();

private:
    void clipboardChanged();
    // Whether the clipboard's text is a secret, for the next keyboard process,
    // which finds the text only: an empty file, nothing of the text.
    void keepMark();
    void copied(const QString &text, bool secret);
    void cleared();     // by an app: password managers clear what they copied
    void otherData();   // an image: the texts stay

    int indexOf(int id) const;

    struct Item {
        QString text;
        bool secret;
        int id;
    };
    QList<Item> m_items;
    int m_nextId = 1;
    bool m_onClipboard = false;   // m_items.first() is the clipboard's text
    bool m_reused = false;
    bool m_secretField = false;
    bool m_marked = false;       // the mark is there
    bool m_leftSecret = false;   // it was at the start: the first text is one
    QClipboard *m_clipboard;
};
