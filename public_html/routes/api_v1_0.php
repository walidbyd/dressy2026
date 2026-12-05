<?php

use App\Http\Controllers\CustomLoginController;
use Illuminate\Support\Facades\Route;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\AppInfo\AppInfoApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Authorization\PushNotificationTokenApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Category\CategoryApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Category\SubcategoryApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Configuration\ColorApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Configuration\PhoneCountryCodeApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Favourite\FavouriteApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Financial\ItemCurrencyApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Financial\PackageInAppPurchaseSettingApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Image\ImageApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Information\AboutApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Information\BlogApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Item\ComplaintItemApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Item\ItemApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Item\ItemImageApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Item\ItemVideoApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Item\PackageBoughtTransactionApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Item\PaidItemApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Localization\MobileLanguageApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Localization\MobileLanguageStringApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Location\LocationCityApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Location\LocationTownshipApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Notification\ChatApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Notification\FirebaseCloudMessagingApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Notification\PushNotificationMessageApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\PushNotificationReadUser\PushNotificationReadUserApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\SearchHistory\SearchHistoryApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\SubCatSubscribe\SubCatSubscribeApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Support\ContactUsMessageApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Table\TableApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Touch\TouchApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\User\BlockUserApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\User\BlueMarkUserApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\User\FollowUserApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\User\RatingApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\User\UserApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Vendor\VendorApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Vendor\VendorApplicationApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Vendor\VendorInfoApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Vendor\VendorSubscriptionPlanBoughtTransactionApiController;
use Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Vendor\VendorSubscriptionPlanSettingApiController;
use Modules\Payment\Http\Controllers\Backend\Rests\App\V1_0\OfflinePaymentSetting\OfflinePaymentSettingApiController;
use Modules\StoreFront\VendorPanel\Http\Controllers\Backend\Rests\App\V1_0\Cart\CartApiController;
use Modules\StoreFront\VendorPanel\Http\Controllers\Backend\Rests\App\V1_0\Order\OrderApiController;
use Modules\StoreFront\VendorPanel\Http\Controllers\Backend\Rests\App\V1_0\ShippingAndBilling\ShippingAndBillingApiController;
use Modules\StoreFront\VendorPanel\Http\Controllers\Backend\Rests\App\V1_0\UserAddress\UserAddressApiController;
use Modules\StoreFront\VendorPanel\Http\Controllers\Backend\Rests\App\V1_0\VendorItem\VendorItemBoughtTransactionApiController;
use Modules\Theme\Http\Controllers\Backend\Rests\App\V1_0\Theme\ThemeApiController;
use Modules\Theme\Http\Controllers\Backend\Rests\App\V1_0\Theme\ThemeInfoApiController;

/*
|--------------------------------------------------------------------------
| API Routes
|--------------------------------------------------------------------------
|
| Here is where you can register API routes for your application. These
| routes are loaded by the RouteServiceProvider within a group which
| is assigned the "api" middleware group. Enjoy building your API!
|
*/

// this api include token and policy layer testing
Route::middleware(['auth:sanctum', 'isUserAndDeliboyMobileToken', 'checkAuthUserForApi'])->name('api.')->group(function () {
    // Route::apiResource('/sub-category', SubcategoryApiController::class, array("as" => "api"));
    Route::get('/token', [SubcategoryApiController::class, 'token']);
    // this apiResource route will support for SubcategoryApiController => index, store, show, update, destroy - KZL test
});

