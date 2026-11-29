import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../data/wall_repository.dart';

// Saves Wall media to the phone's gallery — Community Posts only (owner,
// 29 Nov 2026); members' own dua photos are never downloadable, since some
// show the member themselves. Photos, GIFs and videos keep their original
// file type.
Future<void> downloadWallMedia(BuildContext context, List<WallMediaItem> media) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  if (media.isEmpty) return;

  messenger.showSnackBar(SnackBar(content: Text(l10n.wallDownloadStarted), duration: const Duration(seconds: 2)));
  try {
    if (!await Gal.hasAccess()) {
      if (!await Gal.requestAccess()) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.wallDownloadPermissionDenied)));
        return;
      }
    }
    final dir = await getTemporaryDirectory();
    final dio = Dio();
    for (final item in media) {
      final uri = Uri.parse(item.url);
      final name = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : 'sallaamti_${DateTime.now().millisecondsSinceEpoch}';
      final path = '${dir.path}/sallaamti_$name';
      await dio.download(item.url, path);
      if (item.isVideo) {
        await Gal.putVideo(path, album: 'Sallaamti');
      } else {
        await Gal.putImage(path, album: 'Sallaamti');
      }
      try {
        await File(path).delete();
      } catch (_) {}
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.wallDownloadSaved)));
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.wallDownloadFailed)));
  }
}
