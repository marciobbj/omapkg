#include "version.h"

#include "omapkg_version.h"
#include "security.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>

namespace AppVersion {

namespace {

constexpr const char *kPluginId = "marciobbj.omapkg";

QString repoManifestPath(const QString &applicationDirPath) {
    if (applicationDirPath.isEmpty())
        return {};
    return QDir::cleanPath(applicationDirPath + "/../manifest.json");
}

} // namespace

QString compiledVersion() {
    return QStringLiteral(OMAPKG_VERSION).trimmed();
}

QString readManifestVersion(const QString &manifestPath) {
    if (manifestPath.isEmpty())
        return {};
    QFile file(manifestPath);
    if (!file.open(QIODevice::ReadOnly))
        return {};

    QJsonParseError err;
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject())
        return {};

    const QJsonObject obj = doc.object();
    const QString id = obj.value(QStringLiteral("id")).toString().trimmed();
    if (!id.isEmpty() && id != QLatin1String(kPluginId))
        return {};

    return obj.value(QStringLiteral("version")).toString().trimmed();
}

QStringList defaultInstalledManifestPaths() {
    QStringList paths;
    QString configHome = qEnvironmentVariable("XDG_CONFIG_HOME");
    if (configHome.isEmpty())
        configHome = QDir::homePath() + QStringLiteral("/.config");
    paths.append(QDir::cleanPath(configHome + QStringLiteral("/omarchy/plugins/marciobbj.omapkg/manifest.json")));
    paths.append(QStringLiteral("/usr/share/omapkg/manifest.json"));
    return paths;
}

QString resolve(const QString &applicationDirPath,
                const QStringList &candidateManifestPaths,
                const QString &fallbackVersion) {
    const QString baseline = fallbackVersion.isEmpty() ? compiledVersion() : fallbackVersion.trimmed();

    const QString localManifest = repoManifestPath(applicationDirPath);
    if (!localManifest.isEmpty()) {
        const QString localVersion = readManifestVersion(localManifest);
        if (!localVersion.isEmpty())
            return localVersion;
    }

    const QStringList candidates = candidateManifestPaths.isEmpty()
        ? defaultInstalledManifestPaths()
        : candidateManifestPaths;

    QString best = baseline;
    for (const QString &path : candidates) {
        const QString ver = readManifestVersion(path);
        if (ver.isEmpty())
            continue;
        if (best.isEmpty() || Security::compareArchVersions(ver, best) > 0)
            best = ver;
    }
    return best;
}

} // namespace AppVersion

AppVersionWatcher::AppVersionWatcher(const QString &applicationDirPath, QObject *parent)
    : QObject(parent),
      m_applicationDirPath(applicationDirPath) {
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(80);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_debounce.start(); });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_debounce, &QTimer::timeout, this, &AppVersionWatcher::reload);
    syncWatches();
}

void AppVersionWatcher::syncWatches() {
    QStringList watchPaths;
    auto addManifestAndDir = [&](const QString &manifestPath) {
        if (manifestPath.isEmpty())
            return;
        const QFileInfo fi(manifestPath);
        const QString dir = fi.absolutePath();
        if (QFileInfo::exists(dir) && !watchPaths.contains(dir))
            watchPaths.append(dir);
        if (fi.exists() && !watchPaths.contains(manifestPath))
            watchPaths.append(manifestPath);
    };

    if (!m_applicationDirPath.isEmpty()) {
        const QString localManifest = QDir::cleanPath(m_applicationDirPath + "/../manifest.json");
        if (QFileInfo::exists(localManifest))
            addManifestAndDir(localManifest);
    }
    for (const QString &path : AppVersion::defaultInstalledManifestPaths())
        addManifestAndDir(path);

    const QStringList existing = m_watcher.files() + m_watcher.directories();
    for (const QString &p : existing) {
        if (!watchPaths.contains(p))
            m_watcher.removePath(p);
    }
    for (const QString &p : watchPaths) {
        if (!existing.contains(p))
            m_watcher.addPath(p);
    }
}

void AppVersionWatcher::reload() {
    syncWatches();
    const QString resolved = AppVersion::resolve(m_applicationDirPath);
    if (!resolved.isEmpty() && resolved != QCoreApplication::applicationVersion())
        QCoreApplication::setApplicationVersion(resolved);
}
