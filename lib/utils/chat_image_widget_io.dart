import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

Widget _imagePlaceholder(BuildContext context, {double? width, double? height}) {
  final w = width ?? 200.0;
  final h = height ?? 200.0;
  return Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      color: const Color(0xFFE8A0BF).withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Center(
      child: Icon(Icons.image_outlined, size: 48, color: Color(0xFF999999)),
    ),
  );
}

/// Mobile/desktop: hiển thị ảnh từ file path, URL hoặc data URL.
Widget buildChatImageWidget(
  BuildContext context,
  String source, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
}) {
  final w = width ?? 200.0;
  final h = height ?? 200.0;
  if (source.startsWith('data:')) {
    try {
      final base64 = source.contains(',') ? source.split(',').last : source;
      final bytes = base64Decode(base64);
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          bytes,
          width: w,
          height: h,
          fit: fit,
          errorBuilder: (_, __, ___) => _imagePlaceholder(context, width: w, height: h),
        ),
      );
    } catch (_) {
      return _imagePlaceholder(context, width: w, height: h);
    }
  }
  if (source.startsWith('http') || source.startsWith('blob:')) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        source,
        width: w,
        height: h,
        fit: fit,
        errorBuilder: (_, __, ___) => _imagePlaceholder(context, width: w, height: h),
      ),
    );
  }
  if (source.isEmpty) return _imagePlaceholder(context, width: w, height: h);
  final file = File(source);
  if (!file.existsSync()) return _imagePlaceholder(context, width: w, height: h);
  return ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: Image.file(
      file,
      width: w,
      height: h,
      fit: fit,
      errorBuilder: (_, __, ___) => _imagePlaceholder(context, width: w, height: h),
    ),
  );
}
