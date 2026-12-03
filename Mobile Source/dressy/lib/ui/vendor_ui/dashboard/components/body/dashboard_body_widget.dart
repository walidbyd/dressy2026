import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../../../config/ps_colors.dart';
import '../../../../../../config/ps_config.dart';
import '../../../../../../config/ps_theme_data.dart';
import '../../../../../../core/vendor/provider/language/app_localization_provider.dart';

import '../../../../../core/vendor/constant/ps_constants.dart';
import '../../../../../core/vendor/provider/chat/buyer_chat_history_list_provider.dart';
import '../../../../../core/vendor/provider/chat/seller_chat_history_list_provider.dart';
import '../../../../../core/vendor/provider/delete_task/delete_task_provider.dart';
import '../../../../../core/vendor/provider/user/user_provider.dart';
import '../../../../../core/vendor/utils/utils.dart';
import '../../../../../core/vendor/viewobject/common/ps_value_holder.dart';
import '../../../../../core/vendor/viewobject/holder/product_parameter_holder.dart';
import '../../../../custom_ui/activity_log/component/activity_log_view.dart';
import '../../../../custom_ui/blog/component/list/blog_list_view.dart';
import '../../../../custom_ui/chat/component/list/chat_list_view.dart';
import '../../../dressy_chat/dressy_inbox_view.dart';
import '../../../../custom_ui/contact/component/contact_us_view.dart';
import '../../../../custom_ui/dashboard/components/body/widgets/call_forgot_password_widget.dart';
import '../../../../custom_ui/dashboard/components/body/widgets/call_login_widget.dart';
import '../../../../custom_ui/dashboard/components/body/widgets/call_phone_sign_in_widget.dart';
import '../../../../custom_ui/dashboard/components/body/widgets/call_register_view_widget.dart';
import '../../../../custom_ui/dashboard/components/body/widgets/call_verify_email_widget.dart';
import '../../../../custom_ui/dashboard/components/body/widgets/call_verify_phone_widget.dart';
import '../../../../custom_ui/dashboard/components/home/home_dashboard_view.dart';
import '../../../../custom_ui/item/entry/category/component/entry_category_vertical_list_view.dart';
import '../../../../custom_ui/item/favourite/component/favourite_product_list_view.dart';
import '../../../../custom_ui/item/list_with_filter/components/item/custom_product_list_with_filter_view.dart';
import '../../../../custom_ui/my_orders/view/my_orders_list_view.dart';
import '../../../../custom_ui/noti/view/noti_list_menu_container_view.dart';
import '../../../../custom_ui/offer/component/offer_list_view.dart';
import '../../../../custom_ui/setting/component/setting/setting_view.dart';
import '../../../../custom_ui/user/profile/view/profile_view.dart';
import 'widgets/call_update_forgot_password_widget.dart';
import 'widgets/call_verify_forgot_password_widget.dart';

class DashboardBodyWidget extends StatefulWidget {
  const DashboardBodyWidget({
    required this.currentIndex,
    required this.updateSelectedIndexWithAnimation,
    required this.scaffoldKey,
    required this.updateSelectedIndexAndAppBarTitle,
    required this.callLogout,
    required this.updateSelectedIndex,
    required this.buyerListProvider,
    required this.sellerListProvider,
  });
  final int currentIndex;
  final Function updateSelectedIndex;
  final Function updateSelectedIndexWithAnimation;
  final Function updateSelectedIndexAndAppBarTitle;
  final Function callLogout;
  final GlobalKey<ScaffoldState> scaffoldKey;
  final BuyerChatHistoryListProvider buyerListProvider;
  final SellerChatHistoryListProvider sellerListProvider;

  @override
  DashboardBodyWidgetState<DashboardBodyWidget> createState() =>
      DashboardBodyWidgetState<DashboardBodyWidget>();
}

