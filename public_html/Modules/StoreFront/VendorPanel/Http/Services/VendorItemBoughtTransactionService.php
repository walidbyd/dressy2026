<?php

namespace Modules\StoreFront\VendorPanel\Http\Services;

use App\Config\ps_constant;
use App\Http\Services\PsService;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Modules\Core\Constants\Constants;
use Modules\Core\Entities\Item\CartItem;
use Modules\Core\Entities\ItemInfo;
use Modules\Core\Entities\Vendor\Vendor;
use Modules\Core\Http\Services\Item\CartItemService;
use Modules\Core\Http\Services\ItemService;
use Modules\Core\Http\Services\UserAccessApiTokenService;
use Modules\Core\Http\Services\VendorService;
use Modules\StoreFront\VendorPanel\Entities\Order;
use Modules\StoreFront\VendorPanel\Entities\VendorTransaction;

class VendorItemBoughtTransactionService extends PsService
{
    protected $orderService;

    protected $userAccessApiTokenService;

    protected $vendorPaymentSettingService;

    protected $orderItemService;

    protected $itemService;

    protected $vendorService;

    protected $cartItemService;

    public function __construct(UserAccessApiTokenService $userAccessApiTokenService, VendorPaymentSettingService $vendorPaymentSettingService, OrderItemService $orderItemService, ItemService $itemService, OrderService $orderService, VendorService $vendorService, CartItemService $cartItemService)
    {
        $this->userAccessApiTokenService = $userAccessApiTokenService;
        $this->vendorPaymentSettingService = $vendorPaymentSettingService;
        $this->orderItemService = $orderItemService;
        $this->itemService = $itemService;
        $this->orderService = $orderService;
        $this->vendorService = $vendorService;
        $this->cartItemService = $cartItemService;
    }

    public function store($request)
    {
        DB::beginTransaction();
        try {
            $transaction = new VendorTransaction;

            if (isset($request->user_id) && ! empty($request->user_id)) {
                $transaction->user_id = $request->user_id;
            }

            if (isset($request->vendor_id) && ! empty($request->vendor_id)) {
                $transaction->vendor_id = $request->vendor_id;
            }

            if (isset($request->order_id) && ! empty($request->order_id)) {
                $transaction->order_id = $request->order_id;
            }

            if (isset($request->currency_id) && ! empty($request->currency_id)) {
                $transaction->currency_id = $request->currency_id;
            }

            if (isset($request->payment_method) && ! empty($request->payment_method)) {
                $transaction->payment_method = $request->payment_method;
            }

            if (isset($request->vendor_payment_status_id) && ! empty($request->vendor_payment_status_id)) {
                $transaction->vendor_payment_status_id = $request->vendor_payment_status_id;
            }

            if (isset($request->payment_amount) && ! empty($request->payment_amount)) {
                $transaction->payment_amount = $request->payment_amount;
            }

            if (isset($request->razor_id) && ! empty($request->razor_id)) {
                $transaction->razor_id = $request->razor_id;
            }

            if (isset($request->is_paystack) && ! empty($request->is_paystack)) {
                $transaction->is_paystack = $request->is_paystack;
            }

            if (isset($request->status)) {
                $transaction->status = $request->status;
            }

            if (isset($request->transaction_id)) {
                $transaction->transaction_id = $request->transaction_id;
            }

            if (isset($request->added_user_id) && ! empty($request->added_user_id)) {
                $transaction->added_user_id = $request->added_user_id;
            } else {
                $transaction->added_user_id = Auth::user()->id;
            }

            $transaction->save();

            DB::commit();
        } catch (\Throwable $e) {
            DB::rollBack();

            return ['error' => $e->getMessage()];
        }

        return $transaction;
    }

