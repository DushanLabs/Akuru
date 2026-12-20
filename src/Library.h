#pragma once
#include "Font.h"
#include <QFileDialog>
#include <QFontDatabase>
#include <QtConcurrent>
#include <QtNetwork>
#include <QtSql>
#include <unistd.h>
// The caller owns the transaction and its history entry. A backend cannot
// receive a user path from QML. The only writable implementation is private.
class FontBackend {
public:
  virtual ~FontBackend() = default;
  virtual bool available() const = 0;
  virtual QByteArray read(const QString &) const = 0;
  virtual bool put(const QString &, const QByteArray &, const QByteArray &,
                   bool) = 0;
  virtual bool erase(const QString &) = 0;
};

class ApplicationPrivateBackend final : public FontBackend {
  QSqlDatabase db;

public:
  explicit ApplicationPrivateBackend(QSqlDatabase database) : db(database) {}
  bool available() const override { return db.isOpen() && !db.isOpenError(); }
  QByteArray read(const QString &id) const override {
    QSqlQuery q(db);
    q.prepare(
        "SELECT data FROM files WHERE sha=? AND length(data) BETWEEN 1 AND ?");
    q.addBindValue(id);
    q.addBindValue(Font::limit);
    return q.exec() && q.next() ? q.value(0).toByteArray() : QByteArray();
  }
  bool put(const QString &id, const QByteArray &meta, const QByteArray &bytes,
           bool install) override {
    if (!available() || bytes.isEmpty() || bytes.size() > Font::limit ||
        Font::hash(bytes) != id)
      return false;
    QSqlQuery q(db);
    if (install) {
      q.prepare("UPDATE files SET installed=1 WHERE sha=? AND installed=0");
      q.addBindValue(id);
      if (!q.exec())
        return false;
      if (q.numRowsAffected() == 1)
        return read(id) == bytes;
    }
    q.prepare("INSERT INTO files(sha,meta,data,installed) VALUES(?,?,?,?)");
    q.addBindValue(id);
    q.addBindValue(meta);
    q.addBindValue(bytes);
    q.addBindValue(install);
    return q.exec() && q.numRowsAffected() == 1 && read(id) == bytes;
  }
  bool erase(const QString &id) override {
    const auto bytes = read(id);
    if (bytes.isEmpty() || Font::hash(bytes) != id)
      return false;
    QSqlQuery q(db);
    q.prepare("DELETE FROM files WHERE sha=?");
    q.addBindValue(id);
    if (!q.exec() || q.numRowsAffected() != 1)
      return false;
    q.prepare("SELECT count(*) FROM files WHERE sha=?");
    q.addBindValue(id);
    return q.exec() && q.next() && q.value(0).toInt() == 0;
  }
};

// No supported user-wide installation service is granted to this Click.
class UserFontBackend final : public FontBackend {
public:
  bool available() const override { return false; }
  QByteArray read(const QString &) const override { return {}; }
  bool put(const QString &, const QByteArray &, const QByteArray &,
           bool) override {
    return false;
  }
  bool erase(const QString &) override { return false; }
};

