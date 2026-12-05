// ignore_for_file: unnecessary_null_comparison

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:platform_device_id_plus/platform_device_id.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:url_launcher/url_launcher.dart';

import '/config/ps_config.dart';
import '../../../config/ps_colors.dart';
import '../../../config/route/route_paths.dart';
import '../../../ui/vendor_ui/common/dialog/chat_noti_dialog.dart';
import '../../../ui/vendor_ui/common/dialog/noti_dialog.dart';
import '../../../ui/vendor_ui/dressy_chat/dressy_thread_view.dart';
import '../../vendor/viewobject/user.dart';
import '../constant/ps_constants.dart';
import '../constant/ps_provider_const.dart';
import '../constant/ps_widget_const.dart';
import '../db/common/ps_data_source_manager.dart';
import '../db/common/ps_shared_preferences.dart';
import '../provider/common/notification_provider.dart';
import '../provider/language/app_localization_provider.dart';
import '../provider/user/user_provider.dart';
import '../viewobject/common/ps_value_holder.dart';
import '../viewobject/holder/intent_holder/chat_history_intent_holder.dart';
import '../viewobject/holder/intent_holder/product_detail_intent_holder.dart';
import '../viewobject/holder/noti_register_holder.dart';
import '../viewobject/holder/widget_provider_dyanmic.dart';
import '../viewobject/product.dart';
import '../viewobject/theme.dart';
import '../viewobject/theme_component.dart';
import '../viewobject/theme_screen.dart';
import 'ps_progress_dialog.dart';