// with laravel jebstream token
Route::middleware(['auth:sanctum', 'isUserMobileToken', 'checkAuthUserForApi'])->name('api.')->group(function () {

    // ItemApiController
    Route::prefix('product')->controller(ItemApiController::class)->group(function () {
        Route::get('/create', 'create');
        Route::get('/get_product', 'get');
        Route::get('/get_related', 'getRelatedTrending');
        Route::post('search', 'search');
        Route::post('/delete_item', 'delete');
        Route::post('/sold_out_item_detail', 'soldOutFromItemDetail');
        Route::post('/item_status_change', 'statusChangeFromApi');
        Route::post('/republish', 'republishFromApi');
        Route::post('/all_search', 'allSearch');

        // Custom Field
        Route::get('/customize-header/{core_keys_id}/customize-details', 'customizeDetails');
        Route::get('/ui-types/for-customize-details', 'customizeHeadersForCustomizeDetails');

    });
    // Item Image and Icon
    Route::prefix('product')->controller(ItemImageApiController::class)->group(function () {
        Route::post('/cover/upload', 'coverUpload');
        Route::post('/icon/upload', 'iconUpload');
        Route::post('/delete_image', 'destroyImage');
        Route::post('reorder_images', 'reorderImages');
        Route::get('/gallery_list', 'getGalleryList');
    });
    // Item Video
    Route::prefix('product')->controller(ItemVideoApiController::class)->group(function () {
        Route::post('/video/upload', 'videoUpload');
        Route::post('/video/upload_v2', 'videoUploadV2');
        Route::post('/delete_video_and_icon', 'destroyVideo');
    });
    Route::apiResource('product', ItemApiController::class, ['as' => 'api']);

    // category api
    Route::prefix('category')->controller(CategoryApiController::class)->group(function () {
        Route::post('/search', 'search');
    });

    // location city api
    Route::prefix('location-city')->controller(LocationCityApiController::class)->group(function () {
        Route::post('/search', 'search');
    });

    // location township api
    Route::prefix('location-township')->controller(LocationTownshipApiController::class)->group(function () {
        Route::post('/search', 'search');
    });

    // rating api
    Route::prefix('rating')->controller(RatingApiController::class)->group(function () {
        Route::post('/', 'rating');
        Route::post('/search', 'search');
    });

    // blog api
    Route::prefix('blog')->controller(BlogApiController::class)->group(function () {
        Route::post('/search', 'search');
        Route::get('/detail', 'detail');
    });

    // contact us message api
    Route::prefix('contact')->controller(ContactUsMessageApiController::class)->group(function () {
        Route::post('/', 'contact');
        Route::get('/get_in_touch', 'getInTouchForContact');
    });

    // currency api controller
    Route::apiResource('/currency', ItemCurrencyApiController::class, ['as' => 'api']);

    // image api controller
    Route::apiResource('image', ImageApiController::class, ['as' => 'api']);

    // block api controller
    Route::prefix('block')->controller(BlockUserApiController::class)->group(function () {
        Route::post('/block_user', 'blockUser');
        Route::post('/unblock_user', 'unblockUser');
        Route::get('/get_blocked_user_by_loginuser', 'getBlockedUser');
    });
    Route::apiResource('/block', BlockUserApiController::class, ['as' => 'api']);

    // paid item api
    Route::prefix('paid_item')->controller(PaidItemApiController::class)->group(function () {
        Route::post('/destroy', 'destroy');
        Route::get('/get_purchased_history', 'getPurchasedHistory');
    });
    Route::apiResource('/paid_item', PaidItemApiController::class, ['as' => 'api']);

    Route::prefix('flutterwave')->controller(PaidItemApiController::class)->group(function () {
        Route::get('verify_transaction', 'verifyTransaction');
    });

    // package api
    Route::prefix('package_bought')->controller(PackageBoughtTransactionApiController::class)->group(function () {
        Route::post('/search', 'search');
        Route::post('/destroy', 'destroy');
    });
    Route::apiResource('/package_bought', PackageBoughtTransactionApiController::class, ['as' => 'api']);

    // vendor subscription plan bought api
    Route::apiResource('/vendor_subscription_bought', VendorSubscriptionPlanBoughtTransactionApiController::class, ['as' => 'api']);

    // Paypal api
    Route::prefix('paypal')->controller(PaidItemApiController::class)->group(function () {
        Route::get('/token', 'token');
    });

    // offline Payment api
    Route::prefix('offline_payment')->controller(OfflinePaymentSettingApiController::class)->group(function () {
        Route::get('/', 'index');
    });

    // complaint item api
    Route::apiResource('/complaint_item', ComplaintItemApiController::class, ['as' => 'api']);

    // Package IAP api
    Route::prefix('package_in_app_purchase')->controller(PackageInAppPurchaseSettingApiController::class)->group(function () {
        Route::get('/', 'index');
        Route::get('/package_purchased_count', 'packagePurchasedCount');
    });

    // Vendor Subscription Plan api
    Route::prefix('vendor_subscription_plan')->controller(VendorSubscriptionPlanSettingApiController::class)->group(function () {
        Route::get('/', 'index');
    });

    // push noti token api
    Route::prefix('push_noti_token')->controller(PushNotificationTokenApiController::class)->group(function () {
        Route::post('/register_noti', 'registerNoti');
        Route::post('/unregister_noti', 'unregisterNoti');
    });

    // push noti read user
    Route::prefix('push_noti_read_user')->controller(PushNotificationReadUserApiController::class)->group(function () {
        Route::post('/is_read', 'isReadNoti');
        Route::post('/is_unread', 'isUnreadNoti');
        Route::post('/destroy', 'destroy');
    });

    // push noti message
    Route::prefix('push_noti_message')->controller(PushNotificationMessageApiController::class)->group(function () {
        Route::post('/all_notis', 'allNotis');
        Route::get('/get_detail', 'getNotiDetail');
    });

    // subcategory api
    Route::prefix('sub_category')->controller(SubcategoryApiController::class)->group(function () {
        Route::post('/search', 'search');
    });

    // subcategory subscribe api
    Route::prefix('subcat_subscribe')->controller(SubCatSubscribeApiController::class)->group(function () {
        Route::post('/subcategory_subscribe', 'subCategorySubscribe');
        Route::get('/is_user_subscribed', 'isUserSubscribed');
    });

    // item touch api
    Route::prefix('touch')->controller(TouchApiController::class)->group(function () {
        Route::post('/item_touch', 'addItemTouchCount');
    });

    // item favourite api
    Route::prefix('favourite')->controller(FavouriteApiController::class)->group(function () {
        Route::post('/item_favourite', 'favouriteItem');
        Route::get('/get_favourite', 'getAllFavouriteItem');
    });

    // search history api
    Route::prefix('search_history')->controller(SearchHistoryApiController::class)->group(function () {
        Route::post('/search', 'search');
        Route::post('/destroy', 'destroy');

        Route::get('/search_category_histories', 'searchCategoryHistory');
        Route::post('/destroy_category_histories', 'destroyCategoryHistory');

        Route::get('/search_item_histories', 'searchItemHistory');
        Route::post('/destroy_item_histories', 'destroyItemHistory');

        Route::get('/search_subCat_histories', 'searchSubCatHistory');
        Route::post('/destroy_subCat_histories', 'destroySubCatHistory');

    });

    // vendor
    Route::prefix('vendor_application')->controller(VendorApplicationApiController::class)->group(function () {
        Route::post('/submit', 'submitApplication');
    });

    Route::prefix('vendor')->controller(VendorApiController::class)->group(function () {
        Route::get('get_vendors', 'getVendors');
        Route::get('get_vendor', 'getVendorById');
        Route::post('get_vendor_branches', 'getVendorBranches');
        Route::post('search', 'search');
    });

    // vendor item checkout (single and basket)
    Route::prefix('vendor')->controller(ShippingAndBillingApiController::class)->group(function () {
        Route::post('order_and_billing_info/submit', 'storeShippingAndBillingInfo');
    });

    Route::prefix('vendor')->controller(VendorItemBoughtTransactionApiController::class)->group(function () {
        Route::post('item_bought', 'store');
        Route::get('paypal/token', 'vendorPaypalNonceGenegrate');
    });

    Route::prefix('vendor')->controller(OrderApiController::class)->group(function () {
        Route::get('get_order_summary', 'getOrderSummary');
        Route::post('get_order_history', 'getOrderHistory');
        Route::get('download-pdf', 'downloadPDF');
        Route::match(['get', 'post'], 'get_seller_orders', 'getSellerOrders');
        Route::match(['get', 'post'], 'get_seller_order_detail', 'getSellerOrderDetail');
        Route::post('order/accept', 'acceptOrder');
        Route::post('order/dispatch', 'dispatchOrder');
        Route::post('order/send-to-delivery', 'sendToDelivery');
        Route::post('order/cancel', 'cancelOrder');
        Route::post('order/seller-action', 'sellerAction');
        Route::post('order/{order_id}/seller-action', 'sellerAction');
        Route::post('order/mark_paid', 'markOrderPaid');
        Route::match(['get', 'post'], 'wallet/balance', 'getWalletBalance');
        Route::match(['get', 'post'], 'wallet/transactions', 'getWalletTransactions');
        Route::match(['get', 'post'], 'sales-transactions', 'getSellerSalesTransactions');
        Route::match(['get', 'post'], 'sales_transactions', 'getSellerSalesTransactions');
        Route::match(['get', 'post'], 'seller/transactions', 'getSellerSalesTransactions');
        Route::post('wallet/withdraw_request', 'submitWithdrawRequest');
        Route::match(['get', 'post'], 'calculate_delivery_fee', 'calculateDeliveryFee');
        Route::post('order/submit-review', 'submitReview');
    });

    Route::post('orders/{order_id}/seller-action', [OrderApiController::class, 'sellerAction']);
    Route::post('orders/{order_id}/dispute', [\App\Http\Controllers\Api\V1_0\DisputeApiController::class, 'store']);
    Route::post('order/submit-review', [OrderApiController::class, 'submitReview']);
    Route::match(['get', 'post'], 'seller/transactions', [OrderApiController::class, 'getSellerSalesTransactions']);

    // Coupons & 24h Spin Roulette
    Route::prefix('coupons')->controller(\App\Http\Controllers\Api\V1_0\CouponApiController::class)->group(function () {
        Route::get('my', 'myCoupons');
        Route::post('validate', 'validateCode');
        Route::get('roulette-status', 'rouletteStatus');
        Route::post('roulette-spin', 'rouletteSpin');
    });

    // Affiliation / Invite a Friend
    Route::prefix('affiliation')->controller(\App\Http\Controllers\Api\V1_0\AffiliationApiController::class)->group(function () {
        Route::get('my', 'myDashboard');
        Route::post('validate', 'validateCode');
    });

    // Chat RTDB fallback
    Route::get('chat/messages', [\App\Http\Controllers\Api\V1_0\ChatMessagesApiController::class, 'index']);

    // Unified Dressy Messaging & Role-Strict Orders API
    Route::prefix('dressy')->controller(\App\Http\Controllers\Api\V1_0\DressyMessagingApiController::class)->group(function () {
        Route::get('conversations', 'inbox');
        Route::post('conversations/open', 'open');
        Route::get('conversations/{id}/messages', 'messages');
        Route::post('conversations/{id}/messages', 'sendMessage');
    });

    // Dressy Mobile Mini-Admin API
    Route::prefix('mobile_admin')->controller(\App\Http\Controllers\Api\V1_0\MobileAdminApiController::class)->group(function () {
        Route::get('dashboard', 'dashboard');
        Route::post('orders/{id}/status', 'updateOrderStatus');
        Route::post('orders/{id}/open_chat', 'openSupportChat');
        Route::get('users', 'users');
        Route::get('notification_groups', 'notificationGroups');
        Route::post('notification_groups', 'saveNotificationGroup');
        Route::delete('notification_groups/{id}', 'deleteNotificationGroup');
        Route::post('notifications/send', 'sendBroadcastNotification');
    });
    Route::get('orders/my-purchases', [\App\Http\Controllers\Api\V1_0\DressyMessagingApiController::class, 'myPurchases']);
    Route::get('orders/my-sales', [\App\Http\Controllers\Api\V1_0\DressyMessagingApiController::class, 'mySales']);

    // Silk Pay Wallet Top-Up
    Route::prefix('wallet')->controller(\App\Http\Controllers\Api\V1_0\SilkpayApiController::class)->group(function () {
        Route::get('topup-packs', 'topupPacks');
        Route::post('topup/initiate', 'initiate');
    });

    // Ads / Publicite (Story Boost & Article Vitrine Boost)
    Route::prefix('ads')->controller(\App\Http\Controllers\Api\V1_0\AdBoostApiController::class)->group(function () {
        Route::get('config', 'config');
        Route::get('my-items', 'myItems');
        Route::post('boost-story', 'boostStory');
        Route::post('boost-item', 'boostItem');
    });

    Route::prefix('vendor')->controller(VendorInfoApiController::class)->group(function () {
        Route::get('info', 'getVendorInfo');
    });

    Route::prefix('vendor')->controller(CartApiController::class)->group(function () {
        Route::post('add_to_cart', 'addToCart');
        Route::post('delete_items_from_cart', 'delItemFromCart');
        Route::get('get_all_item_from_cart', 'getAllItemFromCart');
    });

    Route::prefix('vendor')->controller(UserAddressApiController::class)->group(function () {
        Route::get('get_all_shipping_address', 'getAllShippingForUser');
        Route::get('get_all_billing_address', 'getAllBillingForUser');
        Route::get('get_default_shipping_and_billing_address', 'getDefaultShippingAndBillingForUser');
        Route::post('add_new_shipping_address', 'addNewShippingAddress');
        Route::post('add_new_billing_address', 'addNewBillingAddress');
        Route::post('edit_shipping_address', 'editShippingAddress');
        Route::post('edit_billing_address', 'editBillingAddress');
    });
});

