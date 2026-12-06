#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>

namespace AppVersion {

// Compile-time version extracted from manifest.json during build.
QString compiledVersion();

// Reads the "version" field from an omapkg manifest.json file (rejecting
// manifests whose "id" belongs to another plugin). Returns empty on failure.
QString readManifestVersion(const QString &manifestPath);

// Resolves the effective version for the running process:
// 1. If <applicationDirPath>/../manifest.json exists and is valid (dev build),
//    returns its version directly.
// 2. Otherwise checks candidate manifest paths (defaulting to the user's
//    Omarchy plugin directory and /usr/share/omapkg/manifest.json) and returns
//    the highest version among those manifests and the compiled-in fallback.
// 3. Falls back to the compiled-in version when no manifest is found.
QString resolve(const QString &applicationDirPath,
                const QStringList &candidateManifestPaths = {},
                const QString &fallbackVersion = {});

// Default installed manifest paths searched when no explicit list is given.
QStringList defaultInstalledManifestPaths();

} // namespace AppVersion

// Watches omapkg manifest.json locations and updates
// QCoreApplication::applicationVersion() live when the version changes.
class AppVersionWatcher : public QObject {
    Q_OBJECT

public:
    explicit AppVersionWatcher(const QString &applicationDirPath, QObject *parent = nullptr);

private:
    void syncWatches();
    void reload();

    QString m_applicationDirPath;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
};
