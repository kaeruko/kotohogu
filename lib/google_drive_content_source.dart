import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kReleaseMode;

import 'local_content_preview.dart';
import 'oyasumi_remote_config.dart';
import 'remote_furniture.dart';
import 'story_data.dart';
import 'story_remote_config.dart';
import 'timed_events.dart';

/// Public read-only Drive file; the ID is not a credential.
const String kotohoguContentDriveFileId =
    '1EnL41yBQZ6oY5smL3jPC3RwFUfd-jJ8Q';

const Duration driveEndpointTimeout = Duration(seconds: 12);

/// The catalog and all its sprites are pinned to one immutable release.
class HostedTownContent {
  const HostedTownContent({
    required this.baseUri,
    required this.catalog,
    required this.clubConfig,
    required this.story,
    required this.timedEvents,
    required this.furniture,
  });
  final Uri baseUri;
  final RemoteContentCatalog catalog;
  /// Club dialogue, cast, unlock thresholds and future chapters from the same
  /// pinned release as catalog and sprites.
  final Map<String, dynamic> clubConfig;
  final StoryCatalog story;
  final HostedTimedEvents timedEvents;
  /// Furniture published in the same release, for the shop and the room
  /// editor. Empty on older releases, which never served the document.
  final RemoteFurnitureCatalog furniture;
}

Uri parseGoogleDriveContentEndpoint(String body) {
  final lines = body
      .split(RegExp(r'\r?\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList(growable: false);
  if (lines.length != 1) {
    throw FormatException(
      'kotohogu_api.txt must contain exactly one nonempty HTTPS release URL; '
      'found ${lines.length} nonempty lines.',
    );
  }
  final raw = lines.single;
  final uri = Uri.parse(raw);
  if (isCurrentReleasePointerUri(uri)) return uri;
  final pinnedUri = contentPreviewUri(raw);
  if (pinnedUri.scheme != 'https') {
    throw FormatException('Google Drive content endpoint must use HTTPS: $uri');
  }
  return pinnedUri;
}

// Legacy clients continue reading the PNG release at /current.json.
const _webpPointer = '/releases/webp-current.json';

bool isCurrentReleasePointerUri(Uri uri) =>
    uri.scheme == 'https' &&
    uri.host.isNotEmpty &&
    uri.port == 443 &&
    uri.userInfo.isEmpty &&
    !uri.hasQuery &&
    !uri.hasFragment &&
    (uri.path == '/current.json' || uri.path == _webpPointer);

/// Validate the exact publishing format. Never infer or try another release.
Uri parseCurrentReleasePointer(Uri pointerUri, String body) {
  if (!isCurrentReleasePointerUri(pointerUri)) {
    throw FormatException('Expected an HTTPS release pointer URI: $pointerUri');
  }
  final json = objectOf(jsonDecode(body), 'current.json');
  requireFields(json, {
    'schemaVersion', 'releaseId', 'basePath', 'manifestPath',
    'manifestSha256',
  }, 'current.json');

  bool validDigest(Object? value) {
    return value is String &&
        value.length == 64 &&
        RegExp(r'^[0-9a-f]{64}').hasMatch(value);
  }

  final id = json['releaseId'];
  final manifestHash = json['manifestSha256'];
  if (json['schemaVersion'] is! int ||
      json['schemaVersion'] != 1 ||
      !validDigest(id) ||
      json['basePath'] != '/releases/$id/' ||
      json['manifestPath'] != '/releases/$id/manifest.json' ||
      !validDigest(manifestHash)) {
    throw const FormatException(
        'Invalid or inconsistent current.json release pointer');
  }
  return contentPreviewUri(pointerUri.resolve('/releases/$id/').toString());
}

Future<String> _downloadCurrentReleasePointer(Uri uri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'CloudFront current.json returned HTTP ${response.statusCode}',
        uri: uri,
      );
    }
    if (response.headers.contentType?.mimeType != 'application/json') {
      throw FormatException('Expected application/json for current.json');
    }
    final bytes = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 10))) {
      if (bytes.length + chunk.length > 4096) {
        throw FormatException('CloudFront current.json is too large');
      }
      bytes.addAll(chunk);
    }
    return utf8.decode(bytes, allowMalformed: false);
  } finally {
    client.close(force: true);
  }
}

/// The Drive file is deliberately not changed when a new release is published.
/// Old app versions can still read the pinned Drive URL directly, while the
/// current app uses that URL to identify the CDN and loads the WebP release pointer.
Future<Uri> resolveDriveReleaseBaseUri(
  Uri configuredEndpoint, {
  Future<String> Function(Uri uri)? fetchPointer,
}) async {
  final origin = isCurrentReleasePointerUri(configuredEndpoint)
      ? configuredEndpoint
      : contentPreviewUri(configuredEndpoint.toString());
  if (origin.scheme != 'https') {
    throw FormatException('Drive release origin must be HTTPS');
  }
  final pointerUri = origin.resolve(_webpPointer);
  final pointerBody =
      await (fetchPointer ?? _downloadCurrentReleasePointer)(pointerUri);
  return parseCurrentReleasePointer(pointerUri, pointerBody);
}