// with laravel jetstream token
Route::middleware(['auth:sanctum', 'isBuilderToken', 'checkAuthUserForApi'])->name('api.')->group(function () {

    Route::apiResource('table', TableApiController::class, ['as' => 'api']);

    // for themes
    Route::prefix('themes')->controller(ThemeApiController::class)->group(function () {
        Route::post('sync_themes', 'syncThemes');
    });

});

// about us api
Route::prefix('about')->controller(AboutApiController::class)->group(function () {
    Route::get('/', 'index');
});

// follow api controller
Route::prefix('follow')->controller(FollowUserApiController::class)->group(function () {
    Route::post('/follow_user', 'followUser');
    Route::get('/get_follower_by_loginuser', 'getFollower');
    Route::post('/search_follow_user', 'searchFollower');
    Route::post('/item_from_follower', 'itemListFromFollower');
});
Route::apiResource('/follow', FollowUserApiController::class, ['as' => 'api']);

// MobileLanguageApiController
Route::prefix('mobile_language')->controller(MobileLanguageApiController::class)->group(function () {
    Route::post('/search', 'search');
    Route::get('/langs', 'langs');
});
Route::apiResource('/mobile_language', MobileLanguageApiController::class, ['as' => 'api']);

// MobileLanguageStringApiController
Route::apiResource('/mobile_language/{mobile_language}/mobile_language_string', MobileLanguageStringApiController::class, ['as' => 'api']);

