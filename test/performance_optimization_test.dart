import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trans_prism/models/drug_model.dart';
import 'package:trans_prism/models/medication_log.dart';
import 'package:trans_prism/services/medical_directory_service.dart';
import 'package:trans_prism/services/medication_service.dart';
import 'package:trans_prism/services/wiki_zip_fs.dart';

/// 旧版打开离线 Wiki 的全量解压实现，用于同环境对比真实耗时。
Future<String?> _legacyExtractZipToTemp(String zipPath, String extractDir) async {
  final dir = Directory(extractDir);
  if (await dir.exists()) {
    await dir.delete(recursive: true);
  }
  final bytes = await File(zipPath).readAsBytes();
  final archive = ZipDecoder().decodeBytes(bytes);
  for (final f in archive) {
    if (f.isFile) {
      File('$extractDir/${f.name}')
        ..createSync(recursive: true)
        ..writeAsBytesSync(f.content as List<int>);
    } else {
      Directory('$extractDir/${f.name}').createSync(recursive: true);
    }
  }
  for (final entry in dir.listSync()) {
    if (entry is Directory && File('${entry.path}/index.html').existsSync()) {
      return entry.path;
    }
  }
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is Directory && entity.path.endsWith('/assets')) {
      return entity.parent.path;
    }
  }
  return extractDir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WikiZipFs 零落盘直读与基准对比', () {
    late Directory tempRoot;
    late String zipPath;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('wiki_zip_fs_test_');
      zipPath = '${tempRoot.path}/mtf-wiki-site.zip';

      final archive = Archive();
      const prefix = 'mtf-wiki-site-2026-10-01';

      void addText(String rel, String text, {bool store = false}) {
        final bytes = utf8.encode(text);
        final file = ArchiveFile('$prefix/$rel', bytes.length, bytes);
        file.compress = !store;
        archive.addFile(file);
      }

      addText(
        'zh-cn/docs/index.html',
        '<html><script src="https://example.com/a.js"></script><body>首页</body></html>',
      );
      addText('zh-cn/docs/campus.html', '<html><body>Clean URL 页面</body></html>');
      addText('zh-cn/docs/中文指南/index.html', '<html><body>中文目录页面</body></html>');
      addText('assets/app.webp', 'WEBP_BINARY_PLACEHOLDER', store: true);

      // 填充 500 个压缩页面，模拟真实 Wiki 离线包规模
      for (int i = 0; i < 500; i++) {
        addText(
          'zh-cn/docs/page_$i.html',
          '<html><head><title>Page $i</title></head><body>${'内容段落 $i ' * 40}</body></html>',
        );
        addText(
          'assets/chunk_$i.js',
          'console.log("chunk $i", "${'x' * 200}");',
        );
      }

      final zipBytes = ZipEncoder().encode(archive)!;
      await File(zipPath).writeAsBytes(zipBytes, flush: true);
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('正确探测站点根目录、Clean URL、中文路径、https 剥离、防路径穿越与并发读取', () async {
      final fs = await WikiZipFs.open(zipPath);
      expect(fs, isNotNull);
      final zipFs = fs!;

      try {
        expect(zipFs.siteRootPrefix, 'mtf-wiki-site-2026-10-01/');
        expect(zipFs.detectIndexPath('/zh-cn/docs/index.html'), '/zh-cn/docs/index.html');

        // Clean URL .html 回退
        final campusEntry = zipFs.lookup('/zh-cn/docs/campus');
        expect(campusEntry, isNotNull);
        expect(campusEntry!.name, 'zh-cn/docs/campus.html');

        // URL 编码中文目录 -> /index.html 回退
        final cnEntry = zipFs.lookup('/zh-cn/docs/%E4%B8%AD%E6%96%87%E6%8C%87%E5%8D%97');
        expect(cnEntry, isNotNull);
        expect(cnEntry!.name, 'zh-cn/docs/中文指南/index.html');

        // ZIP_STORED 未压缩条目读取
        final assetEntry = zipFs.lookup('/assets/app.webp');
        expect(assetEntry, isNotNull);
        final assetBytes = await zipFs.readEntryBytes(assetEntry!);
        expect(utf8.decode(assetBytes!), 'WEBP_BINARY_PLACEHOLDER');

        // https:// 剥离
        final indexEntry = zipFs.lookup('/zh-cn/docs/index.html')!;
        final stripped = await zipFs.readEntryBytes(indexEntry, stripHttps: true);
        final strippedText = utf8.decode(stripped!);
        expect(strippedText, isNot(contains('https://')));
        expect(strippedText, contains('http://0.0.0.0/example.com/a.js'));

        // 路径穿越拒绝
        expect(zipFs.lookup('/../etc/passwd'), isNull);
        expect(zipFs.lookup('/zh-cn/../../secret'), isNull);

        // 并发读取 40 个不同条目（验证 RandomAccessFile 异步串行锁不损坏偏移）
        final futures = <Future<Uint8List?>>[];
        for (int i = 0; i < 40; i++) {
          final e = zipFs.lookup('/zh-cn/docs/page_$i')!;
          futures.add(zipFs.readEntryBytes(e));
        }
        final results = await Future.wait(futures);
        for (int i = 0; i < 40; i++) {
          expect(results[i], isNotNull);
          expect(utf8.decode(results[i]!), contains('Page $i'));
        }
      } finally {
        await zipFs.close();
      }
    });

    test('基准对比：WikiZipFs.open + 首屏读取 vs 旧版全量解压落盘', () async {
      final legacySw = Stopwatch()..start();
      final legacySite =
          await _legacyExtractZipToTemp(zipPath, '${tempRoot.path}/legacy_out');
      final legacyHtml =
          await File('$legacySite/zh-cn/docs/index.html').readAsString();
      legacySw.stop();
      expect(legacyHtml, contains('首页'));

      final newSw = Stopwatch()..start();
      final zipFs = (await WikiZipFs.open(zipPath))!;
      final idxPath = zipFs.detectIndexPath('/zh-cn/docs/index.html');
      final idxEntry = zipFs.lookup(idxPath)!;
      final idxBytes = await zipFs.readEntryBytes(idxEntry, stripHttps: true);
      for (int i = 0; i < 5; i++) {
        final jsEntry = zipFs.lookup('/assets/chunk_$i.js')!;
        await zipFs.readEntryBytes(jsEntry, stripHttps: true);
      }
      newSw.stop();
      await zipFs.close();
      expect(utf8.decode(idxBytes!), contains('首页'));

      final legacyUs = legacySw.elapsedMicroseconds;
      final newUs = newSw.elapsedMicroseconds > 0 ? newSw.elapsedMicroseconds : 1;
      final speedup = legacyUs / newUs;
      debugPrint(
        '[BENCH][WikiOffline] legacy=${(legacyUs / 1000).toStringAsFixed(2)}ms '
        'vs zipFs=${(newUs / 1000).toStringAsFixed(2)}ms '
        '(${speedup.toStringAsFixed(1)}x)',
      );
      expect(newUs, lessThan(legacyUs));
    });
  });

  group('MedicationService 缓存一致性与性能基准', () {
    test('缓存命中结果正确，且外部直接覆盖 SharedPreferences 时自动失效', () async {
      final now = DateTime.now();
      final initialLogs = [
        for (int i = 0; i < 200; i++)
          MedicationLog(
            id: 'log_$i',
            medicationId: i.isEven ? 'd1' : 'd2',
            timestamp: now.subtract(Duration(minutes: i)),
            dosage: 2.0,
            injectionSite: 'site_${i % 4}',
          ),
      ];
      SharedPreferences.setMockInitialValues({
        'medication_logs': MedicationLog.listToJson(initialLogs),
        'drug_inventory_list': Drug.listToJson([
          Drug(
            id: 'd1',
            name: 'E2',
            dosage: 2.0,
            currentStock: 20.0,
            intervalValue: 12,
            intervalUnit: IntervalUnit.hours,
          ),
        ]),
      });

      final first = await MedicationService.getLogsForDrug('d1');
      expect(first.length, 100);
      expect(first.first.id, 'log_0');

      // 模拟外部绕过 MedicationService 直接写 SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'medication_logs',
        MedicationLog.listToJson([
          MedicationLog(
            id: 'external_new',
            medicationId: 'd1',
            timestamp: now.add(const Duration(minutes: 1)),
            dosage: 4.0,
            injectionSite: '左臀',
          ),
        ]),
      );

      final afterExternal = await MedicationService.getLogsForDrug('d1');
      expect(afterExternal.length, 1);
      expect(afterExternal.first.id, 'external_new');
      expect(await MedicationService.getLastInjectionSite('d1'), '左臀');

      // 500 条日志连续 200 次查询基准
      final bigLogs = [
        for (int i = 0; i < 500; i++)
          MedicationLog(
            id: 'b_$i',
            medicationId: 'd_${i % 5}',
            timestamp: now.subtract(Duration(minutes: i)),
            dosage: 1.0,
            injectionSite: 'S${i % 3}',
          ),
      ];
      final rawBig = MedicationLog.listToJson(bigLogs);
      await prefs.setString('medication_logs', rawBig);

      final legacySw = Stopwatch()..start();
      for (int i = 0; i < 200; i++) {
        final s = prefs.getString('medication_logs')!;
        final parsed = MedicationLog.listFromJson(s)
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        parsed.where((l) => l.medicationId == 'd_1').toList();
      }
      legacySw.stop();

      // 预热一次后连续 200 次走缓存
      await MedicationService.getLogsForDrug('d_1');
      final cachedSw = Stopwatch()..start();
      for (int i = 0; i < 200; i++) {
        await MedicationService.getLogsForDrug('d_1');
      }
      cachedSw.stop();

      final legacyUs = legacySw.elapsedMicroseconds;
      final cachedUs = cachedSw.elapsedMicroseconds > 0 ? cachedSw.elapsedMicroseconds : 1;
      debugPrint(
        '[BENCH][MedicationService] legacy=${(legacyUs / 1000).toStringAsFixed(2)}ms '
        'vs cached=${(cachedUs / 1000).toStringAsFixed(2)}ms '
        '(${(legacyUs / cachedUs).toStringAsFixed(1)}x)',
      );
      expect(cachedUs, lessThan(legacyUs));
    });
  });

  group('MedicalDirectoryService 预构建索引检索基准', () {
    test('搜索与科室筛选结果准确', () async {
      SharedPreferences.setMockInitialValues({});
      final svc = MedicalDirectoryService();
      await svc.init();
      expect(svc.allInstitutions, isNotEmpty);

      final byDept = svc.filterByDepartment('endocrinology');
      expect(
        byDept.every((inst) => inst.departmentIds.contains('endocrinology')),
        isTrue,
      );

      final res = svc.search('北京');
      expect(res.institutions, isNotEmpty);
      expect(svc.search('').institutions.length, svc.allInstitutions.length);
    });
  });
}
