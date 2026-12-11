import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// 离线 Wiki ZIP 中单个条目的元数据（来自 Central Directory）
class WikiZipEntry {
  final String name;
  final int compressionMethod;
  final int compressedSize;
  final int uncompressedSize;
  final int localHeaderOffset;
  final bool isDirectory;

  const WikiZipEntry({
    required this.name,
    required this.compressionMethod,
    required this.compressedSize,
    required this.uncompressedSize,
    required this.localHeaderOffset,
    required this.isDirectory,
  });
}

/// 离线 Wiki 零落盘随机访问虚拟文件系统。
///
/// 通过只读取 ZIP 末尾 EOCD 与 Central Directory 建立内存索引，
/// 在 WebView 请求资源时按需定位 Local File Header 并使用原生 C++ `ZLibDecoder`
/// 解压单个条目，避免打开 Wiki 时全量解压数千文件落盘。
class WikiZipFs {
  WikiZipFs._({
    required RandomAccessFile raf,
    required Map<String, WikiZipEntry> entries,
    required String siteRootPrefix,
  })  : _raf = raf,
        _entries = entries,
        _siteRootPrefix = siteRootPrefix;

  static const int _eocdSignature = 0x06054b50;
  static const int _cdSignature = 0x02014b50;
  static const int _localHeaderSignature = 0x04034b50;
  static const int _maxEocdSearchWindow = 65557; // 22 + 65535
  static const int _maxCacheBytes = 24 * 1024 * 1024;
  static const int _maxSingleCachedEntryBytes = 4 * 1024 * 1024;

  final RandomAccessFile _raf;
  final Map<String, WikiZipEntry> _entries;
  final String _siteRootPrefix;

  /// LRU 内存缓存：key = "$stripFlag|${entry.name}"
  final LinkedHashMap<String, Uint8List> _lruCache =
      LinkedHashMap<String, Uint8List>();
  int _cachedBytes = 0;

  /// 串行化 RandomAccessFile 的 seek + read 操作，防止 WebView 并发请求互相覆盖文件指针。
  Future<void> _ioQueue = Future<void>.value();
  bool _closed = false;

  String get siteRootPrefix => _siteRootPrefix;
  int get entryCount => _entries.length;