mixin Utils {
  static Future<void> completeAuthAndGoHome(
      BuildContext context, User user) async {
    // 1. Dismiss any open loading dialog safely
    try {
      await PsProgressDialog.dismissDialog();
    } catch (e) {
      print('PsProgressDialog dismiss in completeAuthAndGoHome error: $e');
    }

    // 2. Immediately update in-memory PsValueHolder
    try {
      final PsValueHolder liveHolder =
          Provider.of<PsValueHolder>(context, listen: false);
      liveHolder.loginUserId = user.userId;
      if (user.userName != null && user.userName!.isNotEmpty) {
        liveHolder.loginUserName = user.userName;
      } else if (user.name != null && user.name!.isNotEmpty) {
        liveHolder.loginUserName = user.name;
      }
      if (user.userEmail != null && user.userEmail!.isNotEmpty) {
        liveHolder.userEmail = user.userEmail;
      }
      liveHolder.isToShowIntroSlider = false;
      liveHolder.showOnboardLanguage = false;
      liveHolder.locationId = '';
      liveHolder.locactionName = 'Toute l’Algérie';
    } catch (e) {
      print('Error updating liveHolder in completeAuthAndGoHome: $e');
    }

    // 3. Await full disk persistence via UserProvider
    try {
      final UserProvider userProvider =
          Provider.of<UserProvider>(context, listen: false);
      await userProvider.replaceLoginUserId(user.userId ?? '');
      if (user.userName != null && user.userName!.isNotEmpty) {
        await userProvider.replaceLoginUserName(user.userName!);
      } else if (user.name != null && user.name!.isNotEmpty) {
        await userProvider.replaceLoginUserName(user.name!);
      }
      if (user.userEmail != null && user.userEmail!.isNotEmpty) {
        await userProvider.replaceUserInfo(user.userEmail!, '');
      }
      await userProvider.replaceIsToShowIntroSlider(false);
      await userProvider.replaceShowOnboardLanguage(false);
      await userProvider.replaceItemLocationData('', 'Toute l’Algérie', '0', '0');
      await userProvider.replaceItemLocationTownshipData(
          '', '', 'Toute l’Algérie', '0', '0');
    } catch (e) {
      print('Error persisting user session in completeAuthAndGoHome: $e');
    }

    // 4. Force navigation to Home with root stack clearing
    if (!context.mounted) {
      return;
    }
    try {
      await Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
        RoutePaths.home,
        (Route<dynamic> route) => false,
      );
    } catch (e) {
      print('completeAuthAndGoHome navigation error: $e');
      if (context.mounted) {
        Navigator.pushReplacementNamed(context, RoutePaths.home);
      }
    }
  }
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final ValueNotifier<int> inboxRefreshNotifier = ValueNotifier<int>(0);
  static int? activeConversationId;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static const String _highChannelId = 'dressy_high_importance_channel';
  static bool _localNotiInitialized = false;
  static bool _fcmListenersAttached = false;
  static Function? _latestOnMessageReceived;
  static Map<String, dynamic>? _pendingNotificationTapPayload;

  static bool isReachChatView = false;
  static String? activeChatOrderId;
  static String? activeChatBuyerId;
  static String? activeChatSellerId;
  static String? activeChatItemId;
  static bool isNotiFromToolbar = false;
  static final InAppReview inAppReview = InAppReview.instance;
  static List<CameraDescription> cameras = <CameraDescription>[];

  static bool checkIsChatView() {
    return isReachChatView;
  }

  static bool isShowNotiFromToolbar() {
    return isNotiFromToolbar;
  }

  static bool? checkEmailFormat(String email) {
    bool? emailFormat;
    if (email != '') {
      emailFormat = RegExp(
              r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+")
          .hasMatch(email);
    }
    return emailFormat;
  }

  static bool checkUserNameFormat(String userName) {
    return RegExp(r'^[a-zA-Z0-9]*$').hasMatch(userName);
  }

  static DateTime? previous;
  static void psPrint(String? msg) {
    final DateTime now = DateTime.now();
    int min = 0;
    if (previous == null) {
      previous = now;
    } else {
      min = now.difference(previous!).inMilliseconds;
      previous = now;
    }

    print('$now ($min)- $msg');
  }

  static String getPriceFormat(String price, String priceFormat) {
    String cleanFormat = priceFormat;
    if (cleanFormat.contains('.')) {
      cleanFormat = cleanFormat.split('.')[0];
    }
    if (cleanFormat.startsWith(',')) {
      cleanFormat = '#' + cleanFormat;
    }
    if (cleanFormat.isEmpty) {
      cleanFormat = '#,##0';
    }
    try {
      final double parsed = double.parse(price != '' ? price : '0');
      return NumberFormat(cleanFormat).format(parsed.round());
    } catch (e) {
      return price;
    }
  }

  static String getChatPriceFormat(String message, String priceFormat) {
    String currencySymbol, price;
    try {
      currencySymbol = message.split(' ')[0];
      price = getPriceFormat(message.split(' ')[1], priceFormat);
      return '$currencySymbol  $price';
    } catch (e) {
      return message;
    }
  }

  static String splitMessage(String message) {
    try {
      return message.split(' ')[1];
    } catch (e) {
      return message;
    }
  }

  static String getPriceTwoDecimal(String price) {
    try {
      final double parsed = double.parse(price != '' ? price : '0');
      return PsConst.priceTwoDecimalFormat.format(parsed.round());
    } catch (e) {
      return price;
    }
  }

  static bool isLightMode(BuildContext context) {
    return Theme.of(context).brightness == Brightness.light;
  }

  static Map<String, String> getTimeStamp() {
    return ServerValue.timestamp;
  }

  static dynamic getBannerAdUnitId(BuildContext context) {
    final PsValueHolder psValueHolder =
        Provider.of<PsValueHolder>(context, listen: false);
    if (Platform.isIOS) {
      return psValueHolder.iosAdMobBannerAdUnitId;
    } else {
      return psValueHolder.androidAdMobBannerAdUnitId!;
    }
  }

  static dynamic getNativeAdUnitId(BuildContext context) {
    final PsValueHolder psValueHolder =
        Provider.of<PsValueHolder>(context, listen: false);
    if (Platform.isIOS) {
      return psValueHolder.iosAdMobNativeAdUnitId;
    } else {
      return psValueHolder.androidAdMobNativeAdUnitId;
    }
  }

  static dynamic getInterstitialUnitId(BuildContext context) {
    final PsValueHolder psValueHolder =
        Provider.of<PsValueHolder>(context, listen: false);
    if (Platform.isIOS) {
      return psValueHolder.iosAdMobInterstitialAdUnitId;
    } else {
      return psValueHolder.androidAdMobInterstitialAdUnitId;
    }
  }

  static int getTimeStampDividedByOneThousand(DateTime dateTime) {
    final double dividedByOneThousand = dateTime.millisecondsSinceEpoch / 1000;
    final int doubleToInt = dividedByOneThousand.round();
    return doubleToInt;
  }

  static DateTime getDateOnlyFromTimeStamp(int timeStamp) {
    final DateFormat formatter = DateFormat('yyyy-MM-dd', 'en_US');
    final DateTime datetimeMessage =
        DateTime.fromMillisecondsSinceEpoch(timeStamp, isUtc: true);
    final String s = formatter.format(datetimeMessage);
    return DateTime.parse(s);
  }

  static String convertTimeStampToDate(int? timeStamp) {
    if (timeStamp == null) {
      return '';
    }
    final DateTime dateTime2 =
        DateTime.fromMillisecondsSinceEpoch(timeStamp, isUtc: true);
    final DateTime dateTime = dateTime2.toLocal();
    final DateFormat format = DateFormat.yMMMMd(); //"6:00 AM"
    return format.format(dateTime);
  }

  static String convertTimeStampToTime(int? timeStamp) {
    if (timeStamp == null) {
      return '';
    }

    final DateTime dateTime2 =
        DateTime.fromMillisecondsSinceEpoch(timeStamp, isUtc: true);
    final DateTime dateTime = dateTime2.toLocal();
    final DateFormat format = DateFormat.jm(); //"6:00 AM"
    return format.format(dateTime);
  }

  static String getTimeString() {
    final DateTime dateTime = DateTime.now();
    final DateFormat format = DateFormat.Hms();
    return format.format(dateTime);
  }

  static String getDateFormat(String? dateTime, String dateFormat) {
    final DateTime date = DateTime.parse(dateTime!);
    return DateFormat(dateFormat).format(date);
  }

  static String changeTimeStampToStandardDateTimeFormat(String? timeStamp) {
    if (timeStamp == null || timeStamp == '') {
      return '';
    } else {
      final String standardDateTime =
          DateTime.fromMillisecondsSinceEpoch(int.parse(timeStamp) * 1000)
              .toString();
      return changeDateTimeStandardFormat(standardDateTime);
    }
  }

  static String changeDateTimeStandardFormat(String selectedDateTime) {
    // if (selectedDateTime == null) {
    //   return '';
    // }
    final String standardDateTime =
        selectedDateTime.split(' ')[0].split('-')[2] +
            '/' +
            selectedDateTime.split(' ')[0].split('-')[1] +
            '/' +
            selectedDateTime.split(' ')[0].split('-')[0] +
            ' ' +
            selectedDateTime.split(' ')[1].split('.')[0];
    return standardDateTime;
  }

  static bool? checkHexColorCodeFormat(String code) {
    bool? codeFormat;
    if (code != '') {
      codeFormat = RegExp(r'^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$').hasMatch(code);
    }
    return codeFormat;
  }

  static Color rgboToColor(String code, Color defaultColor) {
    if (code.startsWith('rgba(') && code.endsWith(')')) {
      code = code.replaceAll('rgba(', '');
      code = code.replaceAll(')', '');
      final List<String> arr = code.split(', ');
      if (arr.length == 4 &&
          int.tryParse(arr[0]) != null &&
          int.tryParse(arr[1]) != null &&
          int.tryParse(arr[2]) != null &&
          double.tryParse(arr[3]) != null) {
        return Color.fromRGBO(int.parse(arr[0]), int.parse(arr[1]),
            int.parse(arr[2]), double.parse(arr[3]));
      } else {
        return defaultColor;
      }
    } else {
      return defaultColor;
    }
  }

  //check color format and return Color
  static Color codeToColor(String? code, Color defaultColor) {
    if (code != null && code != '') {
      if (checkHexColorCodeFormat(code) == true) {
        return Color(int.parse(code.substring(1, 7), radix: 16) + 0xFF000000);
      } else {
        return rgboToColor(code, defaultColor);
      }
    } else {
      return defaultColor;
    }
  }

  static Color hexToColor(String code, Color defaultColor) {
    if (code != null && code != '' && checkHexColorCodeFormat(code)!) {
      return Color(int.parse(code.substring(1, 7), radix: 16) + 0xFF000000);
    } else {
      return defaultColor;
    }
  }

  static Brightness getBrightnessForAppBar(BuildContext context) {
    if (Platform.isAndroid) {
      return Utils.isLightMode(context) ? Brightness.dark : Brightness.light;
    } else {
      return Theme.of(context).brightness;
    }
  }

  // static Future<File?> getImageFileFromAssets(
  //     XFile xFile, int imageAize) async {
  //   final int imageWidth = imageAize;

  //   // final ByteData byteData = await asset.getByteData(quality: 80);

  //   final Uint8List byteData = await xFile.readAsBytes();

  //   // final bool status = await Utils.requestWritePermission();

  //   // if (status) {
  //   final Directory _appTempDir = await getTemporaryDirectory();

  //   final Directory _appTempDirFolder =
  //       Directory('${_appTempDir.path}/${PsConfig.tmpImageFolderName}');

  //   if (!_appTempDirFolder.existsSync()) {
  //     await _appTempDirFolder.create(recursive: true);
  //   }
  //   final File file = File('${_appTempDirFolder.path}/${xFile.name}');
  //   await file.writeAsBytes(byteData.buffer
  //       .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes));

  //   print(file.path);

  //   final ImageProperties properties =
  //       await FlutterNativeImage.getImageProperties(file.path);
  //   final File compressedFile = await FlutterNativeImage.compressImage(
  //       file.path,
  //       quality: 80,
  //       targetWidth: imageWidth,
  //       targetHeight:
  //           (properties.height! * imageWidth / properties.width!).round());

  //   return compressedFile;
  // }

  static Future<File?> getImageFileFromAssets(
      XFile xFile, int imageSize) async {
    // Read original bytes
    final Uint8List byteData = await xFile.readAsBytes();

    // Get a temporary directory
    final Directory appTempDir = await getTemporaryDirectory();
    final Directory appTempDirFolder =
        Directory('${appTempDir.path}/${PsConfig.tmpImageFolderName}');

    if (!appTempDirFolder.existsSync()) {
      await appTempDirFolder.create(recursive: true);
    }

    // Determine target dimensions capped at max 1280px without upscaling
    const int maxEdge = 1280;
    final int requestedLimit =
        (imageSize > 0 && imageSize <= maxEdge) ? imageSize : maxEdge;
    int targetWidth = requestedLimit;
    int targetHeight = requestedLimit;

    try {
      final ui.Codec codec = await ui.instantiateImageCodec(byteData);
      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      final int origW = frameInfo.image.width;
      final int origH = frameInfo.image.height;
      frameInfo.image.dispose();

      if (origW > 0 && origH > 0) {
        if (origW > requestedLimit || origH > requestedLimit) {
          if (origW >= origH) {
            targetWidth = requestedLimit;
            targetHeight = ((origH * requestedLimit) / origW).round();
          } else {
            targetHeight = requestedLimit;
            targetWidth = ((origW * requestedLimit) / origH).round();
          }
        } else {
          // Never upscale smaller images
          targetWidth = origW;
          targetHeight = origH;
        }
      }
    } catch (_) {
      targetWidth = requestedLimit;
      targetHeight = requestedLimit;
    }

    // Compress using flutter_image_compress (82% quality, stripped EXIF, auto-orient)
    final Uint8List? compressedBytes =
        await FlutterImageCompress.compressWithList(
      byteData,
      quality: 82,
      minWidth: targetWidth,
      minHeight: targetHeight,
      keepExif: false,
      autoCorrectionAngle: true,
    );

    if (compressedBytes == null || compressedBytes.isEmpty) {
      return File(xFile.path);
    }

    final String tempFilePath =
        '${appTempDirFolder.path}/compressed_${DateTime.now().millisecondsSinceEpoch}_${xFile.name}';
    final File compressedFile = File(tempFilePath);
    await compressedFile.writeAsBytes(compressedBytes);

    return compressedFile;
  }

  static Future<File?> getImageFileFromCameraImagePath(
      String? imagePath, int imageSize) async {
    if (imagePath != null && File(imagePath).existsSync()) {
      final Uint8List imageBytes = await File(imagePath).readAsBytes();

      final Directory appTempDir = await getTemporaryDirectory();
      final Directory appTempDirFolder =
          Directory('${appTempDir.path}/${PsConfig.tmpImageFolderName}');

      if (!appTempDirFolder.existsSync()) {
        await appTempDirFolder.create(recursive: true);
      }

      const int maxEdge = 1280;
      final int requestedLimit =
          (imageSize > 0 && imageSize <= maxEdge) ? imageSize : maxEdge;
      int targetWidth = requestedLimit;
      int targetHeight = requestedLimit;

      try {
        final ui.Codec codec = await ui.instantiateImageCodec(imageBytes);
        final ui.FrameInfo frameInfo = await codec.getNextFrame();
        final int origW = frameInfo.image.width;
        final int origH = frameInfo.image.height;
        frameInfo.image.dispose();

        if (origW > 0 && origH > 0) {
          if (origW > requestedLimit || origH > requestedLimit) {
            if (origW >= origH) {
              targetWidth = requestedLimit;
              targetHeight = ((origH * requestedLimit) / origW).round();
            } else {
              targetHeight = requestedLimit;
              targetWidth = ((origW * requestedLimit) / origH).round();
            }
          } else {
            targetWidth = origW;
            targetHeight = origH;
          }
        }
      } catch (_) {
        targetWidth = requestedLimit;
        targetHeight = requestedLimit;
      }

      final Uint8List? compressedBytes =
          await FlutterImageCompress.compressWithList(
        imageBytes,
        quality: 82,
        minWidth: targetWidth,
        minHeight: targetHeight,
        keepExif: false,
        autoCorrectionAngle: true,
      );

      if (compressedBytes == null || compressedBytes.isEmpty) {
        return File(imagePath);
      }

      final String targetPath =
          '${appTempDirFolder.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final File compressedFile =
          await File(targetPath).writeAsBytes(compressedBytes);

      return compressedFile;
    } else {
      Fluttertoast.showToast(
          msg: 'We don\'t have permission to read/write images.',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          timeInSecForIosWeb: 1,
          backgroundColor: PsColors.info400,
          textColor: PsColors.achromatic800);
      return null;
    }
  }

  static String convertColorToString(Color? color) {
    String convertedColorString = '';

    String colorString = color.toString().toUpperCase();

    colorString = colorString.replaceAll(')', '');

    convertedColorString = colorString.substring(colorString.length - 6);

    return '#' + convertedColorString;
  }

  static Future<bool> requestWritePermission() async {
    // final Map<Permission, PermissionStatus> permissionss =
    //     await PermissionHandler()
    //         .requestPermissions(<Permission>[Permission.storage]);
    // if (permissionss != null &&
    //     permissionss.isNotEmpty &&
    //     permissionss[Permission.storage] == PermissionStatus.granted) {
    // ignore: prefer_const_declarations
    final Permission _storage = Permission.storage;
    final PermissionStatus permissionss = await _storage.request();

    if (permissionss == PermissionStatus.granted) {
      return true;
    } else {
      return false;
    }
  }

  static Future<bool> checkInternetConnectivity() async {
    final List<ConnectivityResult> connectivityResult =
        await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.mobile)) {
      // print('Mobile');
      return true;
    } else if (connectivityResult.contains(ConnectivityResult.wifi)) {
      // print('Wifi');
      return true;
    } else if (connectivityResult.contains(ConnectivityResult.none)) {
      print('No Connection');
      return false;
    } else {
      return false;
    }
  }

  static dynamic launchURL() async {
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    print(packageInfo.packageName);
    final Uri url = Uri.parse(
        'https://play.google.com/store/apps/details?id=${packageInfo.packageName}');
    if (await canLaunchUrl(url)) {
      final bool nativeAppLaunchSucceeded = await launchUrl(
        url,
        mode: LaunchMode.externalNonBrowserApplication,
      );
      if (!nativeAppLaunchSucceeded) {
        await launchUrl(
          url,
          mode: LaunchMode.inAppWebView,
        );
      }
    } else {
      throw 'Could not launch $url';
    }
  }

  static dynamic launchAppStoreURL(
      {String? iOSAppId, bool writeReview = false}) async {
    inAppReview.openStoreListing(appStoreId: iOSAppId);
    //LaunchReview.launch(writeReview: writeReview, iOSAppId: iOSAppId);
  }

  static dynamic navigateOnUserVerificationView(
      BuildContext context, Function onLoginSuccess) async {
    PsValueHolder psValueHolder =
        Provider.of<PsValueHolder>(context, listen: false);

    if (Utils.isLoginUserToVerifyEmpty(psValueHolder)) {
      if (Utils.isLoginUserEmpty(psValueHolder)) {
        final dynamic returnData = await Navigator.pushNamed(
          context,
          RoutePaths.login_container,
          arguments: false, //from app start = false
        );

        if (returnData != null && returnData is User) {
          final User user = returnData;
          psValueHolder = Provider.of<PsValueHolder>(context, listen: false);
          psValueHolder.loginUserId = user.userId;
        }
      } else {
        onLoginSuccess();
      }
    } else {
      Navigator.pushNamed(context, RoutePaths.user_verify_email_container,
          arguments: psValueHolder.userIdToVerify);
    }
  }

  static String sortingUserId(String loginUserId, String itemAddedUserId) {
    final int? id1 = int.tryParse(loginUserId);
    final int? id2 = int.tryParse(itemAddedUserId);
    if (id1 != null && id2 != null) {
      return id1 < id2 ? '${id1}_$id2' : '${id2}_$id1';
    }
    return loginUserId.compareTo(itemAddedUserId) < 0
        ? '${loginUserId}_$itemAddedUserId'
        : '${itemAddedUserId}_$loginUserId';
  }

  static String checkUserLoginId(PsValueHolder? psValueHolder) {
    if (psValueHolder == null ||
        psValueHolder.loginUserId == null ||
        psValueHolder.loginUserId == '') {
      return 'nologinuser';
    } else {
      return psValueHolder.loginUserId!;
    }
  }

  static bool isOwnerItem(PsValueHolder psValueHolder, Product product) {
    return psValueHolder.loginUserId == product.user?.userId;
  }

  static bool isActiveLoginUser(PsValueHolder psValueHolder, String userId) {
    return psValueHolder.loginUserId == userId;
  }

  static bool isLoginUserEmpty(PsValueHolder? psValueHolder) {
    return psValueHolder == null ||
        psValueHolder.loginUserId == null ||
        psValueHolder.loginUserId == 'nologinuser' ||
        psValueHolder.loginUserId == '';
  }

  static bool isLoginUserToVerifyEmpty(PsValueHolder? psValueHolder) {
    return psValueHolder == null ||
        psValueHolder.userIdToVerify == null ||
        psValueHolder.userIdToVerify == '';
  }

  static Widget flightShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    return DefaultTextStyle(
      style: DefaultTextStyle.of(toHeroContext).style,
      child: toHeroContext.widget,
    );
  }

  static int isAppleSignInAvailable = 0;
  static Future<void> checkAppleSignInAvailable() async {
    //final bool _isAvailable = await TheAppleSignIn.isAvailable();
    final bool _isAvailable = await SignInWithApple.isAvailable();
    isAppleSignInAvailable = _isAvailable ? 1 : 2;
  }

  // static void subscribeToTopic(bool isEnable) {
  //   if (isEnable) {
  //     if (Platform.isIOS) {
  //       FirebaseMessaging.instance.requestPermission(
  //         alert: true,
  //         announcement: false,
  //         badge: true,
  //         carPlay: false,
  //         criticalAlert: false,
  //         provisional: false,
  //         sound: true,
  //       );
  //     }

  //     FirebaseMessaging.instance.subscribeToTopic('broadcast');
  //   }
  // }

  static Future<void> saveHeaderInfoAndToken(UserProvider provider) async {
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    final String phoneId = await PlatformDeviceId.getDeviceId ?? 'Unknown Id';

    String modelName = '';
    if (Platform.isIOS) {
      final IosDeviceInfo iosDeviceInfo = await deviceInfo.iosInfo;
      // modelName = iosDeviceInfo.name ?? '' + (iosDeviceInfo.model ?? '');
      modelName = iosDeviceInfo.name + iosDeviceInfo.model;
    } else if (Platform.isAndroid) {
      // const AndroidId _androidIdPlugin = AndroidId();
      final AndroidDeviceInfo androidDeviceInfo = await deviceInfo.androidInfo;
      modelName = androidDeviceInfo.brand + androidDeviceInfo.model;
    }
    print('Device_Info $phoneId $modelName');
    final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final encrypt.Key key = encrypt.Key.fromUtf8(
        phoneId.length > 32 ? phoneId.substring(0, 32) : phoneId);
    final encrypt.IV iv = encrypt.IV.fromLength(16);
    final encrypt.Encrypter encrypter = encrypt.Encrypter(encrypt.AES(key));
    print('::: Encrypt timestamp+phoneId with phone Id :::');
    final String encrypted =
        encrypter.encrypt(timestamp + phoneId, iv: iv).base64;
    final String encryptedResult =
        encrypted.length > 15 ? encrypted.substring(0, 15) : encrypted;
    provider.psValueHolder?.deviceUniqueId = phoneId;
    provider.psValueHolder?.deviceModelName = modelName;
    provider.psValueHolder?.headerToken = encryptedResult;
    await provider.replaceDeviceInfo(phoneId, modelName, encryptedResult);
    // final String decrypted = encrypter.decrypt(encrypted, iv: iv);
    print('::: encrypted result : HeaderToken $encryptedResult');
  }

  static Future<void> saveDeviceToken(NotificationProvider notificationProvider,
      AppLocalization langProvider) async {
    final FirebaseMessaging _fcm = FirebaseMessaging.instance;
    final String? fcmToken = await _fcm.getToken();
    if (fcmToken != null) {
      await notificationProvider.replaceNotiToken(fcmToken);

      final NotiRegisterParameterHolder notiRegisterParameterHolder =
          NotiRegisterParameterHolder(
              platformName: PsConst.PLATFORM,
              deviceId: notificationProvider.psValueHolder?.deviceToken ?? '',
              loginUserId:
                  checkUserLoginId(notificationProvider.psValueHolder!));
      //print('Token Key $fcmToken');

      await notificationProvider.rawRegisterNotiToken(
          notiRegisterParameterHolder.toMap(),
          checkUserLoginId(notificationProvider.psValueHolder!),
          langProvider.currentLocale.languageCode);
    }
  }

  // static void subscribeToModelTopics(List<String?> subcatList) {
  //   if (Platform.isIOS) {
  //     FirebaseMessaging.instance.requestPermission(
  //         alert: true,
  //         announcement: false,
  //         badge: true,
  //         carPlay: false,
  //         criticalAlert: false,
  //         provisional: false,
  //         sound: true);
  //   }

  //   for (String? subCat in subcatList) {
  //     FirebaseMessaging.instance.subscribeToTopic(subCat ?? '');
  //   }
  // }

  static void unSubsribeFromModelTopics(List<String?> subcatList) {
    for (String? subCat in subcatList) {
      FirebaseMessaging.instance.unsubscribeFromTopic(subCat ?? '');
    }
  }

  static Future<void> _onSelectReviewNotification(
      BuildContext context, String payload, String? userId) async {
    showDialog<dynamic>(
        context: context,
        builder: (_) {
          return ChatNotiDialog(
              description: '$payload',
              leftButtonText: 'chat_noti__cancel'.tr,
              rightButtonText: 'chat_noti__open'.tr,
              onAgreeTap: () {
                Navigator.pushNamed(context, RoutePaths.ratingList,
                    arguments: userId);
              });
        });
  }

  static Future<void> _onSelectApprovalNotification(
      BuildContext context, String? payload) async {
    showDialog<dynamic>(
        context: context,
        builder: (_) {
          return NotiDialog(message: '$payload');
        });
  }

  static Future<void> initLocalNotifications() async {
    if (_localNotiInitialized) {
      return;
    }
    _localNotiInitialized = true;

    const AndroidInitializationSettings androidInit =
        AndroidInitializationSettings('@drawable/ic_notification');
    const DarwinInitializationSettings darwinInit =
        DarwinInitializationSettings();
    const InitializationSettings initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final String? payload = response.payload;
        if (payload == null || payload.isEmpty) {
          return;
        }
        try {
          final dynamic decoded = json.decode(payload);
          if (decoded is Map<String, dynamic>) {
            final BuildContext? navCtx = navigatorKey.currentContext;
            if (navCtx != null) {
              handleNotificationTap(navCtx, decoded, null);
            } else {
              _pendingNotificationTapPayload = decoded;
            }
          }
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        _highChannelId,
        'Dressy Notifications',
        description: 'Order updates, sales alerts, and customer messages',
        importance: Importance.high,
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    }

    final NotificationAppLaunchDetails? launchDetails =
        await _localNotifications.getNotificationAppLaunchDetails();
    if (launchDetails != null &&
        launchDetails.didNotificationLaunchApp &&
        (launchDetails.notificationResponse?.payload ?? '').isNotEmpty) {
      try {
        final dynamic decoded =
            json.decode(launchDetails.notificationResponse!.payload!);
        if (decoded is Map<String, dynamic>) {
          _pendingNotificationTapPayload = decoded;
        }
      } catch (_) {}
    }
  }

  static Future<void> _showForegroundLocalNotification(
      RemoteMessage event, String? loginUserId) async {
    try {
      await initLocalNotifications();
      final Map<String, dynamic> data = event.data;
      final String? senderId =
          (data['sender_id'] ?? data['sender_user_id'])?.toString();
      final BuildContext? ctx = navigatorKey.currentContext;
      String currentUserId = loginUserId ?? '';
      if (currentUserId.isEmpty && ctx != null) {
        final PsValueHolder vh =
            Provider.of<PsValueHolder>(ctx, listen: false);
        currentUserId = vh.loginUserId ?? '';
      }
      if (currentUserId.isNotEmpty &&
          senderId != null &&
          senderId.isNotEmpty &&
          senderId == currentUserId) {
        return;
      }

      final String? notiOrderId = data['order_id']?.toString();
      final String? notiBuyerId =
          (data['buyer_id'] ?? data['buyer_user_id'])?.toString();
      final String? notiSellerId =
          (data['seller_id'] ?? data['seller_user_id'])?.toString();
      final String? notiItemId = data['item_id']?.toString();
      final int? convId = int.tryParse((data['conversation_id'] ?? '').toString());

      final bool isActiveUnifiedConv = activeConversationId != null &&
          convId != null &&
          convId > 0 &&
          convId == activeConversationId;
      final bool isSameOrder = notiOrderId != null &&
          notiOrderId.isNotEmpty &&
          notiOrderId == activeChatOrderId;
      final bool isSameChat = notiBuyerId != null &&
          notiSellerId != null &&
          notiBuyerId == activeChatBuyerId &&
          notiSellerId == activeChatSellerId &&
          (notiItemId == null ||
              activeChatItemId == null ||
              notiItemId == activeChatItemId);

      if (isActiveUnifiedConv || (isReachChatView && (isSameOrder || isSameChat))) {
        return;
      }

      final String title = (event.notification?.title ??
              data['title'] ??
              data['sender_name'] ??
              'Dressy')
          .toString();
      final String body = (event.notification?.body ??
              data['message'] ??
              data['body'] ??
              '')
          .toString();
      if (body.trim().isEmpty) {
        return;
      }

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        _highChannelId,
        'Dressy Notifications',
        channelDescription: 'Order updates, sales alerts, and customer messages',
        icon: '@drawable/ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        color: Color(0xFFED7768),
        importance: Importance.high,
        priority: Priority.high,
      );
      const DarwinNotificationDetails darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      final int notiId =
          DateTime.now().millisecondsSinceEpoch.remainder(100000);
      await _localNotifications.show(
        id: notiId,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: androidDetails,
          iOS: darwinDetails,
        ),
        payload: json.encode(data),
      );
    } catch (e) {
      psPrint('showForegroundLocalNotification error: $e');
    }
  }

  static void fcmConfigure(BuildContext context, FirebaseMessaging _fcm,
      String? loginUserId, Function onMessageReceived) {
    _latestOnMessageReceived = onMessageReceived;
    initLocalNotifications();

    if (_pendingNotificationTapPayload != null) {
      final Map<String, dynamic> pending = _pendingNotificationTapPayload!;
      _pendingNotificationTapPayload = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        handleNotificationTap(
            navigatorKey.currentContext ?? context, pending, loginUserId);
      });
    }

    if (_fcmListenersAttached) {
      return;
    }
    _fcmListenersAttached = true;

    _fcm.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
    // On Init (terminated app opened from notification)
    FirebaseMessaging.instance
        .getInitialMessage()
        .then((RemoteMessage? event) async {
      if (event != null) {
        final Map<String, dynamic> message = event.data;
        final String notiMessage = _parseNotiMessage(message)!;
        await PsSharedPreferences.instance.replaceNotiMessage(notiMessage);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          handleNotificationTap(
              navigatorKey.currentContext ?? context, message, loginUserId);
        });
      }
      _latestOnMessageReceived?.call();
    });
    // On Foreground Message (show rich heads-up local notification instead of hijacking UI)
    FirebaseMessaging.onMessage.listen((RemoteMessage event) async {
      final Map<String, dynamic> message = event.data;
      final String notiMessage = _parseNotiMessage(message)!;
      await _showForegroundLocalNotification(event, loginUserId);
      await PsSharedPreferences.instance.replaceNotiMessage(notiMessage);
      inboxRefreshNotifier.value++;
      _latestOnMessageReceived?.call();
    });
    // On Background / Resumed Tap
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage event) async {
      final Map<String, dynamic> message = event.data;
      final String notiMessage = _parseNotiMessage(message)!;
      await PsSharedPreferences.instance.replaceNotiMessage(notiMessage);
      await handleNotificationTap(
          navigatorKey.currentContext ?? context, message, loginUserId);
      _latestOnMessageReceived?.call();
    });
    // Background isolate handler
    FirebaseMessaging.onBackgroundMessage(myBackgroundMessageHandler);
  }

  static Future<dynamic> myBackgroundMessageHandler(RemoteMessage event) async {
    final Map<String, dynamic> message = event.data;
    await Firebase.initializeApp();

    print('onBackgroundMessage: $message');
    final String notiMessage = _parseNotiMessage(message)!;

    // Utils.takeDataFromNoti(context, message, loginUserId);

    await PsSharedPreferences.instance.replaceNotiMessage(
      notiMessage,
    );
  }

  static String? _parseNotiMessage(Map<String, dynamic> message) {
    final dynamic data = message['notification'] ?? message;
    String notiMessage = '';
    if (Platform.isAndroid) {
      notiMessage = (data['message'] ?? data['body'] ?? '').toString();
    } else if (Platform.isIOS) {
      notiMessage = (data['message'] ?? data['body'] ?? '').toString();
    }
    return notiMessage;
  }

  static Future<void> handleNotificationTap(BuildContext? context,
      Map<String, dynamic> message, String? loginUserId) async {
    final BuildContext? navContext = navigatorKey.currentContext ?? context;
    if (navContext == null || !navContext.mounted) {
      return;
    }

    final PsValueHolder psValueHolder =
        Provider.of<PsValueHolder>(navContext, listen: false);
    final dynamic data = message['notification'] ?? message;

    final String? chabitType = (message['type'] ?? data['type'])?.toString();
    final String? chabitFlag = (message['flag'] ?? data['flag'])?.toString();
    if (chabitType == 'chabit_chat' || chabitFlag == 'chabit_chat') {
      final int? threadId = int.tryParse(
          (message['thread_id'] ?? data['thread_id'] ?? '').toString());
      if (!Utils.isLoginUserEmpty(psValueHolder)) {
        await Navigator.pushNamed(navContext, RoutePaths.chabitChat,
            arguments: threadId);
      } else {
        Utils.navigateOnUserVerificationView(navContext, () async {
          await Navigator.pushNamed(navContext, RoutePaths.chabitChat,
              arguments: threadId);
        });
      }
      return;
    }

    final String currentUserId =
        (loginUserId != null && loginUserId.isNotEmpty)
            ? loginUserId
            : (psValueHolder.loginUserId ?? '');

    final String? notiOrderId = (message['order_id'] ?? data['order_id'])?.toString();
    final String? notiBuyerId = (message['buyer_id'] ??
            message['buyer_user_id'] ??
            data['buyer_id'] ??
            data['buyer_user_id'])
        ?.toString();
    final String? notiSellerId = (message['seller_id'] ??
            message['seller_user_id'] ??
            data['seller_id'] ??
            data['seller_user_id'])
        ?.toString();
    final String? notiItemId = (message['item_id'] ?? data['item_id'])?.toString();
    final String? effectiveFlag = (message['flag'] ?? data['flag'])?.toString();
    final int? convId = int.tryParse(
        (message['conversation_id'] ?? data['conversation_id'] ?? '')
            .toString());
    final String payloadType =
        (message['type'] ?? data['type'] ?? '').toString().toLowerCase();
    final String msgType =
        (message['message_type'] ?? data['message_type'] ?? '')
            .toString()
            .toLowerCase();
    final bool isVendorNoti =
        (message['is_vendor_notification'] ?? data['is_vendor_notification'])
                ?.toString() ==
            '1';

    final bool isChatPayload = payloadType == 'chat_message' ||
        msgType == 'text' ||
        msgType == 'image';
    if (payloadType == 'admin_new_order' ||
        effectiveFlag == 'admin_new_order') {
      await Navigator.pushNamed(
        navContext,
        RoutePaths.mobileAdminDashboard,
        arguments: <String, dynamic>{'initialTab': 0},
      );
      return;
    }
    if (isChatPayload) {
      if (convId != null && convId > 0) {
        final bool asDressySupport =
            (message['as_dressy_support'] ?? data['as_dressy_support'])
                    ?.toString() ==
                '1';
        await Navigator.push<void>(
          navContext,
          MaterialPageRoute<void>(
            builder: (_) => DressyThreadView(
              conversationId: convId,
              actingAsDressy: asDressySupport,
            ),
          ),
        );
        return;
      }
      if (notiBuyerId != null &&
          notiBuyerId.isNotEmpty &&
          notiSellerId != null &&
          notiSellerId.isNotEmpty) {
        _navigateToChat(
          navContext,
          notiSellerId,
          notiBuyerId,
          (message['sender_name'] ?? data['sender_name'])?.toString(),
          (message['sender_profile_photo'] ?? data['sender_profile_photo'])
              ?.toString(),
          notiItemId,
          (message['action'] ?? data['action'])?.toString(),
          currentUserId,
        );
        return;
      }
    }

    if (notiOrderId != null && notiOrderId.isNotEmpty) {
      final bool openSeller = payloadType == 'order_sale' ||
          isVendorNoti ||
          (notiSellerId != null &&
              notiSellerId.isNotEmpty &&
              notiSellerId == currentUserId &&
              notiBuyerId != currentUserId);
      await Navigator.pushNamed(
        navContext,
        openSeller ? RoutePaths.sellerOrderDetail : RoutePaths.orderDetail,
        arguments: <String, dynamic>{'orderId': notiOrderId},
      );
      return;
    }

    if (convId != null && convId > 0) {
      await Navigator.push<void>(
        navContext,
        MaterialPageRoute<void>(
          builder: (_) => DressyThreadView(conversationId: convId),
        ),
      );
      return;
    }

    if ((effectiveFlag == 'follow' || effectiveFlag == 'new_item') &&
        notiItemId != null &&
        notiItemId.isNotEmpty) {
      await Navigator.pushNamed(
        navContext,
        RoutePaths.productDetail,
        arguments: ProductDetailIntentHolder(
          productId: notiItemId,
          heroTagImage: '',
          heroTagTitle: '',
        ),
      );
      return;
    }
    if (effectiveFlag == 'wallet') {
      await Navigator.pushNamed(navContext, RoutePaths.wallet);
      return;
    }
    if (effectiveFlag == 'review') {
      final String rating = (message['rating'] ?? data['rating'] ?? '5').toString();
      final String notiMessage =
          (message['message'] ?? data['body'] ?? data['message'] ?? '').toString();
      final String ratingMessage = 'noti_message__text1'.tr +
          rating.split('.')[0] +
          'noti_message__text2'.tr +
          '\n"' +
          notiMessage +
          '"';
      await _onSelectReviewNotification(navContext, ratingMessage, currentUserId);
      return;
    }
    if (effectiveFlag == 'broadcast' || effectiveFlag == 'subscribe') {
      await Navigator.pushNamed(navContext, RoutePaths.notiList);
      return;
    }
    if (effectiveFlag == 'chat' &&
        notiSellerId != null &&
        notiSellerId.isNotEmpty &&
        notiBuyerId != null &&
        notiBuyerId.isNotEmpty) {
      _navigateToChat(
        navContext,
        notiSellerId,
        notiBuyerId,
        (message['sender_name'] ?? data['sender_name'])?.toString(),
        (message['sender_profile_photo'] ?? data['sender_profile_photo'])
            ?.toString(),
        notiItemId,
        (message['action'] ?? data['action'])?.toString(),
        currentUserId,
      );
      return;
    }

    final String notiMessage =
        (message['message'] ?? data['body'] ?? data['message'] ?? '').toString();
    if (notiMessage.isNotEmpty) {
      await _onSelectApprovalNotification(navContext, notiMessage);
    } else {
      await Navigator.pushNamed(navContext, RoutePaths.notiList);
    }
  }

  static dynamic takeDataFromNoti(
      BuildContext context, Map<String, dynamic> message, String? loginUserId) {
    return handleNotificationTap(context, message, loginUserId);
  }

  static void _navigateToChat(
      BuildContext context,
      String? sellerId,
      String? buyerId,
      String? senderName,
      String? senderProfilePhoto,
      String? itemId,
      String? action,
      String? loginUserId) {
    if (loginUserId == buyerId) {
      Navigator.pushNamed(context, RoutePaths.chatView,
          arguments: ChatHistoryIntentHolder(
              chatFlag: PsConst.CHAT_FROM_SELLER,
              itemId: itemId,
              buyerUserId: buyerId,
              sellerUserId: sellerId,
              userName: senderName,
              userCoverPhoto: senderProfilePhoto));
    } else {
      Navigator.pushNamed(context, RoutePaths.chatView,
          arguments: ChatHistoryIntentHolder(
              chatFlag: PsConst.CHAT_FROM_BUYER,
              itemId: itemId,
              buyerUserId: buyerId,
              sellerUserId: sellerId,
              userName: senderName,
              userCoverPhoto: senderProfilePhoto));
    }
  }

  static Future<void> launchMaps(String lat, String lng) async {
    final String googleUrl =
        'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
    final String appleUrl = 'https://maps.apple.com/?sll=$lat,$lng';
    if (await canLaunchUrl(Uri.parse(googleUrl))) {
      print('launching com googleUrl');
      await launchUrl(Uri.parse(googleUrl));
    } else if (await canLaunchUrl(Uri.parse(appleUrl))) {
      print('launching apple url');
      await launchUrl(Uri.parse(appleUrl));
    } else {
      throw 'Could not launch url';
    }
  }

  static Future<void> linkifyLinkOpen(LinkableElement link) async {
    if (await canLaunchUrl(Uri.parse(link.url))) {
      await launchUrl(Uri.parse(link.url));
    } else {
      throw 'Could not launch $link';
    }
  }

  static bool showUI(String? valueHolderData) {
    return valueHolderData == PsConst.ONE;
  }

  static String getMilesFromKilometer(String kmValue) {
    final double _km = double.parse(kmValue);
    return (_km * 0.621371).toStringAsFixed(3);
  }

  static void printLog(Object? object, {bool important = false}) {
    if (PsConfig.showLog & important)
      // red
      print('\u001b[31m $object \u001b[0m');
    else
      // green
      print('\u001b[32m $object \u001b[0m');
  }

  static Future<DataConfiguration> getDataConfiguration() async {
    DataConfiguration? dataConfiguration;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    late DataSourceType type = DataSourceType.SERVER_DIRECT;
    final String? _dataConfigurationDataSourceType =
        prefs.getString(PsConst.VALUE_HOLDER__DATA_SOURCE_TYPE) ?? '';
    final int? _dataConfigurationDay =
        prefs.getInt(PsConst.VALUE_HOLDER__DATA_CONFIGURATION_DAY) ?? 0;
    if (_dataConfigurationDataSourceType == 'FULL_CACHE') {
      type = DataSourceType.FULL_CACHE;
    }
    // dataConfiguration = PsConfig.defaultDataConfig;
    if (_dataConfigurationDataSourceType != '' && _dataConfigurationDay != 0) {
      dataConfiguration = DataConfiguration(
          dataSourceType: type,
          storePeriod: Duration(days: _dataConfigurationDay!));
    } else {
      dataConfiguration = DataConfiguration(
          dataSourceType: DataSourceType.FULL_CACHE,
          storePeriod: const Duration(days: 1));
    }
    return dataConfiguration;
  }

  static bool showBottomNavigationBar(int? currentIndex) {
    return currentIndex ==
            PsConst.REQUEST_CODE__DASHBOARD_USER_PROFILE_FRAGMENT ||
        currentIndex ==
            PsConst
                .REQUEST_CODE__DASHBOARD_ITEM_UPLOAD_FRAGMENT || //go to profile
        currentIndex ==
            PsConst
                .REQUEST_CODE__DASHBOARD_FORGOT_PASSWORD_FRAGMENT || //go to forgot password
        currentIndex ==
            PsConst
                .REQUEST_CODE__DASHBOARD_REGISTER_FRAGMENT || //go to register
        currentIndex ==
            PsConst
                .REQUEST_CODE__DASHBOARD_VERIFY_EMAIL_FRAGMENT || //go to email verify
        currentIndex == PsConst.REQUEST_CODE__DASHBOARD_SEARCH_FRAGMENT ||
        currentIndex == PsConst.REQUEST_CODE__DASHBOARD_MESSAGE_FRAGMENT ||
        currentIndex == PsConst.REQUEST_CODE__MENU_FAVOURITE_FRAGMENT ||
        currentIndex == PsConst.REQUEST_CODE__DASHBOARD_LOGIN_FRAGMENT ||
        currentIndex == PsConst.REQUEST_CODE__DASHBOARD_PHONE_SIGNIN_FRAGMENT ||
        currentIndex == PsConst.REQUEST_CODE__DASHBOARD_PHONE_VERIFY_FRAGMENT;
  }

  ///
  /// Check Current Index for Dashboard Fragment
  ///
  static bool showHomeDashboardView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_HOME_FRAGMENT;

  static bool showOrderListView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_ORDERS_FRAGMENT;

  static bool showBlogView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_BLOG_FRAGMENT ||
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_BLOG_FRAGMENT;

  static bool showShoppingCartView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_SHOPPING_CART_FRAGMENT;

  static bool showActivityLogView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_ACTIVITY_LOG_FRAGMENT;

  static bool showContactUs(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_CONTACT_US_FRAGMENT;

  static bool showSetting(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_SETTING_FRAGMENT;

  static bool showLoginWidget(int? currentIndex, PsValueHolder psValueHolder) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_LOGIN_FRAGMENT ||
      currentIndex == PsConst.REQUEST_CODE__MENU_LOGIN_FRAGMENT ||
      ((currentIndex == PsConst.REQUEST_CODE__DASHBOARD_MESSAGE_FRAGMENT ||
              currentIndex ==
                  PsConst.REQUEST_CODE__DASHBOARD_ITEM_UPLOAD_FRAGMENT ||
              currentIndex == PsConst.REQUEST_CODE__MENU_FAVOURITE_FRAGMENT) &&
          isLoginUserEmpty(psValueHolder)) ||
      ((currentIndex ==
                  PsConst.REQUEST_CODE__DASHBOARD_SELECT_WHICH_USER_FRAGMENT ||
              currentIndex ==
                  PsConst.REQUEST_CODE__MENU_SELECT_WHICH_USER_FRAGMENT) &&
          isLoginUserToVerifyEmpty(psValueHolder) &&
          isLoginUserEmpty(psValueHolder));

  static bool showVerifyEmailWidget(
          int? currentIndex, PsValueHolder psValueHolder) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_VERIFY_EMAIL_FRAGMENT ||
      currentIndex == PsConst.REQUEST_CODE__MENU_VERIFY_EMAIL_FRAGMENT ||
      ((currentIndex ==
                  PsConst.REQUEST_CODE__DASHBOARD_SELECT_WHICH_USER_FRAGMENT ||
              currentIndex ==
                  PsConst.REQUEST_CODE__MENU_SELECT_WHICH_USER_FRAGMENT) &&
          !isLoginUserToVerifyEmpty(psValueHolder));

  static bool showVerifyForgotPasswordWidget(
          int? currentIndex, PsValueHolder psValueHolder) =>
      currentIndex ==
          PsConst.REQUEST_CODE__DASHBOARD_VERIFY_FORGOT_PASSWORD_FRAGMENT ||
      currentIndex ==
          PsConst.REQUEST_CODE__MENU_VERIFY_FORGOT_PASSWORD_FRAGMENT ||
      ((currentIndex ==
                  PsConst.REQUEST_CODE__DASHBOARD_SELECT_WHICH_USER_FRAGMENT ||
              currentIndex ==
                  PsConst.REQUEST_CODE__MENU_SELECT_WHICH_USER_FRAGMENT) &&
          !isLoginUserToVerifyEmpty(psValueHolder));

  static bool showUpdateForgotPasswordWidget(
          int? currentIndex, PsValueHolder psValueHolder) =>
      currentIndex ==
          PsConst.REQUEST_CODE__DASHBOARD_UPDATE_FORGOT_PASSWORD_FRAGMENT ||
      currentIndex ==
          PsConst.REQUEST_CODE__MENU_UPDATE_FORGOT_PASSWORD_FRAGMENT ||
      ((currentIndex ==
                  PsConst.REQUEST_CODE__DASHBOARD_SELECT_WHICH_USER_FRAGMENT ||
              currentIndex ==
                  PsConst.REQUEST_CODE__MENU_SELECT_WHICH_USER_FRAGMENT) &&
          !isLoginUserToVerifyEmpty(psValueHolder));

  static bool showProfileView(int? currentIndex, PsValueHolder psValueHolder) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_USER_PROFILE_FRAGMENT ||
      currentIndex == PsConst.REQUEST_CODE__MENU_USER_PROFILE_FRAGMENT ||
      ((currentIndex ==
                  PsConst.REQUEST_CODE__DASHBOARD_SELECT_WHICH_USER_FRAGMENT ||
              currentIndex ==
                  PsConst.REQUEST_CODE__MENU_SELECT_WHICH_USER_FRAGMENT) &&
          isLoginUserToVerifyEmpty(psValueHolder) &&
          !isLoginUserEmpty(psValueHolder));

  static bool showChatListView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_MESSAGE_FRAGMENT;

  static bool showSetUserNameAndPasswordView(int? currentIndex) =>
      currentIndex ==
          PsConst.REQUEST_CODE__MENU_SET_USER_NAME_AND_PASSWORD_FRAGMENT ||
      currentIndex ==
          PsConst.REQUEST_CODE__DASHBOARD_SET_USER_NAME_AND_PASSWORD_FRAGMENT;

  static bool showPhoneSigInView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_PHONE_SIGNIN_FRAGMENT ||
      currentIndex == PsConst.REQUEST_CODE__MENU_PHONE_SIGNIN_FRAGMENT;

  static bool showVerifyPhoneWidget(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_PHONE_VERIFY_FRAGMENT ||
      currentIndex == PsConst.REQUEST_CODE__MENU_PHONE_VERIFY_FRAGMENT;

  static bool showPopularProductView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_TRENDING_PRODUCT_FRAGMENT;

  static bool showFeaturedProductView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_FEATURED_PRODUCT_FRAGMENT;

  static bool showNotificationsView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_NOTIFICATIONS_FRAGMENT;

  static bool showForgotPasswordView(int? currentIndex) =>
      currentIndex ==
          PsConst.REQUEST_CODE__DASHBOARD_FORGOT_PASSWORD_FRAGMENT ||
      currentIndex == PsConst.REQUEST_CODE__MENU_FORGOT_PASSWORD_FRAGMENT;

  static bool showRegisterView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_REGISTER_FRAGMENT ||
      currentIndex == PsConst.REQUEST_CODE__MENU_REGISTER_FRAGMENT;

  static bool showCategoryView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_CATEGORY_FRAGMENT;

  static bool showItemUploadView(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_ITEM_UPLOAD_FRAGMENT;

  static bool showFavoriteProduct(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_FAVOURITE_FRAGMENT;

  static bool showCategory(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_CATEGORY_FRAGMENT;

  static bool showNoti(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__DASHBOARD_NOTI_FRAGMENT;

  static bool showOfferList(int? currentIndex) =>
      currentIndex == PsConst.REQUEST_CODE__MENU_OFFER_FRAGMENT;

  /// Theme
  static void replaceMobileThemeComponent(MobileTheme mobileTheme) {
    final List<ThemeScreen> screens =
        mobileTheme.themeInfo?.screens ?? <ThemeScreen>[];

    if (screens.isEmpty || screens == null) {
      PsConfig.homeWidgetList = PsConfig.defaultHomeWidgetList;
    } else {
      restartTheme();

      for (ThemeScreen screen in screens) {
        if (screen.id == PsConfig.mobile_dashboard_screen) {
          final List<ThemeComponent> components =
              screen.components ?? <ThemeComponent>[];
          if (components.isNotEmpty) {
            for (ThemeComponent component in components) {
              if (component.attributes?.isShow == PsConst.ONE) {
                if (component.id == PsConfig.category_horizontal_list_component ||
                    component.id == PsConfig.recent_item_horizontal_list_component ||
                    component.id == PsConfig.popular_item_horizontal_list_component) {
                  continue;
                }
                PsConfig.homeWidgetList.add(component.id!);
              }
            }
          }
        }
      }
    }
  }

  static void restartTheme() {
    PsConfig.homeWidgetList = <String>[];
  }

  /////--------------------------start Of WIDGET PROVDER DYNAMIC FUNCTION---------------------------------->
  static WidgetProviderDynamic psWidgetToProvider(List<String> widgetList) {
    final Map<String, Map<String, List<String>>> providerWidgetMap =
        <String, Map<String, List<String>>>{
      'Category': <String, List<String>>{
        PsConfig.category_horizontal_list_component: <String>[
          PsProviderConst.init_category_provider,
          // PsProviderConst.init_search_product_provider
        ],
        PsWidgetConst.category_vertical_list: <String>[
          PsProviderConst.init_category_provider
        ],
      },
      'Blog': <String, List<String>>{
        PsWidgetConst.blog_detail: <String>[PsProviderConst.init_blog_provider],
        PsConfig.blog_product_slider_component: <String>[
          PsProviderConst.init_blog_provider
        ],
      },
      'User': <String, List<String>>{
        PsWidgetConst.profile_detail: <String>[
          PsProviderConst.init_user_provider
        ],
        PsConfig.vendor_card_component: <String>[
          PsProviderConst.init_vendor_user_provider
        ],
        PsWidgetConst.profile_vendor_application_card: <String>[
          PsProviderConst.init_vendor_user_provider
        ],
        PsWidgetConst.profile_my_vendor: <String>[
          PsProviderConst.init_vendor_user_provider,
        ],
        // PsWidgetConst.vendor_subscription_plan:<String>[
        //     PsProviderConst.init_vendor_subscription_plan,
        // ],

        PsConfig.top_seller_horizontal_list_component: <String>[
          PsProviderConst.init_top_seller_provider,
          PsProviderConst.init_user_provider
        ],
      },
      'Product': <String, List<String>>{
        PsConfig.feature_item_horizontal_list_component: <String>[
          PsProviderConst.init_paid_ad_product_provider
        ],
        PsConfig.nearest_item_horizontal_list_component: <String>[
          PsProviderConst.init_nearest_product_provider
        ],
        PsConfig.discount_item_horizontal_list_component: <String>[
          PsProviderConst.init_discount_product_provider
        ],
        PsConfig.popular_item_horizontal_list_component: <String>[
          PsProviderConst.init_popular_product_provider
        ],
        PsConfig.followers_item_horizontal_list_component: <String>[
          PsProviderConst.init_item_list_from_followers_provider
        ],
        PsConfig.recent_item_horizontal_list_component: <String>[
          PsProviderConst.init_recent_product_provider
        ],
        PsConfig.item_vertical_list_nav_component: <String>[
          PsProviderConst.init_search_product_provider
        ],
        PsConfig.item_vertical_list_component: <String>[
          PsProviderConst.init_search_product_provider
        ],        
        // PsConfig.vendor_card_component: <String>[
        //   PsProviderConst.init_recent_product_provider
        // ],
        PsConfig.search_header: <String>[
          PsProviderConst.init_recent_product_provider,
          PsProviderConst.init_category_provider
        ],
        PsWidgetConst.profile_detail: <String>[
          PsProviderConst.init_user_provider
        ],
        PsWidgetConst.product_vendor_info_tile: <String>[
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.product_expandable_appbar: <String>[
          PsProviderConst.init_item_detail_provider,
          PsProviderConst.init_user_provider,
          PsProviderConst.init_history_provider,
          PsProviderConst.init_appinfo_provider,
          PsProviderConst.init_mark_soldout_item_provider,
          PsProviderConst.init_touch_count_provider,
          PsProviderConst.init_favourite_item_provider,
        ],
        PsWidgetConst.product_title_with_edit_favorite: <String>[
          PsProviderConst.init_item_detail_provider,
          PsProviderConst.init_appinfo_provider,
          PsProviderConst.init_favourite_item_provider,
        ],
        PsWidgetConst.product_title: <String>[
          PsProviderConst.init_item_detail_provider,
        ],
        PsWidgetConst.product_price: <String>[
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.product_location: <String>[
          PsProviderConst.init_item_entry_provider,
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.product_location_with_price: <String>[
          PsProviderConst.init_item_entry_provider,
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.product_description: <String>[
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.product_map: <String>[
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.product_details_info: <String>[
          PsProviderConst.init_item_entry_provider
        ],
        PsWidgetConst.product_icon_and_customfiled_info: <String>[
          PsProviderConst.init_item_entry_provider
        ],
        PsWidgetConst.product_custom_details_info: <String>[
          PsProviderConst.init_item_entry_provider
        ],
        PsWidgetConst.product_custom_facilities_widget: <String>[
          PsProviderConst.init_item_entry_provider
        ],
        PsWidgetConst.product_custom_amenities_widget: <String>[
          PsProviderConst.init_item_entry_provider
        ],
        PsWidgetConst.product_specification_widget: <String>[
          PsProviderConst.init_item_entry_provider
        ],
        PsWidgetConst.product_safety_tips_tile: <String>[
          PsProviderConst.init_about_us_provider
        ],
        PsWidgetConst.product_terms_and_condition: <String>[
          PsProviderConst.init_about_us_provider
        ],
        PsWidgetConst.product_faq_tile: <String>[
          PsProviderConst.init_about_us_provider
        ],
        PsWidgetConst.product_statistic_tile: <String>[
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.product_contact_list: <String>[
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.product_seller_info_tile: <String>[
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.product_give_rating: <String>[
          PsProviderConst.init_item_detail_provider
        ],
        PsWidgetConst.related_product_list: <String>[
          PsProviderConst.init_item_detail_provider,
          PsProviderConst.init_related_product_provider,
        ],
        PsWidgetConst.paid_product_list: <String>[
          PsProviderConst.init_paid_ad_item_provider
        ],
        PsWidgetConst.active_product_list: <String>[
          PsProviderConst.init_added_item_provider
        ],
        PsWidgetConst.pending_product_list_widget: <String>[
          PsProviderConst.init_pending_product_provider
        ],
        PsWidgetConst.soldout_product_list: <String>[
          PsProviderConst.init_soldout_item_provider
        ],
        PsWidgetConst.rejected_listing_data: <String>[
          PsProviderConst.init_rejected_product_provider
        ],
        PsWidgetConst.disabled_listing_data: <String>[
          PsProviderConst.init_disabled_product_provider
        ],
        PsWidgetConst.filter_nav_items: <String>[
          PsProviderConst.init_search_product_provider
        ],
        PsWidgetConst.filter_item_list_view: <String>[
          PsProviderConst.init_search_product_provider
        ],
        PsWidgetConst.filter_item_nearest_list_view: <String>[
          PsProviderConst.init_search_nearest_product_provider
        ],
      },
    };
    late List<String> _providerList = <String>[];

    for (String i in widgetList) {
      for (String outerKey in providerWidgetMap.keys) {
        if (providerWidgetMap[outerKey]?[i] != null)
          _providerList.addAll(providerWidgetMap[outerKey]![i]!);
      }
    }
    _providerList = _providerList.toSet().toList();
    return WidgetProviderDynamic(
        providerList: _providerList, widgetList: widgetList);
  }
  /////--------------------------End Of WIDGET PROVDER DYNAMIC FUNCTION---------------------------------->

  ///
  ///End
  ///
}
