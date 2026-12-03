import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:nested/nested.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../../config/ps_colors.dart';
import '../../../../../config/ps_theme_data.dart';
import '../../../../../config/route/route_paths.dart';
import '../../../../../core/vendor/api/common/ps_resource.dart';
import '../../../../../core/vendor/api/common/ps_status.dart';
import '../../../../../core/vendor/constant/ps_constants.dart';
import '../../../../../core/vendor/constant/ps_provider_const.dart';
import '../../../../../core/vendor/db/common/ps_data_source_manager.dart';
import '../../../../../core/vendor/provider/add_to_cart/add_to_cart_provider.dart';
import '../../../../../core/vendor/provider/category/category_provider.dart';
import '../../../../../core/vendor/provider/gallery/gallery_provider.dart';
import '../../../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../../../core/vendor/provider/order_id/order_id_provider.dart';
import '../../../../../core/vendor/provider/product/favourite_item_provider.dart';
import '../../../../../core/vendor/provider/product/product_provider.dart';
import '../../../../../core/vendor/provider/product/related_product_provider.dart';
import '../../../../../core/vendor/provider/user/user_provider.dart';
import '../../../../../core/vendor/utils/ps_progress_dialog.dart';
import '../../../../../core/vendor/utils/utils.dart';
import '../../../../../core/vendor/viewobject/api_status.dart';
import '../../../../../core/vendor/viewobject/common/ps_value_holder.dart';
import '../../../../../core/vendor/viewobject/default_photo.dart';
import '../../../../../core/vendor/viewobject/holder/billing_address_holder.dart';
import '../../../../../core/vendor/viewobject/holder/favourite_parameter_holder.dart';
import '../../../../../core/vendor/viewobject/holder/intent_holder/chat_history_intent_holder.dart';
import '../../../../../core/vendor/viewobject/holder/intent_holder/user_intent_holder.dart';
import '../../../../../core/vendor/viewobject/holder/intent_holder/vendor_user_intent_holder.dart';
import '../../../../../core/vendor/viewobject/holder/request_path_holder.dart';
import '../../../../../core/vendor/viewobject/holder/shipping_address_holder.dart';
import '../../../../../core/vendor/viewobject/holder/user_block_parameter_holder.dart';
import '../../../../../core/vendor/viewobject/holder/user_report_item_parameter_holder.dart';
import '../../../../../core/vendor/viewobject/holder/widget_provider_dyanmic.dart';
import '../../../../../core/vendor/viewobject/product.dart';
import '../../../../../core/vendor/viewobject/shopping_cart_item.dart';
import '../../../../custom_ui/item/detail/component/sticky_bottom/owner_action/owner_actions_widget.dart';
import '../../../../custom_ui/item/related_item/component/horizontal/related_product_list_widget.dart';
import '../../../common/bluemark_icon.dart';
import '../../../common/dialog/check_item_dialog.dart';
import '../../../common/dialog/confirm_dialog_view.dart';
import '../../../common/ps_ui_widget.dart';
import '../../../sort_widget/ps_dynamic_provider.dart';

class ProductDetailView extends StatefulWidget {
  const ProductDetailView({
    required this.productId,
    required this.heroTagImage,
    required this.heroTagTitle,
    this.initialProduct,
  });

  final String? productId;
  final String? heroTagImage;
  final String? heroTagTitle;
  final Product? initialProduct;

  @override
  ProductDetailState<ProductDetailView> createState() =>
      ProductDetailState<ProductDetailView>();
}

