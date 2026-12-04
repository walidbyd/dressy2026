import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../../../config/ps_colors.dart';
import '../../../../../../../config/ps_config.dart';
import '../../../../../../../config/route/route_paths.dart';
import '../../../../../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../../../../../core/vendor/utils/utils.dart';
import '../../../../../../../core/vendor/viewobject/holder/intent_holder/vendor_user_intent_holder.dart';
import '../../../../../../../core/vendor/viewobject/vendor_user.dart';

class MyVendorListGridItem extends StatefulWidget {
  const MyVendorListGridItem({
    Key? key,
    required this.vendorUser,
    this.animation,
    this.animationController,
    this.isLoading = false,
    this.width,
  }) : super(key: key);

  final VendorUser vendorUser;
  final AnimationController? animationController;
  final Animation<double>? animation;
  final bool isLoading;
  final double? width;

  @override
  State<MyVendorListGridItem> createState() => _MyVendorListGridItemState();
}

class _MyVendorListGridItemState extends State<MyVendorListGridItem> {
  void _navigateToVendorProfile(BuildContext context) {
    if (widget.vendorUser.id != null && widget.vendorUser.id!.isNotEmpty) {
      Navigator.pushNamed(
        context,
        RoutePaths.userVendorDetail,
        arguments: VendorUserIntentHolder(
          vendorId: widget.vendorUser.id,
          vendorUserId: widget.vendorUser.ownerUserId,
          vendorUserName: widget.vendorUser.name,
        ),
      );
    }
  }

  String _resolveVendorLogoUrl(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      return '${PsConfig.ps_core_url}$trimmed';
    }
    if (trimmed.contains('/')) {
      return '${PsConfig.ps_core_url}/$trimmed';
    }
    return '${PsConfig.ps_app_image_url}$trimmed';
  }

  Widget _buildSkeletonRow(bool isLight) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isLight ? PsColors.surfaceColor : PsColors.achromatic800,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLight ? PsColors.cardBorderColor : PsColors.achromatic700,
          width: 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isLight ? PsColors.cardBorderColor : PsColors.achromatic700,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  height: 14,
                  width: 140,
                  decoration: BoxDecoration(
                    color: isLight
                        ? PsColors.cardBorderColor
                        : PsColors.achromatic700,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 11,
                  width: 100,
                  decoration: BoxDecoration(
                    color: isLight
                        ? PsColors.primarySoftTint
                        : PsColors.achromatic700,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    widget.animationController?.forward();
    final bool isLight = Utils.isLightMode(context);

    if (widget.isLoading) {
      return _buildSkeletonRow(isLight);
    }

    final String shopName =
        (widget.vendorUser.name != null && widget.vendorUser.name!.isNotEmpty)
            ? widget.vendorUser.name!
            : 'default__user_name'.tr;
    final String productCount = widget.vendorUser.productCount ?? '0';
    final String logoUrl =
        _resolveVendorLogoUrl(widget.vendorUser.logo?.imgPath ?? '');
    final String rating = (widget.vendorUser.overallRating ?? '').trim();
    final bool hasRating = rating.isNotEmpty &&
        rating != '0' &&
        rating != '0.0' &&
        rating != '0.00';

    final Widget fallbackAvatar = Container(
      width: 54,
      height: 54,
      color: PsColors.primarySoftTint,
      alignment: Alignment.center,
      child: Text(
        shopName.isNotEmpty ? shopName[0].toUpperCase() : 'D',
        style: TextStyle(
          color: PsColors.burgundy,
          fontWeight: FontWeight.w800,
          fontSize: 20,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: widget.animationController!,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isLight ? PsColors.surfaceColor : PsColors.achromatic800,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isLight ? PsColors.cardBorderColor : PsColors.achromatic700,
            width: 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _navigateToVendorProfile(context),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  // Left: 54x54 Circular Profile Photo + #ED7768 Verified Badge
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      SizedBox(
                        width: 54,
                        height: 54,
                        child: ClipOval(
                          child: logoUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: logoUrl,
                                  width: 54,
                                  height: 54,
                                  memCacheWidth: 162,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => fallbackAvatar,
                                  errorWidget: (_, __, ___) => fallbackAvatar,
                                )
                              : fallbackAvatar,
                        ),
                      ),
                      if (widget.vendorUser.isVendorUser)
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            decoration: BoxDecoration(
                              color: isLight
                                  ? PsColors.surfaceColor
                                  : PsColors.achromatic800,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(1.5),
                            child: const Icon(
                              Icons.verified,
                              color: Color(0xFFED7768),
                              size: 16,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),

                  // Middle: Bold Name, Rating / New Seller Pill & Articles Count
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          shopName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color:
                                isLight ? PsColors.primaryInk : PsColors.text50,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: <Widget>[
                            if (hasRating)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const Icon(
                                    Icons.star_rounded,
                                    color: Color(0xFFF59E0B),
                                    size: 15,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '$rating (${widget.vendorUser.ratingCount ?? '0'})',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: isLight
                                          ? PsColors.primaryInk
                                          : PsColors.text200,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isLight
                                      ? PsColors.primarySoftTint
                                      : PsColors.achromatic700,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'vendor__new_seller'.tr,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: PsColors.burgundy,
                                  ),
                                ),
                              ),
                            Text(
                              '$productCount ${'vendor__articles_count'.tr}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: isLight
                                    ? PsColors.secondaryInk
                                    : PsColors.text400,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Right: Subtle Chevron
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: isLight ? PsColors.secondaryInk : PsColors.text400,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      builder: (BuildContext context, Widget? child) {
        return FadeTransition(
          opacity: widget.animation ?? const AlwaysStoppedAnimation<double>(1.0),
          child: Transform(
            transform: Matrix4.translationValues(
              0.0,
              60 * (1.0 - (widget.animation?.value ?? 1.0)),
              0.0,
            ),
            child: child,
          ),
        );
      },
    );
  }
}
