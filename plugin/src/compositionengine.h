// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include <QAbstractListModel>
#include <QStringList>
#include <QVector>

class HelperProcess;

// Chinese pinyin for the CJK handler, through the helper parrotfish-cjk
// (cjk/helper/main.cpp): the letters typed, the reading shown, the
// candidates as a list model (roles text, whole), and the text to commit.
//
// Keys and picks wait for the helper's replies (a few milliseconds); pages
// and next words come later. The engine keeps the letters typed since the
// last commit, so that a restarted helper gets them again (a partial
// selection is lost then); while the helper can't answer (restarting after
// a crash, or given up), Space and the other commits give the letters as
// typed.
class CompositionEngine : public QAbstractListModel
{
    Q_OBJECT
    // The reading as shown, with the selected characters first.
    Q_PROPERTY(QString preedit READ preedit NOTIFY stateChanged)
    // Where the cursor is in it (UTF-16 units).
    Q_PROPERTY(int cursor READ cursor NOTIFY stateChanged)
    // Letters are being converted.
    Q_PROPERTY(bool composing READ composing NOTIFY stateChanged)
    // All the candidates (the model holds the pages fetched so far).
    Q_PROPERTY(int candidateCount READ candidateCount NOTIFY stateChanged)
    // The model shows next words after a commit, not candidates.
    Q_PROPERTY(bool predicting READ predicting NOTIFY stateChanged)
    // "" while it works; "nodata" (not downloaded) or "failed": the
    // handler types the letters as they are.
    Q_PROPERTY(QString problem READ problem NOTIFY problemChanged)
    Q_PROPERTY(bool learning READ learning WRITE setLearning NOTIFY learningChanged)
    // The debug file is there (~/.local/share/parrotfish-keyboard/debug).
    Q_PROPERTY(bool debug READ debug CONSTANT)

public:
    explicit CompositionEngine(QObject *parent = nullptr);
    ~CompositionEngine() override;

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString preedit() const { return m_preedit; }
    int cursor() const { return m_cursor; }
    bool composing() const { return !m_letters.isEmpty(); }
    int candidateCount() const { return m_count; }
    bool predicting() const { return m_predicting; }
    QString problem() const { return m_problem; }
    bool learning() const { return m_learning; }
    void setLearning(bool learning);
    bool debug() const { return m_debug; }
    // To the journal with the debug file on; no typed text.
    Q_INVOKABLE void log(const QString &message) const;

    // Starts the helper ahead of the first key (the layout became active).
    Q_INVOKABLE void prepare();
    Q_INVOKABLE void typeText(const QString &letters);
    Q_INVOKABLE void backspace();
    // A candidate (or a next word) of the model.
    Q_INVOKABLE void select(int index);
    // The first candidate, then `after` (Space: "", or a sign typed).
    Q_INVOKABLE void selectFirst(const QString &after);
    // The letters as typed, then `after`.
    Q_INVOKABLE void commitRaw(const QString &after);
    // The next page of candidates into the model.
    Q_INVOKABLE void fetchMore();
    // A new field: nothing pending, no previous words.
    Q_INVOKABLE void reset();
    Q_INVOKABLE void clearPredictions();
    // The settings changed the learning files: a running helper reads them
    // again (one that isn't running reads them when it starts).
    Q_INVOKABLE void reloadLearning();
    // The text before the cursor changed outside a composition (deleted,
    // pasted): no previous words for the ranking, no next words shown.
    Q_INVOKABLE void forgetContext();
    // Data was downloaded or deleted: if the pinyin data changed, the helper
    // starts again with it at the next key.
    Q_INVOKABLE void dataChanged();

signals:
    void stateChanged();
    void problemChanged();
    void learningChanged();
    void commit(const QString &text);

private:
    void sendState();
    void reply(quint32 seq, const QStringList &fields);
    void handle(const QStringList &fields, const QString &after);
    bool call(const QStringList &fields, const QString &after = QString());
    void writeGlyphsOnce();
    void setProblem(const QString &problem);
    void setItems(const QStringList &items, bool predicting, const QString &whole = QString());
    quint32 send(const QStringList &fields);
    void sendIfRunning(const QString &command);

    QString m_dataKey;   // the data the helper was started with
    HelperProcess *m_helper;
    QString m_letters;   // typed since the last commit
    int m_selections = 0;
    QString m_preedit;
    int m_cursor = 0;
    int m_count = 0;
    int m_pages = 0;
    bool m_predicting = false;
    QStringList m_items;
    QVector<bool> m_whole;   // parallel to m_items
    QString m_problem;
    bool m_learning = true;
    bool m_glyphsWritten = false;
    bool m_debug = false;
};