class ProductDetailState<T extends ProductDetailView>
    extends State<ProductDetailView> with SingleTickerProviderStateMixin {
  RelatedProductProvider? relatedProductProvider;
  PsValueHolder? psValueHolder;
  AnimationController? animationController;
  late final Animation<double> _contentFadeAnimation;
  late final Animation<Offset> _contentSlideAnimation;
  final ScrollController scrollController = ScrollController();
  final PageController _pageController = PageController();
  int _currentImageIndex = 0;

  AddToCartProvider? addToCartProvider;

  bool isFirstTime = true;
  WidgetProviderDynamic? widgetProviderDynamic = WidgetProviderDynamic(
      providerList: <String>[''], widgetList: <String>['']);

  @override
  void initState() {
    super.initState();
    animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _contentFadeAnimation = CurvedAnimation(
      parent: animationController!,
      curve: const Interval(0.15, 1.0, curve: Curves.easeOut),
    );
    _contentSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: animationController!,
        curve: const Interval(0.15, 1.0, curve: Curves.easeOutCubic),
      ),
    );
  }

  @override
  void dispose() {
    animationController?.dispose();
    _pageController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  String _getCondition(Product product) {
    for (final String key in <String>['ps-itm00004', 'itm00004']) {
      final String val = product.selectedValuesOfProductRelation(key).trim();
      if (val.isNotEmpty) {
        return val;
      }
    }
    return '';
  }

  String _getSize(Product product) {
    for (final String sizeKey in <String>[
      'itm00037',
      'ps-itm00037',
      'itm00033',
      'ps-itm00033',
    ]) {
      final String val =
          product.selectedValuesOfProductRelation(sizeKey).trim();
      if (val.isNotEmpty) {
        return val;
      }
    }
    return '';
  }

  String _getBrand(Product product) {
    for (final String brandKey in <String>[
      'ps-itm00001',
      'itm00039',
      'ps-itm00002',
      'ps-itm00003',
      'ps-itm00005',
    ]) {
      final String val =
          product.selectedValuesOfProductRelation(brandKey).trim();
      if (val.isNotEmpty) {
        return val;
      }
    }
    return '';
  }

  String _getDisplayPrice(Product product, PsValueHolder valueHolder) {
    final bool isLoginUserEmpty = Utils.isLoginUserEmpty(valueHolder);
    if (valueHolder.hidePriceSetting == PsConst.ONE && isLoginUserEmpty) {
      return '*****';
    }
    final String? price = (product.isDiscountedItem == true &&
            product.currentPrice != null &&
            product.currentPrice != '')
        ? product.currentPrice
        : product.originalPrice;
    if (price == null || price == '' || price == '0') {
      return 'item_price_free'.tr;
    }
    final String formattedPrice =
        Utils.getPriceFormat(price, valueHolder.priceFormat!);
    final String symbol = (product.itemCurrency?.currencySymbol != null &&
            product.itemCurrency!.currencySymbol!.isNotEmpty)
        ? product.itemCurrency!.currencySymbol!
        : 'DA';
    return '$formattedPrice $symbol';
  }

  void _onCommanderToutDeSuite(
      BuildContext context,
      Product product,
      ItemDetailProvider itemDetailProvider,
      OrderIdProvider orderIdProvider,
      PsValueHolder psValueHolder) {
    if (Utils.isLoginUserEmpty(psValueHolder)) {
      Navigator.pushNamed(context, RoutePaths.login_container);
      return;
    }

    orderIdProvider.count = 1;
    final String currencyId =
        itemDetailProvider.itemDetail.data?.vendorUser?.currencyId ?? '';
    if (currencyId == '' &&
        product.vendorId.isNotEmpty &&
        product.vendorId != '0') {
      showDialog<dynamic>(
          context: context,
          builder: (BuildContext context) {
            return CheckOutDialog(
              title: 'vendor_set_default_currency'.tr,
              message: 'vendor_set_default_currency_description'.tr,
            );
          });
      return;
    }

    Utils.navigateOnUserVerificationView(context, () {
      final String discountPrice = (product.isDiscountedItem == true &&
              product.currentPrice != null &&
              product.currentPrice != '')
          ? product.currentPrice!
          : (product.originalPrice ?? '0');
      final String subTotal =
          (double.parse(discountPrice) * orderIdProvider.count)
              .toStringAsFixed(0);

      final List<ShoppingCartItem> shoppingCartItemList = <ShoppingCartItem>[
        ShoppingCartItem(
          availableQuantity: '1',
          defaultPhoto: product.defaultPhoto,
          discountPrice: discountPrice,
          isSoldOut: '0',
          itemId: product.id,
          itemName: product.title,
          originalPrice: product.originalPrice,
          quantity: '1',
          salePrice: product.currentPrice,
          vendorCurrencySymbol:
              product.itemCurrency?.currencySymbol ?? 'DA',
          subTotal: subTotal,
        )
      ];

      Navigator.pushNamed(context, RoutePaths.checkout, arguments: <String, dynamic>{
        'vendorId': product.vendorId,
        'checkoutItemList': shoppingCartItemList,
        'isSingleItemCheckout': true,
      });
    });
  }

  void _showReportDialog(BuildContext context) {
    final ItemDetailProvider? itemDetailProvider =
        Provider.of<ItemDetailProvider>(context, listen: false);
    if (itemDetailProvider == null || !itemDetailProvider.hasData) {
      return;
    }
    final Product currentProduct = itemDetailProvider.product;
    final PsValueHolder psValueHolder =
        Provider.of<PsValueHolder>(context, listen: false);
    final String loginUserId = Utils.checkUserLoginId(psValueHolder);
    if (Utils.isLoginUserEmpty(psValueHolder)) {
      Navigator.pushNamed(context, RoutePaths.login_container);
      return;
    }
    showDialog<dynamic>(
      context: context,
      builder: (BuildContext ctx) => ConfirmDialogView(
        description: 'item_detail__confirm_dialog_report_item'.tr,
        leftButtonText: 'dialog__cancel'.tr,
        rightButtonText: 'item_detail__report_item'.tr,
        onAgreeTap: () async {
          await PsProgressDialog.showDialog(context);
          final UserProvider userProvider =
              Provider.of<UserProvider>(context, listen: false);
          final UserReportItemParameterHolder holder =
              UserReportItemParameterHolder(
            itemId: currentProduct.id,
            reportedUserId: loginUserId,
          );
          final PsResource<ApiStatus> res =
              await userProvider.userReportItem(holder.toMap(), loginUserId);
          await PsProgressDialog.dismissDialog();
          if (res.status == PsStatus.SUCCESS) {
            Fluttertoast.showToast(msg: 'Merci. Votre signalement a été envoyé.');
            Navigator.of(context).pushNamedAndRemoveUntil(
              RoutePaths.home,
              (Route<dynamic> route) => false,
              arguments: true,
            );
          } else {
            Fluttertoast.showToast(msg: res.message);
          }
        },
      ),
    );
  }

  void _showBlockDialog(BuildContext context) {
    final ItemDetailProvider? itemDetailProvider =
        Provider.of<ItemDetailProvider>(context, listen: false);
    if (itemDetailProvider == null || !itemDetailProvider.hasData) {
      return;
    }
    final Product currentProduct = itemDetailProvider.product;
    final PsValueHolder psValueHolder =
        Provider.of<PsValueHolder>(context, listen: false);
    final String loginUserId = Utils.checkUserLoginId(psValueHolder);
    if (Utils.isLoginUserEmpty(psValueHolder)) {
      Navigator.pushNamed(context, RoutePaths.login_container);
      return;
    }
    showDialog<dynamic>(
      context: context,
      builder: (BuildContext ctx) => ConfirmDialogView(
        description: 'item_detail__confirm_dialog_block_user'.tr,
        leftButtonText: 'dialog__cancel'.tr,
        rightButtonText: 'item_detail__block_user'.tr,
        onAgreeTap: () async {
          await PsProgressDialog.showDialog(context);
          final UserProvider userProvider =
              Provider.of<UserProvider>(context, listen: false);
          final UserBlockParameterHolder holder = UserBlockParameterHolder(
            loginUserId: loginUserId,
            addedUserId: currentProduct.addedUserId,
          );
          final PsResource<ApiStatus> res = await userProvider.blockUser(
            holder.toMap(),
            loginUserId,
            psValueHolder.languageCode ?? 'fr',
          );
          await PsProgressDialog.dismissDialog();
          if (res.status == PsStatus.SUCCESS || res.data?.status != null) {
            Fluttertoast.showToast(msg: 'Utilisateur bloqué avec succès.');
            Navigator.of(context).pushNamedAndRemoveUntil(
              RoutePaths.home,
              (Route<dynamic> route) => false,
              arguments: true,
            );
          } else {
            Fluttertoast.showToast(msg: res.message);
          }
        },
      ),
    );
  }

  Widget _buildEditorialSpecPill(
    BuildContext context, {
    required String label,
    required String value,
    required bool isLight,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: isLight ? PsColors.surfaceColor : PsColors.achromatic800,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isLight ? PsColors.cardBorderColor : PsColors.achromatic700,
        ),
      ),
      child: RichText(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style.copyWith(fontSize: 12.5),
          children: <InlineSpan>[
            TextSpan(
              text: '$label · ',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: isLight ? PsColors.secondaryInk : PsColors.text400,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: isLight ? PsColors.primaryInk : PsColors.achromatic100,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _onOpenSellerChat(
      BuildContext context, Product product, PsValueHolder psValueHolder) {
    if (Utils.isLoginUserEmpty(psValueHolder)) {
      Navigator.pushNamed(context, RoutePaths.login_container);
      return;
    }
    if (product.vendorUser?.isVendorUser == true &&
        product.vendorUser?.expiredStatus == PsConst.EXPIRED_NOTI) {
      return;
    }
    final String sellerName = (product.vendorUser?.name != null &&
            product.vendorUser!.name!.isNotEmpty)
        ? product.vendorUser!.name!
        : (product.user?.userName ?? 'Vendeur Dressy');
    final String? sellerAvatar =
        (product.vendorUser?.logo?.imgPath != null &&
                product.vendorUser!.logo!.imgPath!.isNotEmpty)
            ? product.vendorUser!.logo!.imgPath
            : product.user?.userCoverPhoto;
    Utils.navigateOnUserVerificationView(context, () async {
      Navigator.pushNamed(
        context,
        RoutePaths.chatView,
        arguments: ChatHistoryIntentHolder(
          chatFlag: PsConst.CHAT_FROM_SELLER,
          itemId: product.id,
          buyerUserId: psValueHolder.loginUserId,
          sellerUserId: product.addedUserId,
          userCoverPhoto: sellerAvatar ?? '',
          userName: sellerName,
          itemDetail: product,
        ),
      );
    });
  }

  Widget _buildBottomCTA(
      BuildContext context,
      Product product,
      ItemDetailProvider itemDetailProvider,
      OrderIdProvider orderIdProvider,
      PsValueHolder psValueHolder) {
    final bool isOwner = Utils.isOwnerItem(psValueHolder, product);
    final bool isSoldOut = product.isSoldOutItem;
    final bool isLight = Utils.isLightMode(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: isLight ? PsColors.surfaceColor : PsColors.achromatic900,
        border: Border(
          top: BorderSide(
            color: isLight ? PsColors.cardBorderColor : PsColors.achromatic700,
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: isOwner
            ? (itemDetailProvider.hasData
                ? CustomOwnerActionButtonsWidget()
                : const SizedBox(height: 48))
            : isSoldOut
                ? Container(
                    width: double.infinity,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isLight
                          ? PsColors.primarySoftTint
                          : PsColors.achromatic800,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isLight
                            ? PsColors.coralBorderTint
                            : PsColors.achromatic700,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        'item_detail__sold_banner'.tr,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: isLight
                              ? PsColors.secondaryInk
                              : PsColors.text400,
                        ),
                      ),
                    ),
                  )
                : Row(
                    children: <Widget>[
                      SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PsColors.burgundy,
                            backgroundColor: isLight
                                ? PsColors.surfaceColor
                                : PsColors.achromatic800,
                            side: BorderSide(
                              color: PsColors.burgundy,
                              width: 1.3,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            _onOpenSellerChat(
                              context,
                              product,
                              psValueHolder,
                            );
                          },
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                          label: Text(
                            'item_detail__chat'.tr,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: PsColors.burgundy,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () {
                              _onCommanderToutDeSuite(
                                context,
                                product,
                                itemDetailProvider,
                                orderIdProvider,
                                psValueHolder,
                              );
                            },
                            child: Text(
                              'order_now'.tr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final OrderIdProvider orderIdProvider =
        Provider.of<OrderIdProvider>(context);
    final AppLocalization langProvider =
        Provider.of<AppLocalization>(context, listen: false);
    psValueHolder = Provider.of<PsValueHolder>(context);
    final bool isLight = Utils.isLightMode(context);
    animationController!.forward();

    if (isFirstTime) {
      widgetProviderDynamic!.providerList!.addAll(<String>[
        PsProviderConst.init_item_detail_provider,
        PsProviderConst.init_user_provider,
        PsProviderConst.init_history_provider,
        PsProviderConst.init_appinfo_provider,
        PsProviderConst.init_mark_soldout_item_provider,
        PsProviderConst.init_touch_count_provider,
        PsProviderConst.init_about_us_provider,
        PsProviderConst.init_favourite_item_provider,
        PsProviderConst.init_gallery_provider,
      ]);
      isFirstTime = false;
    }

    widgetProviderDynamic!.providerList =
        widgetProviderDynamic!.providerList!.toSet().toList();

    void _handleBack() {
      orderIdProvider.count = 1;
      orderIdProvider.shippingAddressHolder = ShippingAddressHolder();
      orderIdProvider.billingAddressHolder = BillingAddressHolder();
      if (mounted) {
        Navigator.pop(context, true);
      }
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? dynamic) async {
        if (didPop) {
          return;
        }
        _handleBack();
      },
      child: Scaffold(
        backgroundColor:
            isLight ? PsColors.backgroundColor : PsColors.achromatic900,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor:
              isLight ? PsColors.backgroundColor : PsColors.achromatic900,
          leadingWidth: 58,
          leading: Padding(
            padding: const EdgeInsets.only(left: 14.0),
            child: Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _handleBack,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isLight
                        ? PsColors.surfaceColor
                        : PsColors.achromatic800,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isLight
                          ? PsColors.cardBorderColor
                          : PsColors.achromatic700,
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: isLight ? PsColors.primaryInk : Colors.white,
                  ),
                ),
              ),
            ),
          ),
          title: Text(
            'product_detail__title'.tr,
            style: editorialSerifStyle(
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: isLight ? PsColors.primaryInk : Colors.white,
            ),
          ),
          centerTitle: true,
          actions: <Widget>[
            Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  final String shareUrl =
                      'https://dressy-dz.com/item/${widget.productId}';
                  SharePlus.instance.share(
                    ShareParams(
                      text: '${'item_detail__share_text'.tr}\n$shareUrl',
                    ),
                  );
                },
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isLight
                        ? PsColors.surfaceColor
                        : PsColors.achromatic800,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isLight
                          ? PsColors.cardBorderColor
                          : PsColors.achromatic700,
                    ),
                  ),
                  child: Icon(
                    Icons.share_outlined,
                    size: 19,
                    color: isLight ? PsColors.primaryInk : Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(right: 12.0),
              child: PopupMenuButton<String>(
                icon: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isLight
                        ? PsColors.surfaceColor
                        : PsColors.achromatic800,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isLight
                          ? PsColors.cardBorderColor
                          : PsColors.achromatic700,
                    ),
                  ),
                  child: Icon(
                    Icons.more_horiz,
                    size: 19,
                    color: isLight ? PsColors.primaryInk : Colors.white,
                  ),
                ),
                onSelected: (String val) {
                  if (val == 'report') {
                    _showReportDialog(context);
                  } else if (val == 'block') {
                    _showBlockDialog(context);
                  }
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'report',
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.flag_outlined,
                            size: 18, color: PsColors.burgundy),
                        const SizedBox(width: 8),
                        Text('item_detail__report_item'.tr),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'block',
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.block_outlined,
                            size: 18, color: PsColors.burgundy),
                        const SizedBox(width: 8),
                        Text('item_detail__block_user'.tr),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        body: MultiProvider(
          providers: <SingleChildWidget>[
            ChangeNotifierProvider<AddToCartProvider>(
                lazy: false,
                create: (BuildContext context) {
                  addToCartProvider = AddToCartProvider(context: context);
                  addToCartProvider?.loadData(
                      dataConfig: DataConfiguration(
                          dataSourceType: DataSourceType.SERVER_DIRECT),
                      requestPathHolder: RequestPathHolder(
                          isCheckoutPage: PsConst.ZERO,
                          loginUserId: psValueHolder?.loginUserId ?? '',
                          languageCode: psValueHolder?.languageCode ?? ''));
                  return addToCartProvider!;
                }),
            ...psDynamicProvider(context, (Function fn) {},
                productId: widget.productId,
                categoryProvider: (CategoryProvider pro) {},
                providerList: widgetProviderDynamic!.providerList!)
          ],
          child: Consumer3<ItemDetailProvider, FavouriteItemProvider,
              GalleryProvider>(
            builder: (BuildContext context,
                ItemDetailProvider provider,
                FavouriteItemProvider favProvider,
                GalleryProvider galleryProvider,
                Widget? child) {
              final Product? effectiveProduct =
                  provider.hasData ? provider.product : widget.initialProduct;
              if (effectiveProduct == null) {
                return Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(PsColors.burgundy),
                  ),
                );
              }

              final Product product = effectiveProduct;
              final bool isFav = product.isFavorite;
              final String activeHeroTag = (widget.heroTagImage != null &&
                      widget.heroTagImage!.trim().isNotEmpty)
                  ? widget.heroTagImage!.trim()
                  : 'hero-image-${product.id ?? ''}';

              // Collect image list
              final List<String> imageList = <String>[];
              if (product.defaultPhoto?.imgPath != null &&
                  product.defaultPhoto!.imgPath!.isNotEmpty) {
                imageList.add(product.defaultPhoto!.imgPath!);
              }
              if (galleryProvider.galleryList.data != null) {
                for (final DefaultPhoto p in galleryProvider.galleryList.data!) {
                  if (p.imgPath != null &&
                      p.imgPath!.isNotEmpty &&
                      !imageList.contains(p.imgPath)) {
                    imageList.add(p.imgPath!);
                  }
                }
              }

              // Seller info
              final String? sellerAvatar =
                  (product.vendorUser?.logo?.imgPath != null &&
                          product.vendorUser!.logo!.imgPath!.isNotEmpty)
                      ? product.vendorUser!.logo!.imgPath
                      : product.user?.userCoverPhoto;
              final String sellerName = (product.vendorUser?.name != null &&
                      product.vendorUser!.name!.isNotEmpty)
                  ? product.vendorUser!.name!
                  : (product.user?.userName ?? 'Vendeur Dressy');
              final bool isVerified =
                  product.user?.isVerifyBlueMark == '1' ||
                      product.user?.isVefifiedBlueMarkUser == true;
              final double? rating =
                  double.tryParse(product.user?.overallRating ?? '');
              final int reviewCount =
                  int.tryParse(product.user?.ratingCount ?? '0') ?? 0;

              // Dynamic attributes
              final String condition = _getCondition(product);
              final String size = _getSize(product);
              final String brand = _getBrand(product);

              return Stack(
                children: <Widget>[
                  CustomScrollView(
                    controller: scrollController,
                    slivers: <Widget>[
                      // Hero 4:5 Editorial Gallery Carousel & Dots
                      SliverToBoxAdapter(
                        child: Padding(
                          padding:
                              const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 4.0),
                          child: AspectRatio(
                            aspectRatio: 4 / 5,
                            child: Container(
                              decoration: BoxDecoration(
                                color: isLight
                                    ? PsColors.surfaceColor
                                    : PsColors.achromatic800,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isLight
                                      ? PsColors.cardBorderColor
                                      : PsColors.achromatic700,
                                  width: 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                fit: StackFit.expand,
                                children: <Widget>[
                                  if (imageList.isNotEmpty)
                                    PageView.builder(
                                      controller: _pageController,
                                      itemCount: imageList.length,
                                      onPageChanged: (int index) {
                                        setState(() {
                                          _currentImageIndex = index;
                                        });
                                      },
                                      itemBuilder:
                                          (BuildContext context, int index) {
                                        final Widget slide = GestureDetector(
                                          onTap: () {
                                            Navigator.pushNamed(
                                                context,
                                                RoutePaths.galleryGrid,
                                                arguments: product);
                                          },
                                          child: PsNetworkImageWithUrl(
                                            photoKey: '',
                                            width: double.infinity,
                                            height: double.infinity,
                                            imageAspectRation:
                                                PsConst.Aspect_Ratio_3x,
                                            imagePath: imageList[index],
                                            boxfit: BoxFit.cover,
                                          ),
                                        );
                                        if (index == 0) {
                                          return Hero(
                                            tag: activeHeroTag,
                                            child: slide,
                                          );
                                        }
                                        return slide;
                                      },
                                    )
                                  else
                                    Hero(
                                      tag: activeHeroTag,
                                      child: Container(
                                        color: isLight
                                            ? PsColors.primarySoftTint
                                            : PsColors.achromatic800,
                                        child: Center(
                                          child: Icon(Icons.image_outlined,
                                              size: 56,
                                              color: PsColors.secondaryInk),
                                        ),
                                      ),
                                    ),
                                  // Floating Favorite button on Hero
                                  if (!Utils.isOwnerItem(
                                      psValueHolder!, product))
                                    Positioned(
                                      top: 14,
                                      right: 14,
                                      child: GestureDetector(
                                        onTap: () async {
                                          if (Utils.isLoginUserEmpty(
                                              psValueHolder!)) {
                                            Navigator.pushNamed(context,
                                                RoutePaths.login_container);
                                            return;
                                          }
                                          setState(() {
                                            product.isFavourited =
                                                isFav ? '0' : '1';
                                          });
                                          final FavouriteParameterHolder
                                              holder =
                                              FavouriteParameterHolder(
                                            userId: psValueHolder!.loginUserId,
                                            itemId: product.id,
                                          );
                                          final PsResource<Product> res =
                                              await favProvider.postFavourite(
                                            holder.toMap(),
                                            psValueHolder!.loginUserId!,
                                            psValueHolder!.headerToken!,
                                            langProvider
                                                .currentLocale.languageCode,
                                          );
                                          if (res.status != PsStatus.SUCCESS) {
                                            setState(() {
                                              product.isFavourited =
                                                  isFav ? '1' : '0';
                                            });
                                          }
                                        },
                                        child: Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.92),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: PsColors.cardBorderColor,
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Center(
                                            child: Icon(
                                              isFav
                                                  ? Icons.favorite_rounded
                                                  : Icons
                                                      .favorite_border_rounded,
                                              color: isFav
                                                  ? PsColors.burgundy
                                                  : PsColors.secondaryInk,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  // Dots Indicator
                                  if (imageList.length > 1)
                                    Positioned(
                                      bottom: 12,
                                      left: 0,
                                      right: 0,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: List<Widget>.generate(
                                            imageList.length, (int index) {
                                          final bool isActive =
                                              _currentImageIndex == index;
                                          return AnimatedContainer(
                                            duration: const Duration(
                                                milliseconds: 250),
                                            margin: const EdgeInsets.symmetric(
                                                horizontal: 3),
                                            width: isActive ? 18 : 6,
                                            height: 6,
                                            decoration: BoxDecoration(
                                              color: isActive
                                                  ? PsColors.burgundy
                                                  : Colors.white
                                                      .withValues(alpha: 0.7),
                                              borderRadius:
                                                  BorderRadius.circular(3),
                                            ),
                                          );
                                        }),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Content details with gentle fade & slide entrance
                      SliverToBoxAdapter(
                        child: FadeTransition(
                          opacity: _contentFadeAnimation,
                          child: SlideTransition(
                            position: _contentSlideAnimation,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16.0, vertical: 16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  // Title & Price Header
                                  Text(
                                    product.title ?? '',
                                    style: editorialSerifStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: isLight
                                          ? PsColors.primaryInk
                                          : PsColors.achromatic50,
                                      height: 1.25,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _getDisplayPrice(product, psValueHolder!),
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: PsColors.burgundy,
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  // Dynamic Seller / Vendor Card
                                  InkWell(
                                    onTap: () {
                                      if (product.vendorId.isNotEmpty &&
                                          product.vendorId != '0') {
                                        Navigator.pushNamed(
                                          context,
                                          RoutePaths.userVendorDetail,
                                          arguments: VendorUserIntentHolder(
                                            vendorId: product.vendorId,
                                            vendorUserName: sellerName,
                                            vendorUserId:
                                                product.vendorUser?.id,
                                          ),
                                        );
                                      } else {
                                        Navigator.pushNamed(
                                          context,
                                          RoutePaths.userDetail,
                                          arguments: UserIntentHolder(
                                            userId: product.addedUserId ?? '',
                                            userName: sellerName,
                                          ),
                                        );
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(16),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14.0, vertical: 12.0),
                                      decoration: BoxDecoration(
                                        color: isLight
                                            ? PsColors.surfaceColor
                                            : PsColors.achromatic800,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isLight
                                              ? PsColors.cardBorderColor
                                              : PsColors.achromatic700,
                                        ),
                                      ),
                                      child: Row(
                                        children: <Widget>[
                                          // Seller circular avatar
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isLight
                                                    ? PsColors.cardBorderColor
                                                    : PsColors.achromatic600,
                                              ),
                                            ),
                                            child: ClipOval(
                                              child: (sellerAvatar != null &&
                                                      sellerAvatar.isNotEmpty)
                                                  ? PsNetworkCircleImageForUser(
                                                      photoKey: '',
                                                      imagePath: sellerAvatar,
                                                      boxfit: BoxFit.cover,
                                                      onTap: () {},
                                                    )
                                                  : CircleAvatar(
                                                      backgroundColor: PsColors
                                                          .primarySoftTint,
                                                      child: Text(
                                                        sellerName.isNotEmpty
                                                            ? sellerName[0]
                                                                .toUpperCase()
                                                            : 'D',
                                                        style: TextStyle(
                                                          color:
                                                              PsColors.burgundy,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 16,
                                                        ),
                                                      ),
                                                    ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          // Seller name
                                          Expanded(
                                            child: Row(
                                              children: <Widget>[
                                                Flexible(
                                                  child: Text(
                                                    sellerName,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: isLight
                                                          ? PsColors.primaryInk
                                                          : PsColors
                                                              .achromatic50,
                                                    ),
                                                  ),
                                                ),
                                                if (isVerified) ...<Widget>[
                                                  const SizedBox(width: 4),
                                                  const BluemarkIcon(),
                                                ],
                                              ],
                                            ),
                                          ),
                                          // Rating or New Seller Pill
                                          if (rating != null &&
                                              rating > 0 &&
                                              reviewCount > 0)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                Icon(Icons.star_rounded,
                                                    size: 17,
                                                    color: PsColors.burgundy),
                                                const SizedBox(width: 3),
                                                Text(
                                                  rating.toStringAsFixed(1),
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                    color: isLight
                                                        ? PsColors.primaryInk
                                                        : PsColors.achromatic50,
                                                  ),
                                                ),
                                                Text(
                                                  ' ($reviewCount)',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        PsColors.secondaryInk,
                                                  ),
                                                ),
                                              ],
                                            )
                                          else
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                color: isLight
                                                    ? PsColors.primarySoftTint
                                                    : PsColors.achromatic700,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: isLight
                                                      ? PsColors.coralBorderTint
                                                      : PsColors.achromatic600,
                                                ),
                                              ),
                                              child: Text(
                                                'new_seller'.tr,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: isLight
                                                      ? PsColors.burgundy
                                                      : PsColors.achromatic100,
                                                ),
                                              ),
                                            ),
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            size: 20,
                                            color: PsColors.secondaryInk,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  // Dynamic Attribute Spec Pills
                                  if (condition.isNotEmpty ||
                                      size.isNotEmpty ||
                                      brand.isNotEmpty) ...<Widget>[
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: <Widget>[
                                        if (condition.isNotEmpty)
                                          _buildEditorialSpecPill(
                                            context,
                                            label: 'condition'.tr,
                                            value: condition,
                                            isLight: isLight,
                                          ),
                                        if (size.isNotEmpty)
                                          _buildEditorialSpecPill(
                                            context,
                                            label: 'size'.tr,
                                            value: size,
                                            isLight: isLight,
                                          ),
                                        if (brand.isNotEmpty)
                                          _buildEditorialSpecPill(
                                            context,
                                            label: 'brand'.tr,
                                            value: brand,
                                            isLight: isLight,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                  ],

                                  // Description
                                  if (product.description != null &&
                                      product.description!.isNotEmpty) ...<Widget>[
                                    Text(
                                      'item_detail__description'.tr,
                                      style: editorialSerifStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        color: isLight
                                            ? PsColors.primaryInk
                                            : PsColors.achromatic50,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      product.description!,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.55,
                                        color: isLight
                                            ? PsColors.secondaryInk
                                            : PsColors.text200,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                  ],

                                  // Yalidine Delivery Line
                                  Divider(
                                    height: 24,
                                    thickness: 1,
                                    color: isLight
                                        ? PsColors.cardBorderColor
                                        : PsColors.achromatic700,
                                  ),
                                  Row(
                                    children: <Widget>[
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: PsColors.primarySoftTint,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: PsColors.coralBorderTint,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.local_shipping_outlined,
                                          color: PsColors.burgundy,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          'yalidine_delivery_text'.tr,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: isLight
                                                ? PsColors.primaryInk
                                                : Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Related Products
                      CustomRelatedProductListWidget(),
                      const SliverToBoxAdapter(
                        child: SizedBox(height: 100),
                      ),
                    ],
                  ),

                  // Bottom Sticky CTA Button
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: _buildBottomCTA(
                      context,
                      product,
                      provider,
                      orderIdProvider,
                      psValueHolder!,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
