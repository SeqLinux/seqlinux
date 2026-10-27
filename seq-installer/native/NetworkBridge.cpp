#include "NetworkBridge.h"
#include <QJsonDocument>
#include <QJsonObject>
#include <QDebug>

NetworkBridge::NetworkBridge(const QString &root, QObject *parent) : QObject(parent) {
    connect(&m_process, &QProcess::readyReadStandardOutput, this, &NetworkBridge::readEvents);
    connect(&m_process, &QProcess::readyReadStandardError, this, [this] {
        // The helper logs error domain/code only, never credentials or requests.
        const auto output = m_process.readAllStandardError().trimmed();
        if (!output.isEmpty()) qWarning().noquote() << output;
    });
    connect(&m_process, &QProcess::errorOccurred, this, [this] {
        fail("The network service could not start. Open diagnostics for details.");
    });
    connect(&m_process, &QProcess::finished, this, [this] {
        readEvents();
        fail("The network service stopped. Reopen the installer to retry.");
    });
    m_process.start("/usr/bin/python3", {"-I", root + "/network/main.py"});
}

NetworkBridge::~NetworkBridge() {
    if (m_process.state() == QProcess::NotRunning) return;
    m_process.closeWriteChannel();
    if (!m_process.waitForFinished(1000)) {
        m_process.terminate();
        if (!m_process.waitForFinished(1000)) m_process.kill();
    }
}

void NetworkBridge::fail(const QString &message) {
    m_state["available"] = false;
    m_state["busy"] = false;
    m_state["message"] = message;
    emit changed();
}

void NetworkBridge::send(const QJsonObject &request) {
    if (m_process.state() != QProcess::Running) return;
    QByteArray payload = QJsonDocument(request).toJson(QJsonDocument::Compact) + '\n';
    m_process.write(payload);
    payload.fill('\0');
}

void NetworkBridge::refresh() { send({{"action", "refresh"}}); }
void NetworkBridge::scan() { send({{"action", "scan"}}); }
void NetworkBridge::setWifi(bool enabled) { send({{"action", "wifi"}, {"enabled", enabled}}); }
void NetworkBridge::connectWifi(const QString &id, const QString &password) {
    send({{"action", "connect"}, {"id", id}, {"password", password}});
}
void NetworkBridge::disconnectWifi(const QString &id) { send({{"action", "disconnect"}, {"id", id}}); }

void NetworkBridge::readEvents() {
    m_buffer += m_process.readAllStandardOutput();
    if (m_buffer.size() > 1024 * 1024) {
        m_buffer.clear();
        fail("The network service exceeded the response limit.");
        m_process.terminate();
        return;
    }
    while (m_buffer.contains('\n')) {
        const auto end = m_buffer.indexOf('\n');
        QJsonParseError error;
        const auto document = QJsonDocument::fromJson(m_buffer.left(end), &error);
        m_buffer.remove(0, end + 1);
        if (error.error != QJsonParseError::NoError || !document.isObject()) {
            fail("Invalid network service response.");
            return;
        }
        const auto event = document.object();
        if (event.value("event").toString() == "state") m_state = event.toVariantMap();
        else if (event.value("event").toString() == "error") fail(event.value("message").toString());
        else { fail("Unknown network service response."); return; }
        emit changed();
    }
}
