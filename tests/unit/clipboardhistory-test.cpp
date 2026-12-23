// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// ClipboardHistory on Qt's in-process clipboard (offscreen platform):
// secrets, repeated changes, an app clearing the clipboard, the older texts.

#include "clipboardhistory.h"

#include <QClipboard>
#include <QDir>
#include <QGuiApplication>
#include <QMimeData>
#include <QTemporaryDir>
#include <cstdio>

namespace {

int failures = 0;

void check(const QString &got, const QString &want, const char *what)
{
    if (got != want) {
        ++failures;
        std::printf("FAIL %s: \"%s\", expected \"%s\"\n", what, qPrintable(got), qPrintable(want));
    }
}

QString older(const ClipboardHistory &h)
{
    QStringList out;
    for (const QVariant &entry : h.older())
        out << entry.toMap().value(QStringLiteral("label")).toString();
    return out.join(QLatin1Char('|'));
}

int idAt(const ClipboardHistory &h, int index)
{
    return h.older().value(index).toMap().value(QStringLiteral("id"), -1).toInt();
}

void check(bool ok, const char *what)
{
    check(QLatin1String(ok ? "yes" : "no"), QStringLiteral("yes"), what);
}

const QString dots = QString(8, QChar(0x2022));

} // namespace

int main(int argc, char **argv)
{
    qputenv("QT_QPA_PLATFORM", "offscreen");
    const QTemporaryDir runtime;
    qputenv("XDG_RUNTIME_DIR", QFile::encodeName(runtime.path()));
    QGuiApplication app(argc, argv);
    QClipboard *clipboard = QGuiApplication::clipboard();
    clipboard->setText(QStringLiteral("before"));

    ClipboardHistory h;
    check(h.preview(), QStringLiteral("before"), "the clipboard's text when it starts");
    clipboard->setText(QStringLiteral("one\ntwo\tthree"));
    check(h.preview(), QStringLiteral("one two three"), "on one line");
    clipboard->setText(QString(1000, QLatin1Char('a')));
    check(h.preview(), QString(ClipboardHistory::MaxLabel, QLatin1Char('a')), "a long text's label is cut");

    h.setSecretField(true);
    clipboard->setText(QStringLiteral("hunter2"));
    check(h.preview(), dots, "copied from a password field");
    check(ClipboardHistory().preview(), dots, "the keyboard started again");
    h.setSecretField(false);
    check(h.preview(), dots, "still dots after the field");
    clipboard->setText(QStringLiteral("other"));
    check(h.preview(), QStringLiteral("other"), "a plain text after it");
    check(ClipboardHistory().preview(), QStringLiteral("other"), "started again with a plain text");
    clipboard->setText(QStringLiteral("hunter2"));
    check(h.preview(), dots, "the secret copied again elsewhere");
    {
        ClipboardHistory again;
        check(again.preview(), dots, "started again once more");
        clipboard->setText(QStringLiteral("next"));
        check(again.preview(), QStringLiteral("next"), "only the first text after it");
        clipboard->setText(QStringLiteral("hunter2"));
    }
    for (const QFileInfo &file : QDir(runtime.path()).entryInfoList(QDir::Files))
        check(file.size() == 0, "nothing of the text in the mark");

    clipboard->setText(QStringLiteral("other"));
    h.setSecretField(true);
    clipboard->setText(QStringLiteral("other"));
    h.setSecretField(false);
    check(h.preview(), QStringLiteral("other"), "a repeated change in a password field: no copy from it");

    clipboard->clear();
    check(h.preview(), QString(), "cleared");
    clipboard->setText(QStringLiteral("x"));
    QMimeData *empty = new QMimeData;
    empty->setText(QString());
    clipboard->setMimeData(empty);
    check(h.preview(), QString(), "cleared with an empty text");
    clipboard->setText(QStringLiteral("x"));
    QMimeData *image = new QMimeData;
    image->setData(QStringLiteral("image/png"), QByteArray("png"));
    clipboard->setMimeData(image);
    check(h.preview(), QString(), "an image");

    // The older texts.
    h.clear();
    check(h.preview() + older(h) + clipboard->text(), QString(), "clear all");
    for (const char *text : { "one", "two", "three", "one" })
        clipboard->setText(QLatin1String(text));
    check(older(h), QStringLiteral("three|two"), "newest first, each once, without the clipboard's");
    h.setSecretField(true);
    clipboard->setText(QStringLiteral("hunter2"));
    clipboard->clear();
    check(older(h), QStringLiteral("one|three|two"), "a text goes when its app clears it");
    clipboard->setText(QStringLiteral("hunter2"));
    h.setSecretField(false);
    clipboard->setText(QStringLiteral("four"));
    check(older(h), dots + QStringLiteral("|one|three|two"), "a secret among the older ones");

    check(h.use(idAt(h, 0)), QStringLiteral("hunter2"), "use a secret");
    check(clipboard->text(), QStringLiteral("hunter2"), "use: on the clipboard");
    check(h.preview(), dots, "use: still a secret");
    check(older(h), QStringLiteral("four|one|three|two"), "use: the last one is an older one now");
    check(h.reused(), "reused");
    h.setSecretField(true);
    h.use(idAt(h, 0));
    h.setSecretField(false);
    check(h.preview(), QStringLiteral("four"), "used in a password field: not made a secret");
    clipboard->setText(QStringLiteral("five"));
    check(!h.reused(), "not reused after another copy");

    h.remove(idAt(h, 1));
    check(older(h), QStringLiteral("four|one|three|two"), "remove");
    check(h.preview(), QStringLiteral("five"), "remove leaves the clipboard");
    h.remove(9999);
    check(h.use(9999), QString(), "an unknown id");
    check(older(h), QStringLiteral("four|one|three|two"), "an unknown id changes nothing");
    clipboard->clear();
    h.use(idAt(h, 0));
    clipboard->clear();
    check(older(h), QStringLiteral("one|three|two"), "a used one goes too when cleared");

    for (int i = 0; i < ClipboardHistory::MaxItems + 3; ++i)
        clipboard->setText(QString::number(i));
    check(h.older().size() == ClipboardHistory::MaxItems - 1 && older(h).startsWith(QStringLiteral("11|10")),
          "only the newest are kept");

    std::printf(failures ? "%d failures\n" : "all passed\n", failures);
    return failures ? 1 : 0;
}