class DashboardBodyWidgetState<T extends DashboardBodyWidget>
    extends State<DashboardBodyWidget> with TickerProviderStateMixin {

  String? _userId = '';
  String phoneUserName = '';
  String phoneNumber = '';
  String phoneId = '';
  bool _isJustLogined = false;
  late AnimationController animationController;
  late PsValueHolder psValueHolder;
  late AppLocalization langProvider;
  String? isUserNameExisted;

  String? _lastAuthUserId;
  final Map<int, Widget> _persistentTabs = <int, Widget>{};

  int _resolvePersistentSlot(PsValueHolder vh) {
    if (Utils.showLoginWidget(widget.currentIndex, vh) ||
        Utils.showVerifyEmailWidget(widget.currentIndex, vh) ||
        Utils.showVerifyForgotPasswordWidget(widget.currentIndex, vh) ||
        Utils.showUpdateForgotPasswordWidget(widget.currentIndex, vh) ||
        Utils.showPhoneSigInView(widget.currentIndex) ||
        Utils.showVerifyPhoneWidget(widget.currentIndex) ||
        Utils.showForgotPasswordView(widget.currentIndex) ||
        Utils.showRegisterView(widget.currentIndex)) {
      return 4;
    }
    if (Utils.showHomeDashboardView(widget.currentIndex)) {
      return 0;
    }
    if (Utils.showChatListView(widget.currentIndex)) {
      return 1;
    }
    if (Utils.showFavoriteProduct(widget.currentIndex)) {
      return 2;
    }
    if (Utils.showProfileView(widget.currentIndex, vh)) {
      return 3;
    }
    return 4;
  }

  @override
  void initState() {
    animationController =
        AnimationController(duration: PsConfig.animation_duration, vsync: this);
    super.initState();
  }

  @override
  void dispose() {
    animationController.dispose();
    super.dispose();
  }

  Widget _buildActiveView(
    BuildContext context,
    UserProvider provider,
    DeleteTaskProvider deleteTaskProvider,
    ProductParameterHolder popularParameterHolder,
    ProductParameterHolder paiditemParameterHolder,
  ) {
    final String authId = psValueHolder.loginUserId ?? '';
    if (_lastAuthUserId != authId) {
      _lastAuthUserId = authId;
      _persistentTabs.remove(1);
      _persistentTabs.remove(2);
      _persistentTabs.remove(3);
    }

    final int slot = _resolvePersistentSlot(psValueHolder);
    Widget? transientChild;

    if (slot == 0) {
      animationController.forward();
      _persistentTabs.putIfAbsent(
        0,
        () => CustomHomeDashboardViewWidget(
          animationController,
          context,
        ),
      );
    } else if (slot == 1) {
      _persistentTabs.putIfAbsent(
        1,
        () => Scaffold(
          appBar: AppBar(
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: Utils.isLightMode(context)
                ? PsColors.backgroundColor
                : Theme.of(context).scaffoldBackgroundColor,
            leading: IconButton(
              icon: Icon(
                Icons.menu,
                color: Utils.isLightMode(context)
                    ? PsColors.primaryInk
                    : PsColors.achromatic50,
              ),
              onPressed: () =>
                  widget.scaffoldKey.currentState?.openDrawer(),
            ),
            title: Text(
              'home__bottom_app_bar_messages'.tr,
              style: editorialSerifStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Utils.isLightMode(context)
                    ? PsColors.primaryInk
                    : PsColors.achromatic50,
              ),
            ),
          ),
          body: const DressyInboxView(),
        ),
      );
    } else if (slot == 2) {
      _persistentTabs.putIfAbsent(
        2,
        () => CustomFavouriteProductListView(
          animationController: animationController,
          scaffoldKey: widget.scaffoldKey,
          fromActivityLog: false,
        ),
      );
    } else if (slot == 3) {
      _persistentTabs.putIfAbsent(
        3,
        () => CustomProfileView(
          scaffoldKey: widget.scaffoldKey,
          animationController: animationController,
          flag: widget.currentIndex,
          userId: _userId,
          loadUserData: (String userId) {
            provider.getUser(userId, langProvider.currentLocale.languageCode);
          },
          isJustLogined: _isJustLogined,
          changeIsJustLoginToFalse: () {
            _isJustLogined = false;
          },
          onDeactivate: widget.updateSelectedIndexWithAnimation,
          callLogoutCallBack: (String userId) {
            widget.callLogout(provider, deleteTaskProvider,
                PsConst.REQUEST_CODE__MENU_HOME_FRAGMENT);
          },
        ),
      );
    } else {
      if (Utils.showLoginWidget(widget.currentIndex, psValueHolder)) {
        transientChild = CustomCallLoginWidget(
            currentIndex: widget.currentIndex,
            animationController: animationController,
            updateCurrentIndex: widget.updateSelectedIndexWithAnimation,
            updateUserCurrentIndex:
                (String title, int index, String userId) {
              _isJustLogined = true;
              widget.updateSelectedIndexAndAppBarTitle(title, index);
              _userId = userId;
            });
      } else if (Utils.showVerifyEmailWidget(
          widget.currentIndex, psValueHolder)) {
        transientChild = CustomCallVerifyEmailWidget(
            animationController: animationController,
            currentIndex: widget.currentIndex,
            userId: _userId,
            updateCurrentIndex: widget.updateSelectedIndexWithAnimation,
            updateUserCurrentIndex:
                (String title, int index, String userId) async {
              _userId = userId;
              provider.psValueHolder!.loginUserId = userId;
              widget.updateSelectedIndexAndAppBarTitle(title, index);
            });
      } else if (Utils.showVerifyForgotPasswordWidget(
          widget.currentIndex, psValueHolder)) {
        transientChild = CallVerifyForgotPasswordWidget(
          animationController: animationController,
          currentIndex: widget.currentIndex,
          userEmail: psValueHolder.userEmailToVerify,
          updateSelectedIndexWithAnimation:
              widget.updateSelectedIndexWithAnimation,
        );
      } else if (Utils.showUpdateForgotPasswordWidget(
          widget.currentIndex, psValueHolder)) {
        transientChild = CallUpdateForgotPasswordWidget(
            animationController: animationController,
            currentIndex: widget.currentIndex,
            userId: provider.psValueHolder!.loginUserId,
            updateSelectedIndexWithAnimation:
                widget.updateSelectedIndexWithAnimation);
      } else if (Utils.showPhoneSigInView(widget.currentIndex)) {
        transientChild = CustomCallPhoneSignInWidget(
            animationController: animationController,
            currentIndex: widget.currentIndex,
            updateSelectedIndexWithAnimation:
                widget.updateSelectedIndexWithAnimation,
            updatePhoneInfo: (String name, String phoneNo, String verifyId) {
              setState(() {
                phoneUserName = name;
                phoneNumber = phoneNo;
                phoneId = verifyId;
              });
            });
      } else if (Utils.showVerifyPhoneWidget(widget.currentIndex)) {
        _isJustLogined = true;
        transientChild = CustomCallVerifyPhoneWidget(
            userName: phoneUserName,
            phoneNumber: phoneNumber,
            phoneId: phoneId,
            animationController: animationController,
            currentIndex: widget.currentIndex,
            updateCurrentIndex: widget.updateSelectedIndexWithAnimation,
            updateUserCurrentIndex:
                (String title, int index, String userId) async {
              _userId = userId;
              widget.updateSelectedIndexAndAppBarTitle(title, index);
            });
      } else if (Utils.showPopularProductView(widget.currentIndex)) {
        transientChild = CustomProductListWithFilterView(
          scaffoldKey: widget.scaffoldKey,
          key: const Key('3'),
          productParameterHolder: popularParameterHolder,
          animationController: animationController,
          title: 'home__drawer_menu_popular_item'.tr,
        );
      } else if (Utils.showFeaturedProductView(widget.currentIndex)) {
        transientChild = CustomProductListWithFilterView(
          scaffoldKey: widget.scaffoldKey,
          key: const Key('4'),
          productParameterHolder: paiditemParameterHolder,
          animationController: animationController,
          title: 'home__drawer_menu_feature_item'.tr,
        );
      } else if (Utils.showNotificationsView(widget.currentIndex)) {
        transientChild = CustomNotiListMenuContainerView(
          scaffoldKey: widget.scaffoldKey,
          key: const Key('5'),
          title: 'home__drawer_menu_notifications_item'.tr,
        );
      } else if (Utils.showForgotPasswordView(widget.currentIndex)) {
        transientChild = CustomCallForgotPasswordView(
            animationController: animationController,
            currentIndex: widget.currentIndex,
            updateSelectedIndexWithAnimation:
                widget.updateSelectedIndexWithAnimation);
      } else if (Utils.showRegisterView(widget.currentIndex)) {
        transientChild = CustomCallRegisterView(
            animationController: animationController,
            currentIndex: widget.currentIndex,
            updateSelectedIndexWithAnimationUserId:
                updateSelectedIndexWithAnimationUserId,
            updateSelectedIndexWithAnimation:
                widget.updateSelectedIndexWithAnimation);
      } else if (Utils.showItemUploadView(widget.currentIndex)) {
        transientChild = CutomEntryCategoryVerticalListView(
            animationController: animationController,
            onItemUploaded: () {
              widget.updateSelectedIndexWithAnimation(
                  ''.tr, PsConst.REQUEST_CODE__MENU_HOME_FRAGMENT);
            },
            isFromChat: false);
      } else if (Utils.showOfferList(widget.currentIndex)) {
        transientChild =
            CustomOfferListView(animationController: animationController);
      } else if (Utils.showOrderListView(widget.currentIndex)) {
        transientChild =
            CustomMyOrdersListView(animationController: animationController);
      } else if (Utils.showBlogView(widget.currentIndex)) {
        transientChild =
            CustomBlogListView(animationController: animationController);
      } else if (Utils.showActivityLogView(widget.currentIndex)) {
        transientChild = CustomActivityLogView(
          animationController: animationController,
          scaffoldKey: widget.scaffoldKey,
        );
      } else if (Utils.showContactUs(widget.currentIndex)) {
        transientChild =
            CustomContactUsView(animationController: animationController);
      } else if (Utils.showSetting(widget.currentIndex)) {
        transientChild = CustomSettingView(
          animationController: animationController,
        );
      } else {
        transientChild = CustomHomeDashboardViewWidget(
          animationController,
          context,
        );
      }
    }

    return IndexedStack(
      index: slot,
      children: <Widget>[
        _persistentTabs[0] ?? const SizedBox.shrink(),
        _persistentTabs[1] ?? const SizedBox.shrink(),
        _persistentTabs[2] ?? const SizedBox.shrink(),
        _persistentTabs[3] ?? const SizedBox.shrink(),
        transientChild ?? const SizedBox.shrink(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    psValueHolder = Provider.of<PsValueHolder>(context);
    langProvider = Provider.of<AppLocalization>(context);
    final ProductParameterHolder popularParameterHolder =
        ProductParameterHolder().getPopularParameterHolder();
    final ProductParameterHolder paiditemParameterHolder =
        ProductParameterHolder().getPaidItemParameterHolder();
    popularParameterHolder.mile = psValueHolder.mile;

    return Consumer2<UserProvider, DeleteTaskProvider>(builder:
        (BuildContext context, UserProvider provider,
            DeleteTaskProvider deleteTaskProvider, Widget? child) {
      return _buildActiveView(
        context,
        provider,
        deleteTaskProvider,
        popularParameterHolder,
        paiditemParameterHolder,
      );
    });
  }

  Future<void> updateSelectedIndexWithAnimationUserId(
      String title, int index, String? userId) async {
    await animationController.reverse().then<dynamic>((void data) {
      if (!mounted) {
        return;
      }
      if (userId != null) {
        _userId = userId;
      }
      widget.updateSelectedIndexAndAppBarTitle(title, index);
    });
  }
}
