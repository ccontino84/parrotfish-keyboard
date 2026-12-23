// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Tells the clipboard history while the focused field is a password: what is
// copied there is a secret. Jolla keeps neighbouring layouts loaded, each with
// one of these: one that was loaded after the password was shown takes it for
// free text, so only the end of a password or a focus it saw, or of the input,
// says no.
import QtQuick 2.6

Item {
    id: secret

    property QtObject field: null     // active (MInputMethodQuick)
    property Item kind: null          // the layout's FieldKind
    property QtObject history: null   // secretField (ClipboardHistory)

    function _update() {
        history.secretField = field.active && kind.password
    }

    Component.onCompleted: if (kind && kind.password) _update()

    Connections {
        target: secret.kind
        onPasswordChanged: secret._update()
        onSettled: secret._update()   // the layout that saw the last password may be gone
    }
    Connections {
        target: secret.field
        onActiveChanged: if (secret.kind && (!secret.field.active || secret.kind.password)) secret._update()
    }
}
