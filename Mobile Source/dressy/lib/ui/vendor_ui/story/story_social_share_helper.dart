import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/vendor/provider/language/app_localization_provider.dart';

enum StorySocialPlatform { instagram, tiktok, facebook }

class StorySocialShareHelper {
  static const MethodChannel _channel =
      MethodChannel('com.dressy.app/social_share');

  static Future<bool> captureAndShare({
    required BuildContext context,
    required GlobalKey captureKey,
    required StorySocialPlatform platform,
  }) async {
    try {
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final RenderObject? renderObject =
          captureKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw StateError('RepaintBoundary not mounted');
      }

      final ui.Image image = await renderObject.toImage(pixelRatio: 3.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) {
        throw StateError('Unable to encode captured story image');
      }

      final Directory tempDir = await getTemporaryDirectory();
      final String filePath =
          '${tempDir.path}/dressy_story_${DateTime.now().millisecondsSinceEpoch}.png';
      final File outFile = File(filePath);
      await outFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      String dispatchResult = 'fallback';
      if (Platform.isAndroid) {
        try {
          final String? nativeStatus =
              await _channel.invokeMethod<String>('shareMediaToPlatform', <String, dynamic>{
            'platform': platform.name,
            'filePath': outFile.path,
            'mimeType': 'image/png',
          });
          dispatchResult = nativeStatus ?? 'fallback';
        } on MissingPluginException {
          dispatchResult = 'fallback';
        } on PlatformException {
          dispatchResult = 'fallback';
        }
      }

      if (dispatchResult == 'fallback') {
        await SharePlus.instance.share(
          ShareParams(
            files: <XFile>[XFile(outFile.path, mimeType: 'image/png')],
          ),
        );
      }
      return true;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('story__share_error'.tr),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    }
  }

  static Widget buildQuickShareButtonsRow({
    required bool isBusy,
    required ValueChanged<StorySocialPlatform> onShareTap,
    bool compact = false,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _SocialSharePill(
          label: 'story__share_instagram'.tr,
          icon: Icons.camera_alt_rounded,
          accentColor: const Color(0xFFE1306C),
          isBusy: isBusy,
          compact: compact,
          onTap: () => onShareTap(StorySocialPlatform.instagram),
        ),
        SizedBox(width: compact ? 6 : 8),
        _SocialSharePill(
          label: 'story__share_tiktok'.tr,
          icon: Icons.music_note_rounded,
          accentColor: const Color(0xFF111827),
          borderAccent: const Color(0xFF25F4EE),
          isBusy: isBusy,
          compact: compact,
          onTap: () => onShareTap(StorySocialPlatform.tiktok),
        ),
        SizedBox(width: compact ? 6 : 8),
        _SocialSharePill(
          label: 'story__share_facebook'.tr,
          icon: Icons.facebook_rounded,
          accentColor: const Color(0xFF1877F2),
          isBusy: isBusy,
          compact: compact,
          onTap: () => onShareTap(StorySocialPlatform.facebook),
        ),
      ],
    );
  }
}

class _SocialSharePill extends StatelessWidget {
  const _SocialSharePill({
    required this.label,
    required this.icon,
    required this.accentColor,
    required this.isBusy,
    required this.compact,
    required this.onTap,
    this.borderAccent,
  });

  final String label;
  final IconData icon;
  final Color accentColor;
  final Color? borderAccent;
  final bool isBusy;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isBusy ? null : onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12,
            vertical: compact ? 6 : 7,
          ),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: (borderAccent ?? Colors.white).withValues(alpha: 0.45),
              width: 1,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, color: Colors.white, size: compact ? 14 : 15),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 11 : 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
