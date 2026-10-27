#include "DiagnosticsBridge.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>

DiagnosticsBridge::DiagnosticsBridge(QObject *parent) : QObject(parent) {
    m_timeout.setSingleShot(true);
    m_timeout.setInterval(15000);
    connect(&m_timeout, &QTimer::timeout, this, [this] {
        m_invalid = true;
        m_status = "Diagnostic authorization timed out. Use the active installer session and try again.";
        m_process.kill();
        emit changed();
    });
    connect(&m_process, &QProcess::readyReadStandardOutput, this, [this] {
        m_buffer += m_process.readAllStandardOutput();
        if (m_buffer.size() > 2 * 1024 * 1024) {
            m_buffer.clear();
            m_invalid = true;
            m_status = "Diagnostic response exceeded its limit.";
            m_process.kill();
        }
    });
    connect(&m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            m_timeout.stop();
            m_status = "Cannot start the read-only diagnostic helper.";
            emit changed();
        }
    });
    connect(&m_process, &QProcess::finished, this, [this](int code, QProcess::ExitStatus exit) {
        m_timeout.stop();
        m_buffer += m_process.readAllStandardOutput();
        if (!m_invalid) {
            QJsonParseError error;
            const auto report = QJsonDocument::fromJson(m_buffer, &error).object();
            if (code != 0 || exit != QProcess::NormalExit || error.error != QJsonParseError::NoError
                    || report.value("event").toString() != "diagnostics") {
                m_status = "Cannot read the installation logs. Run seq-installer-logs in the active live session.";
            } else {
                m_text = report.value("text").toString();
                m_status = report.value("available").toBool()
                    ? "Read-only log snapshot. Sensitive fields are filtered; review before sharing."
                    : "No installation log exists in this boot. Previous /run logs were lost on reboot.";
            }
        }
        m_buffer.clear();
        emit changed();
    });
}

void DiagnosticsBridge::refresh() {
    if (busy()) return;
    m_invalid = false;
    m_buffer.clear();
    m_status = "Reading installation logs…";
    m_process.start("/usr/bin/pkexec", {"/usr/libexec/seq-installer-log-reader"});
    m_process.closeWriteChannel();
    m_timeout.start();
    emit changed();
}

void DiagnosticsBridge::save() {
    if (busy() || m_text.isEmpty()) return;
    // Export only the already filtered report, with user ownership and mode 0600.
    // Never elevate writes or accept an arbitrary destination from the helper.
    auto directory = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
    if (directory.isEmpty()) directory = QDir::homePath();
    if (!QDir().mkpath(directory)) {
        m_status = "Cannot create the report directory.";
        emit changed();
        return;
    }
    const auto path = directory + "/seq-installer-report-"
        + QDateTime::currentDateTimeUtc().toString("yyyyMMdd-hhmmss-zzz") + ".txt";
    QFile report(path);
    if (!report.open(QIODevice::WriteOnly | QIODevice::NewOnly)) {
        m_status = "Cannot create a new report file.";
    } else if (!report.setPermissions(QFile::ReadOwner | QFile::WriteOwner)) {
        report.close();
        report.remove();
        m_status = "Cannot set private report permissions.";
    } else {
        const auto data = m_text.toUtf8();
        if (report.write(data) == data.size() && report.flush()) {
            m_savedPath = path;
            m_status = "Report saved. Copy it to another device before shutting down this live session.";
        } else {
            report.close();
            report.remove();
            m_status = "Cannot finish writing the report.";
        }
    }
    emit changed();
}