  /// 打开 ZIP 并仅解析 Central Directory；若为 ZIP64、非标准格式或损坏则返回 `null`。
  static Future<WikiZipFs?> open(String zipPath) async {
    RandomAccessFile? raf;
    try {
      final file = File(zipPath);
      if (!await file.exists()) return null;

      raf = await file.open(mode: FileMode.read);
      final fileLen = await raf.length();
      if (fileLen < 22) {
        await raf.close();
        return null;
      }

      final tailSize =
          fileLen < _maxEocdSearchWindow ? fileLen : _maxEocdSearchWindow;
      final tailStart = fileLen - tailSize;
      await raf.setPosition(tailStart);
      final tail = await raf.read(tailSize);
      final tailData = ByteData.sublistView(tail);

      int eocdRelOffset = -1;
      for (int i = tail.length - 22; i >= 0; i--) {
        if (tailData.getUint32(i, Endian.little) == _eocdSignature) {
          final commentLen = tailData.getUint16(i + 20, Endian.little);
          if (i + 22 + commentLen == tail.length) {
            eocdRelOffset = i;
            break;
          }
        }
      }
      if (eocdRelOffset < 0) {
        await raf.close();
        return null;
      }

      final diskNo = tailData.getUint16(eocdRelOffset + 4, Endian.little);
      final cdStartDisk = tailData.getUint16(eocdRelOffset + 6, Endian.little);
      final entryCountOnDisk =
          tailData.getUint16(eocdRelOffset + 8, Endian.little);
      final entryCountTotal =
          tailData.getUint16(eocdRelOffset + 10, Endian.little);
      final cdSize = tailData.getUint32(eocdRelOffset + 12, Endian.little);
      final cdOffset = tailData.getUint32(eocdRelOffset + 16, Endian.little);

      // 多分卷或 ZIP64 回退到常规解压路径
      if (diskNo != 0 ||
          cdStartDisk != 0 ||
          entryCountOnDisk == 0xFFFF ||
          entryCountTotal == 0xFFFF ||
          cdSize == 0xFFFFFFFF ||
          cdOffset == 0xFFFFFFFF ||
          cdOffset + cdSize > fileLen) {
        await raf.close();
        return null;
      }

      await raf.setPosition(cdOffset);
      final cdBytes = await raf.read(cdSize);
      if (cdBytes.length != cdSize) {
        await raf.close();
        return null;
      }

      final cdData = ByteData.sublistView(cdBytes);
      final rawEntries = <WikiZipEntry>[];
      int pos = 0;

      while (pos + 46 <= cdBytes.length) {
        final sig = cdData.getUint32(pos, Endian.little);
        if (sig != _cdSignature) {
          await raf.close();
          return null;
        }

        final flags = cdData.getUint16(pos + 8, Endian.little);
        final method = cdData.getUint16(pos + 10, Endian.little);
        final compressedSize = cdData.getUint32(pos + 20, Endian.little);
        final uncompressedSize = cdData.getUint32(pos + 24, Endian.little);
        final nameLen = cdData.getUint16(pos + 28, Endian.little);
        final extraLen = cdData.getUint16(pos + 30, Endian.little);
        final commentLen = cdData.getUint16(pos + 32, Endian.little);
        final localHeaderOffset = cdData.getUint32(pos + 42, Endian.little);

        final recordEnd = pos + 46 + nameLen + extraLen + commentLen;
        if (recordEnd > cdBytes.length) {
          await raf.close();
          return null;
        }

        // ZIP64 扩展字段或加密条目回退
        if ((flags & 0x01) != 0 ||
            compressedSize == 0xFFFFFFFF ||
            uncompressedSize == 0xFFFFFFFF ||
            localHeaderOffset == 0xFFFFFFFF) {
          await raf.close();
          return null;
        }

        final nameSlice = Uint8List.sublistView(
          cdBytes,
          pos + 46,
          pos + 46 + nameLen,
        );
        final decodedName = _decodeEntryName(nameSlice, utf8Flag: (flags & 0x800) != 0);
        final normalized = _normalizeZipPath(decodedName);
        final isDir = decodedName.endsWith('/') || decodedName.endsWith('\\');

        if (!isDir && method != 0 && method != 8) {
          await raf.close();
          return null;
        }

        if (normalized.isNotEmpty) {
          rawEntries.add(
            WikiZipEntry(
              name: normalized,
              compressionMethod: method,
              compressedSize: compressedSize,
              uncompressedSize: uncompressedSize,
              localHeaderOffset: localHeaderOffset,
              isDirectory: isDir,
            ),
          );
        }

        pos = recordEnd;
      }

      if (rawEntries.isEmpty) {
        await raf.close();
        return null;
      }

      final siteRootPrefix = _detectSiteRootPrefix(rawEntries);
      final entries = <String, WikiZipEntry>{};
      for (final entry in rawEntries) {
        if (entry.isDirectory) continue;
        if (siteRootPrefix.isNotEmpty && !entry.name.startsWith(siteRootPrefix)) {
          continue;
        }
        final rel = siteRootPrefix.isEmpty
            ? entry.name
            : entry.name.substring(siteRootPrefix.length);
        if (rel.isEmpty) continue;
        entries[rel] = WikiZipEntry(
          name: rel,
          compressionMethod: entry.compressionMethod,
          compressedSize: entry.compressedSize,
          uncompressedSize: entry.uncompressedSize,
          localHeaderOffset: entry.localHeaderOffset,
          isDirectory: false,
        );
      }

      return WikiZipFs._(
        raf: raf,
        entries: entries,
        siteRootPrefix: siteRootPrefix,
      );
    } catch (_) {
      try {
        await raf?.close();
      } catch (_) {}
      return null;
    }
  }

  static String _decodeEntryName(Uint8List bytes, {required bool utf8Flag}) {
    if (utf8Flag) {
      return utf8.decode(bytes, allowMalformed: true);
    }
    try {
      return utf8.decode(bytes, allowMalformed: false);
    } catch (_) {
      return latin1.decode(bytes);
    }
  }

  static String _normalizeZipPath(String raw) {
    var path = raw.replaceAll('\\', '/');
    while (path.startsWith('/')) {
      path = path.substring(1);
    }
    while (path.startsWith('./')) {
      path = path.substring(2);
    }
    return path;
  }

