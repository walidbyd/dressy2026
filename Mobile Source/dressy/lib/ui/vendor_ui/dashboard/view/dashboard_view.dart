import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../../coupon/widgets/spin_roulette_dialog.dart';
import 'package:provider/single_child_widget.dart';
import 'package:psxmpc/core/services/dressy_analytics_service.dart';
import 'package:psxmpc/core/vendor/provider/common/subscribe_topic_provider.dart';
import 'package:psxmpc/core/vendor/repository/Common/subscribe_topic_repository.dart';
import '../../../../config/ps_config.dart';
import '../../../../config/route/route_paths.dart';
import '../../../../core/vendor/constant/ps_constants.dart';
import '../../../../core/vendor/db/common/ps_data_source_manager.dart';
import '../../../../core/vendor/db/common/ps_shared_preferences.dart';
import '../../../../core/vendor/provider/add_to_cart/add_to_cart_provider.dart';
import '../../../../core/vendor/provider/app_info/app_info_provider.dart';
import '../../../../core/vendor/provider/chat/buyer_chat_history_list_provider.dart';
import '../../../../core/vendor/provider/chat/seller_chat_history_list_provider.dart';
import '../../../../core/vendor/provider/chat/user_unread_message_provider.dart';
import '../../../../core/vendor/provider/common/notification_provider.dart';
import '../../../../core/vendor/provider/delete_task/delete_task_provider.dart';
import '../../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../../core/vendor/provider/product/item_entry_provider.dart';
import '../../../../core/vendor/provider/user/user_provider.dart';
import '../../../../core/vendor/repository/Common/notification_repository.dart';
import '../../../../core/vendor/repository/app_info_repository.dart';
import '../../../../core/vendor/repository/chat_history_repository.dart';
import '../../../../core/vendor/repository/delete_task_repository.dart';
import '../../../../core/vendor/repository/item_entry_field_repository.dart';
import '../../../../core/vendor/repository/product_repository.dart';
import '../../../../core/vendor/repository/user_repository.dart';
import '../../../../core/vendor/repository/user_unread_message_repository.dart';
import '../../../../core/vendor/utils/ps_progress_dialog.dart';
import '../../../../core/vendor/utils/utils.dart';
import '../../../../core/vendor/viewobject/common/ps_value_holder.dart';
import '../../../../core/vendor/viewobject/holder/chat_history_parameter_holder.dart';
import '../../../../core/vendor/viewobject/holder/intent_holder/product_detail_intent_holder.dart';
import '../../../../core/vendor/viewobject/holder/intent_holder/user_intent_holder.dart';
import '../../../../core/vendor/viewobject/holder/product_parameter_holder.dart';
import '../../../../core/vendor/viewobject/holder/request_path_holder.dart';
import '../../../../core/vendor/viewobject/holder/subscripe_topic_parameter_holder.dart';
import '../../../../core/vendor/viewobject/holder/user_unread_message_parameter_holder.dart';
import '../../../custom_ui/dashboard/components/app_bar/appbar.dart';
import '../../../custom_ui/dashboard/components/body/dashboard_body_widget.dart';
import '../../../custom_ui/dashboard/components/bottom_nav/bottom_navigation_bar.dart';
import '../../../custom_ui/dashboard/components/drawer/drawer_widgets_list.dart';
import '../../common/dialog/confirm_dialog_view.dart';

class DashboardView extends StatefulWidget {
  @override
  _HomeViewState createState() => _HomeViewState();
}

