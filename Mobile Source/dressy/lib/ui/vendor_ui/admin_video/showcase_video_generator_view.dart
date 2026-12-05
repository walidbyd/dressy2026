import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../../../config/ps_colors.dart';
import '../../../../config/ps_config.dart';
import '../../../../core/vendor/api/common/ps_resource.dart';
import '../../../../core/vendor/api/common/ps_status.dart';
import '../../../../core/vendor/api/ps_api_service.dart';
import '../../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../../core/vendor/provider/user/user_provider.dart';
import '../../../../core/vendor/utils/utils.dart';
import '../../../../core/vendor/viewobject/common/ps_value_holder.dart';
import '../../../../core/vendor/viewobject/holder/product_parameter_holder.dart';
import '../../../../core/vendor/viewobject/product.dart';

enum ShowcaseTemplate {
  editorialZoom,
  luxuryWheel,
  runwaySlide,
  boutiqueFlip,
  spotlightShowcase,
}

class _TemplateMeta {
  const _TemplateMeta({
    required this.template,
    required this.icon,
    required this.labelKey,
  });

  final ShowcaseTemplate template;
  final IconData icon;
  final String labelKey;
}

class ShowcaseAdminGuard {
  static const String _adminEmail = 'biadwalid@gmail.com';

  static String resolveEmail(
    PsValueHolder? valueHolder,
    UserProvider? userProvider, {
    String? fallbackEmail,
  }) {
    final String providerEmail =
        (userProvider?.user.data?.userEmail ?? '').trim().toLowerCase();
    if (providerEmail.isNotEmpty) {
      return providerEmail;
    }
    final String holderEmail =
        (valueHolder?.userEmail ?? '').trim().toLowerCase();
    if (holderEmail.isNotEmpty) {
      return holderEmail;
    }
    return (fallbackEmail ?? '').trim().toLowerCase();
  }

  static bool isAuthorized(
    PsValueHolder? valueHolder,
    UserProvider? userProvider, {
    String? fallbackEmail,
  }) {
    if (valueHolder != null) {
      final String loginId = Utils.checkUserLoginId(valueHolder);
      if (loginId.isEmpty || loginId == 'nologinuser') {
        return false;
      }
    } else if ((fallbackEmail ?? '').trim().isEmpty) {
      return false;
    }
    if (userProvider?.user.data?.canGenerateVideos == '1' ||
        valueHolder?.canGenerateVideos == '1') {
      return true;
    }
    final String effectiveEmail = resolveEmail(
      valueHolder,
      userProvider,
      fallbackEmail: fallbackEmail,
    );
    return effectiveEmail == _adminEmail;
  }

  static bool isMobileAdmin(
    PsValueHolder? valueHolder,
    UserProvider? userProvider, {
    String? fallbackEmail,
  }) {
    if (valueHolder != null) {
      final String loginId = Utils.checkUserLoginId(valueHolder);
      if (loginId.isEmpty || loginId == 'nologinuser') {
        return false;
      }
    } else if ((fallbackEmail ?? '').trim().isEmpty) {
      return false;
    }
    if (userProvider?.user.data?.isMobileAdmin == '1' ||
        valueHolder?.isMobileAdmin == '1') {
      return true;
    }
    final String effectiveEmail = resolveEmail(
      valueHolder,
      userProvider,
      fallbackEmail: fallbackEmail,
    );
    return effectiveEmail == _adminEmail;
  }
}

class _PreparedSlide {
  _PreparedSlide({
    required this.product,
    required this.image,
    required this.formattedPrice,
  });

  final Product product;
  final ui.Image image;
  final String formattedPrice;
}

class ShowcaseVideoGeneratorView extends StatefulWidget {
  const ShowcaseVideoGeneratorView({
    Key? key,
    this.authorizedEmail,
  }) : super(key: key);

  final String? authorizedEmail;

  @override
  State<ShowcaseVideoGeneratorView> createState() =>
      _ShowcaseVideoGeneratorViewState();
}

