import 'dart:io';
import 'dart:isolate';
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'wiki_zip_fs.dart';

/// Wiki 离线模式服务（阅后即焚版）
///
/// 文件布局：
/// ```
/// {appDocDir}/
///   offline_wiki/
///     mtf-wiki-site.zip           ← 标准命名的 ZIP（只保留压缩包）
///     .mtf-wiki-site.version      ← 版本日志："2026-05-24"
///     ftm-wiki-site.zip
///     .ftm-wiki-site.version
///     rle-wiki-site.zip
///     .rle-wiki-site.version
///   live_mtf_site/                ← 临时解压（打开时创建，关闭即焚）
///   live_ftm_site/
///   live_rle_site/
/// ```
class WikiOfflineService {
  WikiOfflineService._();

  static final WikiOfflineService instance = WikiOfflineService._();

  static String? _cachedDocDirPath;

  static Future<String> _docDirPath() async {
    final cached = _cachedDocDirPath;
    if (cached != null) return cached;
    final docDir = await getApplicationDocumentsDirectory();
    _cachedDocDirPath = docDir.path;
    return docDir.path;
  }

  // ==================================================================
  // 路径
  // ==================================================================

  /// 离线 ZIP 统一存放目录
  static Future<Directory> get offlineWikiDir async {
    final docPath = await _docDirPath();
    final dir = Directory('$docPath/offline_wiki');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// ZIP 文件路径
  static Future<String> zipPath(String wikiType) async {
    final dir = await offlineWikiDir;
    return '${dir.path}/$wikiType-wiki-site.zip';
  }

  /// 版本日志路径
  static Future<String> versionLogPath(String wikiType) async {
    final dir = await offlineWikiDir;
    return '${dir.path}/.$wikiType-wiki-site.version';
  }

  /// 临时解压目录
  static Future<String> extractRootPath(String wikiType) async {
    final docPath = await _docDirPath();
    return '$docPath/live_${wikiType}_site';
  }

  // ==================================================================
  // 离线开关
  // ==================================================================

  static Future<bool> isOfflineEnabled(String wikiType) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('wiki_offline_enabled_$wikiType') ?? false;
  }

  static Future<void> setOfflineEnabled(String wikiType, bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('wiki_offline_enabled_$wikiType', enabled);
  }

  // ==================================================================
  // 版本管理
  // ==================================================================

  /// 读取当前离线版本日期
  static Future<String?> readVersion(String wikiType) async {
    try {
      final f = File(await versionLogPath(wikiType));
      if (await f.exists()) return await f.readAsString();
    } catch (_) {}
    return null;
  }

  /// 写入当前离线版本日期
  static Future<void> writeVersion(String wikiType, String date) async {
    try {
      // 确保目录存在
      await offlineWikiDir;
      await File(await versionLogPath(wikiType)).writeAsString(date);
    } catch (_) {}
  }

  // ==================================================================
  // 阅后即焚：现场解压 / 清理
  // ==================================================================

  /// 判断 ZIP 文件是否存在
  static Future<bool> hasOfflineZip(String wikiType) async {
    try {
      return await File(await zipPath(wikiType)).exists();
    } catch (_) {
      return false;
    }
  }

  /// 打开零落盘直读 ZIP 虚拟文件系统（只解析 Central Directory，不解压落盘）。
  static Future<WikiZipFs?> openOfflineZipFs(String wikiType) async {
    try {
      final path = await zipPath(wikiType);
      return await WikiZipFs.open(path);
    } catch (e) {
      debugPrint('[$wikiType] 打开直读 ZIP 失败: $e');
      return null;
    }
  }

  /// 现场解压 ZIP 到临时目录，返回实际站点路径
  ///
  /// 返回的 sitePath 会自动探测 ZIP 内是否含版本号子目录
  /// （如 `rle-wiki-site-2026-05-24/`），指向真正含 index.html 的目录。
  /// 如果 ZIP 不存在或解压失败，返回 `null`。
  static Future<String?> extractZipToTemp(String wikiType) async {
    try {
      final zipFilePath = await zipPath(wikiType);
      final zipFile = File(zipFilePath);
      if (!await zipFile.exists()) return null;

      // 清理上一次解压残留
      await cleanupExtracted(wikiType);

      final extractDir = await extractRootPath(wikiType);

      // 在后台 Isolate 中流式解压，避免阻塞 UI 线程及全量读入字节数组
      return await Isolate.run(() => _extractZipAndDetectRoot(zipFilePath, extractDir, wikiType));
    } catch (e) {
      debugPrint('[$wikiType] 解压失败: $e');
      return null;
    }
  }