// chat api
Route::prefix('chat')->controller(ChatApiController::class)->group(function () {
    Route::post('/', 'store');
    Route::post('/update_price', 'updatePrice');
    Route::post('/get_chat_history', 'show');
    Route::post('/chat_image_upload', 'chatImageUpload');
    Route::post('/reset_count', 'resetCount');
    Route::post('/unread_count', 'unreadCount');
    Route::post('/get_offer_list', 'getOfferList');
    Route::post('/is_user_bought', 'isUserBought');
    Route::post('/update_accept', 'updateAccept');
    Route::post('/get_buyer_seller_list', 'getBuyerSellerList');
    Route::match(['get', 'post'], '/unified-list', 'getUnifiedList');
    Route::match(['get', 'post'], '/unified_list', 'getUnifiedList');
    Route::post('/item_sold_out', 'itemSoldOut');

    Route::post('/chat_image_delete', 'chatImageDelete');
});

Route::post('/existuser', [CustomLoginController::class, 'existUser'])->name('existUser');

Route::post('/CreateUser', [CustomLoginController::class, 'createUser'])->name('CreateUser');

Route::post('/set_username_password', [UserApiController::class, 'setUsernamePassword'])->name('setUsernamePassword');

Route::prefix('user')->controller(UserApiController::class)->group(function () {
    Route::get('/create', 'create');
    Route::post('/login', 'login');
    Route::post('/logout', 'logout');
    Route::post('/register', 'register');
    // Route::post("/user_register", 'userRegister');
    Route::post('/google_register', 'googleRegister');
    Route::post('/phone_register', 'phoneRegister');
    Route::post('/apple_register', 'appleRegister');
    Route::post('/facebook_register', 'facebookRegister');
    Route::post('/user_image_upload', 'userImageUpload');
    Route::post('/verify_code', 'verifyCode');
    Route::post('/request_code', 'requestCode');
    Route::post('/reset_password', 'resetPassword');
    Route::post('/forgot_password', 'forgotPassword');
    Route::post('/forgot_password_verify', 'forgotPasswordVerify');
    Route::post('/update_password', 'userPasswordUpdate');
    Route::post('/update_forgot_password', 'userForgotPasswordUpdate');
    Route::post('/profile_update', 'userProfileUpdate');
    Route::post('/search', 'search');
    Route::post('/delete_user', 'deleteUser');
    Route::get('/get_detail', 'userDetail');
    Route::get('/top_rated_seller', 'getTopRatedSeller');
});

