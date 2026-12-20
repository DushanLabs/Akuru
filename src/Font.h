#pragma once
#include <QtCore>
#include <fcntl.h>
#include <ft2build.h>
#include <minizip/unzip.h>
#include <minizip/zip.h>
#include <sys/stat.h>
#include <unistd.h>
#include FT_FREETYPE_H
#include FT_SFNT_NAMES_H
#include FT_TRUETYPE_TABLES_H
#include FT_MULTIPLE_MASTERS_H

namespace Font {
constexpr int limit = 16 * 1024 * 1024;
inline QString hash(const QByteArray &b) {
  return QCryptographicHash::hash(b, QCryptographicHash::Sha256).toHex();
}
inline QByteArray read(const QString &path) {
  if (path.contains(QChar::Null))
    return {};
  const int fd = ::open(QFile::encodeName(path).constData(),
                        O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
  if (fd < 0)
    return {};
  auto closeFile = qScopeGuard([fd] { ::close(fd); });
  struct stat st{};
  if (::fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 1 ||
      st.st_size > limit)
    return {};
  QFile f;
  if (!f.open(fd, QFile::ReadOnly, QFileDevice::DontCloseHandle))
    return {};
  auto bytes = f.read(limit + 1);
  return bytes.size() == st.st_size ? bytes : QByteArray();
}
inline QString name(FT_Face face, int id) {
  for (unsigned i = 0; i < FT_Get_Sfnt_Name_Count(face); ++i) {
    FT_SfntName n;
    if (!FT_Get_Sfnt_Name(face, i, &n) && n.name_id == id &&
        n.platform_id == 3) {
      QString s;
      for (unsigned j = 0; j + 1 < n.string_len && j < 2048; j += 2)
        s += QChar((n.string[j] << 8) | n.string[j + 1]);
      return s.simplified();
    }
  }
  return {};
}
inline QVariantMap inspect(const QByteArray &b) {
  if (b.size() > limit ||
      !(b.startsWith("OTTO") || b.startsWith(QByteArray::fromHex("00010000"))))
    return {};
  FT_Library lib;
  if (FT_Init_FreeType(&lib))
    return {};
  auto cleanup = qScopeGuard([&] { FT_Done_FreeType(lib); });
  FT_Face face;
  if (FT_New_Memory_Face(lib, reinterpret_cast<const FT_Byte *>(b.constData()),
                         b.size(), 0, &face))
    return {};
  auto close = qScopeGuard([&] { FT_Done_Face(face); });
  if (!FT_IS_SCALABLE(face) || !face->family_name || face->num_glyphs < 2 ||
      FT_Select_Charmap(face, FT_ENCODING_UNICODE))
    return {};
  QString family = QString::fromUtf8(face->family_name).simplified();
  if (family.isEmpty() || family.size() > 180 ||
      family.contains(QChar::ReplacementCharacter))
    return {};
  QStringList missing;
  int total = 0;
  for (int c = 0xd80; c <= 0xdff; ++c) {
    if (QChar::category(c) == QChar::Other_NotAssigned)
      continue;
    ++total;
    if (!FT_Get_Char_Index(face, c))
      missing << QString::number(c, 16).toUpper();
  }
  auto os = static_cast<TT_OS2 *>(FT_Get_Sfnt_Table(face, ft_sfnt_os2));
  QStringList scripts, ranges;
  FT_UInt index = 0;
  FT_ULong code = FT_Get_First_Char(face, &index);
  int prior = -2, first = -1;
  auto storeRange = [&] {
    if (first >= 0 && ranges.size() < 48)
      ranges << ("U+" + QString::number(first, 16).toUpper() +
                 (first == prior ? QString()
                                 : "–" + QString::number(prior, 16).toUpper()));
  };
  for (int i = 0; index && code <= 0x10ffff && i < 65536; ++i) {
    if (int(code) != prior + 1) {
      storeRange();
      first = int(code);
    }
    prior = int(code);
    auto next = FT_Get_Next_Char(face, code, &index);
    if (next <= code)
      break;
    code = next;
  }
  storeRange();
  for (auto pair : {qMakePair(QStringLiteral("Latin"), 0x41),
                    qMakePair(QStringLiteral("Sinhala"), 0xd85),
                    qMakePair(QStringLiteral("Tamil"), 0xb85),
                    qMakePair(QStringLiteral("Devanagari"), 0x905),
                    qMakePair(QStringLiteral("Arabic"), 0x627),
                    qMakePair(QStringLiteral("Greek"), 0x391),
                    qMakePair(QStringLiteral("Cyrillic"), 0x410),
                    qMakePair(QStringLiteral("Han"), 0x4e00),
                    qMakePair(QStringLiteral("Bengali"), 0x985)})
    if (FT_Get_Char_Index(face, pair.second))
      scripts << pair.first;
  QString category;
  if (FT_IS_FIXED_WIDTH(face))
    category = "mono";
  else if (os && os->version != 0xffff) {
    const int cls = (os->sFamilyClass >> 8) & 255;
    if (cls >= 1 && cls <= 7)
      category = "serif";
    else if (cls == 8)
      category = "sans";
    else if (cls == 9)
      category = "display";
    else if (cls == 10 || os->panose[0] == 3)
      category = "handwriting";
    else if (os->panose[0] == 2 && os->panose[1] >= 2 && os->panose[1] <= 15)
      category = os->panose[1] >= 11 ? "sans" : "serif";
  }
  QStringList axes;
  FT_MM_Var *variations = nullptr;
  if (FT_HAS_MULTIPLE_MASTERS(face) && !FT_Get_MM_Var(face, &variations)) {
    for (unsigned i = 0; i < qMin(variations->num_axis, 16u); ++i) {
      const auto axis = variations->axis[i];
      axes << QString("%1 %2–%3")
                  .arg(QString::fromLatin1(axis.name))
                  .arg(axis.minimum / 65536.)
                  .arg(axis.maximum / 65536.);
    }
    FT_Done_MM_Var(lib, variations);
  }
  return {{"name", family},
          {"fullName", name(face, 4)},
          {"scripts", scripts.join(" ")},
          {"ranges", ranges.join("  ")},
          {"category", category},
          {"axes", axes.join(", ")},

          {"style", QString::fromUtf8(face->style_name)},
          {"sha", hash(b)},
          {"size", b.size()},
          {"glyphs", int(face->num_glyphs)},
          {"covered", total - missing.size()},
          {"total", total},
          {"missing", missing.join(" ")},
          {"weight", os ? int(os->usWeightClass) : 0},
          {"format", b.startsWith("OTTO") ? "OTF" : "TTF"},
          {"version", name(face, 5)},
          {"designer", name(face, 9)},
          {"manufacturer", name(face, 8)},
          {"copyright", name(face, 0)},
          {"licenseText", name(face, 13)},
          {"variable", bool(FT_HAS_MULTIPLE_MASTERS(face))},
          {"mono", bool(FT_IS_FIXED_WIDTH(face))}};
}
struct Candidate {
  QByteArray data;
  QVariantMap meta;
};
using Batch = QVector<Candidate>;

inline bool appendFace(Batch &out, const QByteArray &bytes, int &remaining) {
  if (out.size() >= 24 || bytes.size() > remaining || bytes.isEmpty())
    return false;
  auto m = inspect(bytes);
  if (m.isEmpty())
    return false;
  remaining -= bytes.size();
  for (const auto &face : out)
    if (face.meta["sha"] == m["sha"])
      return true;
  out.append({bytes, m});
  return true;
}

// Rebuild a standalone SFNT per collection face. Offsets in TTC/OTC tables
// address the original collection, so slicing the input cannot isolate a face.
inline bool collect(Batch &out, const QByteArray &data, int &remaining) {
  if (!data.startsWith("ttcf"))
    return appendFace(out, data, remaining);
  if (data.size() < 16 || data.size() > limit)
    return false;
  const auto *raw = reinterpret_cast<const uchar *>(data.constData());
  quint32 count = qFromBigEndian<quint32>(raw + 8);
  if (!count || count > 24 || data.size() < int(12 + count * 4))
    return false;
  for (quint32 i = 0; i < count; ++i) {
    auto off = qFromBigEndian<quint32>(raw + 12 + 4 * i);
    if (off > quint32(data.size() - 12))
      return false;
    auto n = qFromBigEndian<quint16>(raw + off + 4);
    if (!n || n > 256 || off + 12 + 16 * n > quint32(data.size()))
      return false;
    QByteArray bytes = data.mid(off, 12 + 16 * n);
    int head = -1;
    QSet<quint32> tags;
    for (int j = 0; j < n; ++j) {
      int pos = 12 + 16 * j;
      const auto *entry = raw + off + pos;
      auto tag = qFromBigEndian<quint32>(entry);
      auto start = qFromBigEndian<quint32>(entry + 8);
      auto length = qFromBigEndian<quint32>(entry + 12);
      if (tags.contains(tag) || start > quint32(data.size()) ||
          length > quint32(data.size()) - start || length > quint32(limit) ||
          bytes.size() + int(length) > qMin(limit, remaining))
        return false;
      tags.insert(tag);
      const int dest = bytes.size();
      qToBigEndian<quint32>(dest, bytes.data() + pos + 8);
      bytes.append(data.constData() + start, int(length));
      while (bytes.size() % 4)
        bytes.append(char(0));
      if (tag == 0x68656164) {
        if (length < 12)
          return false;
        head = dest + 8;
        qToBigEndian<quint32>(0, bytes.data() + head);
      }
      quint32 sum = 0;
      for (int k = dest; k < bytes.size(); k += 4)
        sum += qFromBigEndian<quint32>(bytes.constData() + k);
      qToBigEndian<quint32>(sum, bytes.data() + pos + 4);
    }
    if (head < 0)
      return false;
    quint32 adjustment = 0xB1B0AFBA;
    for (int k = 0; k < bytes.size(); k += 4)
      adjustment -= qFromBigEndian<quint32>(bytes.constData() + k);
    qToBigEndian<quint32>(adjustment, bytes.data() + head);
    if (!appendFace(out, bytes, remaining))
      return false;
  }
  return true;
}

// A port without Minizip can still open standalone fonts and collections.
struct ZipApi {
  QLibrary module{"minizip", 1};
#define ZIP_FN(fn)                                                             \
  decltype(&fn) fn##Ptr = reinterpret_cast<decltype(&fn)>(module.resolve(#fn))
  ZIP_FN(unzOpen64);
  ZIP_FN(unzClose);
  ZIP_FN(unzGetGlobalInfo64);
  ZIP_FN(unzGoToFirstFile);
  ZIP_FN(unzGoToNextFile);
  ZIP_FN(unzGetCurrentFileInfo64);
  ZIP_FN(unzOpenCurrentFile);
  ZIP_FN(unzReadCurrentFile);
  ZIP_FN(unzCloseCurrentFile);
  ZIP_FN(zipOpen64);
  ZIP_FN(zipOpenNewFileInZip);
  ZIP_FN(zipWriteInFileInZip);
  ZIP_FN(zipCloseFileInZip);
  ZIP_FN(zipClose);
#undef ZIP_FN
  bool available() const {
    return unzOpen64Ptr && unzClosePtr && unzGetGlobalInfo64Ptr &&
           unzGoToFirstFilePtr && unzGoToNextFilePtr &&
           unzGetCurrentFileInfo64Ptr && unzOpenCurrentFilePtr &&
           unzReadCurrentFilePtr && unzCloseCurrentFilePtr;
  }
};
inline const ZipApi &zipApi() {
  static const ZipApi api;
  return api;
}

inline bool writeBundle(const QString &path, const QByteArray &name,
                        const QByteArray &data, const QByteArray &terms) {
  const auto &z = zipApi();
  if (!z.zipOpen64Ptr || !z.zipOpenNewFileInZipPtr ||
      !z.zipWriteInFileInZipPtr || !z.zipCloseFileInZipPtr || !z.zipClosePtr)
    return false;
  auto file =
      z.zipOpen64Ptr(QFile::encodeName(path).constData(), APPEND_STATUS_CREATE);
  if (!file)
    return false;
  auto add = [&](const QByteArray &filename, const QByteArray &bytes) {
    if (z.zipOpenNewFileInZipPtr(file, filename.constData(), nullptr, nullptr,
                                 0, nullptr, 0, nullptr, 0, 0) != ZIP_OK)
      return false;
    bool ok = z.zipWriteInFileInZipPtr(file, bytes.constData(), bytes.size()) ==
              ZIP_OK;
    return z.zipCloseFileInZipPtr(file) == ZIP_OK && ok;
  };
  const bool success = add(name, data) && add("OFL.txt", terms);
  return z.zipClosePtr(file, nullptr) == ZIP_OK && success;
}

inline Batch parse(const QByteArray &data) {
  Batch out;
  int remaining = limit * 2;
  if (data.isEmpty() || data.size() > limit)
    return {};
  if (!data.startsWith("PK\003\004"))
    return collect(out, data, remaining) ? out : Batch{};
  auto &api = zipApi();
  // Open only a private snapshot, never an archive-controlled filename.
  QTemporaryFile file;
  if (!api.available() || !file.open() || file.write(data) != data.size() ||
      !file.flush())
    return {};
  auto zip = api.unzOpen64Ptr(QFile::encodeName(file.fileName()).constData());
  if (!zip)
    return {};
  auto close = qScopeGuard([&] { api.unzClosePtr(zip); });
  unz_global_info64 info{};
  if (api.unzGetGlobalInfo64Ptr(zip, &info) != UNZ_OK || !info.number_entry ||
      info.number_entry > 64 || api.unzGoToFirstFilePtr(zip) != UNZ_OK)
    return {};
  int budget = limit * 2;
  QSet<QByteArray> paths;
  for (int i = 0; i < int(info.number_entry); ++i) {
    if (i && api.unzGoToNextFilePtr(zip) != UNZ_OK)
      return {};
    unz_file_info64 entry{};
    char name[1025]{};
    if (api.unzGetCurrentFileInfo64Ptr(zip, &entry, name, sizeof(name), nullptr,
                                       0, nullptr, 0) != UNZ_OK ||
        entry.size_filename == 0 || entry.size_filename >= sizeof(name) ||
        (entry.flag & 1) ||
        (entry.compression_method != 0 && entry.compression_method != 8) ||
        entry.uncompressed_size > quint64(qMin(limit, budget)) ||
        entry.compressed_size > quint64(data.size()))
      return {};
    QByteArray path(name, entry.size_filename);
    if (path.startsWith('/') || path.contains('\\') || path.contains(':') ||
        path.contains(char(0)) || path.split('/').contains("..") ||
        path.split('/').contains(".") || paths.contains(path))
      return {};
    paths.insert(path);
    const auto kind = (entry.external_fa >> 16) & 0170000;
    if (path.endsWith('/')) {
      if ((kind && kind != 0040000) || entry.uncompressed_size)
        return {};
      continue;
    }
    if ((kind && kind != 0100000) || api.unzOpenCurrentFilePtr(zip) != UNZ_OK)
      return {};
    QByteArray bytes(int(entry.uncompressed_size) + 1, Qt::Uninitialized);
    int read = 0, amount;
    while ((amount = api.unzReadCurrentFilePtr(zip, bytes.data() + read,
                                               bytes.size() - read)) > 0) {
      read += amount;
      if (read == bytes.size())
        break;
    }
    if (api.unzCloseCurrentFilePtr(zip) != UNZ_OK || amount < 0 ||
        read != int(entry.uncompressed_size))
      return {};
    bytes.resize(read);
    budget -= read;
    if (bytes.startsWith("PK\003\004"))
      return {};
    const auto suffix = path.split('.').last().toLower();
    if (suffix == "ttf" || suffix == "otf" || suffix == "ttc" ||
        suffix == "otc" || bytes.startsWith("ttcf") ||
        bytes.startsWith("OTTO") ||
        bytes.startsWith(QByteArray::fromHex("00010000"))) {
      if (!collect(out, bytes, remaining))
        return {};
    }
  }
  return out;
}

} // namespace Font
