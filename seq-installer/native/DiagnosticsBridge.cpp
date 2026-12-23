#include "DiagnosticsBridge.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QNetworkReply>
#include <QRegularExpression>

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
    m_text.clear();
    m_status = "Reading installation logs…";
    m_process.start("/usr/bin/pkexec", {"/usr/libexec/seq-installer-log-reader"});
    m_process.closeWriteChannel();
    m_timeout.start();
    emit changed();
}

void DiagnosticsBridge::save() {
    if (!busy() && !m_text.isEmpty()) saveText(m_text);
}

void DiagnosticsBridge::saveReport(const QString &preview) {
    if (!m_sending && !preview.isEmpty()) saveText(preview);
}

void DiagnosticsBridge::saveText(const QString &text) {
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
        const auto data = text.toUtf8();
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

namespace {
constexpr int ReportLimit = 64 * 1024;

QString readLabel(const QString &path, qsizetype maxLength) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) return {};
    return QString::fromUtf8(file.read(512)).simplified().left(maxLength);
}
}

QString DiagnosticsBridge::report(bool failed, const QString &desktop, int stage, bool includeLog) const {
    auto version = readLabel("/run/archiso/bootmnt/seq/version", 80);
    if (version.isEmpty()) version = "installer-" + QStringLiteral(SEQ_INSTALLER_VERSION);
    QJsonObject fields{
        {"result", failed ? "failure" : "success"},
        {"iso_version", version},
        {"desktop", desktop.left(120)},
    };
    const auto model = readLabel("/sys/devices/virtual/dmi/id/product_name", 160);
    if (!model.isEmpty()) fields.insert("hardware_model", model);
    if (failed) {
        fields.insert("failure_step", QString::number(stage));
        if (includeLog && !m_text.isEmpty()) {
            // Keep the newest lines. Account for JSON escaping and UTF-8 bytes.
            auto tail = m_text.right(12000);
            if (tail.size() < m_text.size()) tail = tail.section('\n', 1);
            fields.insert("diagnostic_log", tail);
            while (QJsonDocument(fields).toJson().size() > ReportLimit) {
                tail.remove(0, tail.size() / 2);
                tail = tail.section('\n', 1);
                fields.insert("diagnostic_log", tail);
            }
        }
    }
    return QString::fromUtf8(QJsonDocument(fields).toJson());
}

void DiagnosticsBridge::resetReport() {
    if (m_sending) return;
    m_reportStatus.clear();
    m_reportId.clear();
    m_savedPath.clear();
    emit reportChanged();
    emit changed();
}

void DiagnosticsBridge::sendReport(const QString &preview) {
    const auto data = preview.toUtf8();
    if (m_sending || !m_reportId.isEmpty() || data.isEmpty() || data.size() > ReportLimit) return;

    QNetworkRequest request(QUrl("https://seqllinux-reports.seqlinux.workers.dev/reports"));
    request.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    request.setTransferTimeout(15000);
    auto *reply = m_network.post(request, data);
    m_sending = true;
    m_reportStatus = "Sending report…";
    emit reportChanged();
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        const auto status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const auto id = QJsonDocument::fromJson(reply->read(1024)).object().value("id").toString();
        static const QRegularExpression uuid("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$");
        if (status == 201 && reply->error() == QNetworkReply::NoError && uuid.match(id).hasMatch()) {
            m_reportId = id;
            m_reportStatus = "Report received. ID: " + id;
        } else if (status == 429) {
            m_reportStatus = "Too many reports. Try again in a minute or save the report.";
        } else {
            m_reportStatus = "Could not confirm delivery. Check your connection or save the report.";
        }
        m_sending = false;
        reply->deleteLater();
        emit reportChanged();
    });
}
