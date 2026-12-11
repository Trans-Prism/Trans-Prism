import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image/image.dart' as img;
import 'package:vector_graphics/vector_graphics.dart' as vg;

/// =============================================================================
/// ImageExportService — 多格式图像导出引擎
///
/// 支持格式：PNG / JPEG / WEBP
///
/// 性能优化策略：
///   - SVG → PNG / WEBP：使用引擎原生 `ui.ImageByteFormat.png`（C++ 编码）
///     跳过纯 Dart `package:image` PNG 编码。
///   - SVG → JPEG：提取 rawRgba 后投递到后台 `Isolate` 编码，避免卡顿 UI。
///   - 位图缩放/编码（PNG/JPEG/WEBP 中间 PNG）：统一投递到后台 `Isolate`。
/// =============================================================================
class ImageExportService {
  ImageExportService._();

  /// 支持的导出格式
  static const Set<String> supportedFormats = {'png', 'jpeg', 'webp'};

  // ─── 核心导出方法 ─────────────────────────────────────────────

  /// 将 SVG 资源导出为指定格式的位图
  static Future<Uint8List?> encodeSvgToBitmap({
    required String assetPath,
    required String format,
    required double targetWidth,
  }) async {
    assert(supportedFormats.contains(format), 'Unsupported format: $format');

    try {
      final String svgString = await rootBundle.loadString(assetPath);
      return await _rasterizeSvgString(
        svgString: svgString,
        format: format,
        targetWidth: targetWidth,
      );
    } catch (e, s) {
      debugPrint('❌ [ImageExportService] 导出失败: $e');
      debugPrint('❌ [ImageExportService] 堆栈: $s');
      return null;
    }
  }

  // ─── 本地图片转换 ─────────────────────────────────────────────

  /// 将本地图片文件（SVG 或位图）转换为指定格式和分辨率
  static Future<Uint8List?> convertLocalImage({
    required String filePath,
    required String targetFormat,
    required double targetWidth,
  }) async {
    assert(
      supportedFormats.contains(targetFormat),
      'Unsupported format: $targetFormat',
    );

    try {
      if (filePath.toLowerCase().endsWith('.svg')) {
        final svgString = await File(filePath).readAsString();
        return await _rasterizeSvgString(
          svgString: svgString,
          format: targetFormat,
          targetWidth: targetWidth,
        );
      } else {
        final fileBytes = await File(filePath).readAsBytes();
        return await _convertLocalBitmapBytes(
          fileBytes: fileBytes,
          targetFormat: targetFormat,
          targetWidth: targetWidth,
        );
      }
    } catch (e, s) {
      debugPrint('❌ [ImageExportService] convertLocalImage 失败: $e');
      debugPrint('❌ [ImageExportService] 堆栈: $s');
      return null;
    }
  }

  // ─── Web 兼容的字节版方法 ──────────────────────────────────────

  /// 将本地图片字节（SVG 或位图）转换为指定格式和分辨率
  static Future<Uint8List?> convertLocalImageBytes({
    required String fileName,
    required Uint8List fileBytes,
    required String targetFormat,
    required double targetWidth,
  }) async {
    assert(
      supportedFormats.contains(targetFormat),
      'Unsupported format: $targetFormat',
    );

    try {
      if (fileName.toLowerCase().endsWith('.svg')) {
        final svgString = utf8.decode(fileBytes, allowMalformed: true);
        return await _rasterizeSvgString(
          svgString: svgString,
          format: targetFormat,
          targetWidth: targetWidth,
        );
      } else {
        return await _convertLocalBitmapBytes(
          fileBytes: fileBytes,
          targetFormat: targetFormat,
          targetWidth: targetWidth,
        );
      }
    } catch (e, s) {
      debugPrint('❌ [ImageExportService] convertLocalImageBytes 失败: $e');
      debugPrint('❌ [ImageExportService] 堆栈: $s');
      return null;
    }
  }