  static String? _extractZipAndDetectRoot(
    String zipFilePath,
    String extractDir,
    String wikiType,
  ) {
    final input = InputFileStream(zipFilePath);
    try {
      final archive = ZipDecoder().decodeBuffer(input);
      for (final f in archive) {
        if (f.isFile) {
          final outFile = File('$extractDir/${f.name}');
          outFile.parent.createSync(recursive: true);
          final out = OutputFileStream(outFile.path);
          try {
            f.writeContent(out);
          } finally {
            out.close();
          }
        } else {
          Directory('$extractDir/${f.name}').createSync(recursive: true);
        }
      }
    } finally {
      input.close();
    }

    final rootDir = Directory(extractDir);
    if (!rootDir.existsSync()) return null;

    // 1. 先找直接包含 index.html 的子目录（处理版本号外壳）
    final entries = rootDir.listSync();
    for (final entry in entries) {
      if (entry is Directory && File('${entry.path}/index.html').existsSync()) {
        return entry.path;
      }
    }

    // 2. 根目录直接有 index.html
    if (File('$extractDir/index.html').existsSync()) {
      return extractDir;
    }

    // 3. 找包含 assets/ 目录的最浅层级
    String? siteRoot;
    int bestDepth = 99999;
    final allEntities = rootDir.listSync(recursive: true);
    for (final entity in allEntities) {
      if (entity is Directory && entity.path.endsWith('/assets')) {
        final parent = entity.parent;
        final depth =
            parent.path.replaceFirst(extractDir, '').split('/').length;
        if (depth < bestDepth) {
          bestDepth = depth;
          siteRoot = parent.path;
        }
      }
    }
    if (siteRoot != null) {
      return siteRoot;
    }

    // 4. 最后兜底：找任意最浅 index.html 的父目录
    String? bestDir;
    int bestDepth2 = 99999;
    for (final f in allEntities) {
      if (f is File && f.path.endsWith('/index.html')) {
        final parentDir = f.parent.path;
        final depth =
            parentDir.replaceFirst(extractDir, '').split('/').length;
        if (depth < bestDepth2) {
          bestDepth2 = depth;
          bestDir = parentDir;
        }
      }
    }
    return bestDir ?? extractDir;
  }

  /// 删除临时解压目录（阅后即焚）
  static Future<void> cleanupExtracted(String wikiType) async {
    try {
      final dir = Directory(await extractRootPath(wikiType));
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  // ==================================================================
  // 完整删除（关闭离线时调用）
  // ==================================================================

  /// 删除 ZIP + 版本日志 + 解压残留
  static Future<void> deleteAllOfflineData(String wikiType) async {
    try {
      // 删 ZIP
      final zip = File(await zipPath(wikiType));
      if (await zip.exists()) await zip.delete();
    } catch (_) {}

    try {
      // 删版本日志
      final log = File(await versionLogPath(wikiType));
      if (await log.exists()) await log.delete();
    } catch (_) {}

    // 删解压残留
    await cleanupExtracted(wikiType);
  }

  // ==================================================================
  // 磁盘空间计算
  // ==================================================================

  /// 计算 ZIP + 解压文件的大小
  static Future<int> getOfflineDiskSizeBytes(String wikiType) async {
    int total = 0;
    try {
      final zip = File(await zipPath(wikiType));
      if (await zip.exists()) total += await zip.length();
    } catch (_) {}

    try {
      final dir = Directory(await extractRootPath(wikiType));
      if (await dir.exists()) {
        await for (final entity in dir.list(recursive: true)) {
          if (entity is File) {
            total += await entity.length();
          }
        }
      }
    } catch (_) {}

    return total;
  }

  static Future<String> getOfflineDiskSizeFormatted(String wikiType) async {
    final bytes = await getOfflineDiskSizeBytes(wikiType);
    return _formatBytes(bytes);
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}
