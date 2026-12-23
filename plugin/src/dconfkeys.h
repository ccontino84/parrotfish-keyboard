// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

// GLib's headers first: Qt's "signals" macro breaks them. Include this first.
#include <dconf.h>

#include <QDateTime>
#include <QString>

// The typing languages (Languages).
const char *const LanguagesKey = "/apps/parrotfish-keyboard/languages";
// The keyboard watches it: dictionaries or the pinyin data were downloaded
// or deleted.
const char *const DictionariesChangedKey = "/apps/parrotfish-keyboard/dictionaries-changed";
// The keyboard watches it too: the learned data changed (a
// LearningStore change).
const char *const LearningChangedKey = "/apps/parrotfish-keyboard/learning-changed";

// "" if unset.
inline QString readDconfString(const char *key)
{
    DConfClient *client = dconf_client_new();
    GVariant *v = dconf_client_read(client, key);
    QString out;
    if (v && g_variant_is_of_type(v, G_VARIANT_TYPE_STRING))
        out = QString::fromUtf8(g_variant_get_string(v, nullptr));
    if (v)
        g_variant_unref(v);
    g_object_unref(client);
    return out;
}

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
