import 'dart:io';
import 'package:flutter/material.dart';

ImageProvider<Object> pawPhotoProvider(String path) {
  final uri = Uri.tryParse(path);
  final ImageProvider<Object> provider = uri != null && uri.scheme == 'https'
      ? NetworkImage(path)
      : FileImage(File(path));
  return ResizeImage(
    provider,
    width: 1200,
    height: 1200,
    policy: ResizeImagePolicy.fit,
  );
}