class Library : public QObject {
  Q_OBJECT
  Q_PROPERTY(QVariantList rows READ rows NOTIFY changed)
  Q_PROPERTY(QString preview READ preview NOTIFY selected)
  Q_PROPERTY(QVariantMap detail READ detail NOTIFY selected)
  Q_PROPERTY(double progress MEMBER progress NOTIFY activity)
  Q_PROPERTY(bool writable READ writable NOTIFY changed)
  Q_PROPERTY(QStringList choices READ choices NOTIFY choicesChanged)
  Q_PROPERTY(bool zipSupported READ zipSupported CONSTANT)
  Q_PROPERTY(bool downloading READ downloading NOTIFY activity)
  Q_PROPERTY(int cachedBytes READ cachedBytes NOTIFY changed)
  Q_PROPERTY(bool auditing READ isAuditing NOTIFY auditChanged)
  Q_PROPERTY(int auditResult READ lastAudit NOTIFY auditChanged)
  bool auditing = false;
  int auditResult = -2;
  QScopedPointer<QTemporaryDir> exportDir;
  Font::Batch imports;
  QSqlDatabase db;
  ApplicationPrivateBackend storage;
  FontBackend *backend;
  QNetworkAccessManager *network;
  QByteArray buffer;
  QTranslator translations;
  QPointer<QNetworkReply> reply;
  QVariantList catalog;
  QVariantMap current;
  QByteArray bundled, stage;
  int registration = -1;
  QString family, root, assetRoot;
  double progress = -1;
  bool ready = false;
  bool discardImport = false;
  QSqlQuery sql(QString s, QVariantList args = {}) const {
    QSqlQuery q(db);
    if (q.prepare(s)) {
      for (auto v : args)
        q.addBindValue(v);
      if (q.exec())
        return q;
    }
    qWarning() << q.lastError().text();
    return q;
  }
  void busy(double p) {
    progress = p;
    emit activity();
  }
  void fail(QString s) { emit error(s); }
  void show(QByteArray b, QVariantMap m) {
    if (m.isEmpty() || Font::hash(b) != m["sha"].toString())
      return fail(tr("Invalid font or checksum"));
    int id = QFontDatabase::addApplicationFontFromData(b);
    auto names = QFontDatabase::applicationFontFamilies(id);
    if (names.isEmpty()) {
      if (id >= 0)
        QFontDatabase::removeApplicationFont(id);
      return fail(tr("Cannot render font"));
    }
    if (registration >= 0)
      QFontDatabase::removeApplicationFont(registration);
    registration = id;
    family = names.first();
    current = m;
    stage = b;
    emit selected();
  }
  void analyze(QFuture<Font::Batch> future) {
    discardImport = false;
    busy(0);
    auto *w = new QFutureWatcher<Font::Batch>(this);
    connect(w, &QFutureWatcherBase::finished, this, [this, w] {
      auto batch = w->result();
      w->deleteLater();
      busy(-1);
      if (discardImport)
        return;
      if (batch.isEmpty())
        return fail(tr("Invalid font or unsafe archive"));
      imports = batch;
      if (imports.size() == 1)
        selectImport(0);
      else
        emit choicesChanged();
    });
    w->setFuture(future);
  }

public:
  bool isAuditing() const { return auditing; }
  int lastAudit() const { return auditResult; }
  Q_INVOKABLE QUrl exportCatalogFont() {
    const auto id = current.value("sha").toString();
    const auto terms = license(id).toUtf8();
    if (terms.isEmpty() || stage.isEmpty() || Font::hash(stage) != id ||
        !hasSpecimen(id))
      return {};
    QString rootPath =
        QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) +
        "/akuru.dushandev";
    if (!QDir().mkpath(rootPath) || QFileInfo(rootPath).isSymLink())
      return {};
    exportDir.reset(new QTemporaryDir(rootPath + "/share-XXXXXX"));
    if (!exportDir->isValid())
      return {};
    QString stem;
    for (const auto &v : catalog)
      if (v.toMap()["sha"] == id)
        stem = v.toMap()["id"].toString();
    if (!QRegularExpression("^[a-z]+$").match(stem).hasMatch())
      return {};
    const auto path = exportDir->filePath(stem + ".zip");
    if (!Font::writeBundle(path, stem.toLatin1() + ".ttf", stage, terms)) {
      exportDir.reset();
      fail(tr("Save failed"));
      return {};
    }
    return QUrl::fromLocalFile(path);
  }
  Q_INVOKABLE void finishExport() { exportDir.reset(); }
  Q_INVOKABLE QString diagnostics() const {
    return QString("Qt %1 · %2 · %3 MiB")
        .arg(qVersion())
        .arg(QSysInfo::buildCpuArchitecture())
        .arg(qMax<qint64>(0, QStorageInfo(root).bytesAvailable()) / 1048576);
  }
  Q_INVOKABLE void verifyLibrary() {
    if (!ready || progress >= 0 || auditing)
      return;
    auditing = true;
    emit auditChanged();
    auto *watcher = new QFutureWatcher<int>(this);
    connect(watcher, &QFutureWatcherBase::finished, this, [this, watcher] {
      auditResult = watcher->result();
      auditing = false;
      watcher->deleteLater();
      emit auditChanged();
    });
    const auto fileName = db.databaseName();
    watcher->setFuture(QtConcurrent::run([fileName] {
      const auto name = QUuid::createUuid().toString();
      int bad = 0;
      {
        auto reader = QSqlDatabase::addDatabase("QSQLITE", name);
        reader.setConnectOptions("QSQLITE_OPEN_READONLY");
        reader.setDatabaseName(fileName);
        if (!reader.open())
          bad = -1;
        else {
          auto q = reader.exec("SELECT sha, CASE WHEN length(data)<=16777216 "
                               "THEN data END FROM files");
          if (!q.isActive())
            bad = -1;
          while (q.next()) {
            const auto b = q.value(1).toByteArray();
            if (b.isEmpty() || Font::hash(b) != q.value(0).toString())
              ++bad;
          }
          if (q.lastError().isValid())
            bad = -1;
        }
      }
      QSqlDatabase::removeDatabase(name);
      return bad;
    }));
  }
  Q_INVOKABLE bool wifiAvailable() const {
#if QT_CONFIG(bearermanagement)
    QT_WARNING_PUSH
    QT_WARNING_DISABLE_DEPRECATED
    const auto config = QNetworkConfigurationManager().defaultConfiguration();
    return config.isValid() &&
           config.state() == QNetworkConfiguration::Active &&
           config.bearerType() == QNetworkConfiguration::BearerWLAN;
    QT_WARNING_POP
#else
    return false;
#endif
  }
  Q_INVOKABLE QString sinhala(const QString &text) const {
    auto value = translations.translate("Akuru", text.toUtf8().constData());
    return value.isEmpty() ? text : value;
  }
  Q_INVOKABLE QStringList styles() const {
    return family.isEmpty() ? QStringList{} : QFontDatabase().styles(family);
  }
  QStringList choices() const {
    QStringList labels;
    for (const auto &face : imports)
      labels << face.meta["name"].toString() + " · " +
                    face.meta["style"].toString() + " · " +
                    face.meta["format"].toString();
    return labels;
  }
  bool zipSupported() const { return Font::zipApi().available(); }
  bool downloading() const { return !reply.isNull(); }
  Q_INVOKABLE void selectImport(int index) {
    if (index < 0 || index >= imports.size())
      return;
    const auto face = imports[index];
    discardChoices();
    auto m = face.meta;
    for (auto entry : rows()) {
      auto row = entry.toMap();
      if (row["sha"] != m["sha"])
        continue;
      for (const auto &key : m.keys())
        row[key] = m[key];
      m = row;
      break;
    }
    show(face.data, m);
  }
  Q_INVOKABLE void discardChoices() {
    imports.clear();
    emit choicesChanged();
  }
  Library(QString path, QString base,
          QString connection = QSqlDatabase::defaultConnection,
          QNetworkAccessManager *transport = nullptr,
          FontBackend *testBackend = nullptr)
      : db(QSqlDatabase::addDatabase("QSQLITE", connection)), storage(db),
        backend(testBackend ? testBackend : &storage), root(path),
        assetRoot(base + "/assets") {
    network = transport ? transport : new QNetworkAccessManager(this);
    translations.load(base + "/data/si.qm");
    QFile file(base + "/data/fonts.json");
    if (!file.open(QFile::ReadOnly))
      return;
    auto json = QJsonDocument::fromJson(file.readAll()).object();
    if (json["version"].toInt() != 1)
      return;
    catalog = json["fonts"].toArray().toVariantList();
    if (catalog.isEmpty())
      return;
    QSet<QString> hashes;
    for (const auto &entry : catalog) {
      const auto m = entry.toMap();
      const auto sha = m.value("sha").toString();
      const auto url = QUrl(m.value("url").toString());
      if (!QRegularExpression("^[a-f0-9]{64}$").match(sha).hasMatch() ||
          hashes.contains(sha) || url.scheme() != "https" ||
          url.host() != "raw.githubusercontent.com" ||
          !url.path().startsWith("/google/fonts/") ||
          m.value("size").toInt() <= 0 ||
          m.value("size").toInt() > Font::limit ||
          m.value("name").toString().isEmpty()) {
        catalog.clear();
        return;
      }
      hashes.insert(sha);
    }
    bundled = Font::read(base + "/assets/fonts/Noto.ttf");
    auto m = Font::inspect(bundled);
    if (m.isEmpty() || m["sha"] != catalog.first().toMap()["sha"]) {
      catalog.clear();
      return;
    }
    m["category"] = catalog.first().toMap()["category"];
    m["bundled"] = true;
    m["id"] = catalog.first().toMap()["id"];
    m["url"] = catalog.first().toMap()["url"];
    catalog[0] = m;
    QFontDatabase::addApplicationFontFromData(bundled);
    if (!backend || !QDir().mkpath(root) || QFileInfo(root).isSymLink())
      return;
    QString pathDb = root + "/library.sqlite";
    if (QFileInfo(root).ownerId() != uint(geteuid()))
      return;
    for (const auto &ending : {"", "-wal", "-shm", "-journal"}) {
      struct stat st{};
      const auto path = QFile::encodeName(pathDb + ending);
      if (::lstat(path.constData(), &st) == 0) {
        if (!S_ISREG(st.st_mode) || st.st_nlink != 1 || st.st_uid != geteuid())
          return;
      } else if (errno != ENOENT)
        return;
    }
    db.setDatabaseName(pathDb);
    if (!db.open())
      return;
    sql("PRAGMA secure_delete=ON");
    auto check = sql("PRAGMA quick_check");
    if (!check.next() || check.value(0) != "ok")
      return;
    check.finish();
    auto version = sql("PRAGMA user_version");
    if (!version.next() || version.value(0).toInt() > 2)
      return;
    version.finish();
    if (!db.transaction())
      return;
    for (QString s :
         {"CREATE TABLE IF NOT EXISTS files(sha TEXT PRIMARY KEY,meta BLOB NOT "
          "NULL,data BLOB NOT NULL,installed INTEGER NOT NULL,created INTEGER "
          "DEFAULT CURRENT_TIMESTAMP)",
          "CREATE TABLE IF NOT EXISTS favorites(sha TEXT PRIMARY KEY)",
          "CREATE TABLE IF NOT EXISTS history(sha TEXT,name TEXT,event TEXT,at "
          "TEXT DEFAULT CURRENT_TIMESTAMP)",
          "CREATE TABLE IF NOT EXISTS partials(sha TEXT PRIMARY KEY,data BLOB "
          "NOT NULL)",
          "CREATE INDEX IF NOT EXISTS history_selection ON history(sha,event)",
          "PRAGMA user_version=2"}) {
      if (!sql(s).isActive()) {
        db.rollback();
        return;
      }
    }
    ready =
        db.commit() && QFileInfo(pathDb).isWritable() && backend->available();
  }
  Q_INVOKABLE bool hasSpecimen(const QString &sha) const {
    for (const auto &entry : catalog)
      if (entry.toMap().value("sha").toString() == sha)
        return true;
    return false;
  }
  bool writable() const { return ready && backend->available(); }
  QString preview() const { return family; }
  QVariantMap detail() const { return current; }
  QVariantList rows() const {
    if (!ready)
      return catalog;
    QVariantList out;
    QHash<QString, QVariantMap> remote;
    for (const auto &v : catalog)
      remote.insert(v.toMap()["sha"].toString(), v.toMap());
    QHash<QString, int> paused;
    auto part = sql("SELECT sha,length(data) FROM partials");
    while (part.next())
      paused.insert(part.value(0).toString(), part.value(1).toInt());
    QSet<QString> stars;
    auto fav = sql("SELECT sha FROM favorites");
    while (fav.next())
      stars.insert(fav.value(0).toString());
    auto q = sql(
        "SELECT f.sha,f.meta,f.installed, (SELECT max(h.rowid) FROM history h "
        "WHERE h.sha=f.sha AND h.event='+') FROM files f ORDER BY f.rowid "
        "DESC");
    while (q.next()) {
      auto m = QJsonDocument::fromJson(q.value(1).toByteArray())
                   .object()
                   .toVariantMap();
      m["sha"] = q.value(0);
      m["installed"] = q.value(2).toBool();
      m["local"] = true;
      m["installOrder"] = q.value(3).toLongLong();
      auto source = remote.take(m["sha"].toString());
      if (!source.isEmpty()) {
        m["category"] = source["category"];
        m["url"] = source["url"];
      }
      out.append(m);
    }
    for (const auto &v : catalog)
      if (remote.contains(v.toMap()["sha"].toString()))
        out.append(v);
    for (auto &v : out) {
      auto m = v.toMap();
      m["partial"] = paused.value(m["sha"].toString());
      m["star"] = stars.contains(m["sha"].toString());
      v = m;
    }
    return out;
  }
  int cachedBytes() const {
    if (!ready)
      return 0;
    auto q = sql(
        "SELECT coalesce((SELECT sum(length(data)) FROM files WHERE "
        "installed=0),0)+coalesce((SELECT sum(length(data)) FROM partials),0)");
    return q.next() ? q.value(0).toInt() : 0;
  }
  Q_INVOKABLE bool clearCache() {
    if (!ready || progress >= 0 || !db.transaction())
      return false;
    auto pending = sql("SELECT sha,meta,CASE WHEN length(data)<=16777216 THEN "
                       "data END FROM files WHERE installed=0");
    bool ok = pending.isActive(), reset = false;
    while (ok && pending.next()) {
      const auto id = pending.value(0).toString();
      auto meta =
          QJsonDocument::fromJson(pending.value(1).toByteArray()).object();
      ok = hasSpecimen(id) && meta.value("downloaded").toBool() &&
           Font::hash(pending.value(2).toByteArray()) == id &&
           sql("INSERT INTO history(sha,name,event) VALUES(?,?,'×')",
               {id, meta.value("name").toString()})
               .isActive();
      reset |= (id == current["sha"]);
    }
    ok = ok && !pending.lastError().isValid();
    pending.finish();
    if (!ok || !sql("DELETE FROM files WHERE installed=0").isActive() ||
        !sql("DELETE FROM partials").isActive() || !db.commit()) {
      db.rollback();
      fail(tr("Removal failed"));
      return false;
    }
    const auto selectedId = current.value("sha").toString();
    emit changed();
    if (reset || current.value("partial").toInt() > 0)
      openFont(selectedId);
    return true;
  }
  Q_INVOKABLE QStringList history() const {
    if (!ready)
      return {};
    QStringList result;
    auto q =
        sql("SELECT at,event,name FROM history ORDER BY rowid DESC LIMIT 30");
    while (q.next())
      result << q.value(0).toString() + "  " + q.value(1).toString() + "  " +
                    q.value(2).toString();
    return result;
  }
  Q_INVOKABLE QString license(QString id) const {
    for (auto row : catalog) {
      const auto m = row.toMap();
      if (m["sha"] == id &&
          QRegularExpression("^[a-z]+$").match(m["id"].toString()).hasMatch()) {
        QFile f(assetRoot + "/licenses/" + m["id"].toString() + ".txt");
        if (f.open(QFile::ReadOnly)) {
          const auto contents = f.readAll();
          return QString::fromUtf8(contents.constData(), contents.size());
        }
      }
    }
    return {};
  }
  Q_INVOKABLE void pick() {
    auto path = QFileDialog::getOpenFileName(
        nullptr, tr("Import"), {},
        zipSupported()
            ? "*.ttf *.otf *.ttc *.otc *.zip *.TTF *.OTF *.TTC *.OTC *.ZIP"
            : "*.ttf *.otf *.ttc *.otc *.TTF *.OTF *.TTC *.OTC");
    if (!path.isEmpty())
      load(QUrl::fromLocalFile(path));
  }
  Q_INVOKABLE void load(QUrl url) {
    if (progress >= 0 || !url.isLocalFile() || !url.host().isEmpty())
      return fail(tr("Local files only"));
    analyze(QtConcurrent::run([url] {
      auto b = Font::read(url.toLocalFile());
      return Font::parse(b);
    }));
  }
  Q_INVOKABLE void openFont(QString id) {
    if (progress >= 0)
      return;
    for (auto v : rows()) {
      auto m = v.toMap();
      if (m["sha"] != id)
        continue;
      if (m["local"].toBool())
        return show(backend->read(id), m);
      if (m["bundled"].toBool())
        return show(bundled, m);
      current = m;
      family.clear();
      stage.clear();
      emit selected();
      return;
    }
  }
  Q_INVOKABLE void favorite(QString id) {
    if (!ready)
      return;
    auto q = sql("DELETE FROM favorites WHERE sha=?", {id});
    if (!q.numRowsAffected())
      sql("INSERT INTO favorites VALUES(?)", {id});
    emit changed();
  }
  Q_INVOKABLE void save() { saveCopy(true); }

