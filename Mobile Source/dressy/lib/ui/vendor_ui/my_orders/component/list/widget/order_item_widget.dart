import 'package:flutter/material.dart';

import '../../../../../../config/ps_colors.dart';
import '../../../../../../core/vendor/constant/ps_constants.dart';
import '../../../../../../core/vendor/constant/ps_dimens.dart';
import '../../../../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../../../../core/vendor/utils/utils.dart';
import '../../../../../../core/vendor/viewobject/item_info.dart';
import '../../../../common/ps_ui_widget.dart';

class OrderItemWidget extends StatelessWidget {
  const OrderItemWidget(
      {Key? key,
      this.itemCount,
      this.orderCode,
      this.orderStatus,
      this.paymentDate,
      this.total,
      this.orderStatusColor,
      this.itemInfo,
      this.isReviewed,
      this.reviewRating,
      this.isDeliveredAndPaid,
      this.deliveredAndPaidLabel,
      this.yalidineDeliveryAttemptFailed,
      this.orderStatusId})
      : super(key: key);
  final String? orderCode;
  final String? orderStatus;
  final String? paymentDate;
  final int? itemCount;
  final String? total;
  final String? orderStatusColor;
  final List<ItemInfo>? itemInfo;
  final String? isReviewed;
  final String? reviewRating;
  final String? isDeliveredAndPaid;
  final String? deliveredAndPaidLabel;
  final String? yalidineDeliveryAttemptFailed;
  final String? orderStatusId;

