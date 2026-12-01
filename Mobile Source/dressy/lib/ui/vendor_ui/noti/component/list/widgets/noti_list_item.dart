import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../../../config/ps_colors.dart';

import '../../../../../../config/route/route_paths.dart';
import '../../../../../../core/vendor/constant/ps_constants.dart';
import '../../../../../../core/vendor/constant/ps_dimens.dart';
import '../../../../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../../../../core/vendor/provider/noti/noti_provider.dart';
import '../../../../../../core/vendor/utils/utils.dart';
import '../../../../../../core/vendor/viewobject/common/ps_value_holder.dart';
import '../../../../../../core/vendor/viewobject/holder/noti_post_parameter_holder.dart';
import '../../../../../../core/vendor/viewobject/noti.dart';
import '../../../../common/ps_ui_widget.dart';

class NotiListItem extends StatelessWidget {
  const NotiListItem({
    Key? key,
    required this.noti,
    this.animationController,
    this.animation,
  }) : super(key: key);

  final Noti noti;
  final AnimationController? animationController;
  final Animation<double>? animation;

  Widget _buildLeadingIcon(BuildContext context) {
    final bool hasItemPhoto =
        (noti.defaultPhoto?.imgPath ?? '').trim().isNotEmpty;
    if (hasItemPhoto) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(PsDimens.space6),
        child: SizedBox(
          width: PsDimens.space40,
          height: PsDimens.space40,
          child: PsNetworkImage(
            photoKey: 'noti_${noti.id ?? ''}',
            defaultPhoto: noti.defaultPhoto,
            imageAspectRation: PsConst.Aspect_Ratio_1x,
            boxfit: BoxFit.cover,
            onTap: () => onTap(context),
          ),
        ),
      );
    }

    IconData iconData = Icons.notifications_outlined;
    Color iconColor = PsColors.primary500;
    if (noti.type == PsConst.CHAT_MESSAGE) {
      iconData = Icons.chat_bubble_outline_rounded;
      iconColor = const Color(0xFF5C1A2B);
    } else if (noti.type == 'ORDER_PLACED' || noti.type == PsConst.OFFER_RECEIVED) {
      iconData = Icons.shopping_bag_outlined;
      iconColor = const Color(0xFF059669);
    } else if (noti.type == 'ORDER_UPDATE') {
      iconData = Icons.local_shipping_outlined;
      iconColor = const Color(0xFF2563EB);
    } else if (noti.type == PsConst.OFFER_REJECTED) {
      iconData = Icons.cancel_outlined;
      iconColor = PsColors.error500;
    } else if (noti.type == PsConst.OFFER_ACCEPTED) {
      iconData = Icons.check_circle_outline;
      iconColor = PsColors.success500;
    }

    return Container(
      width: PsDimens.space40,
      height: PsDimens.space40,
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(PsDimens.space8),
      ),
      child: Icon(iconData, color: iconColor, size: 22),
    );
  }

  @override
  Widget build(BuildContext context) {
    final NotiProvider? notiProvider = Provider.of<NotiProvider>(context);
    final PsValueHolder psValueHolder = Provider.of<PsValueHolder>(context);
    final AppLocalization? langProvider = Provider.of<AppLocalization>(context);
    final String msgText = (noti.message ?? '').trim();
    final String titleText = (noti.title ?? '').trim();
    final bool showTitle = titleText.isNotEmpty && titleText != msgText;

    animationController!.forward();
    return AnimatedBuilder(
        animation: animationController!,
        child: Container(
          child: Material(
            child: InkWell(
              onTap: () {
                onTap(context);
              },
              child: Container(
                color: noti.isRead == '0'
                    ? Utils.isLightMode(context)
                        ? PsColors.primary50
                        : PsColors.text700
                    : Utils.isLightMode(context)
                        ? PsColors.achromatic50
                        : PsColors.achromatic800,
                child: Column(
                  children: <Widget>[
                    Container(
                        padding: const EdgeInsets.only(
                            left: PsDimens.space16,
                            right: PsDimens.space12,
                            top: PsDimens.space12,
                            bottom: PsDimens.space12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _buildLeadingIcon(context),
                            const SizedBox(width: PsDimens.space12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          showTitle ? titleText : msgText,
                                          maxLines: showTitle ? 1 : 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall!
                                              .copyWith(
                                                fontWeight: showTitle ||
                                                        noti.isRead == '0'
                                                    ? FontWeight.w700
                                                    : FontWeight.w400,
                                                color: Utils.isLightMode(
                                                        context)
                                                    ? PsColors.text800
                                                    : PsColors.text50,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: PsDimens.space6),
                                      Text(
                                        noti.addedDateStr ?? '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall!
                                            .copyWith(
                                              color: Utils.isLightMode(context)
                                                  ? PsColors.text500
                                                  : PsColors.text50,
                                            ),
                                      ),
                                    ],
                                  ),
                                  if (showTitle && msgText.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 3),
                                    Text(
                                      msgText,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium!
                                          .copyWith(
                                            fontSize: 13,
                                            color: Utils.isLightMode(context)
                                                ? PsColors.text700
                                                : PsColors.text100,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (!Utils.isLoginUserEmpty(psValueHolder))
                              PopupMenuButton<String>(
                                  child: const Icon(Icons.more_vert),
                                      onSelected: (Object? value) async {
                                        final NotiPostParameterHolder
                                            notiPostParameterHolder =
                                            NotiPostParameterHolder(
                                                notiId: noti.id,
                                                notiType: noti.type,
                                                userId: notiProvider!
                                                    .psValueHolder!.loginUserId,
                                                deviceToken: notiProvider
                                                    .psValueHolder!
                                                    .deviceToken);
                                        if (value.toString() ==
                                            '/Mark as read') {
                                          await notiProvider.postNoti(
                                              notiPostParameterHolder.toMap(),
                                              notiProvider
                                                  .psValueHolder!.loginUserId,
                                              langProvider!
                                                  .currentLocale.languageCode);
                                        }
                                        if (value.toString() ==
                                            '/Mark as unread') {
                                          await notiProvider.postUnReadNoti(
                                              notiPostParameterHolder.toMap(),
                                              notiProvider
                                                  .psValueHolder!.loginUserId,
                                              langProvider!
                                                  .currentLocale.languageCode);
                                        }
                                        if (value.toString() == '/Delete') {
                                          await notiProvider.postDeleteNoti(
                                              notiPostParameterHolder.toMap(),
                                              notiProvider
                                                  .psValueHolder!.loginUserId,
                                              langProvider!
                                                  .currentLocale.languageCode);
                                        }
                                        await notiProvider.loadDataList(
                                            reset: true);
                                      },
                                      itemBuilder: (BuildContext context) =>
                                          <PopupMenuItem<String>>[
                                            if (noti.isRead != '1')
                                              PopupMenuItem<String>(
                                                height: PsDimens.space40,
                                                child: Text(
                                                  'noti__mark_as_read'.tr,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall!
                                                      .copyWith(fontSize: 14),
                                                ),
                                                value: '/Mark as read',
                                              ),
                                            if (noti.isRead != '0')
                                              PopupMenuItem<String>(
                                                height: PsDimens.space40,
                                                child: Text(
                                                  'noti__mark_as_unread'.tr,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall!
                                                      .copyWith(fontSize: 14),
                                                ),
                                                value: '/Mark as unread',
                                              ),
                                            PopupMenuItem<String>(
                                              height: PsDimens.space40,
                                              child: Text(
                                                'noti__delete'.tr,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall!
                                                    .copyWith(
                                                        fontSize: 14,
                                                        color: Theme.of(context)
                                                            .primaryColor),
                                              ),
                                              value: '/Delete',
                                            ),
                                          ]),
                          ],
                        )),
                    Divider(
                      height: PsDimens.space1,
                      thickness: 1,
                      color: Utils.isLightMode(context)
                          ? PsColors.text100
                          : PsColors.achromatic700,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        builder: (BuildContext context, Widget? child) {
          return FadeTransition(
            opacity: animation!,
            child: Transform(
                transform: Matrix4.translationValues(
                    0.0, 100 * (1.0 - animation!.value), 0.0),
                child: child),
          );
        });
  }

  Future<void> onTap(BuildContext context) async {
    final NotiProvider provider =
        Provider.of<NotiProvider>(context, listen: false);
    final AppLocalization? langProvider =
        Provider.of<AppLocalization>(context, listen: false);
    final String? loginUserId = provider.psValueHolder?.loginUserId;
    final NotiPostParameterHolder notiPostParameterHolder =
        NotiPostParameterHolder(
            notiId: noti.id,
            notiType: noti.type,
            userId: loginUserId,
            deviceToken: provider.psValueHolder!.deviceToken);
    provider.postNoti(
        notiPostParameterHolder.toMap(),
        loginUserId,
        langProvider!.currentLocale.languageCode);

    if (noti.type == PsConst.PUSH_NOTI) {
      await Navigator.pushNamed(
        context,
        RoutePaths.noti,
        arguments: noti,
      );
    } else {
      await Utils.handleNotificationTap(
        context,
        <String, dynamic>{
          'type': noti.type == PsConst.CHAT_MESSAGE
              ? 'chat_message'
              : (noti.isVendorNotification == '1'
                  ? 'order_sale'
                  : 'order_purchase'),
          'flag': 'chat',
          'order_id': noti.orderId ?? '',
          'order_code': noti.orderCode ?? '',
          'conversation_id': noti.conversationId ?? '',
          'item_id': noti.itemId ?? '',
          'buyer_user_id': noti.buyerUserId ?? '',
          'seller_user_id': noti.sellerUserId ?? '',
          'sender_name': noti.userName ?? '',
          'sender_profile_photo': noti.userCoverPhoto ?? '',
          'is_vendor_notification': noti.isVendorNotification ?? '0',
          'message_type': noti.messageType ?? '',
          'message': noti.message ?? '',
        },
        loginUserId,
      );
    }
    await provider.loadDataList(reset: true);
  }
}
