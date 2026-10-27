#include "EngineBridge.h"
#include "NetworkBridge.h"
#include "DiagnosticsBridge.h"
#include <QCommandLineParser>
#include <QDir>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QTimer>
#include <QTextStream>
#include <unistd.h>
#include <sys/resource.h>

int main(int argc, char **argv) {
    const rlimit noCore{0, 0};
    setrlimit(RLIMIT_CORE, &noCore);
    if (geteuid() == 0) {
        qCritical("The graphical installer must not run as root.");
        return 1;
    }
    QQuickStyle::setStyle("Basic");
    QGuiApplication app(argc, argv);
    app.setApplicationName("org.seqlinux.Installer");
    app.setDesktopFileName("org.seqlinux.Installer");
    app.setApplicationVersion(QStringLiteral(SEQ_INSTALLER_VERSION));
    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addOption({"root", "Unprivileged UI source directory; privileged helpers use fixed packaged paths.", "directory", "/usr/share/seq-installer"});
    parser.addOption({"smoke-test", "Inspect the environment, then close without installing."});
    parser.process(app);
    const auto root = QDir(parser.value("root")).absolutePath();
    EngineBridge bridge(root);
    NetworkBridge network(root);
    DiagnosticsBridge diagnostics;
    QQmlApplicationEngine engine;
    engine.setInitialProperties({{"nativeBridge", QVariant::fromValue(&bridge)},
                                 {"networkBackend", QVariant::fromValue(&network)},
                                 {"diagnosticsBackend", QVariant::fromValue(&diagnostics)}});
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl::fromLocalFile(root + "/VmMain.qml"));
    if (parser.isSet("smoke-test")) {
        QObject::connect(&bridge, &EngineBridge::changed, &app, [&] {
            QTextStream(stdout) << bridge.message() << Qt::endl;
            if (!bridge.message().startsWith("Checking"))
                QTimer::singleShot(100, &app, &QCoreApplication::quit);
        });
        QTimer::singleShot(15000, &app, [] { QCoreApplication::exit(2); });
    }
    return app.exec();
}
