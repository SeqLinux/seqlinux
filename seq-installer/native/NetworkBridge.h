#pragma once
#include <QObject>
#include <QProcess>
#include <QVariantMap>
#include <QJsonObject>

// Read-only state is event-driven; only explicit UI actions send network requests.
class NetworkBridge final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap state READ state NOTIFY changed)
public:
    explicit NetworkBridge(const QString &root, QObject *parent = nullptr);
    ~NetworkBridge() override;
    QVariantMap state() const { return m_state; }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void scan();
    Q_INVOKABLE void setWifi(bool enabled);
    Q_INVOKABLE void connectWifi(const QString &id, const QString &password);
    Q_INVOKABLE void disconnectWifi(const QString &id);
signals:
    void changed();
private:
    void send(const QJsonObject &request);
    void readEvents();
    void fail(const QString &message);
    QProcess m_process;
    QByteArray m_buffer;
    QVariantMap m_state{{"available", false}, {"busy", false}, {"hasWifi", false},
                        {"message", "Checking network…"}};
};
