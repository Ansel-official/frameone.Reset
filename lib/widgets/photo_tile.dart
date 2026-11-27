import 'dart:io';

import 'package:flutter/material.dart';
import 'package:frameone/models/photo_asset.dart';
import 'package:frameone/widgets/common.dart';
import 'package:intl/intl.dart';

class PhotoThumb extends StatelessWidget {
  const PhotoThumb({super.key, required this.photo, this.fit = BoxFit.cover});
  final PhotoAsset photo;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: const Color(0xff252a2d),
      alignment: Alignment.center,
      child: const Icon(
        Icons.broken_image_outlined,
        color: Color(0xff778087),
        size: 28,
      ),
    );
    if (photo.bytes != null) {
      return Image.memory(
        photo.bytes!,
        fit: fit,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    final path = photo.thumbnailPath ?? photo.path;
    if (path == null) return fallback;
    return Image.file(
      File(path),
      fit: fit,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class PhotoTile extends StatelessWidget {
  const PhotoTile({
    super.key,
    required this.photo,
    required this.onOpen,
    required this.onFavorite,
    this.onMenu,
  });
  final PhotoAsset photo;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onOpen,
      onSecondaryTap: onMenu,
      child: Container(
        color: colors.surface,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PhotoThumb(photo: photo),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black54],
                  stops: [0.55, 1],
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 6,
              bottom: 8,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          photo.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          '${photo.resolution}  ·  ${formatBytes(photo.bytesLength)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (photo.rating > 0)
                    Text(
                      '${photo.rating}★',
                      style: const TextStyle(
                        color: Color(0xffd9f99d),
                        fontSize: 10,
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              top: 4,
              right: 2,
              child: IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: photo.favorite ? '取消收藏' : '收藏',
                onPressed: onFavorite,
                icon: Icon(
                  photo.favorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  size: 18,
                  color: photo.favorite
                      ? const Color(0xffd9f99d)
                      : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String formatDate(DateTime date) => DateFormat('yyyy.MM.dd HH:mm').format(date);
