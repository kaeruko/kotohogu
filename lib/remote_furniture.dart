import 'dart:convert';
import 'dart:io';

import 'local_content_preview.dart';
import 'room_layout.dart';

/// Furniture published through the same pinned CDN release as the gacha
/// residents, so new furniture reaches the shop and the room editor without
/// an aab/ipa update.
///
/// The catalog is fetched at startup with the rest of the hosted content
/// (see [loadPinnedTownContent]). Its items merge into the bundled choices,
/// so the editor, the shop and the save treat a remote item like any other
/// furniture id. Remote ids persist in the local save, so they must stay
/// listed in the release, exactly like remote residents.
class RemoteFurnitureItem {
  const RemoteFurnitureItem({
    required this.id,
    required this.label,
    required this.slot,
    required this.price,
    required this.file,
    this.tiled = false,
  });

  final String id;
  final String label;

  /// The category slot the item belongs to. Always a shared slot, never an
  /// alias such as `lamp` (its category is `light`).
  final RoomSlot slot;

  /// Price in kotohodollar, taken from the catalog.
  final int price;

  /// Sprite file under `api/runtime/sprites/furniture/`.
  final String file;

  /// True for floor tiles, which repeat and can be stamped cell by cell.
  final bool tiled;

  factory RemoteFurnitureItem.fromJson(Object? raw) {
    final row = objectOf(raw, 'furniture item');
    requireFields(
      row, {'id', 'label', 'slot', 'price', 'file', 'tiled'}, 'furniture item');
    final id = nonempty(row['id'], 'furniture.id');
    final file = nonempty(row['file'], 'furniture.file');
    final slotName = nonempty(row['slot'], 'furniture.slot');
    final label = row['label'];
    final price = row['price'];
    RoomSlot? slot;
    for (final candidate in RoomSlot.values) {
      if (candidate.name == slotName) slot = candidate;
    }
    if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(id) ||
        label is! String ||
        label.trim().isEmpty ||
        label.trim().length > 40 ||
        slot == null ||
        slot.category != slot ||
        price is! int ||
        price <= 0 ||
        price > 10000 ||
        file.contains('/') ||
        file.contains('..') ||
        !file.endsWith('.webp') ||
        file.length > 80 ||
        row['tiled'] is! bool) {
      throw FormatException('Invalid furniture item: $id');
    }
    return RemoteFurnitureItem(
      id: id,
      label: label.trim(),
      slot: slot,
      price: price,
      file: file,
      tiled: row['tiled'] as bool,
    );
  }
}

class RemoteFurnitureCatalog {
  const RemoteFurnitureCatalog(this.items, this.baseUri);

  final List<RemoteFurnitureItem> items;

  /// The pinned release the sprites are served from.
  final Uri baseUri;

  factory RemoteFurnitureCatalog.fromJson(String text, Uri baseUri) {
    final root = objectOf(jsonDecode(text), 'furniture catalog');
    requireFields(root, {'version', 'furniture'}, 'furniture catalog');
    if (root['version'] is! int || root['version'] != 1) {
      throw const FormatException('Unsupported furniture catalog version');
    }
    final items = arrayOf(root['furniture'], 'furniture')
        .map(RemoteFurnitureItem.fromJson)
        .toList();
    final ids = <String>{};
    for (final item in items) {
      if (!ids.add(item.id) || RoomSlot.isBundledItem(item.id)) {
        throw FormatException(
          'Duplicate or bundled furniture id: ${item.id}');
      }
    }
    return RemoteFurnitureCatalog(List.unmodifiable(items), baseUri);
  }

  factory RemoteFurnitureCatalog.empty(Uri baseUri) =>
      RemoteFurnitureCatalog(const [], baseUri);

  Map<String, RemoteFurnitureItem> get byId =>
      {for (final item in items) item.id: item};

  RemoteFurnitureItem? item(String id) => byId[id];

  bool isRemote(String id) => byId.containsKey(id);

  List<RemoteFurnitureItem> forSlot(RoomSlot slot) =>
      List.unmodifiable(items.where((item) => item.slot == slot));

  Map<String, String> labelsFor(RoomSlot slot) =>
      {for (final item in forSlot(slot)) item.id: item.label};

  /// Remote IDs persist in the local save and must remain listed in the
  /// same pinned release, even when removed from the shop.
  void validateSavedItemIds(Iterable<String> ids) {
    for (final id in ids) {
      if (!RoomSlot.isBundledItem(id) && !isRemote(id)) {
        throw FormatException('Saved furniture absent from catalog: $id');
      }
    }
  }

  /// The registry the room code reads while the app is running. It is
  /// installed once the hosted content loads, and stays empty (bundled
  /// furniture only) until then. Tests install their own catalog.
  static RemoteFurnitureCatalog? _current;
  static RemoteFurnitureCatalog? get current => _current;
  static void install(RemoteFurnitureCatalog catalog) => _current = catalog;
  static void clear() => _current = null;
}

Uri remoteFurnitureSpriteUri(Uri baseUri, RemoteFurnitureItem item) =>
    baseUri.resolve(
      'api/runtime/sprites/furniture/${Uri.encodeComponent(item.file)}',
    );

/// Fetch the furniture catalog. A missing document (an older release that
/// predates remote furniture) is an empty catalog, not an error, so the app
/// keeps working on bundled furniture alone.
Future<RemoteFurnitureCatalog> fetchRemoteFurniture(Uri baseUri,
    {Future<String?> Function(Uri uri)? fetchText}) async {
  final url = baseUri.resolve('api/runtime/furniture');
  final body = await (fetchText ?? _downloadFurniture)(url);
  if (body == null) return RemoteFurnitureCatalog.empty(baseUri);
  return RemoteFurnitureCatalog.fromJson(body, baseUri);
}

Future<String?> _downloadFurniture(Uri url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(url);
    final response = await request.close();
    final payload = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == HttpStatus.notFound) return null;
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}: $payload', uri: url);
    }
    if (response.headers.contentType?.mimeType != 'application/json') {
      throw FormatException(
        'Expected JSON from $url, got ${response.headers.contentType}');
    }
    return payload;
  } finally {
    client.close(force: true);
  }
}