  /// 按与磁盘探测一致的 4 级优先级定位站点根前缀（返回带尾斜杠前缀或空串）。
  static String _detectSiteRootPrefix(List<WikiZipEntry> entries) {
    final fileNames = <String>{};
    for (final e in entries) {
      if (!e.isDirectory) {
        fileNames.add(e.name);
      }
    }

    // 1. 顶级子目录直接含 index.html（如 rle-wiki-site-2026-05-24/index.html）
    final topLevelDirs = <String>[];
    for (final name in fileNames) {
      final firstSlash = name.indexOf('/');
      if (firstSlash <= 0) continue;
      final rest = name.substring(firstSlash + 1);
      if (rest == 'index.html') {
        topLevelDirs.add(name.substring(0, firstSlash + 1));
      }
    }
    if (topLevelDirs.isNotEmpty) {
      topLevelDirs.sort();
      return topLevelDirs.first;
    }

    // 2. 根目录直接有 index.html
    if (fileNames.contains('index.html')) {
      return '';
    }

    // 3. 找最浅的 assets/ 目录父前缀
    String? bestAssetsPrefix;
    int bestAssetsDepth = 1 << 30;
    for (final name in fileNames) {
      final idx = name.indexOf('/assets/');
      if (idx >= 0) {
        final prefix = name.substring(0, idx + 1);
        final depth = '/'.allMatches(prefix).length;
        if (depth < bestAssetsDepth) {
          bestAssetsDepth = depth;
          bestAssetsPrefix = prefix;
        }
      } else if (name.startsWith('assets/')) {
        return '';
      }
    }
    if (bestAssetsPrefix != null) {
      return bestAssetsPrefix;
    }

    // 4. 兜底：最浅的 index.html 所在目录
    String? bestIndexPrefix;
    int bestIndexDepth = 1 << 30;
    for (final name in fileNames) {
      if (name == 'index.html') return '';
      if (name.endsWith('/index.html')) {
        final prefix = name.substring(0, name.length - 'index.html'.length);
        final depth = '/'.allMatches(prefix).length;
        if (depth < bestIndexDepth) {
          bestIndexDepth = depth;
          bestIndexPrefix = prefix;
        }
      }
    }
    return bestIndexPrefix ?? '';
  }

  /// 探测首页路径（返回以 `/` 开头的路径）。
  String detectIndexPath(String preferredIndexPath) {
    final candidates = <String>[
      preferredIndexPath,
      '/zh-cn/index.html',
      '/index.html',
    ];
    for (final candidate in candidates) {
      final key = _normalizeZipPath(candidate);
      if (_entries.containsKey(key)) {
        return '/$key';
      }
    }

    String? bestZhCn;
    int bestDepth = 1 << 30;
    for (final key in _entries.keys) {
      if (key.startsWith('zh-cn/') && key.endsWith('/index.html')) {
        final depth = '/'.allMatches(key).length;
        if (depth < bestDepth) {
          bestDepth = depth;
          bestZhCn = '/$key';
        }
      }
    }
    if (bestZhCn != null) return bestZhCn;

    return preferredIndexPath.startsWith('/')
        ? preferredIndexPath
        : '/$preferredIndexPath';
  }

  /// 依据 HTTP 请求路径查找 ZIP 内条目（支持中文解码、Clean URL `.html` 与目录 `/index.html`）。
  WikiZipEntry? lookup(String rawRequestPath) {
    String decoded;
    try {
      decoded = Uri.decodeComponent(rawRequestPath);
    } catch (_) {
      decoded = rawRequestPath;
    }

    final hasTrailingSlash = decoded.endsWith('/');
    final normalized = _normalizeZipPath(decoded);

    // 拒绝路径穿越
    if (normalized.split('/').any((seg) => seg == '..')) {
      return null;
    }

    if (normalized.isEmpty) {
      return _entries['index.html'];
    }

    final cleanPath =
        hasTrailingSlash ? normalized.substring(0, normalized.length - 1) : normalized;
    if (cleanPath.isEmpty) {
      return _entries['index.html'];
    }

    if (hasTrailingSlash) {
      return _entries['$cleanPath/index.html'] ?? _entries[cleanPath];
    }

    return _entries[cleanPath] ??
        _entries['$cleanPath.html'] ??
        _entries['$cleanPath/index.html'];
  }

