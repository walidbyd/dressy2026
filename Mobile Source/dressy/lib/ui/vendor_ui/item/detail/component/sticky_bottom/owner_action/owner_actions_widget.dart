import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:psxmpc/core/services/dressy_analytics_service.dart';

import '../../../../../../../../config/ps_colors.dart';
import '../../../../../../../../config/ps_config.dart';
import '../../../../../../../../config/route/route_paths.dart';
import '../../../../../../../../core/vendor/constant/ps_constants.dart';
import '../../../../../../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../../../../../../core/vendor/provider/product/product_provider.dart';
import '../../../../../../../../core/vendor/utils/ps_progress_dialog.dart';
import '../../../../../../../../core/vendor/utils/utils.dart';
import '../../../../../../../../core/vendor/viewobject/common/ps_value_holder.dart';
import '../../../../../../../../core/vendor/viewobject/holder/intent_holder/item_entry_intent_holder.dart';
import '../../../../../../../../core/vendor/viewobject/holder/request_path_holder.dart';
import '../../../../../../../../core/vendor/viewobject/product.dart';
import '../../../../../common/dialog/error_dialog.dart';
import '../../../../../../custom_ui/item/detail/component/sticky_bottom/owner_action/widgets/delete_widget.dart';

class OwnerActionButtonsWidget extends StatelessWidget {
  Future<void> _confirmAndRepublishItem(
    BuildContext context,
    ItemDetailProvider provider,
    Product product,
  ) async {
    final bool isLight = Utils.isLightMode(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor:
              isLight ? PsColors.surfaceColor : PsColors.achromatic800,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: isLight ? PsColors.cardBorderColor : PsColors.achromatic700,
              width: 1,
            ),
          ),
          title: Text(
            'item_detail__sell_again_confirm_title'.tr,
            style: TextStyle(
              color: isLight ? PsColors.primaryInk : PsColors.text50,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          content: Text(
            'item_detail__sell_again_confirm_body'.tr,
            style: TextStyle(
              color: isLight ? PsColors.secondaryInk : PsColors.text300,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'dialog__cancel'.tr,
                style: TextStyle(
                  color: isLight ? PsColors.secondaryInk : PsColors.text300,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: PsColors.burgundy,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                'dialog__confirm'.tr,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      await _republishItem(context, provider, product);
    }
  }

  Future<void> _republishItem(
    BuildContext context,
    ItemDetailProvider provider,
    Product product,
  ) async {
    final PsValueHolder valueHolder =
        Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(valueHolder);
    if (userId.isEmpty || userId == 'nologinuser') {
      return;
    }

    await PsProgressDialog.showDialog(context);
    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}product/republish?login_user_id=$userId',
      );
      final http.Response res = await http
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': PsConfig.ps_bearer_token,
              'header-token': valueHolder.headerToken ?? '',
            },
            body: json.encode(<String, dynamic>{
              'item_id': product.id,
              'login_user_id': userId,
            }),
          )
          .timeout(const Duration(seconds: 20));

      await PsProgressDialog.dismissDialog();
      if (!context.mounted) {
        return;
      }

      if (res.statusCode >= 200 && res.statusCode < 300) {
        DressyAnalyticsService.instance.logPublishListing(
          action: 'sell_again',
          itemId: product.id,
          category: product.category?.catName,
        );
        // Immediately reflect available/published state in local UI
        product.isSoldOut = PsConst.ZERO;
        product.isAvailable = PsConst.ONE;
        product.status = PsConst.ONE;
        provider.updateProduct(product);
        provider.loadData(
          requestPathHolder: RequestPathHolder(
            itemId: product.id,
            loginUserId: userId,
          ),
        );

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('item_detail__sell_again_success'.tr),
            backgroundColor: PsColors.burgundy,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        String errMsg = 'item_detail__sell_again_error'.tr;
        try {
          final dynamic decoded = json.decode(res.body);
          if (decoded is Map<String, dynamic> && decoded['message'] != null) {
            errMsg = decoded['message'].toString();
          }
        } catch (_) {}
        showDialog<void>(
          context: context,
          builder: (BuildContext ctx) => ErrorDialog(message: errMsg),
        );
      }
    } catch (_) {
      await PsProgressDialog.dismissDialog();
      if (context.mounted) {
        showDialog<void>(
          context: context,
          builder: (BuildContext ctx) => ErrorDialog(
            message: 'item_detail__sell_again_error'.tr,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ItemDetailProvider provider = Provider.of<ItemDetailProvider>(context);
    final PsValueHolder valueHolder =
        Provider.of<PsValueHolder>(context, listen: false);
    final Product product = provider.product;

    if (!product.isSoldOutItem) {
      return Row(
        children: <Widget>[
          Expanded(
            child: CustomDeleteItemWidget(),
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
                onPressed: () async {
                  final dynamic entryData = await Navigator.pushNamed(
                    context,
                    RoutePaths.itemEntry,
                    arguments: ItemEntryIntentHolder(
                      categoryId: product.catId ?? '',
                      flag: PsConst.EDIT_ITEM,
                      item: product,
                    ),
                  );
                  if (entryData == true) {
                    provider.loadData(
                      requestPathHolder: RequestPathHolder(
                        itemId: product.id,
                        loginUserId: Utils.checkUserLoginId(valueHolder),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(
                  'item_detail__edit'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: PsColors.primary500,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () =>
                _confirmAndRepublishItem(context, provider, product),
            icon: const Icon(Icons.replay_rounded, size: 20),
            label: Text(
              'item_detail__sell_again'.tr,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        CustomDeleteItemWidget(),
      ],
    );
  }
}