private:
  void saveCopy(bool install) {
    auto id = current["sha"].toString();
    if (!ready || progress >= 0 || stage.isEmpty() || Font::hash(stage) != id ||
        QStorageInfo(root).bytesAvailable() < stage.size() * 3 + 65536)
      return fail(tr("Check storage and font integrity"));
    for (auto v : rows()) {
      auto m = v.toMap();
      if (m["installed"].toBool() && m["name"] == current["name"] &&
          m["style"] == current["style"])
        return fail(tr("Already installed or conflicting version"));
    }
    if (!db.transaction())
      return fail(tr("Database unavailable"));
    auto meta =
        QJsonDocument::fromVariant(current).toJson(QJsonDocument::Compact);
    if (!backend->put(id, meta, stage, install) ||
        !sql("INSERT INTO history(sha,name,event) VALUES(?,?,?)",
             {id, current["name"], install ? "+" : "↓"})
             .isActive() ||
        !db.commit()) {
      db.rollback();
      return fail(tr("Save failed"));
    }
    emit changed();
    openFont(id);
    emit notification(install ? "Saved" : "Downloaded");
  }

public:
  Q_INVOKABLE void remove() {
    auto id = current["sha"].toString();
    if (!ready || progress >= 0 || !current["local"].toBool() ||
        !db.transaction())
      return fail(tr("Protected font"));
    if (!backend->erase(id) ||
        !sql("INSERT INTO history(sha,name,event) VALUES(?,?,'−')",
             {id, current["name"]})
             .isActive() ||
        !db.commit()) {
      db.rollback();
      return fail(tr("Removal failed"));
    }
    if (registration >= 0)
      QFontDatabase::removeApplicationFont(registration);
    registration = -1;
    stage.clear();
    family.clear();
    current.clear();
    emit changed();
    emit selected();
    emit notification("Private copy removed");
  }
  Q_INVOKABLE void cancel() {
    if (reply) {
      reply->setProperty("cancelled", true);
      reply->abort();
    } else
      discardImport = true;
  }
  Q_INVOKABLE void pause() {
    if (reply) {
      reply->setProperty("paused", true);
      reply->abort();
    }
  }
  Q_INVOKABLE void download() {
    if (!ready || progress >= 0 || current["local"].toBool())
      return;
    const auto id = current.value("sha").toString();
    QVariantMap source;
    for (const auto &v : catalog)
      if (v.toMap()["sha"] == id)
        source = v.toMap();
    const int size = source["size"].toInt();
    const auto url = QUrl(source["url"].toString());
    if (source.isEmpty() || source["bundled"].toBool() || size <= 0 ||
        size > Font::limit ||
        QStorageInfo(root).bytesAvailable() < size * 3 + 65536)
      return fail(tr("Check source and space"));
    auto saved = sql("SELECT data FROM partials WHERE sha=? AND length(data)<?",
                     {id, size});
    buffer = saved.next() ? saved.value(0).toByteArray() : QByteArray();
    const int offset = buffer.size();
    int checkpoint = offset;
    QNetworkRequest req(url);
    req.setRawHeader("Accept-Encoding", "identity");
    if (offset)
      req.setRawHeader("Range", "bytes=" + QByteArray::number(offset) + "-");
#if QT_VERSION >= QT_VERSION_CHECK(5, 15, 0)
    req.setTransferTimeout(30000);
#endif
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute,
                     QNetworkRequest::ManualRedirectPolicy);
    auto *r = network->get(req);