Route::prefix('user')->controller(BlueMarkUserApiController::class)->group(function () {
    Route::post('/verify_blue_mark', 'verifyBlueMark');
});

// app info api
Route::prefix('app_info')->controller(AppInfoApiController::class)->group(function () {
    Route::post('/', 'appInfo');
    Route::get('/fe_setting', 'feSettingConfig');
});

// phone_country_code api controller
Route::prefix('phone_country_code')->controller(PhoneCountryCodeApiController::class)->group(function () {
    Route::post('/search', 'search');
});
Route::apiResource('/phone_country_code', PhoneCountryCodeApiController::class, ['as' => 'api']);

// mobile color api controller
Route::prefix('color')->controller(ColorApiController::class)->group(function () {
    Route::get('/', 'index');
});

// theme api
Route::prefix('theme')->controller(ThemeInfoApiController::class)->group(function () {
    Route::get('/get_all_theme_info_for_mobile', 'getAllThemeInfoForMobile');
});

// get bearer token for fcm
Route::prefix('firebase')->controller(FirebaseCloudMessagingApiController::class)->name('firebase.')->group(function () {
    Route::get('/get_bearer_token_for_fcm', 'getBearerTokenForFCM')->name('getBearerToken');

    // Topic Subscribe For Noti
    Route::post('/topic_subscribe_for_noti', 'topicSubscribeForNoti')->name('topicSubscribeForNoti');
});

