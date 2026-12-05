import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:psxmpc/core/services/dressy_analytics_service.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../../core/vendor/utils/story_filter_helper.dart';

enum StorySocialPlatform { instagram, tiktok, facebook }

class StoryExportTaggedProduct {
  const StoryExportTaggedProduct({
    required this.title,
    required this.priceText,
    this.metaText,
    this.thumbnailUrl,
  });

  final String title;
  final String priceText;
  final String? metaText;
  final String? thumbnailUrl;
}

class StoryShareExportCard extends StatelessWidget {
  const StoryShareExportCard({
    Key? key,
    required this.mediaProvider,
    required this.filterPreset,
    this.sellerHandle,
    this.caption,
    this.taggedProduct,
    this.thumbnailProvider,
  }) : super(key: key);

  final ImageProvider mediaProvider;
  final String filterPreset;
  final String? sellerHandle;
  final String? caption;
  final StoryExportTaggedProduct? taggedProduct;
  final ImageProvider? thumbnailProvider;

  @override
  Widget build(BuildContext context) {
    final String cleanHandle = (sellerHandle ?? '').trim().replaceFirst('@', '');
    final String cleanCaption = (caption ?? '').trim();

    return SizedBox(
      width: 360,
      height: 640,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[
              Color(0xFF1C1B1A),
              Color(0xFF282422),
              Color(0xFF1C1B1A),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Ambient warm glow behind contained full-frame media
            Positioned(
              top: 72,
              left: 24,
              right: 24,
              bottom: 72,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFFBF8F3).withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: const Color(0xFFEFEAE2).withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
              ),
            ),

            // 1. Full uncropped story visual (BoxFit.contain inside 9:16 safe bounds)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 86, 16, 84),
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: ColorFiltered(
                    colorFilter: StoryFilterHelper.getColorFilter(filterPreset),
                    child: Image(
                      image: mediaProvider,
                      fit: BoxFit.contain,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  ),
                ),
              ),
            ),

            // 2. Top Safe Zone Branding (clear of top 48px Instagram/TikTok UI chrome)
            Positioned(
              top: 48,
              left: 20,
              right: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFED7768),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.28),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.shopping_bag_rounded,
                          color: Colors.white,
                          size: 13,
                        ),
                        const SizedBox(width: 5),
                        const Text(
                          'Dressy',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (cleanHandle.isNotEmpty)
                    Flexible(
                      child: Container(
                        margin: const EdgeInsets.only(left: 10),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFEFEAE2)
                                .withValues(alpha: 0.35),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          '@$cleanHandle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFBF8F3),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 3. Luxury Centered Tagged Product Card (Safe center zone of 9:16 canvas)
            if (taggedProduct != null)
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFEFEAE2),
                          width: 1,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.24),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 64,
                              height: 80,
                              color: const Color(0xFFFBF8F3),
                              child: thumbnailProvider != null
                                  ? Image(
                                      image: thumbnailProvider!,
                                      width: 64,
                                      height: 80,
                                      fit: BoxFit.cover,
                                    )
                                  : const Center(
                                      child: Icon(
                                        Icons.shopping_bag_outlined,
                                        color: Color(0xFFED7768),
                                        size: 24,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  taggedProduct!.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF1C1B1A),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                  ),
                                ),
                                if (taggedProduct!.metaText != null &&
                                    taggedProduct!.metaText!
                                        .trim()
                                        .isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 3),
                                  Text(
                                    taggedProduct!.metaText!.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF7A756E),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  taggedProduct!.priceText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFED7768),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFED7768),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.shopping_bag_outlined,
                                  color: Colors.white,
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                const Text(
                                  'Dressy',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // 4. Optional Caption in Bottom Safe Zone (clear of bottom 64px overlay)
            if (cleanCaption.isNotEmpty)
              Positioned(
                bottom: 64,
                left: 22,
                right: 22,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.56),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    cleanCaption,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFFBF8F3),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class StorySocialShareHelper {
  static const MethodChannel _channel =
      MethodChannel('com.dressy.app/social_share');

  static ImageProvider? _resolveProvider({
    String? localFilePath,
    String? networkUrl,
  }) {
    if (localFilePath != null &&
        localFilePath.trim().isNotEmpty &&
        File(localFilePath.trim()).existsSync()) {
      return FileImage(File(localFilePath.trim()));
    }
    if (networkUrl != null && networkUrl.trim().isNotEmpty) {
      return CachedNetworkImageProvider(networkUrl.trim());
    }
    return null;
  }

  static Future<void> _safePrecache(
    ImageProvider? provider,
    BuildContext context,
  ) async {
    if (provider == null) {
      return;
    }
    try {
      await precacheImage(provider, context)
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  static Future<bool> captureExportCardAndShare({
    required BuildContext context,
    required StorySocialPlatform platform,
    String? localMediaPath,
    String? networkMediaUrl,
    String filterPreset = 'original',
    String? sellerHandle,
    String? caption,
    StoryExportTaggedProduct? taggedProduct,
  }) async {
    OverlayEntry? overlayEntry;
    try {
      final ImageProvider? mediaProvider = _resolveProvider(
        localFilePath: localMediaPath,
        networkUrl: networkMediaUrl,
      );
      if (mediaProvider == null) {
        throw StateError('Missing story media');
      }

      final ImageProvider? thumbProvider =
          (taggedProduct?.thumbnailUrl ?? '').trim().isNotEmpty
              ? CachedNetworkImageProvider(taggedProduct!.thumbnailUrl!.trim())
              : null;

      await _safePrecache(mediaProvider, context);
      if (thumbProvider != null && context.mounted) {
        await _safePrecache(thumbProvider, context);
      }
      if (!context.mounted) {
        return false;
      }

      final OverlayState? overlayState =
          Overlay.maybeOf(context, rootOverlay: true);
      if (overlayState == null) {
        throw StateError('No root Overlay available');
      }

      final GlobalKey exportKey = GlobalKey();
      overlayEntry = OverlayEntry(
        builder: (BuildContext _) => IgnorePointer(
          child: Transform.translate(
            offset: const Offset(-10000, -10000),
            child: Align(
              alignment: Alignment.topLeft,
              child: Material(
                type: MaterialType.transparency,
                child: Directionality(
                  textDirection: ui.TextDirection.ltr,
                  child: RepaintBoundary(
                    key: exportKey,
                    child: StoryShareExportCard(
                      mediaProvider: mediaProvider,
                      filterPreset: filterPreset,
                      sellerHandle: sellerHandle,
                      caption: caption,
                      taggedProduct: taggedProduct,
                      thumbnailProvider: thumbProvider,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      overlayState.insert(overlayEntry);
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final RenderObject? renderObject =
          exportKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw StateError('Offscreen StoryShareExportCard boundary missing');
      }

      final ui.Image image = await renderObject.toImage(pixelRatio: 3.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      overlayEntry.remove();
      overlayEntry = null;

      if (byteData == null) {
        throw StateError('Unable to encode 1080x1920 PNG');
      }

      final Directory tempDir = await getTemporaryDirectory();
      final String filePath =
          '${tempDir.path}/dressy_story_${DateTime.now().millisecondsSinceEpoch}.png';
      final File outFile = File(filePath);
      await outFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      String dispatchResult = 'fallback';
      if (Platform.isAndroid) {
        try {
          final String? nativeStatus = await _channel.invokeMethod<String>(
            'shareMediaToPlatform',
            <String, dynamic>{
              'platform': platform.name,
              'filePath': outFile.path,
              'mimeType': 'image/png',
            },
          );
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
      DressyAnalyticsService.instance.logShareStory(
        platform: platform.name,
        hasTaggedProduct: taggedProduct != null,
      );
      return true;
    } catch (_) {
      overlayEntry?.remove();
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
