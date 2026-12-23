#pragma once
#include <QObject>
#include <QNetworkAccessManager>
#include <QProcess>
#include <QTimer>

// A separate read-only process can inspect a failed job without restarting it.
class DiagnosticsBridge final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString text READ text NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QString savedPath READ savedPath NOTIFY changed)
    Q_PROPERTY(bool sending READ sending NOTIFY reportChanged)
    Q_PROPERTY(QString reportStatus READ reportStatus NOTIFY reportChanged)
    Q_PROPERTY(QString reportId READ reportId NOTIFY reportChanged)
public:
    explicit DiagnosticsBridge(QObject *parent = nullptr);
    bool busy() const { return m_process.state() != QProcess::NotRunning; }
    QString text() const { return m_text; }
    QString status() const { return m_status; }
    QString savedPath() const { return m_savedPath; }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void save();
    bool sending() const { return m_sending; }
    QString reportStatus() const { return m_reportStatus; }
    QString reportId() const { return m_reportId; }
    Q_INVOKABLE QString report(bool failed, const QString &desktop, int stage, bool includeLog) const;
    Q_INVOKABLE void sendReport(const QString &preview);
    Q_INVOKABLE void resetReport();
    Q_INVOKABLE void saveReport(const QString &preview);
signals:
    void reportChanged();
    void changed();
private:
    void saveText(const QString &text);
    QNetworkAccessManager m_network;
    bool m_sending = false;
    QString m_reportStatus;
    QString m_reportId;
    QProcess m_process;
    QTimer m_timeout;
    QByteArray m_buffer;
    QString m_text;
    QString m_status = "Open diagnostics to read the installation logs.";
    QString m_savedPath;
    bool m_invalid = false;
};