Future<String> _downloadDriveFile(Uri uri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Google Drive returned HTTP ${response.statusCode}',
        uri: uri,
      );
    }
    const maxFileBytes = 4096;
    final bytes = <int>[];
    await for (final chunk in response.timeout(driveEndpointTimeout)) {
      if (bytes.length + chunk.length > maxFileBytes) {
        throw const FormatException('Google Drive endpoint file is too large');
      }
      bytes.addAll(chunk);
    }
    return utf8.decode(bytes, allowMalformed: false);
  } finally {
    client.close(force: true);
  }
}

Future<Uri> loadGoogleDriveContentEndpoint({
  String fileId = kotohoguContentDriveFileId,
  Future<String> Function(Uri uri)? fetchText,
  DateTime? now,
}) async {
  final id = fileId.trim();
  if (!RegExp(r'^[a-zA-Z0-9_-]{10,}$').hasMatch(id)) {
    throw StateError('Invalid Google Drive content file ID');
  }
  final downloadUrl = Uri.https('drive.google.com', '/uc', {
    'export': 'download',
    'id': id,
    't': (now ?? DateTime.now()).millisecondsSinceEpoch.toString(),
  });
  final download = fetchText ?? _downloadDriveFile;
  final body = await download(downloadUrl).timeout(driveEndpointTimeout);
  return parseGoogleDriveContentEndpoint(body);
}

/// Release always loads Drive; a debug-only define may override it.
Future<Uri> resolveTownContentEndpoint({
  required String debugOverride,
  required bool isRelease,
  required Future<Uri> Function() loadDriveEndpoint,
}) {
  if (debugOverride.isNotEmpty) {
    if (isRelease) {
      throw StateError(
        'KOTOHOGU_LOCAL_CONTENT_URL is restricted to non-release builds.',
      );
    }
    return Future<Uri>.value(contentPreviewUri(debugOverride));
  }
  return loadDriveEndpoint();
}

/// Read the club event from the exact, already pinned release. A missing,
/// malformed or mismatched document terminates loading; never use packaged
/// dialogue as an automatic substitute.
Future<Map<String, dynamic>> fetchHostedOyasumi(Uri baseUri) async =>
    parseHostedOyasumi(await _fetchPinnedJson(baseUri.resolve('api/runtime/oyasumi')));

Future<String> _fetchPinnedJson(Uri url, {int maxBytes = 256 * 1024}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(url);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Content returned HTTP ${response.statusCode}',
          uri: url);
    }
    if (response.headers.contentType?.mimeType != 'application/json') {
      throw FormatException('Expected application/json: $url');
    }
    final bytes = <int>[];
    await for (final part in response.timeout(const Duration(seconds: 10))) {
      if (bytes.length + part.length > maxBytes) {
        throw FormatException('Content exceeds $maxBytes bytes: $url');
      }
      bytes.addAll(part);
    }
    return utf8.decode(bytes, allowMalformed: false);
  } finally {
    client.close(force: true);
  }
}

const timedEventsJsonPath = 'api/runtime/timed-events';

Future<HostedTownContent> loadPinnedTownContent(Uri baseUri) async {
  // Furniture is additive: a broken or missing document must never block
  // the game, since the bundled furniture still works. The publish script
  // validates the document before a release goes out, so a failure here
  // means the release is bad, not the save.
  final furnitureFuture = fetchRemoteFurniture(baseUri);
  final contents = await Future.wait<Object>([
    fetchLocalContent(baseUri),
    fetchHostedOyasumi(baseUri),
    _fetchPinnedJson(baseUri.resolve(storyJsonPath), maxBytes: maxStoryJsonBytes),
    _fetchPinnedJson(baseUri.resolve(timedEventsJsonPath)),
  ]);
  RemoteFurnitureCatalog furniture;
  try {
    furniture = await furnitureFuture;
  } catch (error) {
    debugPrint(
      'Remote furniture unavailable; continuing with bundled furniture: $error');
    furniture = RemoteFurnitureCatalog.empty(baseUri);
  }
  final catalog = contents[0] as RemoteContentCatalog;
  return HostedTownContent(
    baseUri: baseUri,
    catalog: catalog,
    clubConfig: contents[1] as Map<String, dynamic>,
    story: parseHostedStory(contents[2] as String, baseUri, catalog),
    timedEvents: HostedTimedEvents.parse(contents[3] as String),
    furniture: furniture,
  );
}

Future<HostedTownContent> loadAppTownContent() async {
  const override = String.fromEnvironment('KOTOHOGU_LOCAL_CONTENT_URL');
  final endpoint = await resolveTownContentEndpoint(
    debugOverride: override,
    isRelease: kReleaseMode,
    loadDriveEndpoint: loadGoogleDriveContentEndpoint,
  );
  // Keep explicit debug overrides pinned. Release and normal launches read
  // one current.json pointer and use its immutable base throughout the session.
  final baseUri = override.isNotEmpty
      ? endpoint
      : await resolveDriveReleaseBaseUri(endpoint);
  return loadPinnedTownContent(baseUri);
}
