// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// ClipboardHistory on Qt's in-process clipboard (offscreen platform):
// secrets, repeated changes, an app clearing the clipboard, the older texts.

#include "clipboardhistory.h"

#include <QClipboard>
#include <QDir>
#include <QEventLoop>
#include <QGuiApplication>
#include <QMimeData>
#include <QTemporaryDir>
#include <QTimer>
#include <cstdio>
#include <utime.h>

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

void wait(int ms)
{
    QEventLoop loop;
    QTimer::singleShot(ms, &loop, SLOT(quit()));
    loop.exec();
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

    {
        // Alone: each history writes the mark.
        ClipboardHistory first;
        first.setSecretField(true);
        clipboard->setText(QStringLiteral("hunter2"));
        first.setSecretField(false);
        clipboard->setText(QStringLiteral("before"));
        wait(2100);
        first.use(idAt(first, 0));
        const ClipboardHistory next;
        check(next.preview(), dots, "started again with a used secret");
        check(next.until() - next.now() < 59000, "its time counts from the copy");
        clipboard->setText(QStringLiteral("before"));
    }

    {
        const QString mark = runtime.path() + QStringLiteral("/parrotfish-clipboard-secret");
        const auto image = [&] {
            QMimeData *data = new QMimeData;
            data->setData(QStringLiteral("image/png"), QByteArray("png"));
            clipboard->setMimeData(data);
        };
        image();
        QFile left(mark);
        left.open(QIODevice::WriteOnly);
        utimbuf copied;
        copied.actime = copied.modtime = time(nullptr) - 90;
        utime(QFile::encodeName(mark).constData(), &copied);
        ClipboardHistory next;
        check(!QFile::exists(mark), "started again with an image: no secret there");
        clipboard->setText(QStringLiteral("before"));
        check(next.preview(), QStringLiteral("before"), "then a plain text");
    }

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
    check(h.preview(), QStringLiteral("hunter2"), "the same text copied later elsewhere: a plain one");
    check(older(h).startsWith(QStringLiteral("other|") + dots), "beside the secret");
    clipboard->setText(QStringLiteral("other"));
    h.setSecretField(true);
    clipboard->setText(QStringLiteral("hunter2"));
    h.setSecretField(false);
    check(h.preview(), dots, "copied from the password field again");
    check(older(h).startsWith(QStringLiteral("other|hunter2|a")), "one secret; the plain one stays as it was");
    clipboard->setText(QStringLiteral("hunter2"));
    check(h.preview(), dots, "still on the clipboard, copied again: a secret");
    check(h.use(idAt(h, 1)), QStringLiteral("hunter2"), "use the plain one");
    check(h.preview(), QStringLiteral("hunter2"), "used: still plain");
    check(older(h).startsWith(dots + QStringLiteral("|other|")), "used: the secret is an older one");
    check(ClipboardHistory().preview(), QStringLiteral("hunter2"), "started again with the plain one");
    h.use(idAt(h, 0));
    check(h.preview(), dots, "the secret used");
    {
        ClipboardHistory again;
        check(again.preview(), dots, "started again once more");
        clipboard->setText(QStringLiteral("next"));
        check(again.preview(), QStringLiteral("next"), "only the first text after it");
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

    // A secret's time.
    h.clear();
    {
        const QString mark = runtime.path() + QStringLiteral("/parrotfish-clipboard-secret");
        ClipboardHistory t(nullptr, 600);
        const auto copySecret = [&](const char *text) {
            t.setSecretField(true);
            clipboard->setText(QLatin1String(text));
            t.setSecretField(false);
        };
        clipboard->setText(QStringLiteral("plain"));
        check(t.until() == 0, "a plain text has no end");
        copySecret("old");
        copySecret("pw");
        check(t.until() > t.now() && t.until() <= t.now() + t.secretTime(), "a secret has one");
        check(older(t), dots + QStringLiteral("|plain"), "secrets before their end");
        wait(400);
        clipboard->setText(QStringLiteral("pw"));
        wait(400);
        check(older(t), QStringLiteral("plain"), "an older secret goes");
        check(t.preview(), dots, "copied again: its time starts again");
        wait(900);
        check(t.preview(), QString(), "the clipboard's goes");
        check(t.until() == 0, "with its end");
        check(clipboard->text(), QStringLiteral("pw"), "the clipboard itself keeps it");
        check(older(t), QStringLiteral("plain"), "a plain text stays");
        check(QFile::exists(mark), "the mark stays with the clipboard's text");

        clipboard->setText(QStringLiteral("pw"));
        check(t.preview(), dots, "copied again after its end: again a secret");
        wait(1300);
        clipboard->setText(QStringLiteral("next"));
        check(older(t), QStringLiteral("plain"), "after its end, another text: not among the older");
        check(!QFile::exists(mark), "no mark for a plain text");

        copySecret("pw");
        clipboard->setText(QStringLiteral("next"));
        const qreal end = t.older().value(0).toMap().value(QStringLiteral("until")).toReal();
        wait(100);
        t.use(idAt(t, 0));
        check(t.until() == end, "used: the same end");
        wait(1300);
        check(t.preview(), QString(), "used, then gone");
        t.use(idAt(t, 0));
        check(older(t), QStringLiteral("plain"), "another used after its end");

        copySecret("pw");
        wait(1300);
        QMimeData *picture = new QMimeData;
        picture->setData(QStringLiteral("image/png"), QByteArray("png"));
        clipboard->setMimeData(picture);
        check(older(t), QStringLiteral("next|plain"), "after its end, an image");
        copySecret("pw");
        wait(1300);
        clipboard->clear();
        check(t.preview() + older(t), QStringLiteral("next|plain"), "after its end, cleared");
        clipboard->setText(QStringLiteral("more"));
        check(older(t), QStringLiteral("next|plain"), "then another text: the older ones stay");

        // The next keyboard process: the time counts from the copy.
        copySecret("pw");
        utimbuf copied;
        copied.actime = copied.modtime = time(nullptr) - 40;
        utime(QFile::encodeName(mark).constData(), &copied);
        ClipboardHistory soon;
        check(soon.preview(), dots, "started again before its end");
        check(soon.until() - soon.now() > 15000 && soon.until() - soon.now() <= 20000, "the time left goes on");
        copied.actime = copied.modtime = time(nullptr) - 90;
        utime(QFile::encodeName(mark).constData(), &copied);
        ClipboardHistory late;
        check(late.preview() + older(late), QString(), "started again after its end: not in clear");
        check(QFile::exists(mark), "and the mark stays");
        clipboard->setText(QStringLiteral("pw"));
        check(late.preview(), dots, "copied again there");
        check(late.until() - late.now() > 59000, "with all its time");
    }

    {
        // The history switched off: the clipboard's text alone.
        ClipboardHistory off;
        clipboard->setText(QStringLiteral("one"));
        clipboard->setText(QStringLiteral("two"));
        check(older(off).startsWith(QStringLiteral("one")), "on: the older one is there");
        off.setKeepsOlder(false);
        check(off.preview(), QStringLiteral("two"), "switched off: the clipboard's text stays");
        check(older(off), QString(), "the older ones go");
        clipboard->setText(QStringLiteral("three"));
        check(off.preview() + older(off), QStringLiteral("three"), "a copy replaces the one before");
        off.setSecretField(true);
        clipboard->setText(QStringLiteral("hunter2"));
        off.setSecretField(false);
        check(off.preview(), dots, "a password: still dots");
        check(off.until() > off.now(), "with its time");
        QMimeData *image = new QMimeData;
        image->setData(QStringLiteral("image/png"), QByteArray("png"));
        clipboard->setMimeData(image);
        check(off.preview() + older(off), QString(), "an image: no text kept");
        off.setKeepsOlder(true);
        check(older(off), QString(), "switched on: starts empty");
        clipboard->setText(QStringLiteral("four"));
        clipboard->setText(QStringLiteral("five"));
        check(older(off), QStringLiteral("four"), "and keeps again");
    }

    std::printf(failures ? "%d failures\n" : "all passed\n", failures);
    return failures ? 1 : 0;
}
