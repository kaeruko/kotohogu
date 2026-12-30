import 'package:flutter/material.dart';

import 'remote_furniture.dart';
import 'room_layout.dart';

/// Resolve a furniture id to the image that shows it: a network image for
/// a remote item, a bundled asset otherwise. An unknown id (a remote item
/// from a release that has not loaded, or one removed from the catalog)
/// renders as the empty clearing instead of throwing, so the room never
/// crashes while the catalog is still loading.
ImageProvider roomItemImageProvider(String item) {
  final catalog = RemoteFurnitureCatalog.current;
  final remote = catalog?.item(item);
  if (remote != null) {
    return NetworkImage(
      remoteFurnitureSpriteUri(catalog!.baseUri, remote).toString());
  }
  if (RoomSlot.isBundledItem(item)) {
    return AssetImage(RoomSlot.assetPath(item));
  }
  return const AssetImage('assets/room/furniture/night_forest/clearing.png');
}

/// Fallback for a small furniture image (choice chip, placement, shop)
/// whose network image fails to load. Floors and walls use a blank fallback
/// instead, so a failed tile does not repeat an icon across the room.
Widget roomItemImageError(
  BuildContext context,
  Object error,
  StackTrace? stackTrace,
) =>
    const Icon(Icons.broken_image_outlined, color: Colors.red);
