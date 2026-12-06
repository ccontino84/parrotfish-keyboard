// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

// GLib's headers first: Qt's "signals" macro breaks them. Include this first.
#include <dconf.h>

#include <QDateTime>
#include <QString>

// The keyboard watches it: dictionaries or the pinyin data were downloaded
// or deleted.
const char *const DictionariesChangedKey = "/apps/parrotfish-keyboard/dictionaries-changed";

inline void writeDconfString(const char *key, const QString &value)
{
    DConfClient *client = dconf_client_new();
    GError *error = nullptr;
    if (!dconf_client_write_sync(client, key, g_variant_new_string(value.toUtf8().constData()), nullptr, nullptr,
                                 &error)) {
        qWarning("parrotfish: %s not written: %s", key, error ? error->message : "?");
        g_clear_error(&error);
    }
    g_object_unref(client);
}

inline void tellKeyboardDictionariesChanged()
{
    writeDconfString(DictionariesChangedKey, QString::number(QDateTime::currentMSecsSinceEpoch()));
}