  Widget _buildStatusPill({
    required BuildContext context,
    required String label,
    required Color textColor,
    required Color borderColor,
    Color? backgroundColor,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: PsDimens.space6, vertical: PsDimens.space2),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: borderColor, width: 1),
        borderRadius: const BorderRadius.all(Radius.circular(PsDimens.space4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: textColor),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String statusLower = (orderStatus ?? '').toLowerCase();
    final bool isDeliveredPaid = isDeliveredAndPaid == '1' ||
        statusLower.contains('livré et payé') ||
        statusLower.contains('delivered & paid') ||
        (orderStatus ?? '').contains('تم التوصيل والدفع');
    final bool isReturned = orderStatusId == '6' ||
        statusLower.contains('returned') ||
        statusLower.contains('retour') ||
        (orderStatus ?? '').contains('مرتجع');
    final bool isCancelled = orderStatusId == '5' ||
        statusLower.contains('cancelled') ||
        statusLower.contains('annul') ||
        (orderStatus ?? '').contains('ملغ');
    final bool hasDeliveryAttemptAlert = yalidineDeliveryAttemptFailed == '1' &&
        !isDeliveredPaid &&
        !isReturned &&
        !isCancelled &&
        orderStatusId != '4';

    final Widget statusPill;
    if (isDeliveredPaid) {
      final String label = (deliveredAndPaidLabel != null &&
              deliveredAndPaidLabel!.trim().isNotEmpty)
          ? deliveredAndPaidLabel!
          : 'order__delivered_and_paid'.tr;
      statusPill = _buildStatusPill(
        context: context,
        label: label,
        textColor: const Color(0xFF047857),
        borderColor: const Color(0xFF10B981),
        backgroundColor: const Color(0xFFE8F5E9),
        icon: Icons.done_all,
      );
    } else if (isReturned) {
      final String label = (orderStatus ?? '').trim().isNotEmpty
          ? orderStatus!
          : 'order__status_returned'.tr;
      statusPill = _buildStatusPill(
        context: context,
        label: label,
        textColor: const Color(0xFFB45309),
        borderColor: const Color(0xFFF59E0B),
        backgroundColor: const Color(0xFFFFFBEB),
        icon: Icons.assignment_return_outlined,
      );
    } else if (isCancelled) {
      final String label = (orderStatus ?? '').trim().isNotEmpty
          ? orderStatus!
          : 'order__status_cancelled'.tr;
      statusPill = _buildStatusPill(
        context: context,
        label: label,
        textColor: const Color(0xFFB91C1C),
        borderColor: const Color(0xFFEF4444),
        backgroundColor: const Color(0xFFFEF2F2),
        icon: Icons.cancel_outlined,
      );
    } else {
      final Color fallbackColor = Utils.codeToColor(
        orderStatusColor.toString(),
        Colors.black,
      );
      statusPill = _buildStatusPill(
        context: context,
        label: orderStatus ?? '',
        textColor: fallbackColor,
        borderColor: fallbackColor,
      );
    }

    return Container(
        margin: const EdgeInsets.only(top: PsDimens.space6),
        decoration: BoxDecoration(
            color: Utils.isLightMode(context)
                ? PsColors.achromatic50
                : PsColors.achromatic700,
            border: Border.all(
              color: hasDeliveryAttemptAlert
                  ? const Color(0xFFF59E0B)
                  : (Utils.isLightMode(context)
                      ? PsColors.achromatic100
                      : PsColors.achromatic600),
            ),
            borderRadius:
                const BorderRadius.all(Radius.circular(PsDimens.space8))),
        padding: const EdgeInsets.all(PsDimens.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: PsDimens.space8,
              runSpacing: PsDimens.space4,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'order_id'.tr,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Utils.isLightMode(context)
                              ? PsColors.text800
                              : PsColors.achromatic50,
                          fontWeight: FontWeight.w500,
                          fontSize: 16),
                    ),
                    Text(
                      ': $orderCode',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Utils.isLightMode(context)
                              ? PsColors.text800
                              : PsColors.achromatic50,
                          fontWeight: FontWeight.w500,
                          fontSize: 16),
                    ),
                  ],
                ),
                statusPill,
                if (isReviewed == '1')
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: PsDimens.space6, vertical: PsDimens.space2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBF4E8),
                      border: Border.all(color: const Color(0xFFE5C158)),
                      borderRadius: const BorderRadius.all(
                          Radius.circular(PsDimens.space4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(Icons.star_rounded,
                            size: 13, color: Color(0xFFD97706)),
                        const SizedBox(width: 2),
                        Text(
                          reviewRating != null && reviewRating!.isNotEmpty
                              ? '$reviewRating'
                              : '5.0',
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF92400E)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (hasDeliveryAttemptAlert)
              Container(
                margin: const EdgeInsets.only(top: PsDimens.space8),
                padding: const EdgeInsets.symmetric(
                    horizontal: PsDimens.space8, vertical: PsDimens.space6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(PsDimens.space6),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.warning_amber_rounded,
                        size: 15, color: Color(0xFFD97706)),
                    const SizedBox(width: PsDimens.space6),
                    Expanded(
                      child: Text(
                        'order__delivery_attempt_alert'.tr,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: PsDimens.space10),
              child: Row(
                children: <Widget>[
                  Text('$paymentDate',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Utils.isLightMode(context)
                              ? PsColors.text800
                              : PsColors.achromatic50,
                          fontWeight: FontWeight.w400,
                          fontSize: 12)),
                  Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: PsDimens.space2),
                    width: PsDimens.space2,
                    height: PsDimens.space10,
                    color: Utils.isLightMode(context)
                        ? PsColors.achromatic200
                        : PsColors.achromatic600,
                  ),
                  Row(
                    children: <Widget>[
                      Text('${itemCount.toString()} ',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                  color: Utils.isLightMode(context)
                                      ? PsColors.text800
                                      : PsColors.achromatic50,
                                  fontWeight: FontWeight.w400,
                                  fontSize: 12)),
                      Text(
                          (itemCount ?? 0) < 2
                              ? 'order_item'.tr
                              : 'order_items'.tr,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                  color: Utils.isLightMode(context)
                                      ? PsColors.text800
                                      : PsColors.achromatic50,
                                  fontWeight: FontWeight.w400,
                                  fontSize: 12)),
                    ],
                  ),
                  Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: PsDimens.space2),
                    width: PsDimens.space2,
                    height: PsDimens.space10,
                    color: Utils.isLightMode(context)
                        ? PsColors.achromatic200
                        : PsColors.achromatic600,
                  ),
                  Text(' $total',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Utils.isLightMode(context)
                              ? PsColors.text800
                              : PsColors.achromatic50,
                          fontWeight: FontWeight.w400,
                          fontSize: 12)),
                ],
              ),
            ),
            Row(
              children: <Widget>[
                for (int i = 0; i < (itemInfo?.length ?? 0); i++)
                  if (i < 4)
                    Container(
                      margin: const EdgeInsets.only(right: PsDimens.space6),
                      width: PsDimens.space56,
                      height: PsDimens.space56,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(PsDimens.space4),
                        child: PsNetworkImage(
                          key: Key(itemInfo![i].itemId.toString()),
                          photoKey: '',
                          defaultPhoto: itemInfo![i].defaultPhoto,
                          imageAspectRation: PsConst.Aspect_Ratio_2x,
                        ),
                      ),
                    ),
                if ((itemInfo?.length ?? 0) > 4)
                  Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Utils.isLightMode(context)
                            ? PsColors.achromatic300
                            : PsColors.achromatic600,
                        borderRadius: BorderRadius.circular(PsDimens.space4),
                      ),
                      margin: const EdgeInsets.only(right: PsDimens.space6),
                      width: PsDimens.space56,
                      height: PsDimens.space56,
                      child: Text('+${itemInfo!.length - 4}',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: PsColors.achromatic50,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ))),
              ],
            ),
          ],
        ));
  }
}