class _HomeViewState extends State<DashboardView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController animationController;
  late AnimationController animationControllerForFab;

  late Animation<double> animation;

  String? appBarTitle = 'Home';
  int? _currentIndex = PsConst.REQUEST_CODE__MENU_HOME_FRAGMENT;
  bool isLogout = false;
  bool isFirstTime = true;

  UserProvider? provider;
  AppInfoProvider? appInfoProvider;
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  bool isResumed = false;
  String loginUserId = '';

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.hidden) {
      isResumed = true;
      // resumeStateDynamicLinks(context);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (psValueHolder?.loginUserId != null &&
          psValueHolder?.loginUserId != '' &&
          psValueHolder?.loginUserId != 'nologinuser') {
        userUnreadMessageHolder = UserUnreadMessageParameterHolder(
            userId: psValueHolder!.loginUserId,
            deviceToken: psValueHolder!.deviceToken);
        userUnreadMessageProvider!
            .loadData(requestBodyHolder: userUnreadMessageHolder);

        if (_currentIndex == PsConst.REQUEST_CODE__DASHBOARD_MESSAGE_FRAGMENT) {
          _refreshMessagesList();
        }
      }
    }
  }

  Future<void> updateSelectedIndexWithAnimation(
      String? title, int? index) async {
    await animationController.reverse().then<dynamic>((void data) {
      if (!mounted) {
        return;
      }

      setState(() {
        appBarTitleName = '';
        appBarTitle = title;
        _currentIndex = index;
      });

      if (index == PsConst.REQUEST_CODE__DASHBOARD_MESSAGE_FRAGMENT) {
        _refreshMessagesList();
      } else if (index == PsConst.REQUEST_CODE__MENU_HOME_FRAGMENT) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _checkAndShowSpinRoulette();
          }
        });
      }
    });
  }

  void updateSelectedIndexAndAppBarTitle(String? title, int? index) {
    setState(() {
      appBarTitle = title;
      _currentIndex = index;
    });

    if (index == PsConst.REQUEST_CODE__DASHBOARD_MESSAGE_FRAGMENT) {
      _refreshMessagesList();
    } else if (index == PsConst.REQUEST_CODE__MENU_HOME_FRAGMENT) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _checkAndShowSpinRoulette();
        }
      });
    }
  }

  void _refreshMessagesList() {
    if (buyerListProvider != null &&
        psValueHolder != null &&
        !Utils.isLoginUserEmpty(psValueHolder) &&
        !buyerListProvider!.isLoading) {
      final String loginUserId = Utils.checkUserLoginId(psValueHolder);
      final ChatHistoryParameterHolder holder =
          ChatHistoryParameterHolder().getUnifiedHistoryList();
      holder.userId = loginUserId;
      buyerListProvider!.resetShowProgress();
      buyerListProvider!.loadDataList(
        reset: true,
        requestBodyHolder: holder,
        requestPathHolder: RequestPathHolder(
          loginUserId: loginUserId,
          headerToken: psValueHolder!.headerToken,
          languageCode: psValueHolder!.languageCode ?? 'fr',
        ),
        dataConfig:
            DataConfiguration(dataSourceType: DataSourceType.SERVER_DIRECT),
      );
    }
  }

  bool _checkedRouletteThisSession = false;
  String? _checkedRouletteUserId;

  Future<void> _checkAndShowSpinRoulette() async {
    if (psValueHolder == null || Utils.isLoginUserEmpty(psValueHolder)) {
      return;
    }
    final String userId = Utils.checkUserLoginId(psValueHolder);
    if (userId.isEmpty || userId == 'nologinuser') {
      return;
    }
    if (_checkedRouletteThisSession && _checkedRouletteUserId == userId) {
      return;
    }
    _checkedRouletteThisSession = true;
    _checkedRouletteUserId = userId;

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}coupons/roulette-status?login_user_id=$userId',
      );
      final http.Response res = await http.get(
        uri,
        headers: <String, String>{
          'Accept': 'application/json',
          'Authorization': PsConfig.ps_bearer_token,
          'header-token': psValueHolder?.headerToken ?? '',
        },
      ).timeout(const Duration(seconds: 10));

      if (!mounted || res.statusCode != 200) {
        return;
      }
      final dynamic decoded = json.decode(res.body);
      if (decoded is Map<String, dynamic> &&
          decoded['is_enabled'] != false &&
          decoded['eligible'] == true) {
        final List<Map<String, dynamic>>? slices = decoded['slices'] is List
            ? (decoded['slices'] as List<dynamic>)
                .whereType<Map<String, dynamic>>()
                .toList()
            : null;
        showDialog<void>(
          context: context,
          barrierDismissible: true,
          builder: (BuildContext ctx) => SpinRouletteDialog(
            userId: userId,
            headerToken: psValueHolder?.headerToken ?? '',
            slices: slices,
          ),
        );
      }
    } catch (_) {}
  }

  @override
  void initState() {
    initDynamicLinks(context);

    animationController =
        AnimationController(duration: PsConfig.animation_duration, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndShowSpinRoulette();
    });

    animationControllerForFab = AnimationController(
        duration: const Duration(milliseconds: 300), vsync: this, value: 1);
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    // resumeStateDynamicLinks(context);
  }

  StreamSubscription<Uri>? _linkSubscription;
  final AppLinks _appLinks = AppLinks();

  @override
  void dispose() {
    _linkSubscription?.cancel();
    animationController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _handleDeepLinkUri(Uri uri, BuildContext context) {
    Utils.psPrint('Handling Deep Link: ');
    String? itemId;
    String? profileId;

    // Check custom scheme dressy://item/123 or dressy://profile/456
    if (uri.scheme == 'dressy') {
      if (uri.host == 'item') {
        itemId = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
      } else if (uri.host == 'profile') {
        profileId = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
      }
    }

    // Check universal web link: https://dressy-dz.com/item/123 or https://dressy-dz.com/profile/456
    final List<String> segments = uri.pathSegments;
    if (segments.isNotEmpty) {
      if (segments[0] == 'item' && segments.length > 1) {
        itemId = segments[1];
      } else if (segments[0] == 'profile' && segments.length > 1) {
        profileId = segments[1];
      }
    }

    // Fallback: query parameters
    if (itemId == null || itemId.isEmpty) {
      itemId = uri.queryParameters['item_id'];
    }

    if (itemId != null && itemId.isNotEmpty) {
      final ProductDetailIntentHolder holder = ProductDetailIntentHolder(
        productId: itemId,
        heroTagImage: 'hero-image-$itemId',
        heroTagTitle: '-1' + itemId + PsConst.HERO_TAG__TITLE,
      );
      Navigator.pushNamed(context, RoutePaths.productDetail, arguments: holder);
    } else if (profileId != null && profileId.isNotEmpty) {
      Navigator.pushNamed(
        context,
        RoutePaths.userDetail,
        arguments: UserIntentHolder(userId: profileId, userName: ''),
      );
    }
  }

  Future<void> initDynamicLinks(BuildContext context) async {
    try {
      final Uri? initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _handleDeepLinkUri(initialUri, context);
      }
    } catch (e) {
      Utils.psPrint('Error getInitialLink: ');
    }

    try {
      _linkSubscription?.cancel();
      _linkSubscription = _appLinks.uriLinkStream.listen((Uri uri) {
        _handleDeepLinkUri(uri, context);
      }, onError: (dynamic err) {
        Utils.psPrint('Error in uriLinkStream: ');
      });
    } catch (e) {
      Utils.psPrint('Error listening to uriLinkStream: ');
    }
  }

  // if (!isResumed) {
    // ignore: prefer_final_locals
    // final PendingDynamicLinkData? data =
    //     // ignore: deprecated_member_use
    //     await FirebaseDynamicLinks.instance.getInitialLink();

    // final Uri? deepLink = data?.link;
    // if (deepLink != null) {
    //   final Map<String, String> queryParams = deepLink.queryParameters;
    //   if (queryParams.isNotEmpty) {
    //     itemId = queryParams['item_id'];

    //     final ProductDetailIntentHolder holder = ProductDetailIntentHolder(
    //         productId: itemId,
    //         heroTagImage: '-1' + itemId! + PsConst.HERO_TAG__IMAGE,
    //         heroTagTitle: '-1' + itemId + PsConst.HERO_TAG__TITLE);
    //     Navigator.pushNamed(context, RoutePaths.productDetail,
    //         arguments: holder);
    //   }
    // }
    // // ignore: deprecated_member_use
    // FirebaseDynamicLinks.instance.onLink;
    // }

  late AddToCartProvider addToCartProvider;
  SubscribeTopicProvider? subscribeTopicProvider;

  UserRepository? userRepository;
  UserProvider? userProvider;
  ItemEntryFieldProvider? itemEntryFieldProvider;
  ItemEntryFieldRepository? itemEntryFieldRepository;
  AppInfoRepository? appInfoRepository;
  ProductRepository? productRepository;
  DeleteTaskRepository? deleteTaskRepository;
  late DeleteTaskProvider deleteTaskProvider;
  UserUnreadMessageProvider? userUnreadMessageProvider;
  UserUnreadMessageRepository? userUnreadMessageRepository;
  NotificationRepository? notificationRepository;
  late UserUnreadMessageParameterHolder userUnreadMessageHolder;
  SubscribeTopicRepository? subscribeTopicRepository;

  ChatHistoryRepository? chatHistoryRepository;
  BuyerChatHistoryListProvider? buyerListProvider;
  SellerChatHistoryListProvider? sellerListProvider;
  PsValueHolder? psValueHolder;
  ChatHistoryParameterHolder? buyerHolder;
  ChatHistoryParameterHolder? sellerHolder;

  String appBarTitleName = '';
  void changeAppBarTitle(String categoryName) {
    appBarTitleName = categoryName;
  }

  @override
  Widget build(BuildContext context) {
    userRepository = Provider.of<UserRepository>(context);
    appInfoRepository = Provider.of<AppInfoRepository>(context);
    productRepository = Provider.of<ProductRepository>(context);
    itemEntryFieldRepository = Provider.of<ItemEntryFieldRepository>(context);
    deleteTaskRepository = Provider.of<DeleteTaskRepository>(context);
    userUnreadMessageRepository =
        Provider.of<UserUnreadMessageRepository>(context);
    notificationRepository = Provider.of<NotificationRepository>(context);

    psValueHolder = Provider.of<PsValueHolder>(context);
    chatHistoryRepository = Provider.of<ChatHistoryRepository>(context);
    buyerListProvider ??=
        BuyerChatHistoryListProvider(repo: chatHistoryRepository);
    sellerListProvider ??=
        SellerChatHistoryListProvider(repo: chatHistoryRepository);
    final AppLocalization langProvider =
        Provider.of<AppLocalization>(context, listen: false);

    // timeDilation = 1.0;

    if (isFirstTime) {
      appBarTitle = 'app_name'.tr;
      if (psValueHolder!.notiSetting ?? true) {
        FirebaseMessaging.instance.requestPermission(
          alert: true,
          announcement: false,
          badge: true,
          carPlay: false,
          criticalAlert: false,
          provisional: false,
          sound: true,
        );
        subscribeTopicProvider = SubscribeTopicProvider(context: context);
        subscribeTopicProvider?.postData(
            requestBodyHolder: SubscripeTopicParameterHolder(
                token: psValueHolder?.deviceToken, topic: 'broadcast'),
            requestPathHolder: RequestPathHolder(
                languageCode: psValueHolder?.languageCode ?? 'en'));
      }
      // Always sync active FCM token when authenticated and listen for token refresh
      if (!Utils.isLoginUserEmpty(psValueHolder)) {
        DressyAnalyticsService.instance.setUserId(psValueHolder?.loginUserId);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !Utils.isLoginUserEmpty(psValueHolder)) {
            try {
              Provider.of<UserProvider>(context, listen: false).getUser(
                psValueHolder!.loginUserId,
                psValueHolder?.languageCode ?? 'fr',
              );
            } catch (_) {}
          }
        });
        final NotificationProvider syncNotiProvider = NotificationProvider(
            repo: Provider.of<NotificationRepository>(context, listen: false),
            psValueHolder: psValueHolder);
        Utils.saveDeviceToken(syncNotiProvider, langProvider);
        FirebaseMessaging.instance.onTokenRefresh.listen((String _) {
          if (!Utils.isLoginUserEmpty(psValueHolder)) {
            Utils.saveDeviceToken(syncNotiProvider, langProvider);
          }
        });
      }
      // Utils.subscribeToTopic(psValueHolder!.notiSetting ?? true);
      Utils.fcmConfigure(context, _fcm, psValueHolder!.loginUserId, () {
        if (psValueHolder?.loginUserId != null &&
            psValueHolder?.loginUserId != '' &&
            psValueHolder?.loginUserId != 'nologinuser') {
          userUnreadMessageHolder = UserUnreadMessageParameterHolder(
              userId: psValueHolder!.loginUserId,
              deviceToken: psValueHolder!.deviceToken);
          userUnreadMessageProvider!.loadData(
              requestPathHolder: RequestPathHolder(
                loginUserId: psValueHolder!.loginUserId,
              ),
              requestBodyHolder: userUnreadMessageHolder);

          if (_currentIndex ==
              PsConst.REQUEST_CODE__DASHBOARD_MESSAGE_FRAGMENT) {
            _refreshMessagesList();
          }
        }
      });
      isFirstTime = false;
    }

    Future<void> updateSelectedIndex(int index) async {
      setState(() {
        _currentIndex = index;
      });
      if (index == PsConst.REQUEST_CODE__MENU_HOME_FRAGMENT) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _checkAndShowSpinRoulette();
          }
        });
      }
    }

    dynamic callLogout(UserProvider provider,
        DeleteTaskProvider deleteTaskProvider, int index) async {
      _checkedRouletteThisSession = false;
      _checkedRouletteUserId = null;
      if (PsProgressDialog.isShowing()) {
        await PsProgressDialog.dismissDialog();
      }
      try {
        await FacebookAuth.instance.logOut();
      } catch (_) {}
      try {
        await UserProvider.ensureGoogleSignInInitialized();
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
      try {
        await fb_auth.FirebaseAuth.instance.signOut();
      } catch (_) {}
      DressyAnalyticsService.instance.setUserId(null);
      psValueHolder?.canGenerateVideos = '0';
      psValueHolder?.isMobileAdmin = '0';
      buyerListProvider = null;
      sellerListProvider = null;
      appBarTitle = 'app_name'.tr;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted) {
          updateSelectedIndex(index);
        }
        Future<void>.microtask(() async {
          try {
            await PsSharedPreferences.instance.replaceMobilePermissions('0', '0');
            await deleteTaskProvider.deleteTask();
            await provider.replaceLoginUserId('');
            await provider.replaceLoginUserName('');
            await provider.replaceIsUserNameAndPwdNeeded(false, false);
          } catch (_) {}
        });
      });
    }

    Future<bool> _onWillPop() {
      if (_currentIndex == PsConst.REQUEST_CODE__MENU_HOME_FRAGMENT) {
        return showDialog<dynamic>(
            context: context,
            builder: (BuildContext context) {
              return ConfirmDialogView(
                  title: 'Confirm'.tr,
                  description: 'home__quit_dialog_description'.tr,
                  leftButtonText: 'dialog__cancel'.tr,
                  rightButtonText: 'dialog__ok'.tr,
                  onAgreeTap: () {
                    Navigator.pop(context, true);
                  });
            }).then((dynamic value) {
          if (value) {
            SystemChannels.platform.invokeMethod<void>('SystemNavigator.pop');
          }
          return value;
        });
      } else {
        Navigator.pushReplacementNamed(
          context,
          RoutePaths.home,
        );
        return Future<bool>.value(false);
      }
    }

    final ProductParameterHolder latestParameterHolder =
        ProductParameterHolder().getLatestParameterHolder();
    latestParameterHolder.mile = psValueHolder!.mile;
    final ProductParameterHolder recentParameterHolder =
        ProductParameterHolder().getRecentParameterHolder();
    recentParameterHolder.mile = psValueHolder!.mile;
    final ProductParameterHolder popularParameterHolder =
        ProductParameterHolder().getPopularParameterHolder();
    popularParameterHolder.mile = psValueHolder!.mile;

    return PopScope(
        canPop: false,
       onPopInvokedWithResult: (bool didPop, Object? dynamic) async {
          if (didPop) {
            return;
          }
          _onWillPop();
        },
        child: MultiProvider(
            providers: <SingleChildWidget>[
              ChangeNotifierProvider<ItemEntryFieldProvider?>(
                  lazy: false,
                  create: (BuildContext context) {
                    itemEntryFieldProvider =
                        ItemEntryFieldProvider(repo: itemEntryFieldRepository!);
                    itemEntryFieldProvider!.loadData(
                        dataConfig: DataConfiguration(
                            dataSourceType: PsConfig.cacheInItemEntry
                                ? DataSourceType.FULL_CACHE
                                : DataSourceType.SERVER_DIRECT),
                        requestPathHolder: RequestPathHolder(
                            loginUserId: psValueHolder?.loginUserId,
                            languageCode:
                                langProvider.currentLocale.languageCode,
                            categoryId: ''));
                    return itemEntryFieldProvider;
                  }),
              ChangeNotifierProvider<UserProvider?>(
                  lazy: false,
                  create: (BuildContext context) {
                    userProvider = UserProvider(
                        repo: userRepository!, psValueHolder: psValueHolder);
                    if (!Utils.isLoginUserEmpty(psValueHolder!)) {
                      userProvider!.getUser(
                          userProvider!.psValueHolder!.loginUserId ?? '',
                          langProvider.currentLocale.languageCode);
                    }
                    return userProvider;
                  }),
              ChangeNotifierProvider<DeleteTaskProvider?>(
                  lazy: false,
                  create: (BuildContext context) {
                    deleteTaskProvider = DeleteTaskProvider(
                        repo: deleteTaskRepository,
                        psValueHolder: psValueHolder);
                    return deleteTaskProvider;
                  }),
              ChangeNotifierProvider<NotificationProvider>(
                  lazy: false,
                  create: (BuildContext context) {
                    final NotificationProvider provider = NotificationProvider(
                        repo: notificationRepository,
                        psValueHolder: psValueHolder);
                    if (provider.psValueHolder!.deviceToken == null ||
                        provider.psValueHolder!.deviceToken == '') {
                      Utils.saveDeviceToken(provider, langProvider);
                    } else {
                      print(
                          'Notification Token is already registered. Notification Setting : true.');
                    }
                    return provider;
                  }),
              ChangeNotifierProvider<UserUnreadMessageProvider?>(
                  lazy: false,
                  create: (BuildContext context) {
                    userUnreadMessageProvider = UserUnreadMessageProvider(
                        repo: userUnreadMessageRepository);

                    if (!Utils.isLoginUserEmpty(psValueHolder!)) {
                      userUnreadMessageHolder =
                          UserUnreadMessageParameterHolder(
                              userId: psValueHolder!.loginUserId,
                              deviceToken: psValueHolder!.deviceToken);
                      userUnreadMessageProvider!.loadData(
                          requestBodyHolder: userUnreadMessageHolder,
                          requestPathHolder: RequestPathHolder(
                              loginUserId: psValueHolder!.loginUserId,
                              headerToken: psValueHolder!.headerToken,
                              languageCode:
                                  langProvider.currentLocale.languageCode));
                    }
                    return userUnreadMessageProvider;
                  }),
              ChangeNotifierProvider<AddToCartProvider>(
                  lazy: false,
                  create: (BuildContext context) {
                    addToCartProvider = AddToCartProvider(context: context);

                    if (!Utils.isLoginUserEmpty(psValueHolder)) {
                      addToCartProvider.loadData(
                          dataConfig: DataConfiguration(
                              dataSourceType: DataSourceType.SERVER_DIRECT),
                          requestPathHolder: RequestPathHolder(
                              isCheckoutPage: PsConst.ZERO,
                              loginUserId: psValueHolder?.loginUserId,
                              languageCode: psValueHolder?.languageCode));
                    }
                    return addToCartProvider;
                  }),
            ],
            child: Consumer3<UserProvider, UserUnreadMessageProvider,
                    ItemEntryFieldProvider>(
                builder: (BuildContext context,
                    UserProvider provider,
                    UserUnreadMessageProvider unreadMessageProvider,
                    ItemEntryFieldProvider itemEntryFieldProvider,
                    Widget? child) {
              /**
               * UI SECTION
               */
              return Scaffold(
                key: scaffoldKey,
                extendBody: true,
                drawer: CustomDrawerWidgetList(
                  scaffoldKey: scaffoldKey,
                  callLogout: callLogout,
                  updateSelectedIndexWithAnimation:
                      updateSelectedIndexWithAnimation,
                  deleteTaskProvider: deleteTaskProvider,
                ),
                appBar: (Utils.showChatListView(_currentIndex) ||
                        Utils.showProfileView(_currentIndex, psValueHolder!))
                    ? null
                    : CustomDashboardAppBar(
                        currentIndex: _currentIndex,
                        appBarTitle: appBarTitle ?? '',
                        appBarTitleName: appBarTitleName),
                body: CustomDashboardBodyWidget(
                  callLogout: callLogout,
                  currentIndex: _currentIndex!,
                  scaffoldKey: scaffoldKey,
                  updateSelectedIndex: updateSelectedIndex,
                  updateSelectedIndexAndAppBarTitle:
                      updateSelectedIndexAndAppBarTitle,
                  updateSelectedIndexWithAnimation:
                      updateSelectedIndexWithAnimation,
                  buyerListProvider: buyerListProvider!,
                  sellerListProvider: sellerListProvider!,
                ),
                bottomNavigationBar: (_currentIndex ==
                            PsConst.REQUEST_CODE__MENU_HOME_FRAGMENT ||
                        _currentIndex ==
                            PsConst.REQUEST_CODE__DASHBOARD_MESSAGE_FRAGMENT ||
                        _currentIndex ==
                            PsConst.REQUEST_CODE__MENU_FAVOURITE_FRAGMENT ||
                        _currentIndex ==
                            PsConst.REQUEST_CODE__DASHBOARD_USER_PROFILE_FRAGMENT ||
                        _currentIndex ==
                            PsConst.REQUEST_CODE__DASHBOARD_SELECT_WHICH_USER_FRAGMENT ||
                        _currentIndex ==
                            PsConst.REQUEST_CODE__DASHBOARD_LOGIN_FRAGMENT)
                    ? CustomBottomNaviationWidget(
                        currentIndex: _currentIndex,
                        updateSelectedIndexWithAnimation:
                            updateSelectedIndexWithAnimation)
                    : null,
              );
            })));
    // );
  }
}
