// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include <QList>
#include <QObject>
#include <QTimer>
#include <QVariantList>

class QClipboard;

// The last texts copied, newest first, in memory only (the keyboard process
// sees every copy, also while it is hidden). A text copied from a password
// field (secretField) is a secret: its label is dots, and it goes a minute
// after the copy (from here only: the clipboard keeps it). While it is on the
// clipboard, it stays one when it is copied again elsewhere; later that is an
// entry of its own: a word's dots would tell that it is a password somewhere.
class ClipboardHistory : public QObject
{
    Q_OBJECT
    // The text on the clipboard now, on one line; dots for a secret; "": none.
    Q_PROPERTY(QString preview READ preview NOTIFY changed)
    // When preview goes, on now's clock; 0: it stays.
    Q_PROPERTY(qreal until READ until NOTIFY changed)
    // The other texts: [{ "id": a number that stays; "label", "until": as above }].
    Q_PROPERTY(QVariantList older READ older NOTIFY changed)
    // In ms, each second while there is a secret.
    Q_PROPERTY(qreal now READ now NOTIFY ticked)
    Q_PROPERTY(int secretTime READ secretTime CONSTANT)
    // The clipboard's text is an older one, put back by use().
    Q_PROPERTY(bool reused READ reused NOTIFY changed)
    // Off: only the text on the clipboard is kept.
    Q_PROPERTY(bool keepsOlder READ keepsOlder WRITE setKeepsOlder NOTIFY keepsOlderChanged)
    // The focused field is, or was during this focus, a password field.
    Q_PROPERTY(bool secretField READ secretField WRITE setSecretField NOTIFY secretFieldChanged)

public:
    static const int MaxItems = 10;
    static const int MaxLabel = 300;
    static const int SecretTime = 60000;

    // On the application's clipboard.
    explicit ClipboardHistory(QObject *parent = nullptr, int secretTime = SecretTime);

    QString preview() const;
    qreal until() const;
    QVariantList older() const;
    qreal now() const { return m_now; }
    int secretTime() const { return m_secretTime; }
    bool reused() const { return m_onClipboard && m_reused; }
    bool keepsOlder() const { return m_keepsOlder; }
    void setKeepsOlder(bool on);
    bool secretField() const { return m_secretField; }
    void setSecretField(bool on);

    // Puts an older text back on the clipboard; returns it.
    Q_INVOKABLE QString use(int id);
    Q_INVOKABLE void remove(int id);   // an older one
    // Drops everything, the clipboard too.
    Q_INVOKABLE void clear();

signals:
    void changed();
    void ticked();
    void keepsOlderChanged();
    void secretFieldChanged();

private:
    void clipboardChanged();
    // Whether the clipboard's text is a secret, for the next keyboard process,
    // which finds the text only: an empty file, nothing of the text, as old as
    // the copy.
    void keepMark();
    void tick();        // the time goes on: secrets past theirs go
    void dropLapsed();  // before another text or none is the clipboard's
    void copied(const QString &text, bool secret);
    void cleared();     // by an app: password managers clear what they copied
    void otherData();   // an image: the texts stay
    bool dropOlder();   // too many, or all while they aren't kept; whether any went

    int indexOf(int id) const;

    struct Item {
        QString text;
        bool secret;
        int id;
        qint64 until;   // a secret's end
    };
    QList<Item> m_items;
    int m_nextId = 1;
    bool m_onClipboard = false;   // m_items.first() is the clipboard's text
    // It is a secret past its time: kept, unseen, to know it when it is copied again.
    bool m_lapsed = false;
    bool m_reused = false;
    bool m_keepsOlder = true;
    bool m_secretField = false;
    qint64 m_marked = 0;       // the mark's secret's end; 0: no mark
    qint64 m_leftSecret = 0;   // as it was at the start: the first text's
    const int m_secretTime;
    qint64 m_now;
    QTimer m_tick;
    QClipboard *m_clipboard;
};
