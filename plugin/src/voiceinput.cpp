// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "voiceinput.h"

#include "helperprocess.h"
#include "voicepaths.h"

#include <QFileInfo>

namespace {

int idleSeconds()
{
    const int test = qEnvironmentVariableIntValue("PARROTFISH_VOICE_IDLE");
    return test > 0 ? test : 60;   // the model is large; loading it again takes seconds
}

} // namespace

VoiceInput::VoiceInput(QObject *parent)
    : QObject(parent),
      m_helper(new HelperProcess(VoicePaths::helper(), {VoicePaths::modelDir(), QString::number(idleSeconds())},
                                 QStringLiteral("voice.log"), this))
{
    m_helper->setRestartAfterCrash(false);   // the model is large: loaded again when needed
    connect(m_helper, &HelperProcess::started, this, [this] {
        if (!m_startWanted.isEmpty()) {
            m_recording = m_helper->request({m_startWanted});
            m_startWanted.clear();
        }
    });
    connect(m_helper, &HelperProcess::reply, this, [this](quint32 seq, const QStringList &fields) {
        if (seq == m_recording && !fields.isEmpty())
            handle(fields);
    });
    connect(m_helper, &HelperProcess::notice, this, [this](const QStringList &fields) {
        if (fields.value(0) == QStringLiteral("model"))
            model(fields.value(1));
    });
    connect(m_helper, &HelperProcess::exited, this, [this] {
        setReady(false);
        m_recording = 0;
        if (!m_startWanted.isEmpty() && m_helper->restartPending())
            return;   // the start goes out once it runs again
        abort(QStringLiteral("stopped"));
    });
    connect(m_helper, &HelperProcess::failed, this, [this](const QString &) {
        m_recording = 0;
        abort(QStringLiteral("stopped"));
    });
    refresh();
}

VoiceInput::~VoiceInput() = default;

void VoiceInput::refresh()
{
    const bool available = QFileInfo(VoicePaths::helper()).isExecutable() && VoicePaths::modelReady();
    if (available == m_available)
        return;
    m_available = available;
    m_modelFailed = false;
    emit availableChanged();
}

// Starts a recording now, or once the helper is ready.
bool VoiceInput::begin(const QString &command)
{
    if (!m_available)
        return false;
    m_recording = m_helper->request({command});
    if (m_recording == 0) {
        if (m_helper->hasFailed())
            return false;
        m_startWanted = command;
    }
    return true;
}

void VoiceInput::send(const QString &command)
{
    if (m_helper->isReady())
        m_helper->request({command});
}

void VoiceInput::prepare()
{
    if (m_available)
        m_helper->prepare();
}

void VoiceInput::start()
{
    if (m_state == QStringLiteral("finishing") && m_pausing) {
        m_resumeWanted = true;
        return;
    }
    const bool resume = m_state == QStringLiteral("paused");
    if (m_state != QStringLiteral("off") && !resume)
        return;
    if (m_modelFailed) {
        emit failed(QStringLiteral("model"));
        return;
    }
    if (!begin(resume ? QStringLiteral("continue") : QStringLiteral("start"))) {
        if (m_available)
            emit failed(QStringLiteral("stopped"));
        return;
    }
    if (!resume)
        m_text.clear();
    m_text.startRecording();
    emit textChanged();
    setState(QStringLiteral("listening"));
}

void VoiceInput::stop()
{
    m_resumeWanted = false;
    m_undoWanted = false;
    if (m_state == QStringLiteral("paused")) {
        setState(QStringLiteral("off"));
        emit finished(text());
        return;
    }
    if (m_state == QStringLiteral("finishing") && m_pausing) {
        m_pausing = false;   // finishes instead
        return;
    }
    if (m_state == QStringLiteral("listening"))
        finishRecording();
}

void VoiceInput::pause()
{
    m_resumeWanted = false;
    if (m_state == QStringLiteral("listening")) {
        m_pausing = true;
        finishRecording();
    } else if (m_state == QStringLiteral("finishing")) {
        m_pausing = true;
    }
}