  /// 统一的 SVG 栅格化与多格式编码管线
  static Future<Uint8List?> _rasterizeSvgString({
    required String svgString,
    required String format,
    required double targetWidth,
  }) async {
    ui.Picture? picture;
    ui.Picture? scaledPicture;
    ui.Image? image;

    try {
      final loader = SvgStringLoader(svgString);
      final PictureInfo pictureInfo = await vg.vg.loadPicture(
        loader,
        null,
        clipViewbox: true,
      );

      picture = pictureInfo.picture;
      final Size originalSize = pictureInfo.size;

      if (originalSize.width <= 0 || originalSize.height <= 0) {
        throw Exception('无效的 SVG 尺寸: $originalSize');
      }
      final double aspectRatio = originalSize.height / originalSize.width;
      final double targetHeight = (targetWidth * aspectRatio).ceilToDouble();

      final int w = targetWidth.ceil();
      final int h = targetHeight.ceil();
      final double scale = targetWidth / originalSize.width;

      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder);

      // JPEG 无透明通道：先绘制纯白背景，避免透明区变黑
      if (format == 'jpeg') {
        canvas.drawRect(
          Rect.fromLTWH(0, 0, targetWidth, targetHeight),
          Paint()..color = Colors.white,
        );
      }

      canvas.scale(scale, scale);
      canvas.drawPicture(picture);

      scaledPicture = recorder.endRecording();
      image = await scaledPicture.toImage(w, h);

      if (format == 'png') {
        final ByteData? pngData = await image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (pngData == null) {
          throw Exception('原生 PNG 编码失败');
        }
        return pngData.buffer.asUint8List(
          pngData.offsetInBytes,
          pngData.lengthInBytes,
        );
      }

      if (format == 'webp') {
        // 先用引擎原生 PNG 编码，再转码 WEBP，省去纯 Dart PNG 编码的大量耗时
        final ByteData? pngData = await image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (pngData == null) {
          throw Exception('原生 PNG 编码失败');
        }
        final pngBytes = pngData.buffer.asUint8List(
          pngData.offsetInBytes,
          pngData.lengthInBytes,
        );
        return await FlutterImageCompress.compressWithList(
          pngBytes,
          format: CompressFormat.webp,
          quality: 95,
        );
      }

      // JPEG：提取 RGBA 后交给后台 Isolate 编码
      final ByteData? rawBytes = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (rawBytes == null) {
        throw Exception('raw RGBA 提取失败');
      }
      final rawRgba = rawBytes.buffer.asUint8List(
        rawBytes.offsetInBytes,
        rawBytes.lengthInBytes,
      );
      return await compute(
        _encodeJpegFromRgbaTask,
        _RgbaEncodeTask(rawBytes: rawRgba, width: w, height: h),
      );
    } finally {
      image?.dispose();
      scaledPicture?.dispose();
      picture?.dispose();
    }
  }

  /// 从字节数据转换本地位图（PNG/JPEG/WEBP）
  static Future<Uint8List?> _convertLocalBitmapBytes({
    required Uint8List fileBytes,
    required String targetFormat,
    required double targetWidth,
  }) async {
    final isolateOutput = await compute(
      _convertBitmapTask,
      _BitmapConvertTask(
        fileBytes: fileBytes,
        targetFormat: targetFormat,
        targetWidth: targetWidth,
      ),
    );
    if (isolateOutput == null) return null;

    if (targetFormat == 'webp') {
      return await FlutterImageCompress.compressWithList(
        isolateOutput,
        format: CompressFormat.webp,
        quality: 95,
      );
    }
    return isolateOutput;
  }

  /// 将带有 Alpha 通道的图像与纯白底色混合（纯整数算术，为 JPEG 编码做准备）
  static img.Image _compositeOnWhite(img.Image src) {
    final img.Image dst = img.Image(width: src.width, height: src.height);
    for (int y = 0; y < src.height; y++) {
      for (int x = 0; x < src.width; x++) {
        final px = src.getPixel(x, y);
        final int a = px.a.toInt();
        if (a >= 255) {
          dst.setPixelRgba(x, y, px.r, px.g, px.b, 255);
        } else if (a <= 0) {
          dst.setPixelRgba(x, y, 255, 255, 255, 255);
        } else {
          final int invA = 255 - a;
          final int r = (px.r.toInt() * a + 255 * invA + 127) ~/ 255;
          final int g = (px.g.toInt() * a + 255 * invA + 127) ~/ 255;
          final int b = (px.b.toInt() * a + 255 * invA + 127) ~/ 255;
          dst.setPixelRgba(x, y, r, g, b, 255);
        }
      }
    }
    return dst;
  }
}

class _RgbaEncodeTask {
  final Uint8List rawBytes;
  final int width;
  final int height;

  const _RgbaEncodeTask({
    required this.rawBytes,
    required this.width,
    required this.height,
  });
}

Uint8List _encodeJpegFromRgbaTask(_RgbaEncodeTask task) {
  final img.Image image = img.Image.fromBytes(
    width: task.width,
    height: task.height,
    bytes: task.rawBytes.buffer,
    bytesOffset: task.rawBytes.offsetInBytes,
    numChannels: 4,
  );
  return img.encodeJpg(image, quality: 95);
}

class _BitmapConvertTask {
  final Uint8List fileBytes;
  final String targetFormat;
  final double targetWidth;

  const _BitmapConvertTask({
    required this.fileBytes,
    required this.targetFormat,
    required this.targetWidth,
  });
}

Uint8List? _convertBitmapTask(_BitmapConvertTask task) {
  final img.Image? originalImage = img.decodeImage(task.fileBytes);
  if (originalImage == null || originalImage.width <= 0) {
    return null;
  }

  final double aspectRatio = originalImage.height / originalImage.width;
  final int targetW = task.targetWidth.toInt();
  final int targetH = (task.targetWidth * aspectRatio).round();

  final img.Image resizedImage =
      (originalImage.width == targetW && originalImage.height == targetH)
          ? originalImage
          : img.copyResize(
              originalImage,
              width: targetW,
              height: targetH,
              interpolation: img.Interpolation.linear,
            );

  switch (task.targetFormat) {
    case 'png':
    case 'webp':
      return img.encodePng(resizedImage);
    case 'jpeg':
      if (resizedImage.hasAlpha) {
        final whiteBg = ImageExportService._compositeOnWhite(resizedImage);
        return img.encodeJpg(whiteBg, quality: 95);
      }
      return img.encodeJpg(resizedImage, quality: 95);
    default:
      return null;
  }
}