class _ShowcaseVideoGeneratorViewState
    extends State<ShowcaseVideoGeneratorView> {
  static const MethodChannel _channel =
      MethodChannel('com.dressy.app/video_generator');

  static const int _videoWidth = 1080;
  static const int _videoHeight = 1920;
  static const int _fps = 30;
  static const int _maxSelectedItems = 6;

  static const List<_TemplateMeta> _templates = <_TemplateMeta>[
    _TemplateMeta(
      template: ShowcaseTemplate.editorialZoom,
      icon: Icons.zoom_in_rounded,
      labelKey: 'video_showcase__tpl_editorial_zoom',
    ),
    _TemplateMeta(
      template: ShowcaseTemplate.luxuryWheel,
      icon: Icons.autorenew_rounded,
      labelKey: 'video_showcase__tpl_luxury_wheel',
    ),
    _TemplateMeta(
      template: ShowcaseTemplate.runwaySlide,
      icon: Icons.view_day_outlined,
      labelKey: 'video_showcase__tpl_runway_slide',
    ),
    _TemplateMeta(
      template: ShowcaseTemplate.boutiqueFlip,
      icon: Icons.flip_rounded,
      labelKey: 'video_showcase__tpl_boutique_flip',
    ),
    _TemplateMeta(
      template: ShowcaseTemplate.spotlightShowcase,
      icon: Icons.auto_awesome_rounded,
      labelKey: 'video_showcase__tpl_spotlight',
    ),
  ];

  bool _isLoadingProducts = true;
  bool _isGenerating = false;
  bool _isSavingGallery = false;
  double _generationProgress = 0.0;
  String? _loadError;
  String? _generatedVideoPath;
  double _slideSeconds = 2.5;
  ShowcaseTemplate _selectedTemplate = ShowcaseTemplate.editorialZoom;

  final List<Product> _latestProducts = <Product>[];
  final List<String> _selectedIds = <String>[];
  VideoPlayerController? _videoController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchLatestProducts());
  }

  @override
  void dispose() {
    _videoController?.dispose();
    if (_isGenerating) {
      _channel.invokeMethod<void>('cancelVideo');
    }
    super.dispose();
  }

  String _resolveProductImageUrl(Product product) {
    final String raw = (product.defaultPhoto?.imgPath ?? '').trim();
    if (raw.isEmpty) {
      return '';
    }
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    if (raw.startsWith('/')) {
      return '${PsConfig.ps_core_url}$raw';
    }
    return '${PsConfig.ps_app_image_url}$raw';
  }

  String _formatPriceDa(Product product) {
    final String rawPrice =
        (product.currentPrice != null &&
                product.currentPrice!.trim().isNotEmpty &&
                product.currentPrice != '0')
            ? product.currentPrice!.trim()
            : (product.originalPrice ?? '0').trim();
    final double? parsed = double.tryParse(rawPrice);
    final String numText = parsed != null
        ? (parsed == parsed.roundToDouble()
            ? parsed.toInt().toString()
            : parsed.toStringAsFixed(0))
        : rawPrice;
    return '$numText DA';
  }

  Future<void> _fetchLatestProducts() async {
    setState(() {
      _isLoadingProducts = true;
      _loadError = null;
    });
    try {
      final PsApiService apiService =
          Provider.of<PsApiService>(context, listen: false);
      final PsValueHolder? valueHolder =
          Provider.of<PsValueHolder?>(context, listen: false);

      final ProductParameterHolder holder =
          ProductParameterHolder().getLatestParameterHolder();
      holder.status = '1';
      holder.isSoldOut = '0';

      final String loginUserId = valueHolder != null
          ? Utils.checkUserLoginId(valueHolder)
          : 'nologinuser';
      final String langCode = (valueHolder?.languageCode ?? '').isNotEmpty
          ? valueHolder!.languageCode!
          : 'fr';
      final PsResource<List<Product>> res = await apiService.getProductList(
        holder.toMap(),
        loginUserId,
        langCode,
        24,
        0,
      );

      if (!mounted) {
        return;
      }

      if (res.status == PsStatus.SUCCESS && res.data != null) {
        final List<Product> valid = res.data!
            .where((Product p) =>
                (p.id ?? '').isNotEmpty &&
                !p.isSoldOutItem &&
                _resolveProductImageUrl(p).isNotEmpty)
            .toList();

        setState(() {
          _latestProducts
            ..clear()
            ..addAll(valid);
          _selectedIds
            ..clear()
            ..addAll(
              valid.take(5).map((Product p) => p.id!),
            );
          _isLoadingProducts = false;
        });
      } else {
        setState(() {
          _isLoadingProducts = false;
          _loadError = res.message.isNotEmpty
              ? res.message
              : 'video_showcase__no_items'.tr;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingProducts = false;
          _loadError = e.toString();
        });
      }
    }
  }

  void _autoQueueLatest() {
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(_latestProducts.take(5).map((Product p) => p.id!));
    });
  }

  void _toggleSelection(Product product) {
    final String? id = product.id;
    if (id == null || id.isEmpty || _isGenerating) {
      return;
    }
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else if (_selectedIds.length < _maxSelectedItems) {
        _selectedIds.add(id);
      }
    });
  }

  Future<ui.Image?> _decodeNetworkImage(String url) async {
    try {
      final http.Response response =
          await http.get(Uri.parse(url)).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return null;
      }
      final ui.Codec codec = await ui.instantiateImageCodec(
        response.bodyBytes,
        targetWidth: 1080,
      );
      final ui.FrameInfo frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  Future<ui.Image?> _loadLogoAsset() async {
    try {
      final ByteData data =
          await rootBundle.load('assets/images/LOGO_DRESSY.png');
      final ui.Codec codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
        targetHeight: 112,
      );
      final ui.FrameInfo frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  void _drawCoverImage(
    ui.Canvas canvas,
    ui.Image image,
    ui.Rect destRect,
    double zoomScale,
    double panXFactor,
    double panYFactor,
    double opacity,
  ) {
    canvas.save();
    canvas.clipRRect(
      ui.RRect.fromRectAndRadius(destRect, const ui.Radius.circular(36)),
    );

    final double srcW = image.width.toDouble();
    final double srcH = image.height.toDouble();
    final double baseScale = math.max(
      destRect.width / srcW,
      destRect.height / srcH,
    );
    final double drawW = srcW * baseScale * zoomScale;
    final double drawH = srcH * baseScale * zoomScale;
    final double extraW = math.max(0.0, drawW - destRect.width);
    final double extraH = math.max(0.0, drawH - destRect.height);

    final double left = destRect.left - extraW * (0.5 + panXFactor);
    final double top = destRect.top - extraH * (0.5 + panYFactor);

    final ui.Paint paint = ui.Paint()
      ..filterQuality = ui.FilterQuality.high
      ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));

    canvas.drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, srcW, srcH),
      ui.Rect.fromLTWH(left, top, drawW, drawH),
      paint,
    );
    canvas.restore();
  }

  void _drawSlideLayer({
    required ui.Canvas canvas,
    required _PreparedSlide slide,
    required double localProgress,
    required int slideIndex,
    required int totalSlides,
    required double opacity,
    required ShowcaseTemplate template,
  }) {
    final double p = localProgress.clamp(0.0, 1.0);
    final double eased = Curves.easeInOutCubic.transform(p);
    final double enterT = Curves.easeOutCubic.transform((p / 0.34).clamp(0.0, 1.0));
    final double exitT = p > 0.78
        ? Curves.easeInCubic.transform(((p - 0.78) / 0.22).clamp(0.0, 1.0))
        : 0.0;
    final double alpha = opacity.clamp(0.0, 1.0);

    double zoom = 1.0;
    double panX = 0.0;
    double panY = 0.0;
    double cardAlpha = alpha;
    double textSlideY = (1.0 - enterT) * 20.0;
    double priceSlideX = 0.0;
    double priceScale = 1.0;
    double priceAlpha = alpha;
    ui.Rect cardFrameRect = const ui.Rect.fromLTWH(74, 240, 932, 1140);
    ui.Rect imageRect = const ui.Rect.fromLTWH(88, 254, 904, 1112);

    canvas.save();

    switch (template) {
      case ShowcaseTemplate.editorialZoom:
        final bool zoomIn = slideIndex.isEven;
        zoom = zoomIn ? (1.0 + 0.12 * eased) : (1.12 - 0.10 * eased);
        panX = (slideIndex.isEven ? 1.0 : -1.0) * (eased - 0.5) * 0.25;
        panY = (eased - 0.5) * 0.14;
        break;

      case ShowcaseTemplate.luxuryWheel:
        zoom = 0.94 + 0.10 * enterT;
        final double wheelAngle = (1.0 - enterT) * 0.42 - exitT * 0.42;
        final double wheelScale = 0.86 + 0.14 * enterT * (1.0 - 0.18 * exitT);
        canvas.translate(540, 2240);
        canvas.rotate(wheelAngle);
        canvas.translate(-540, -2240);
        canvas.translate(540, 810);
        canvas.scale(wheelScale, wheelScale);
        canvas.translate(-540, -810);
        cardAlpha = alpha * enterT * (1.0 - 0.65 * exitT);
        break;

      case ShowcaseTemplate.runwaySlide:
        zoom = 1.05;
        panY = (0.5 - p) * 0.28;
        final double cardSlideY = (1.0 - enterT) * 520.0 - exitT * 260.0;
        canvas.translate(0, cardSlideY);
        textSlideY = (1.0 - enterT) * 140.0;
        priceSlideX = -(1.0 - enterT) * 240.0;
        cardAlpha = alpha * enterT;
        break;

      case ShowcaseTemplate.boutiqueFlip:
        zoom = 1.0 + 0.05 * eased;
        double flipAngle = 0.0;
        if (p < 0.34) {
          flipAngle = -(math.pi * 0.48) * (1.0 - enterT);
        } else if (p > 0.80) {
          flipAngle = (math.pi * 0.48) * ((p - 0.80) / 0.20).clamp(0.0, 1.0);
        }
        final Matrix4 mat = Matrix4.identity()
          ..setEntry(3, 2, 0.0011)
          ..rotateY(flipAngle);
        canvas.translate(540, 810);
        canvas.transform(mat.storage);
        canvas.translate(-540, -810);
        cardAlpha = alpha * (p < 0.05 ? (p / 0.05) : 1.0);
        break;

      case ShowcaseTemplate.spotlightShowcase:
        zoom = 1.26 - 0.26 * Curves.easeOutCubic.transform(p);
        cardFrameRect = const ui.Rect.fromLTWH(94, 240, 892, 1140);
        imageRect = const ui.Rect.fromLTWH(116, 262, 848, 1052);
        final double pillReveal =
            Curves.easeOutBack.transform(((p - 0.14) / 0.30).clamp(0.0, 1.0));
        priceScale = 0.75 + 0.25 * pillReveal;
        priceAlpha = alpha * ((p - 0.10) / 0.22).clamp(0.0, 1.0);
        break;
    }

    // Card frame in #FFFFFF & #EFEAE2 border
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(cardFrameRect, const ui.Radius.circular(42)),
      ui.Paint()..color = Color.fromRGBO(255, 255, 255, cardAlpha.clamp(0.0, 1.0)),
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(cardFrameRect, const ui.Radius.circular(42)),
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = Color.fromRGBO(239, 234, 226, cardAlpha.clamp(0.0, 1.0)),
    );

    _drawCoverImage(
      canvas,
      slide.image,
      imageRect,
      zoom,
      panX,
      panY,
      cardAlpha,
    );

    canvas.restore();

    // Editorial bottom caption zone inside frame (y: 1425..1840)
    final double textAlpha = alpha * (template == ShowcaseTemplate.editorialZoom ? 1.0 : enterT);

    // Product Title (#1C1B1A)
    final ui.ParagraphBuilder titleBuilder = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        textAlign: TextAlign.center,
        maxLines: 2,
        ellipsis: '...',
        fontSize: 44,
        fontWeight: ui.FontWeight.w700,
        height: 1.18,
      ),
    )
      ..pushStyle(
        ui.TextStyle(
          color: Color.fromRGBO(28, 27, 26, textAlpha.clamp(0.0, 1.0)),
        ),
      )
      ..addText(slide.product.title ?? '');
    final ui.Paragraph titleParagraph = titleBuilder.build()
      ..layout(const ui.ParagraphConstraints(width: 900));
    canvas.drawParagraph(
      titleParagraph,
      ui.Offset(90, 1438 + textSlideY),
    );

    // Bold Price Pill in #ED7768
    final ui.ParagraphBuilder priceBuilder = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        textAlign: TextAlign.center,
        maxLines: 1,
        fontSize: 46,
        fontWeight: ui.FontWeight.w800,
      ),
    )
      ..pushStyle(
        ui.TextStyle(
          color: Color.fromRGBO(255, 255, 255, priceAlpha.clamp(0.0, 1.0)),
        ),
      )
      ..addText(slide.formattedPrice);
    final ui.Paragraph priceParagraph = priceBuilder.build()
      ..layout(const ui.ParagraphConstraints(width: 460));

    final double pillWidth =
        math.max(290.0, priceParagraph.maxIntrinsicWidth + 96.0);
    final double pillLeft = (_videoWidth - pillWidth) / 2.0 + priceSlideX;
    final ui.Rect pillRect =
        ui.Rect.fromLTWH(pillLeft, 1590 + textSlideY, pillWidth, 92);

    canvas.save();
    if (priceScale != 1.0) {
      final double cx = pillRect.center.dx;
      final double cy = pillRect.center.dy;
      canvas.translate(cx, cy);
      canvas.scale(priceScale, priceScale);
      canvas.translate(-cx, -cy);
    }
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(pillRect, const ui.Radius.circular(46)),
      ui.Paint()
        ..color = Color.fromRGBO(237, 119, 104, priceAlpha.clamp(0.0, 1.0)),
    );
    canvas.drawParagraph(
      priceParagraph,
      ui.Offset((_videoWidth - 460) / 2.0 + priceSlideX, 1590 + textSlideY + 18),
    );
    canvas.restore();

    // Progress indicator dots
    const double dotSpacing = 28.0;
    final double totalDotsW = (totalSlides - 1) * dotSpacing;
    final double startX = (_videoWidth - totalDotsW) / 2.0;
    for (int i = 0; i < totalSlides; i++) {
      final bool isCurrent = i == slideIndex;
      canvas.drawCircle(
        ui.Offset(startX + i * dotSpacing, 1756),
        isCurrent ? 8.5 : 6.0,
        ui.Paint()
          ..color = isCurrent
              ? Color.fromRGBO(237, 119, 104, alpha)
              : Color.fromRGBO(214, 204, 192, alpha),
      );
    }
  }

  Future<Uint8List> _renderCompositeFrame({
    required ui.Image? logoImage,
    required List<_PreparedSlide> slides,
    required int currentIndex,
    required double localProgress,
    required ShowcaseTemplate template,
    int? fadeOutFromIndex,
    double fadeOutOpacity = 0.0,
  }) async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(0, 0, _videoWidth.toDouble(), _videoHeight.toDouble()),
    );

    // Warm Alabaster Canvas Background (#FBF8F3)
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, _videoWidth.toDouble(), _videoHeight.toDouble()),
      ui.Paint()..color = const Color(0xFFFBF8F3),
    );

    // Subtle Secondary Linen Header Accent Band (#EFEAE2)
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, 1080, 210),
      ui.Paint()..color = const Color(0xFFF6F1E9),
    );

    // Hairline Coral Divider
    canvas.drawRect(
      const ui.Rect.fromLTWH(180, 208, 720, 3),
      ui.Paint()..color = const Color(0x55ED7768),
    );

    // Brand Logo in Header
    if (logoImage != null) {
      final double aspect = logoImage.width / logoImage.height;
      const double targetH = 108.0;
      final double targetW = targetH * aspect;
      canvas.drawImageRect(
        logoImage,
        ui.Rect.fromLTWH(
            0, 0, logoImage.width.toDouble(), logoImage.height.toDouble()),
        ui.Rect.fromLTWH((_videoWidth - targetW) / 2.0, 62, targetW, targetH),
        ui.Paint()..filterQuality = ui.FilterQuality.high,
      );
    }

    if (fadeOutFromIndex != null && fadeOutOpacity > 0.01) {
      _drawSlideLayer(
        canvas: canvas,
        slide: slides[fadeOutFromIndex],
        localProgress: 1.0,
        slideIndex: fadeOutFromIndex,
        totalSlides: slides.length,
        opacity: fadeOutOpacity,
        template: template,
      );
    }

    _drawSlideLayer(
      canvas: canvas,
      slide: slides[currentIndex],
      localProgress: localProgress,
      slideIndex: currentIndex,
      totalSlides: slides.length,
      opacity: fadeOutFromIndex != null ? (1.0 - fadeOutOpacity) : 1.0,
      template: template,
    );

    // Editorial Footer Watermark
    final ui.ParagraphBuilder footerBuilder = ui.ParagraphBuilder(
      ui.ParagraphStyle(
        textAlign: TextAlign.center,
        fontSize: 26,
        fontWeight: ui.FontWeight.w600,
      ),
    )
      ..pushStyle(
        ui.TextStyle(
          color: const Color(0xFF78716C),
          letterSpacing: 3.0,
        ),
      )
      ..addText('LA MODE SECONDE MAIN EN ALGÉRIE');
    final ui.Paragraph footerParagraph = footerBuilder.build()
      ..layout(const ui.ParagraphConstraints(width: 960));
    canvas.drawParagraph(footerParagraph, const ui.Offset(60, 1824));

    final ui.Picture picture = recorder.endRecording();
    final ui.Image frameImage = await picture.toImage(_videoWidth, _videoHeight);
    picture.dispose();
    final ByteData? byteData =
        await frameImage.toByteData(format: ui.ImageByteFormat.rawRgba);
    frameImage.dispose();
    if (byteData == null) {
      throw StateError('Failed to extract RGBA frame buffer');
    }
    return byteData.buffer.asUint8List();
  }

  Future<void> _generateShowcaseVideo() async {
    if (_isGenerating || _selectedIds.isEmpty) {
      return;
    }

    final List<Product> chosen = _selectedIds
        .map((String id) => _latestProducts.cast<Product?>().firstWhere(
              (Product? p) => p?.id == id,
              orElse: () => null,
            ))
        .whereType<Product>()
        .toList();

    if (chosen.isEmpty) {
      return;
    }

    setState(() {
      _isGenerating = true;
      _generationProgress = 0.03;
    });

    await _videoController?.pause();
    await _videoController?.dispose();
    _videoController = null;

    final List<_PreparedSlide> slides = <_PreparedSlide>[];
    ui.Image? logoImage;
    bool encoderStarted = false;

    try {
      logoImage = await _loadLogoAsset();
      for (int i = 0; i < chosen.length; i++) {
        final Product prod = chosen[i];
        final ui.Image? decoded =
            await _decodeNetworkImage(_resolveProductImageUrl(prod));
        if (decoded != null) {
          slides.add(
            _PreparedSlide(
              product: prod,
              image: decoded,
              formattedPrice: _formatPriceDa(prod),
            ),
          );
        }
        if (mounted) {
          setState(() {
            _generationProgress = 0.05 + 0.15 * ((i + 1) / chosen.length);
          });
        }
      }

      if (slides.isEmpty) {
        throw StateError('No product photos could be loaded');
      }

      final Directory tempDir = await getTemporaryDirectory();
      final String outputPath =
          '${tempDir.path}/dressy_showcase_${DateTime.now().millisecondsSinceEpoch}.mp4';

      await _channel.invokeMethod<bool>('startVideo', <String, dynamic>{
        'width': _videoWidth,
        'height': _videoHeight,
        'fps': _fps,
        'bitrate': 8000000,
        'outputPath': outputPath,
      });
      encoderStarted = true;

      final int framesPerSlide = (_fps * _slideSeconds).round();
      const int transitionFrames = 10;
      final int totalFrames = slides.length * framesPerSlide;
      int encodedSoFar = 0;

      for (int s = 0; s < slides.length; s++) {
        for (int f = 0; f < framesPerSlide; f++) {
          if (!mounted) {
            throw StateError('Cancelled');
          }
          final double progress = f / math.max(1, framesPerSlide - 1);
          final bool useCrossDissolve =
              _selectedTemplate == ShowcaseTemplate.editorialZoom ||
                  _selectedTemplate == ShowcaseTemplate.spotlightShowcase;
          final bool inFade = useCrossDissolve && s > 0 && f < transitionFrames;
          final double fadeOutOpacity =
              inFade ? (1.0 - (f / transitionFrames)) : 0.0;

          final Uint8List rgba = await _renderCompositeFrame(
            logoImage: logoImage,
            slides: slides,
            currentIndex: s,
            localProgress: progress,
            template: _selectedTemplate,
            fadeOutFromIndex: inFade ? (s - 1) : null,
            fadeOutOpacity: fadeOutOpacity,
          );

          await _channel.invokeMethod<bool>(
            'appendRawRgbaFrame',
            <String, dynamic>{'rgbaBytes': rgba},
          );

          encodedSoFar++;
          if (encodedSoFar % 3 == 0 && mounted) {
            setState(() {
              _generationProgress =
                  0.20 + 0.76 * (encodedSoFar / math.max(1, totalFrames));
            });
          }
        }
      }

      final String? finalizedPath =
          await _channel.invokeMethod<String>('finishVideo');
      encoderStarted = false;

      if (finalizedPath == null || finalizedPath.isEmpty) {
        throw StateError('Video finalization returned empty path');
      }

      final VideoPlayerController controller =
          VideoPlayerController.file(File(finalizedPath));
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();

      if (mounted) {
        setState(() {
          _generatedVideoPath = finalizedPath;
          _videoController = controller;
          _generationProgress = 1.0;
          _isGenerating = false;
        });
      } else {
        await controller.dispose();
      }
    } catch (e) {
      if (encoderStarted) {
        await _channel.invokeMethod<void>('cancelVideo');
      }
      if (mounted) {
        setState(() {
          _isGenerating = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      logoImage?.dispose();
      for (final _PreparedSlide s in slides) {
        s.image.dispose();
      }
    }
  }

  Future<void> _saveToGallery() async {
    final String? videoPath = _generatedVideoPath;
    if (videoPath == null || _isSavingGallery) {
      return;
    }
    setState(() {
      _isSavingGallery = true;
    });
    try {
      await _channel.invokeMethod<String>(
        'saveVideoToGallery',
        <String, dynamic>{
          'filePath': videoPath,
          'fileName':
              'Dressy_Showcase_${DateTime.now().millisecondsSinceEpoch}.mp4',
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('video_showcase__saved_success'.tr),
            backgroundColor: PsColors.burgundy,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSavingGallery = false;
        });
      }
    }
  }

  Future<void> _shareVideo() async {
    final String? videoPath = _generatedVideoPath;
    if (videoPath == null) {
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(videoPath, mimeType: 'video/mp4')],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PsValueHolder? valueHolder = Provider.of<PsValueHolder?>(context);
    final bool hasFallback = (widget.authorizedEmail ?? '').trim().isNotEmpty;

    if (valueHolder == null && !hasFallback) {
      return Scaffold(
        backgroundColor: PsColors.backgroundColor,
        appBar: AppBar(
          backgroundColor: PsColors.surfaceColor,
          foregroundColor: PsColors.text800,
          elevation: 0,
          title: Text(
            'video_showcase__screen_title'.tr,
            style: TextStyle(
              color: PsColors.text800,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
        ),
        body: Center(
          child: CircularProgressIndicator(color: PsColors.burgundy),
        ),
      );
    }

    if (!ShowcaseAdminGuard.isAuthorized(
      valueHolder,
      null,
      fallbackEmail: widget.authorizedEmail,
    )) {
      return Scaffold(
        backgroundColor: PsColors.backgroundColor,
        appBar: AppBar(
          backgroundColor: PsColors.surfaceColor,
          foregroundColor: PsColors.text800,
          elevation: 0,
          title: Text('video_showcase__screen_title'.tr),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'video_showcase__no_items'.tr,
              textAlign: TextAlign.center,
              style: TextStyle(color: PsColors.secondaryInk, fontSize: 14),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: PsColors.backgroundColor,
      appBar: AppBar(
        backgroundColor: PsColors.surfaceColor,
        foregroundColor: PsColors.text800,
        elevation: 0,
        title: Text(
          'video_showcase__screen_title'.tr,
          style: TextStyle(
            color: PsColors.text800,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'video_showcase__subtitle'.tr,
                style: TextStyle(
                  color: PsColors.secondaryInk,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),

              // Slide duration selector & Auto-queue button
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: PsColors.surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PsColors.cardBorderColor),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${'video_showcase__slide_duration'.tr}: ${_slideSeconds.toStringAsFixed(1)}s',
                        style: TextStyle(
                          color: PsColors.text800,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('2.5s'),
                      selected: _slideSeconds == 2.5,
                      selectedColor: PsColors.burgundy,
                      labelStyle: TextStyle(
                        color: _slideSeconds == 2.5
                            ? Colors.white
                            : PsColors.text800,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      onSelected: _isGenerating
                          ? null
                          : (_) => setState(() => _slideSeconds = 2.5),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('3.0s'),
                      selected: _slideSeconds == 3.0,
                      selectedColor: PsColors.burgundy,
                      labelStyle: TextStyle(
                        color: _slideSeconds == 3.0
                            ? Colors.white
                            : PsColors.text800,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      onSelected: _isGenerating
                          ? null
                          : (_) => setState(() => _slideSeconds = 3.0),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Section Header + Auto-Queue action
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${'video_showcase__select_items'.tr} (${_selectedIds.length}/$_maxSelectedItems)',
                      style: TextStyle(
                        color: PsColors.text800,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: (_isGenerating || _latestProducts.isEmpty)
                        ? null
                        : _autoQueueLatest,
                    icon: Icon(Icons.auto_awesome_rounded,
                        size: 16, color: PsColors.burgundy),
                    label: Text(
                      'video_showcase__auto_queue'.tr,
                      style: TextStyle(
                        color: PsColors.burgundy,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Product horizontal selection strip
              if (_isLoadingProducts)
                SizedBox(
                  height: 168,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: 4,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, __) => Container(
                      width: 118,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: PsColors.surfaceColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: PsColors.cardBorderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: PsColors.cardBorderColor,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 10,
                            width: 82,
                            decoration: BoxDecoration(
                              color: PsColors.cardBorderColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            height: 10,
                            width: 56,
                            decoration: BoxDecoration(
                              color: PsColors.primarySoftTint,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else if (_latestProducts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: PsColors.surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: PsColors.cardBorderColor),
                  ),
                  child: Column(
                    children: <Widget>[
                      Text(
                        _loadError ?? 'video_showcase__no_items'.tr,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: PsColors.secondaryInk),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: _fetchLatestProducts,
                        child: Text('button__retry'.tr),
                      ),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 168,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _latestProducts.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (BuildContext context, int index) {
                      final Product prod = _latestProducts[index];
                      final bool isSelected = _selectedIds.contains(prod.id);
                      final int orderNum =
                          isSelected ? _selectedIds.indexOf(prod.id!) + 1 : 0;
                      final String url = _resolveProductImageUrl(prod);

                      return GestureDetector(
                        onTap: () => _toggleSelection(prod),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 118,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: PsColors.surfaceColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? PsColors.burgundy
                                  : PsColors.cardBorderColor,
                              width: isSelected ? 2.0 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: <Widget>[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: CachedNetworkImage(
                                        imageUrl: url,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 280,
                                      ),
                                    ),
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isSelected
                                              ? PsColors.burgundy
                                              : Colors.black54,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 1.5,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: isSelected
                                            ? Text(
                                                '$orderNum',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.add,
                                                size: 14,
                                                color: Colors.white,
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                prod.title ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: PsColors.text800,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _formatPriceDa(prod),
                                maxLines: 1,
                                style: TextStyle(
                                  color: PsColors.burgundy,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

              const SizedBox(height: 16),

              // 5 Selectable Luxury Animation Templates
              Text(
                'video_showcase__template_title'.tr,
                style: TextStyle(
                  color: PsColors.text800,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 88,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _templates.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (BuildContext context, int index) {
                    final _TemplateMeta meta = _templates[index];
                    final bool isSelected = _selectedTemplate == meta.template;
                    return GestureDetector(
                      onTap: _isGenerating
                          ? null
                          : () => setState(() {
                                _selectedTemplate = meta.template;
                              }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 134,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? PsColors.primarySoftTint
                              : PsColors.surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? PsColors.burgundy
                                : PsColors.cardBorderColor,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              meta.icon,
                              size: 22,
                              color: isSelected
                                  ? PsColors.burgundy
                                  : PsColors.secondaryInk,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              meta.labelKey.tr,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected
                                    ? PsColors.burgundy
                                    : PsColors.primaryInk,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                fontSize: 11.5,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 16),

              // Generate CTA + Progress Bar
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PsColors.burgundy,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: (_isGenerating || _selectedIds.isEmpty)
                      ? null
                      : _generateShowcaseVideo,
                  icon: _isGenerating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.movie_creation_outlined, size: 20),
                  label: Text(
                    _isGenerating
                        ? '${'video_showcase__generating'.tr} ${(_generationProgress * 100).round()}%'
                        : 'video_showcase__generate_btn'.tr,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              if (_isGenerating) ...<Widget>[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _generationProgress,
                    minHeight: 7,
                    backgroundColor: PsColors.cardBorderColor,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(PsColors.burgundy),
                  ),
                ),
              ],

              // 9:16 Video Preview + Save & Share Actions
              if (_videoController != null &&
                  _videoController!.value.isInitialized &&
                  _generatedVideoPath != null) ...<Widget>[
                const SizedBox(height: 20),
                Center(
                  child: Container(
                    width: 240,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: PsColors.cardBorderColor,
                        width: 1.5,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: AspectRatio(
                        aspectRatio: 9 / 16,
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: <Widget>[
                            VideoPlayer(_videoController!),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black54,
                                  foregroundColor: Colors.white,
                                ),
                                icon: Icon(
                                  _videoController!.value.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                ),
                                onPressed: () {
                                  setState(() {
                                    if (_videoController!.value.isPlaying) {
                                      _videoController!.pause();
                                    } else {
                                      _videoController!.play();
                                    }
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PsColors.text800,
                            backgroundColor: PsColors.surfaceColor,
                            side: BorderSide(color: PsColors.cardBorderColor),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _isSavingGallery ? null : _saveToGallery,
                          icon: _isSavingGallery
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.download_rounded, size: 20),
                          label: Text(
                            'video_showcase__save_gallery'.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: PsColors.burgundy,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _shareVideo,
                          icon: const Icon(Icons.share_rounded, size: 20),
                          label: Text(
                            'video_showcase__share_video'.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