void VoiceInput::finishRecording()
{
    setState(QStringLiteral("finishing"));
    if (!m_startWanted.isEmpty()) {   // the helper never started recording
        m_startWanted.clear();
        endFinishing();
        return;
    }
    send(QStringLiteral("stop"));
}

// The recording ends early: an error, the model, the helper gone.
void VoiceInput::abort(const QString &reason)
{
    m_startWanted.clear();
    if (m_pausing) {
        endFinishing();
    } else if (m_state != QStringLiteral("off") && m_state != QStringLiteral("paused")) {
        setState(QStringLiteral("off"));
        emit failed(reason);
    }
}

// The helper has sent the last phrase.
void VoiceInput::endFinishing()
{
    m_text.commitOpen();
    emit textChanged();
    if (m_pausing) {
        m_pausing = false;
        setState(QStringLiteral("paused"));
        if (m_undoWanted) {
            m_undoWanted = false;
            undo();
        }
        if (m_resumeWanted) {
            m_resumeWanted = false;
            start();
        }
        return;
    }
    m_text.clearSelection();
    setState(QStringLiteral("off"));
    emit finished(text());
}

void VoiceInput::cancel()
{
    m_pausing = false;
    m_resumeWanted = false;
    m_undoWanted = false;
    if (m_state == QStringLiteral("off"))
        return;
    if (m_state != QStringLiteral("paused"))
        send(QStringLiteral("cancel"));
    m_startWanted.clear();
    m_recording = 0;   // its late events are dropped
    setState(QStringLiteral("off"));
    m_text.clear();
    emit textChanged();
}

void VoiceInput::undo()
{
    if (m_state == QStringLiteral("finishing") && m_pausing) {
        m_undoWanted = true;   // the open phrase becomes fixed first
        return;
    }
    if (m_state != QStringLiteral("listening") && m_state != QStringLiteral("paused"))
        return;
    if (m_text.undo())
        emit textChanged();
}

void VoiceInput::select(int from, int to)
{
    m_text.select(from, to);
    emit textChanged();
}

void VoiceInput::clearSelection()
{
    if (m_text.clearSelection())
        emit textChanged();
}

void VoiceInput::deleteSelection()
{
    if (m_text.deleteSelection())
        emit textChanged();
}

void VoiceInput::handle(const QStringList &fields)
{
    const QString &word = fields.at(0);
    if (word == QStringLiteral("level")) {
        m_level = fields.value(1).toDouble();
        emit levelChanged();
    } else if (word == QStringLiteral("fixed") || word == QStringLiteral("open")) {
        if (m_state == QStringLiteral("off") || m_state == QStringLiteral("paused"))
            return;
        const int phrase = fields.value(1).toInt();
        if (word == QStringLiteral("fixed"))
            m_text.fixed(phrase, fields.value(2));
        else
            m_text.open(phrase, fields.value(2));
        emit textChanged();
    } else if (word == QStringLiteral("final") || word == QStringLiteral("idle")) {
        // final repeats this recording's text; the edits are only here.
        if (m_state == QStringLiteral("finishing"))
            endFinishing();
    } else if (word == QStringLiteral("error")) {
        abort(fields.mid(1).join(QLatin1Char(' ')));
    }
}

// The helper's model: loading, ready or failed.
void VoiceInput::model(const QString &state)
{
    setReady(state == QStringLiteral("ready"));
    if (state != QStringLiteral("failed"))
        return;
    m_modelFailed = true;
    if (m_recording) {
        send(QStringLiteral("cancel"));   // it would record with nothing to decode
        m_recording = 0;
    }
    abort(QStringLiteral("model"));
}

void VoiceInput::setState(const QString &state)
{
    if (m_state == state)
        return;
    m_state = state;
    if (state != QStringLiteral("listening")) {
        m_level = 0;
        emit levelChanged();
    }
    emit stateChanged();
}

void VoiceInput::setReady(bool ready)
{
    if (m_ready == ready)
        return;
    m_ready = ready;
    emit readyChanged();
}