// Public Dynamic Yalidine Delivery Fee calculation
Route::match(['get', 'post'], 'vendor/calculate_delivery_fee', [OrderApiController::class, 'calculateDeliveryFee'])->name('vendor.calculateDeliveryFee');

// Dedicated Yalidine Logistics Endpoints
Route::prefix('yalidine')->controller(\App\Http\Controllers\Api\V1_0\YalidineApiController::class)->group(function () {
    Route::get('/locations', 'locations')->name('yalidine.locations');
    Route::get('/centers/{wilayaId?}', 'centers')->name('yalidine.centers');
    Route::match(['get', 'post'], '/calculate-fee', 'calculateFee')->name('yalidine.calculateFee');
    Route::post('/create-parcel/{orderId}', 'createParcel')->name('yalidine.createParcel');
    Route::get('/tracking/{orderId}', 'tracking')->name('yalidine.tracking');
});

// DZBuild dzship Yalidine Shipping Endpoints (Wilayas, Communes & Address-Free Quote)
Route::prefix('shipping')->controller(\App\Http\Controllers\Api\V1_0\ShippingApiController::class)->group(function () {
    Route::get('/wilayas', 'wilayas')->name('shipping.wilayas');
    Route::get('/communes', 'communes')->name('shipping.communes');
    Route::get('/centers/{wilayaId?}', 'centers')->name('shipping.centers');
    Route::match(['get', 'post'], '/yalidine-quote', 'yalidineQuote')->name('shipping.yalidineQuote');
});

// Yalidine Automated Delivery Webhook (GET crc_token verification + POST syncs parcel status)
Route::match(['get', 'post'], 'delivery/yalidine/webhook', [\App\Http\Controllers\Api\YalidineWebhookController::class, 'handle'])->name('delivery.yalidine.webhook');
Route::match(['get', 'post'], 'yalidine/webhook', [\App\Http\Controllers\Api\YalidineWebhookController::class, 'handle'])->name('delivery.yalidine.webhook.alias');

// Silk Pay Wallet Top-Up Webhook (public callback)
Route::post('wallet/silkpay/webhook', [\App\Http\Controllers\Api\V1_0\SilkpayApiController::class, 'webhook'])->name('wallet.silkpay.webhook');

// Chabit AI Assistant & Order Quick-Reply Endpoints (strictly per-user authenticated)
Route::prefix('chabit')->controller(\App\Http\Controllers\Api\V1_0\ChabitApiController::class)->group(function () {
    Route::get('/threads', 'threads')->name('chabit.threads');
    Route::get('/threads/{id}/messages', 'messages')->name('chabit.threads.messages');
    Route::post('/threads/{id}/messages', 'sendMessage')->name('chabit.threads.send');
    Route::post('/threads/{id}/language', 'setLanguage')->name('chabit.threads.language');
});

// 24-Hour Seller Stories API
Route::prefix('stories')->controller(\App\Http\Controllers\Api\V1_0\StoryApiController::class)->group(function () {
    Route::get('/feed', 'feed')->name('stories.feed');
    Route::get('/my-items', 'myItems')->name('stories.myItems');
    Route::post('/upload', 'upload')->name('stories.upload');
    Route::post('/{id}/view', 'view')->name('stories.view');
    Route::delete('/{id}', 'destroy')->name('stories.destroy');
    Route::get('/user/{userId}', 'userStories')->name('stories.user');
    Route::get('/vendor/{vendorId}', 'vendorStories')->name('stories.vendor');
});

// Route::prefix('generate/short_code',);
