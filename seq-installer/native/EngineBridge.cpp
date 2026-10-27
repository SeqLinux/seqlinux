#include "EngineBridge.h"
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>
#include <QCoreApplication>

EngineBridge::EngineBridge(QString root, QObject *parent) : QObject(parent), m_root(std::move(root)) {
    connect(&m_process, &QProcess::readyReadStandardOutput, this, &EngineBridge::readEvents);
    connect(&m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            fail("Cannot start the installer worker: " + m_process.errorString());
    });
    connect(&m_process, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        readEvents();
        m_running = false;
        if (!m_failed && (code != 0 || status != QProcess::NormalExit || !m_received
                          || (m_installing && !m_completed)))
            fail("The installation worker exited without a verified success. Authorization may have been cancelled.");
        emit changed();
    });
    QTimer::singleShot(0, this, &EngineBridge::refresh);
}

void EngineBridge::fail(const QString &message) {
    m_failed = true;
    m_ready = false;
    m_running = false;
    m_message = message;
    emit changed();
}

void EngineBridge::refresh() {
    if (m_process.state() != QProcess::NotRunning || m_installing)
        return;
    m_ready = false;
    m_failed = false;
    m_received = false;
    m_buffer.clear();
    // Metadata inspection needs block-device access, but accepts no UI input.
    m_process.start("/usr/bin/pkexec", {"/usr/libexec/seq-installer-inspect"});
}

void EngineBridge::shutdown() {
    // The unprivileged ISO launcher interprets this exit code only on explicit request.
    if (!m_running && m_process.state() == QProcess::NotRunning)
        QCoreApplication::exit(10);
}

void EngineBridge::restart() {
    if (m_completed && !m_running && m_process.state() == QProcess::NotRunning)
        QCoreApplication::exit(11);
}

bool EngineBridge::start(const QVariantMap &choices, const QString &password) {
    if (!m_ready || m_process.state() != QProcess::NotRunning || m_installing || password.isEmpty())
        return false;
    m_installing = true;
    m_running = true;
    m_ready = false;
    m_received = false;
    m_buffer.clear();
    m_message = "Waiting for administrative authorization…";
    // The elevated path is fixed, never taken from the GUI's --root argument.
    m_process.start("/usr/bin/pkexec", {"/usr/libexec/seq-installer-worker"});
    QByteArray payload = QJsonDocument(QJsonObject{{"choices", QJsonObject::fromVariantMap(choices)},
                                                  {"password", password}}).toJson(QJsonDocument::Compact);
    m_process.write(payload);
    m_process.closeWriteChannel();
    payload.fill('\0');
    emit changed();
    return true;
}

void EngineBridge::readEvents() {
    m_buffer += m_process.readAllStandardOutput();
    // Never echo arbitrary worker output or a request containing credentials.
    if (m_buffer.size() > 1024 * 1024) {
        m_buffer.clear();
        fail("The installer worker exceeded the response limit.");
        return;
    }
    while (m_buffer.contains('\n')) {
        const int end = m_buffer.indexOf('\n');
        QJsonParseError error;
        const auto document = QJsonDocument::fromJson(m_buffer.left(end), &error);
        m_buffer.remove(0, end + 1);
        if (error.error != QJsonParseError::NoError || !document.isObject()) {
            fail("Invalid response from the installer worker.");
            return;
        }
        m_received = true;
        const auto event = document.object();
        const auto type = event.value("event").toString();
        if (type == "inspection" && !m_installing) {
            m_ready = event.value("ready").toBool();
            m_disks = event.value("disks").toArray().toVariantList();
            m_hardware = event.value("environment").toObject().toVariantMap();
            QStringList errors;
            for (const auto &value : event.value("errors").toArray())
                errors << value.toString();
            m_message = m_ready ? "Ready to install. Internet is required."
                                : errors.join('\n');
        } else if (type == "stage" && m_installing) {
            m_stage = event.value("stage").toInt();
            m_message = event.value("message").toString();
        } else if (type == "finished" && m_installing) {
            m_completed = true;
            m_running = false;
            m_message = event.value("message").toString();
            emit finished();
        } else if (type == "error") {
            fail(event.value("message").toString());
        } else {
            fail("Unexpected installer protocol event.");
        }
        emit changed();
    }
}
