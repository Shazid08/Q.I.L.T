import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api_client.dart';

/// Downloads PDF / CSV exports from the Q.I.L.T backend and opens the OS Share Sheet.
class FileShareService {
  FileShareService(this._api);

  final ApiClient _api;

  /// Non-zero anchor required by iPadOS UIActivityViewController popovers.
  static const Rect defaultShareOrigin = Rect.fromLTWH(200, 120, 40, 40);

  static Rect originFromContext(BuildContext? context) {
    final box = context?.findRenderObject();
    if (box is RenderBox && box.hasSize && box.size.width > 0) {
      return box.localToGlobal(Offset.zero) & box.size;
    }
    return defaultShareOrigin;
  }

  Future<void> shareEndpointFile({
    required String path,
    required String fallbackFilename,
    Map<String, dynamic>? query,
    String? subject,
    Rect? sharePositionOrigin,
  }) async {
    final (bytes, serverName, _) = await _api.downloadBytes(path, query: query);
    final sanitized = (serverName ?? fallbackFilename).replaceAll(
      RegExp(r'[^a-zA-Z0-9._-]'),
      '_',
    );
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$sanitized');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: subject ?? sanitized,
        sharePositionOrigin: sharePositionOrigin ?? defaultShareOrigin,
      ),
    );
  }
}
