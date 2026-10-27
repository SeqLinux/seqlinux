#pragma once
#include <QObject>
#include <QProcess>
#include <QTimer>

// A separate read-only process can inspect a failed job without restarting it.
class DiagnosticsBridge final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString text READ text NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QString savedPath READ savedPath NOTIFY changed)
public:
    explicit DiagnosticsBridge(QObject *parent = nullptr);
    bool busy() const { return m_process.state() != QProcess::NotRunning; }
    QString text() const { return m_text; }
    QString status() const { return m_status; }
    QString savedPath() const { return m_savedPath; }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void save();
signals:
    void changed();
private:
    QProcess m_process;
    QTimer m_timeout;
    QByteArray m_buffer;
    QString m_text;
    QString m_status = "Open diagnostics to read the installation logs.";
    QString m_savedPath;
    bool m_invalid = false;
};