    public function handleWhenPaymentSuccess($getItemOrders, $userId, $isSingleCheckout)
    {
        // update decreasing quantity
        foreach ($getItemOrders as $getItemOrder) {
            $itemId = $getItemOrder->item_id;
            if (! $itemId) {
                continue;
            }
            $requestedQty = max(1, (int) ($getItemOrder->quantity ?? 1));
            $currentAvailable = availableQuantityFromItem($itemId);
            $newQty = max(0, $currentAvailable - $requestedQty);

            // Find existing ItemInfo record or create one
            $getItemInfo = ItemInfo::where('item_id', $itemId)
                ->whereIn('core_keys_id', ['ps-itm00046', 'itm00046', 'ps-itm00010', 'itm00010'])
                ->first();

            if (! $getItemInfo) {
                $getItemInfo = new ItemInfo();
                $getItemInfo->item_id = $itemId;
                $getItemInfo->core_keys_id = 'ps-itm00046';
                $getItemInfo->ui_type_id = 'uit00007';
                $getItemInfo->added_user_id = $userId ?? 1;
            }

            $getItemInfo->value = (string) $newQty;
            $getItemInfo->save();

            // Update item sold out status and direct quantity if column exists
            $orderedItem = $this->itemService->getItem($itemId);
            if ($orderedItem) {
                if ($newQty <= 0) {
                    $orderedItem->is_sold_out = 1;
                } else {
                    $orderedItem->is_sold_out = 0;
                }
                if (isset($orderedItem->quantity)) {
                    $orderedItem->quantity = $newQty;
                }
                if (isset($orderedItem->stock)) {
                    $orderedItem->stock = $newQty;
                }
                if (isset($orderedItem->available_quantity)) {
                    $orderedItem->available_quantity = $newQty;
                }
                $orderedItem->save();
            }
        }

        // delete all items from cart
        if (empty($isSingleCheckout)) {
            $cartItemIds = $this->cartItemService->getAll(addedUserId: $userId, noPagination: Constants::yes)->pluck('id');
            CartItem::destroy($cartItemIds);
        }
    }