  /// 按需读取并解压单个条目字节，可选剥离文本资源中的 `https://`。
  Future<Uint8List?> readEntryBytes(
    WikiZipEntry entry, {
    bool stripHttps = false,
  }) async {
    if (_closed) return null;

    final cacheKey = '${stripHttps ? '1' : '0'}|${entry.name}';
    final cached = _lruCache.remove(cacheKey);
    if (cached != null) {
      _lruCache[cacheKey] = cached;
      return cached;
    }

    Uint8List compressed;
    try {
      compressed = await _runSerializedIo(() async {
        if (_closed) {
          throw StateError('WikiZipFs already closed');
        }
        await _raf.setPosition(entry.localHeaderOffset);
        final header = await _raf.read(30);
        if (header.length < 30) {
          throw const FormatException('Truncated local file header');
        }
        final headerData = ByteData.sublistView(header);
        if (headerData.getUint32(0, Endian.little) != _localHeaderSignature) {
          throw const FormatException('Invalid local file header signature');
        }
        final localNameLen = headerData.getUint16(26, Endian.little);
        final localExtraLen = headerData.getUint16(28, Endian.little);
        final dataOffset =
            entry.localHeaderOffset + 30 + localNameLen + localExtraLen;
        if (entry.compressedSize == 0) {
          return Uint8List(0);
        }
        await _raf.setPosition(dataOffset);
        final data = await _raf.read(entry.compressedSize);
        if (data.length != entry.compressedSize) {
          throw const FormatException('Truncated entry payload');
        }
        return data;
      });
    } catch (_) {
      return null;
    }

    Uint8List plain;
    try {
      if (entry.compressionMethod == 0) {
        plain = compressed;
      } else if (entry.compressionMethod == 8) {
        final decoded = ZLibDecoder(raw: true).convert(compressed);
        plain = decoded is Uint8List ? decoded : Uint8List.fromList(decoded);
      } else {
        return null;
      }
    } catch (_) {
      return null;
    }

    if (stripHttps && plain.isNotEmpty) {
      final text = utf8.decode(plain, allowMalformed: true);
      if (text.contains('https://')) {
        plain = Uint8List.fromList(
          utf8.encode(text.replaceAll('https://', 'http://0.0.0.0/')),
        );
      }
    }

    _putCache(cacheKey, plain);
    return plain;
  }

  Future<T> _runSerializedIo<T>(Future<T> Function() action) {
    final prev = _ioQueue.catchError((_) {});
    final task = prev.then((_) => action());
    _ioQueue = task.then((_) {}, onError: (_) {});
    return task;
  }

  void _putCache(String key, Uint8List bytes) {
    if (_closed || bytes.length > _maxSingleCachedEntryBytes) return;

    final existing = _lruCache.remove(key);
    if (existing != null) {
      _cachedBytes -= existing.length;
    }

    while (_cachedBytes + bytes.length > _maxCacheBytes &&
        _lruCache.isNotEmpty) {
      final oldestKey = _lruCache.keys.first;
      final oldestVal = _lruCache.remove(oldestKey);
      if (oldestVal != null) {
        _cachedBytes -= oldestVal.length;
      }
    }

    _lruCache[key] = bytes;
    _cachedBytes += bytes.length;
  }

  List<String> samplePaths({int limit = 50}) {
    return _entries.keys.take(limit).map((p) => '/$p').toList();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _lruCache.clear();
    _cachedBytes = 0;
    try {
      await _ioQueue.catchError((_) {});
    } catch (_) {}
    try {
      await _raf.close();
    } catch (_) {}
  }
}

const Map<String, String> _wikiMimeTypes = <String, String>{
  '.html': 'text/html; charset=utf-8',
  '.htm': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.gif': 'image/gif',
  '.ico': 'image/x-icon',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.ttf': 'font/ttf',
  '.eot': 'application/vnd.ms-fontobject',
  '.xml': 'application/xml; charset=utf-8',
  '.txt': 'text/plain; charset=utf-8',
  '.md': 'text/markdown; charset=utf-8',
};

String mimeTypeForWikiPath(String path) {
  final dot = path.lastIndexOf('.');
  if (dot < 0) return 'application/octet-stream';
  final ext = path.substring(dot).toLowerCase();
  return _wikiMimeTypes[ext] ?? 'application/octet-stream';
}

bool isTextAssetMime(String mime) {
  return mime.contains('text/html') ||
      mime.contains('text/css') ||
      mime.contains('application/javascript') ||
      mime.contains('text/javascript');
}
