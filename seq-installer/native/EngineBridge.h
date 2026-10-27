#pragma once
#include <QObject>
#include <QProcess>
#include <QVariantList>
#include <QVariantMap>

// The UI runs unprivileged. Only the packaged ISO worker can request elevation.
class EngineBridge final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool ready READ ready NOTIFY changed)
    Q_PROPERTY(bool running READ running NOTIFY changed)
    Q_PROPERTY(bool failed READ failed NOTIFY changed)
    Q_PROPERTY(bool completed READ completed NOTIFY changed)
    Q_PROPERTY(int stage READ stage NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
    Q_PROPERTY(QVariantList disks READ disks NOTIFY changed)
    Q_PROPERTY(QVariantMap hardware READ hardware NOTIFY changed)
public:
    explicit EngineBridge(QString root, QObject *parent = nullptr);
    bool ready() const { return m_ready; }
    bool running() const { return m_running; }
    bool failed() const { return m_failed; }
    bool completed() const { return m_completed; }
    int stage() const { return m_stage; }
    QString message() const { return m_message; }
    QVariantList disks() const { return m_disks; }
    QVariantMap hardware() const { return m_hardware; }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void shutdown();
    Q_INVOKABLE void restart();
    Q_INVOKABLE bool start(const QVariantMap &choices, const QString &password);
signals:
    void changed();
    void finished();
private:
    void readEvents();
    void fail(const QString &message);
    QProcess m_process;
    QString m_root;
    QByteArray m_buffer;
    QVariantList m_disks;
    QVariantMap m_hardware;
    QString m_message = "Checking the installer environment…";
    bool m_ready = false;
    bool m_running = false;
    bool m_failed = false;
    bool m_completed = false;
    bool m_installing = false;
    bool m_received = false;
    int m_stage = 0;
};
