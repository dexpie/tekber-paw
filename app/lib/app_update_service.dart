import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

const _downloads = 'https://pawmap.dexpie.web.id/downloads/';
const _maxApkBytes = 250 * 1024 * 1024;

/// The website and Android app consume the same release artifact.
class PawMapRelease {
  const PawMapRelease({
    required this.version,
    required this.versionCode,
    required this.minimumVersionCode,
    required this.name,
    required this.bytes,
    required this.checksum,
    required this.parts,
    required this.notes,
  });

  factory PawMapRelease.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final code = json['versionCode'];
    final minimum = json['minimumVersionCode'];
    final name = json['name'];
    final bytes = json['bytes'];
    final checksum = json['sha256'];
    final parts = json['parts'];
    final notes = json['notes'];
    if (version is! String ||
        !RegExp(r'^\d+\.\d+\.\d+$').hasMatch(version) ||
        code is! int ||
        code < 1 ||
        code > 2100000000 ||
        minimum is! int ||
        minimum < 1 ||
        minimum > code ||
        name is! String ||
        !RegExp(r'^PawMap-[0-9.]+-Android\.apk$').hasMatch(name) ||
        bytes is! int ||
        bytes < 1 ||
        bytes > _maxApkBytes ||
        checksum is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(checksum) ||
        parts is! List ||
        parts.isEmpty ||
        parts.length > 64 ||
        parts.any(
          (part) =>
              part is! String ||
              !RegExp(r'^pawmap-[a-zA-Z0-9._-]+\.bin$').hasMatch(part) ||
              part.contains('..'),
        ) ||
        parts.toSet().length != parts.length ||
        notes is! String ||
        notes.length > 1500) {
      throw const FormatException('Invalid PawMap release');
    }
    return PawMapRelease(
      version: version,
      versionCode: code,
      minimumVersionCode: minimum,
      name: name,
      bytes: bytes,
      checksum: checksum,
      parts: List<String>.unmodifiable(parts),
      notes: notes,
    );
  }

  final String version, name, checksum, notes;
  final int versionCode, minimumVersionCode, bytes;
  final List<String> parts;

  bool isNewerThan(int installedCode) => versionCode > installedCode;
  bool isRequiredFor(int installedCode) => installedCode < minimumVersionCode;

  Map<String, dynamic> toJson() => {
    'version': version,
    'versionCode': versionCode,
    'minimumVersionCode': minimumVersionCode,
    'name': name,
    'bytes': bytes,
    'sha256': checksum,
    'parts': parts,
    'notes': notes,
  };
}

class UpdateCancelled implements Exception {
  const UpdateCancelled();
}

class UpdateDownloadException implements Exception {
  const UpdateDownloadException(this.message);
  final String message;
}

class AppUpdateService {
  AppUpdateService({http.Client Function()? clientFactory})
    : _clientFactory = clientFactory ?? http.Client.new;

  static const channel = MethodChannel('app.pawmap.mobile/updates');
  final http.Client Function() _clientFactory;
  http.Client? _downloader;
  bool _cancelled = false;

  Future<int> installedVersionCode() async {
    final info = await channel.invokeMapMethod<String, dynamic>('appInfo');
    return info!['versionCode'] as int;
  }

  Future<PawMapRelease> fetchRelease() async {
    final client = _clientFactory();
    try {
      final uri = Uri.parse('${_downloads}release.json').replace(
        queryParameters: {'t': '${DateTime.now().millisecondsSinceEpoch}'},
      );
      final request = http.Request('GET', uri)..followRedirects = false;
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw const HttpException('Release unavailable');
      }
      final data = <int>[];
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 12),
      )) {
        data.addAll(chunk);
        if (data.length > 20000) {
          throw const FormatException('Release too large');
        }
      }
      return PawMapRelease.fromJson(
        jsonDecode(utf8.decode(data)) as Map<String, dynamic>,
      );
    } finally {
      client.close();
    }
  }

  void cancelDownload() {
    _cancelled = true;
    _downloader?.close();
  }

  /// Streams the APK into private cache and exposes it only after verification.
  Future<File> download(
    PawMapRelease release, {
    required void Function(double progress) onProgress,
    Directory? cacheDirectory,
  }) async {
    if (_downloader != null) throw StateError('Download already running');
    _cancelled = false;
    final client = _clientFactory();
    _downloader = client;
    RandomAccessFile? output;
    File? partial;
    try {
      final cache = cacheDirectory ?? await getTemporaryDirectory();
      final directory = await Directory(
        '${cache.path}/pawmap-updates',
      ).create(recursive: true);
      partial = File('${directory.path}/update.download');
      final target = File('${directory.path}/update.apk');
      output = await partial.open(mode: FileMode.write);
      var received = 0;
      final progressClock = Stopwatch()..start();
      for (final part in release.parts) {
        _checkCancelled();
        final request = http.Request('GET', Uri.parse('$_downloads$part'))
          ..followRedirects = false;
        final response = await client
            .send(request)
            .timeout(const Duration(seconds: 20));
        if (response.statusCode != 200) {
          throw const HttpException('APK part unavailable');
        }
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 30),
        )) {
          _checkCancelled();
          received += chunk.length;
          if (received > release.bytes) {
            throw const UpdateDownloadException(
              'Ukuran file tidak sesuai. Coba unduh ulang.',
            );
          }
          await output.writeFrom(chunk);
          if (progressClock.elapsedMilliseconds >= 100) {
            onProgress(received / release.bytes);
            progressClock.reset();
          }
        }
      }
      await output.flush();
      await output.close();
      output = null;
      _checkCancelled();
      if (received != release.bytes ||
          (await sha256.bind(partial.openRead()).first).toString() !=
              release.checksum) {
        throw const UpdateDownloadException(
          'File belum lolos pemeriksaan. Coba unduh ulang.',
        );
      }
      _checkCancelled();
      if (await target.exists()) await target.delete();
      final ready = await partial.rename(target.path);
      onProgress(1);
      return ready;
    } catch (_) {
      if (_cancelled) throw const UpdateCancelled();
      rethrow;
    } finally {
      client.close();
      _downloader = null;
      // Storage errors during cleanup must not prevent the next retry.
      try {
        await output?.close();
      } catch (_) {
        /* The OS may already have closed a failed write. */
      }
      try {
        if (partial != null && await partial.exists()) await partial.delete();
      } catch (_) {
        /* The next download truncates this private partial file. */
      }
    }
  }

  void _checkCancelled() {
    if (_cancelled) throw const UpdateCancelled();
  }

  Future<String> install(File file, PawMapRelease release) async =>
      (await channel.invokeMethod<String>('install', {
        'path': file.path,
        'sha256': release.checksum,
        'versionCode': release.versionCode,
      }))!;
}