    public function storeFromApi($request)
    {
        // / check permission start
        $deviceToken = $request->header(ps_constant::deviceTokenKeyFromApi);
        $userId = $request->login_user_id;

        // user token layer permission start
        $userAccessApiToken = $this->userAccessApiTokenService->getUserAccessApiToken($userId, $deviceToken);
        // user token layer permission end

        // / check permission end

        if (empty($userAccessApiToken)) {
            $msg = __('vendor_item__api_create_no_permission', [], $request->language_symbol);

            return responseMsgApi($msg, Constants::forbiddenStatusCode);
        } else {

            $orderId = $request->order_id;
            $orderObj = $orderId ? Order::where(Order::id, $orderId)->first() : null;
            $vendorId = ($orderObj && !empty($orderObj->vendor_id)) ? $orderObj->vendor_id : $request->vendor_id;

            $getItemOrders = $this->orderItemService->getOrderItems($orderId);
            $vendor = $this->vendorService->getVendor($vendorId, ['vendorCurrency']);
            if ($vendor->currency_id == null) {
                $msg = __('this_vendor_does_not_have_default_currency', [], $request->language_symbol);

                return responseMsgApi($msg, Constants::badRequestStatusCode);
            }

            // check quantity enough or not start
            foreach ($getItemOrders as $getItemOrder) {
                $itemId = $getItemOrder->item_id;
                if (! $itemId) {
                    continue;
                }
                $requestedQty = max(1, (int) ($getItemOrder->quantity ?? 1));
                $availableQty = availableQuantityFromItem($itemId);

                $item = DB::table('psx_items')->where('id', $itemId)->first();
                if ($item && (int) ($item->is_sold_out ?? 0) === 1) {
                    $msg = __('this_item_does_not_have_quantity_you_want', [], $request->language_symbol);

                    return responseMsgApi($msg, Constants::badRequestStatusCode);
                }

                if ($availableQty < $requestedQty) {
                    $msg = __('this_item_does_not_have_quantity_you_want', [], $request->language_symbol);

                    return responseMsgApi($msg, Constants::badRequestStatusCode);
                }
            }
            // check quantity enough or not end

            $paypal_result = 0;
            $stripe_result = 0;
            $razor_result = 0;
            $paystack_result = 0;
            $in_app_purchase_result = 0;
            $offline_result = 0;
            $flutterwave_result = 0;
            $cod_result = 0;
            $wallet_result = 0;

            $isSingleCheckout = $request->is_single_checkout;

            $data = new \stdClass;
            $data->user_id = $request->user_id;
            $data->vendor_id = $vendorId;
            $data->order_id = $orderId;
            $data->currency_id = $request->currency_id;
            $data->package_id = $request->package_id;
            $data->razor_id = $request->razor_id;
            $data->payment_amount = $request->payment_amount;
            $data->is_paystack = $request->is_paystack;

            if ($request->payment_method == constants::paypalPaymentMethod) {
                // User using Paypal to submit the transaction
                $payment_method = Constants::paypalPaymentMethod;
                $gateway = new \Braintree\Gateway([
                    'environment' => trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::paypalEnvironment, vendorId: $vendorId)->value),
                    'merchantId' => trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::paypalMerchantId, vendorId: $vendorId)->value),
                    'publicKey' => trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::paypalPublicKey, vendorId: $vendorId)->value),
                    'privateKey' => trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::paypalPrivateKey, vendorId: $vendorId)->value),
                ]);

                $result = $gateway->transaction()->sale([
                    'amount' => $request->payment_amount,
                    'paymentMethodNonce' => $request->payment_method_nonce,
                    'options' => [
                        'submitForSettlement' => true,
                    ],
                ]);

                if ($result->success == 1) {
                    $data->payment_method = $request->payment_method;
                    $data->vendor_payment_status_id = ps_constant::paidStatusOfVendorPayment;
                    $paypal_result = $result->success;
                } else {
                    return responseMsgApi(__('vendor_item__api_paypal_transaction_fail', [], $request->language_symbol), Constants::internalServerErrorStatusCode);
                }
            } elseif ($request->payment_method == constants::stripePaymentMethod) {
                $payment_method = Constants::stripePaymentMethod;
                // User using Stripe to submit the transaction
                $payment_method_nonce = explode('_', $request->payment_method_nonce);

                if ($payment_method_nonce[0] == 'tok') {

                    try {

                        // set stripe test key
                        \Stripe\Stripe::setApiKey(trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::stripeSecretKey, vendorId: $vendorId)->value));

                        $charge = \Stripe\Charge::create([
                            'amount' => $request->payment_amount * 100, // amount in cents, so need to multiply with 100 .. $amount * 100
                            'currency' => trim($vendor->vendorCurrency->currency_short_form),
                            'source' => $request->payment_method_nonce,
                            'description' => __('vendor_item__api_order_desc', [], $request->language_symbol),
                        ]);

                        if ($charge->status == 'succeeded') {
                            $data->payment_method = $request->payment_method;
                            $data->vendor_payment_status_id = ps_constant::paidStatusOfVendorPayment;
                            $stripe_result = 1;
                        } else {
                            return responseMsgApi(__('vendor_item__api_stripe_transaction_failed', [], $request->language_symbol), Constants::internalServerErrorStatusCode);
                        }
                    } catch (\Throwable $e) {

                        return responseMsgApi($e->getMessage(), Constants::internalServerErrorStatusCode);
                    }
                } elseif ($payment_method_nonce[0] == 'pm') {
                    try {
                        \Stripe\Stripe::setApiKey(trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::stripeSecretKey, vendorId: $vendorId)->value));

                        $paymentIntent = \Stripe\PaymentIntent::create([
                            'payment_method' => $request->payment_method_nonce,
                            'amount' => $request->payment_amount * 100, // amount in cents, so need to multiply with 100 .. $amount * 100
                            'currency' => trim($vendor->vendorCurrency->currency_short_form),
                            'confirmation_method' => 'manual',
                            'confirm' => true,
                            'payment_method_types' => ['card'],
                        ]);

                        if ($paymentIntent->status == 'succeeded') {
                            $data->payment_method = $request->payment_method;
                            $data->vendor_payment_status_id = ps_constant::paidStatusOfVendorPayment;
                            $stripe_result = 1;
                        } else {
                            return responseMsgApi(__('vendor_item__api_stripe_transaction_failed', [], $request->language_symbol), Constants::internalServerErrorStatusCode);
                        }
                    } catch (\Throwable $e) {
                        return responseMsgApi(__('vendor_item__api_stripe_transaction_failed', [], $request->language_symbol), Constants::internalServerErrorStatusCode);
                    }
                }
            } elseif ($request->payment_method == constants::razorPaymentMethod) {

                // User Using Razor
                $payment_method = Constants::razorPaymentMethod;
                $data->payment_method = $payment_method;
                $data->vendor_payment_status_id = ps_constant::paidStatusOfVendorPayment;
                $razor_result = 1;
            } elseif ($request->payment_method == constants::paystackPaymentMethod) {

                // User Using Paystack
                $payment_method = Constants::paystackPaymentMethod;
                $data->payment_method = $payment_method;
                $data->vendor_payment_status_id = ps_constant::paidStatusOfVendorPayment;
                $paystack_result = 1;
            } elseif ($request->payment_method == constants::offlinePaymentMethod) {

                // User Using Offline
                $payment_method = Constants::offlinePaymentMethod;
                $data->vendor_payment_status_id = ps_constant::pendingStatusOfVendorPayment;
                $offline_result = 1;
            } elseif ($request->payment_method == constants::codPaymentMethod) {

                // User Using Offline
                $payment_method = Constants::codPaymentMethod;
                $data->vendor_payment_status_id = ps_constant::pendingStatusOfVendorPayment;
                $cod_result = 1;
            } elseif ($request->payment_method == constants::iapPaymentMethod) {

                // User Using COD
                $payment_method = Constants::iapPaymentMethod;
                $in_app_purchase_result = 1;
            } elseif ($request->payment_method == constants::flutterwavePaymentMethod) {

                // User Using flutterwave
                $payment_method = Constants::flutterwavePaymentMethod;
                $data->payment_method = $payment_method;
                $data->vendor_payment_status_id = ps_constant::paidStatusOfVendorPayment;
                $flutterwave_result = 1;
            } elseif ($request->payment_method == 'wallet' || $request->payment_method == 'Wallet') {

                // User paying 100% via Wallet
                $payment_method = 'wallet';
                $data->payment_method = 'wallet';
                $data->vendor_payment_status_id = ps_constant::paidStatusOfVendorPayment;
                $wallet_result = 1;
            }
            if ($cod_result == 1) {
                $this->handleWhenPaymentSuccess($getItemOrders, $userId, $isSingleCheckout);

                $data->payment_method = $payment_method;
                // $data->vendor_payment_status_id = ps_constant::paidStatusOfVendorPayment;
            }

            // Atomically process buyer's wallet deduction if wallet balance was used (full or partial)
            $order = Order::where(Order::id, $orderId)->first();
            $walletAmountUsed = 0.0;
            if ($request->has('wallet_amount_used') && is_numeric($request->wallet_amount_used) && (float) $request->wallet_amount_used > 0) {
                $walletAmountUsed = (float) $request->wallet_amount_used;
            } elseif (!empty($order) && !empty($order->wallet_amount_used) && (float) $order->wallet_amount_used > 0) {
                $walletAmountUsed = (float) $order->wallet_amount_used;
            }

            if ($walletAmountUsed > 0 && !empty($userId)) {
                $walletService = app(\Modules\StoreFront\VendorPanel\Http\Services\WalletService::class);
                $wallet = $walletService->getOrCreateWalletForUser($userId);
                $lockedWallet = \Modules\StoreFront\VendorPanel\Entities\Wallet::where('id', $wallet->id)->lockForUpdate()->first();
                if ($lockedWallet->balance < $walletAmountUsed) {
                    return responseMsgApi(__('Solde de portefeuille insuffisant.'), Constants::badRequestStatusCode);
                }
                $newBalance = round($lockedWallet->balance - $walletAmountUsed, 2);
                $lockedWallet->balance = $newBalance;
                $lockedWallet->save();

                \Modules\StoreFront\VendorPanel\Entities\WalletTransaction::create([
                    'wallet_id' => $lockedWallet->id,
                    'user_id' => $userId,
                    'type' => 'debit',
                    'source' => 'order_payment',
                    'order_code' => (string) ($order?->order_code ?? ''),
                    'amount' => $walletAmountUsed,
                    'gross_amount' => $walletAmountUsed,
                    'commission_amount' => 0,
                    'balance_after' => $newBalance,
                    'reference_type' => 'order_payment',
                    'reference_id' => (string) ($order?->order_code ?? $orderId),
                    'note' => "Paiement commande #" . ($order?->order_code ?? $orderId),
                    'description' => "Paiement commande #" . ($order?->order_code ?? $orderId),
                    'added_user_id' => $userId,
                ]);

                \App\Services\PushHelper::sendToUser(
                    (int) $userId,
                    "Paiement de {$walletAmountUsed} DA débité de votre portefeuille pour la commande #" . ($order?->order_code ?? $orderId) . ".",
                    'wallet',
                    ['title' => 'Paiement Portefeuille']
                );

                if (!empty($order)) {
                    $order->wallet_amount_used = $walletAmountUsed;
                    $codRemaining = max(0.0, round((float) $order->total_price - $walletAmountUsed, 2));
                    if (\Illuminate\Support\Facades\Schema::hasColumn('psx_orders', 'wallet_paid')) {
                        $order->wallet_paid = $walletAmountUsed;
                    }
                    if (\Illuminate\Support\Facades\Schema::hasColumn('psx_orders', 'cod_remaining')) {
                        $order->cod_remaining = $codRemaining;
                    }
                    $order->save();
                }
            }

            // save vendor item bought transaction
            $transaction = $this->store($data);

            if ($paypal_result == 1 || $stripe_result == 1 || $razor_result == 1 || $paystack_result == 1 || $flutterwave_result == 1 || $in_app_purchase_result == 1 || $wallet_result == 1) {

                $this->handleWhenPaymentSuccess($getItemOrders, $userId, $isSingleCheckout);

                $data->payment_method = $payment_method;
                $data->status = 1;
            }

            if (isset($transaction['error'])) {
                return responseMsgApi(__('vendor_item__api_db_error', [], $request->language_symbol), Constants::internalServerErrorStatusCode);
            } else {
                // update order is_payment_fail
                $order = Order::where(Order::id, $orderId)->first();
                $order->is_payment_fail = 0;
                $order->update();
            }

            // preparing data for mail start
            $relation = [
                'orderStatus' => function ($query) use ($vendorId) {
                    $query->where('vendor_id', $vendorId);
                },
                'orderItems' => ['item'],
                'shippingAndBilling',
                'vendorTransaction' => [
                    'vendorPaymentStatus' => function ($query) use ($vendorId) {
                        $query->where('vendor_id', $vendorId);
                    },
                    'currency',
                    'vendor',
                ],
            ];

            $mailData = $this->orderService->getOrder($orderId, $relation);
            // preparing data for mail end

            // send Mail to buyer (vendor owner) and seller
            try {
                sendVendorOwnerForSellingItemMail($mailData);
                sendBuyerForOrderSummaryMail($mailData);
            } catch (\Throwable $e) {
                \Illuminate\Support\Facades\Log::warning('Order notification email error: ' . $e->getMessage());
            }

            // Trigger Chabit AI Order Confirmation quick-reply threads (Buyer & Seller) for COD orders
            if ($cod_result == 1 && ! empty($order)) {
                try {
                    app(\App\Services\Chabit\ChabitAssistantService::class)->triggerNewCodOrderThreads($order);
                } catch (\Throwable $e) {
                    \Illuminate\Support\Facades\Log::warning('Chabit COD order thread trigger error: ' . $e->getMessage());
                }
            }

            // Set 72-hour fulfillment/acceptance deadline and send confirmation request to Seller & Buyer
            if (! empty($order)) {
                try {
                    if (\Illuminate\Support\Facades\Schema::hasColumn('psx_orders', 'fulfillment_deadline_at')) {
                        $order->fulfillment_deadline_at = \Carbon\Carbon::now()->addHours(72);
                        $order->save();
                    }
                } catch (\Throwable $e) {
                    \Illuminate\Support\Facades\Log::warning('Set fulfillment_deadline_at on order creation failed: ' . $e->getMessage());
                }

                try {
                    app(\App\Services\OrderChatNotificationService::class)->sendSellerConfirmationRequest($order);
                } catch (\Throwable $e) {
                    \Illuminate\Support\Facades\Log::warning('Order chat seller confirmation trigger error: ' . $e->getMessage());
                }

                // Instant New-Order Push Notification to all Mobile Admins
                try {
                    $adminQuery = DB::table('users')
                        ->where('status', 1)
                        ->where('is_banned', 0);

                    if (\Illuminate\Support\Facades\Schema::hasColumn('users', 'is_mobile_admin')) {
                        $adminQuery->where(function ($q) {
                            $q->where('is_mobile_admin', 1)
                                ->orWhereRaw('LOWER(email) = ?', ['biadwalid@gmail.com']);
                        });
                    } else {
                        $adminQuery->whereRaw('LOWER(email) = ?', ['biadwalid@gmail.com']);
                    }

                    $mobileAdminIds = $adminQuery->pluck('id')->map(fn ($id) => (int) $id)->unique();
                    $formattedAmount = number_format((float) ($order->total_price ?? 0), 0, '.', ' ');
                    $orderCodeLabel = $order->order_code ?: (string) $order->id;
                    $pushTitle = "Nouvelle commande #{$orderCodeLabel}";
                    $pushBody = "Nouvelle commande #{$orderCodeLabel} — {$formattedAmount} DA";

                    foreach ($mobileAdminIds as $adminUserId) {
                        if ($adminUserId > 0) {
                            \App\Services\PushHelper::sendToUser($adminUserId, $pushBody, Constants::approvalNotiFlag, [
                                'title' => $pushTitle,
                                'type' => 'admin_new_order',
                                'flag' => 'admin_new_order',
                                'order_id' => (string) $order->id,
                                'order_code' => (string) $orderCodeLabel,
                            ]);
                        }
                    }
                } catch (\Throwable $e) {
                    \Illuminate\Support\Facades\Log::warning('Mobile admin new order push failed: ' . $e->getMessage());
                }
            }

            return responseMsgApi(__('vendor_item__api_success_bought', [], $request->language_symbol), Constants::createdStatusCode, Constants::successStatus);
        }
    }

    public function vendorPaypalNonceGenegrate($request)
    {
        // / check permission start
        $deviceToken = $request->header(ps_constant::deviceTokenKeyFromApi);
        $userId = $request->login_user_id;

        // user token layer permission start
        $userAccessApiToken = $this->userAccessApiTokenService->getUserAccessApiToken($userId, $deviceToken);
        // user token layer permission end

        // / check permission end

        if (empty($userAccessApiToken)) {
            $msg = __('payment__api_no_permission', [], $request->language_symbol);

            return responseMsgApi($msg, Constants::forbiddenStatusCode);
        } else {
            $vendorId = $request->vendor_id;

            $gateway = new \Braintree\Gateway([
                'environment' => trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::paypalEnvironment, vendorId: $vendorId)->value),
                'merchantId' => trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::paypalMerchantId, vendorId: $vendorId)->value),
                'publicKey' => trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::paypalPublicKey, vendorId: $vendorId)->value),
                'privateKey' => trim($this->vendorPaymentSettingService->getVendorPaymentInfo(null, null, Constants::paypalPrivateKey, vendorId: $vendorId)->value),
            ]);

            $clientToken = $gateway->clientToken()->generate();

            if ($clientToken != '') {
                return responseMsgApi($clientToken, Constants::okStatusCode, Constants::successStatus);
            } else {
                // no data db
                return responseMsgApi(__('token_not_found', [], $request->language_symbol), Constants::noContentStatusCode, Constants::successStatus);
            }
        }
    }
}