#if QT_VERSION < QT_VERSION_CHECK(5, 15, 0)
    auto *timeout = new QTimer(r);
    timeout->setSingleShot(true);
    connect(timeout, &QTimer::timeout, r, [r] {
      if (!r->isFinished())
        r->abort();
    });
    connect(r, &QIODevice::readyRead, timeout, [timeout] { timeout->start(); });
    timeout->start(30000);
#endif
    reply = r;
    busy(double(offset) / size);
    r->setReadBufferSize(size + 1);
    connect(
        r, &QIODevice::readyRead, this,
        [this, r, size, id, offset, checkpoint]() mutable {
          if (!r->property("accepted").toBool()) {
            int status =
                r->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            const auto range = QString("bytes %1-%2/%3")
                                   .arg(offset)
                                   .arg(size - 1)
                                   .arg(size)
                                   .toLatin1();
            if (status == 200) {
              buffer.clear();
              checkpoint = 0;
            } else if (!offset || status != 206 ||
                       r->rawHeader("Content-Range") != range) {
              r->setProperty("invalid", true);
              r->abort();
              return;
            }
            r->setProperty("accepted", true);
          }
          const int available = size - buffer.size();
          if (r->bytesAvailable() > available) {
            r->setProperty("invalid", true);
            r->abort();
            return;
          }
          buffer += r->read(available);
          if (buffer.size() < size &&
              buffer.size() - checkpoint >= 256 * 1024) {
            if (sql("INSERT OR REPLACE INTO partials VALUES(?,?)", {id, buffer})
                    .isActive())
              checkpoint = buffer.size();
          }
          busy(double(buffer.size()) / size);
        });
    connect(
        r, &QNetworkReply::finished, this, [this, r, size, id, url, source] {
          r->deleteLater();
          reply = nullptr;
          QByteArray bytes;
          bytes.swap(buffer);
          const bool cancelled = r->property("cancelled").toBool();
          const bool paused = r->property("paused").toBool();
          const bool invalid = r->property("invalid").toBool();
          const bool good = !invalid && r->property("accepted").toBool() &&
                            r->error() == QNetworkReply::NoError;
          const bool retain =
              !cancelled && !invalid && !bytes.isEmpty() && bytes.size() < size;
          const bool persisted =
              retain ? sql("INSERT OR REPLACE INTO partials VALUES(?,?)",
                           {id, bytes})
                           .isActive()
                     : sql("DELETE FROM partials WHERE sha=?", {id}).isActive();
          current["partial"] = retain && persisted ? bytes.size() : 0;
          busy(-1);
          if (!persisted)
            return fail(tr("Save failed"));
          if (cancelled || paused || !good || bytes.size() != size ||
              Font::hash(bytes) != id) {
            const QString event = cancelled ? "×" : paused ? "Ⅱ" : "!";
            sql("INSERT INTO history(sha,name,event) VALUES(?,?,?)",
                {id, source["name"], event});
            emit changed();
            emit selected();
            if (!cancelled && !paused)
              fail(good ? tr("Checksum mismatch")
                        : tr("Download failed. Try again."));
            return;
          }
          auto m = Font::inspect(bytes);
          if (!m.contains("sha"))
            return fail(tr("Invalid font"));
          m["url"] = url.toString();
          m["downloaded"] = true;
          m["category"] = source["category"];
          show(bytes, m);
          if (current["sha"] == id && !stage.isEmpty())
            saveCopy(false);
        });
  }
signals:
  void notification(QString message);
  void auditChanged();
  void choicesChanged();
  void activity();
  void selected();
  void changed();
  void error(QString message);
};
