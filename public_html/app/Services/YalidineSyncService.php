<?php

namespace App\Services;

use App\Models\DeliverySetting;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Schema;
use Modules\Core\Constants\Constants;
use Modules\StoreFront\VendorPanel\Entities\Order;
use Modules\StoreFront\VendorPanel\Http\Services\WalletService;

class YalidineSyncService
{
    public function __construct(
        protected YalidineService $yalidineService,
        protected WalletService $walletService,
        protected DressyMessagingService $messagingService,
        protected OrderChatNotificationService $chatNotiService
    ) {
    }

    /**
     * Resolve configured webhook secret (.env YALIDINE_WEBHOOK_SECRET first, then DeliverySetting).
     */
    public function resolveWebhookSecret(): ?string
    {
        $envSecret = trim((string) config('services.yalidine.webhook_secret', ''));
        if ($envSecret !== '') {
            return $envSecret;
        }

        try {
            $setting = DeliverySetting::getSettings();
            $dbSecret = trim((string) ($setting->webhook_secret ?? ''));
            return $dbSecret !== '' ? $dbSecret : null;
        } catch (\Throwable $e) {
            return null;
        }
    }

    /**
     * Verify incoming webhook signature/headers when a webhook secret is configured.
     *
     * @return array{ok: bool, status?: int, error?: string}
     */
    public function verifyWebhookRequest(Request $request, string $rawBody): array
    {
        $secret = $this->resolveWebhookSecret();
        if (empty($secret)) {
            return ['ok' => true];
        }

        $signature = $request->header('X-Yalidine-Signature')
            ?: ($request->header('X-Signature') ?: '');

        if ($signature === '') {
            $fallbackSecret = $request->header('X-Yalidine-Secret')
                ?: ($request->header('X-Webhook-Secret') ?: $request->query('secret'));

            if (!is_string($fallbackSecret) || !hash_equals($secret, $fallbackSecret)) {
                Log::warning('Yalidine webhook rejected: missing X-Yalidine-Signature header.');
                return [
                    'ok' => false,
                    'status' => 401,
                    'error' => 'Unauthorized: Missing signature',
                ];
            }

            return ['ok' => true];
        }

        $normalizedSig = strtolower(preg_replace('/^sha256=/i', '', trim((string) $signature)) ?? '');
        $computed = hash_hmac('sha256', $rawBody, $secret);
        if (!hash_equals($computed, $normalizedSig)) {
            Log::warning('Yalidine webhook signature verification failed.');
            return [
                'ok' => false,
                'status' => 401,
                'error' => 'Unauthorized: Invalid signature',
            ];
        }

        return ['ok' => true];
    }

    /**
     * Process an incoming Yalidine webhook payload (batch events or single event).
     */
    public function processWebhookPayload(array $payload): array
    {
        $topType = strtolower(trim((string) ($payload['type'] ?? $payload['event'] ?? '')));
        $events = [];

        if (isset($payload['events']) && is_array($payload['events'])) {
            $events = $payload['events'];
        } elseif (!empty($payload)) {
            $events = [$payload];
        }

        $processedCount = 0;

        foreach ($events as $event) {
            if (!is_array($event)) {
                continue;
            }

            $eventId = $event['event_id'] ?? ($event['id'] ?? null);
            if (!empty($eventId)) {
                $cacheKey = "yalidine_webhook_evt_{$eventId}";
                if (Cache::has($cacheKey)) {
                    Log::info("Yalidine webhook event #{$eventId} already processed (idempotent skip).");
                    continue;
                }
            }

            $data = (isset($event['data']) && is_array($event['data'])) ? $event['data'] : $event;
            $tracking = trim((string) ($data['tracking'] ?? $data['tracking_number'] ?? $event['tracking'] ?? ''));
            $orderCode = trim((string) ($data['order_id'] ?? $data['reference'] ?? $event['order_id'] ?? ''));

            if ($tracking === '' && $orderCode === '') {
                continue;
            }

            $order = null;
            if ($tracking !== '') {
                $order = Order::where('yalidine_tracking', $tracking)->first();
            }
            if (!$order && $orderCode !== '') {
                $order = Order::where('order_code', $orderCode)->first();
            }

            if (!$order) {
                Log::info("Yalidine webhook: Order not found for tracking {$tracking} or code {$orderCode}");
                continue;
            }

            $eventType = strtolower(trim((string) ($event['type'] ?? $event['event'] ?? $topType)));
            $rawStatus = trim((string) (
                $data['last_status']
                ?? $data['status']
                ?? $data['parcel_status']
                ?? $event['status']
                ?? ''
            ));
            $reason = trim((string) ($data['reason'] ?? $data['status_reason'] ?? $event['reason'] ?? ''));
            $incomingPrice = $data['price'] ?? $data['cod_to_pay'] ?? $data['cod'] ?? $event['price'] ?? null;
            $isDeleted = $this->isDeletedEvent($eventType, $rawStatus, $data, $event);

            $this->applyYalidineEvent($order, [
                'event_type' => $eventType,
                'status' => $rawStatus,
                'reason' => $reason,
                'tracking' => $tracking,
                'price' => is_numeric($incomingPrice) ? (float) $incomingPrice : null,
                'is_deleted' => $isDeleted,
            ], 'webhook');

            if (!empty($eventId)) {
                Cache::put("yalidine_webhook_evt_{$eventId}", true, 86400 * 7);
            }

            $processedCount++;
        }

        return [
            'received' => true,
            'processed' => $processedCount,
        ];
    }

    /**
     * Active reconciliation for a single order (with per-order cache cooldown).
     */
    public function syncOrderIfDue(Order $order, int $cooldownSeconds = 60): bool
    {
        $tracking = trim((string) ($order->yalidine_tracking ?? ''));
        if ($tracking === '' || str_starts_with(strtoupper($tracking), 'STUB-')) {
            return false;
        }

        if (!in_array((int) $order->order_status_id, [
            Constants::orderApprovedStatus,
            Constants::orderDeliveringStatus,
        ], true)) {
            return false;
        }

        $lockKey = "yalidine_order_sync_cd_{$order->id}";
        if (!Cache::add($lockKey, true, max(10, $cooldownSeconds))) {
            return false;
        }

        return $this->syncOrderFromApi($order);
    }

    /**
     * Immediately query Yalidine /v1/parcels/?tracking=... for one order and reconcile Dressy state.
     */
    public function syncOrderFromApi(Order $order): bool
    {
        $tracking = trim((string) ($order->yalidine_tracking ?? ''));
        if ($tracking === '' || str_starts_with(strtoupper($tracking), 'STUB-')) {
            return false;
        }

        $result = $this->yalidineService->fetchParcelFromYalidine($tracking);
        if (($result['state'] ?? 'error') === 'error') {
            return false;
        }

        if (($result['state'] ?? '') === 'not_found') {
            $res = $this->applyYalidineEvent($order, [
                'event_type' => 'parcel.deleted',
                'status' => 'Supprimé chez Yalidine',
                'reason' => 'Colis introuvable ou supprimé manuellement dans Yalidine.',
                'tracking' => $tracking,
                'price' => null,
                'is_deleted' => true,
            ], 'reconcile');

            return !empty($res['changed']);
        }

        $parcel = $result['parcel'] ?? [];
        if (!is_array($parcel) || empty($parcel)) {
            return false;
        }

        $rawStatus = trim((string) ($parcel['last_status'] ?? $parcel['status'] ?? ''));
        $reason = trim((string) ($parcel['reason'] ?? $parcel['last_status_reason'] ?? ''));
        $incomingPrice = $parcel['price'] ?? $parcel['cod_to_pay'] ?? null;

        $res = $this->applyYalidineEvent($order, [
            'event_type' => 'parcel_status_updated',
            'status' => $rawStatus,
            'reason' => $reason,
            'tracking' => (string) ($parcel['tracking'] ?? $tracking),
            'price' => is_numeric($incomingPrice) ? (float) $incomingPrice : null,
            'is_deleted' => false,
        ], 'reconcile');

        return !empty($res['changed']);
    }

    /**
     * Batch active reconciliation across all open Yalidine-tracked orders.
     */
    public function syncAllActiveOrders(int $limit = 100): array
    {
        $orders = Order::where('is_payment_fail', 0)
            ->whereNotNull('yalidine_tracking')
            ->where('yalidine_tracking', '<>', '')
            ->whereIn('order_status_id', [
                Constants::orderApprovedStatus,
                Constants::orderDeliveringStatus,
            ])
            ->orderBy('id', 'asc')
            ->limit($limit)
            ->get();

        $checked = 0;
        $updated = 0;

        foreach ($orders as $order) {
            $tracking = trim((string) ($order->yalidine_tracking ?? ''));
            if ($tracking === '' || str_starts_with(strtoupper($tracking), 'STUB-')) {
                continue;
            }
            $checked++;
            if ($this->syncOrderFromApi($order)) {
                $updated++;
            }
        }

        return [
            'checked' => $checked,
            'updated' => $updated,
        ];
    }

    /**
     * Core deterministic state-transition, wallet-payout, chat-event, and FCM pipeline.
     */
    public function applyYalidineEvent(Order $order, array $eventData, string $source = 'webhook'): array
    {
        $eventType = strtolower(trim((string) ($eventData['event_type'] ?? '')));
        $rawStatus = trim((string) ($eventData['status'] ?? ''));
        $reason = trim((string) ($eventData['reason'] ?? ''));
        $tracking = trim((string) ($eventData['tracking'] ?? ''));
        $incomingPrice = isset($eventData['price']) && is_numeric($eventData['price']) ? round((float) $eventData['price'], 2) : null;
        $isDeleted = !empty($eventData['is_deleted']) || $this->isDeletedEvent($eventType, $rawStatus, $eventData, []);

        $cleanStatus = mb_strtolower($rawStatus, 'UTF-8');
        $postActions = [];
        $changed = false;

        $txResult = DB::transaction(function () use (
            $order,
            $eventType,
            $rawStatus,
            $cleanStatus,
            $reason,
            $tracking,
            $incomingPrice,
            $isDeleted,
            &$postActions,
            &$changed
        ) {
            $lockedOrder = Order::with(['orderItems', 'vendorTransaction', 'vendor'])
                ->where('id', $order->id)
                ->lockForUpdate()
                ->first();

            if (!$lockedOrder) {
                return ['changed' => false, 'status' => 'not_found'];
            }

            $prevStatusId = (int) $lockedOrder->order_status_id;
            $prevParcelStatus = trim((string) ($lockedOrder->yalidine_parcel_status ?? $lockedOrder->yalidine_status ?? ''));
            $prevLastEvent = trim((string) ($lockedOrder->yalidine_last_event ?? ''));
            $isTerminalAlready = in_array($prevStatusId, [
                Constants::orderDeliveredStatus,
                Constants::orderCancelledStatus,
                Constants::orderReturnedStatus,
            ], true);

            if ($tracking !== '' && empty($lockedOrder->yalidine_tracking)) {
                $lockedOrder->yalidine_tracking = $tracking;
            }

            // 6. Check Price / COD change in Yalidine for non-finalized orders
            if ($incomingPrice !== null && $incomingPrice >= 0 && !$isTerminalAlready && !$isDeleted) {
                $walletUsed = max(
                    (float) ($lockedOrder->wallet_amount_used ?? 0),
                    (float) ($lockedOrder->wallet_paid ?? 0)
                );
                $deliveryFee = (float) ($lockedOrder->delivery_fee ?? 0);
                $hasSyncedCol = Schema::hasColumn('psx_orders', 'yalidine_synced_cod');
                $expectedCod = ($hasSyncedCol && $lockedOrder->yalidine_synced_cod !== null)
                    ? (float) $lockedOrder->yalidine_synced_cod
                    : max(0.0, round((float) $lockedOrder->total_price - $deliveryFee - $walletUsed, 2));

                if ($hasSyncedCol && $lockedOrder->yalidine_synced_cod === null && abs($incomingPrice - $expectedCod) < 1.0) {
                    $lockedOrder->yalidine_synced_cod = $incomingPrice;
                    $lockedOrder->save();
                    $changed = true;
                } elseif (abs($incomingPrice - $expectedCod) >= 1.0) {
                    $newTotal = round($incomingPrice + $deliveryFee + $walletUsed, 2);
                    if ($hasSyncedCol) {
                        $lockedOrder->yalidine_synced_cod = $incomingPrice;
                    }
                    if (Schema::hasColumn('psx_orders', 'cod_remaining')) {
                        $lockedOrder->cod_remaining = $incomingPrice;
                    }
                    $lockedOrder->total_price = $newTotal;
                    $lockedOrder->save();

                    if ($lockedOrder->vendorTransaction && (int) $lockedOrder->vendorTransaction->vendor_payment_status_id !== 2) {
                        $lockedOrder->vendorTransaction->payment_amount = $newTotal;
                        $lockedOrder->vendorTransaction->save();
                    }

                    $oldFmt = number_format($expectedCod, 0, '.', ' ');
                    $newFmt = number_format($incomingPrice, 0, '.', ' ');
                    $currentChatStatus = $this->resolveChatStatusForOrder($lockedOrder);
                    $postActions[] = [
                        'order_status' => $currentChatStatus,
                        'legacy_status' => null,
                        'message' => "Montant COD de la commande #{$lockedOrder->order_code} modifié sur Yalidine : {$oldFmt} DA → {$newFmt} DA",
                        'title' => "Commande #{$lockedOrder->order_code}",
                        'recipient' => 'both',
                        'high_priority' => false,
                        'push_type' => 'yalidine_price_adjusted',
                    ];
                    $changed = true;
                }
            }

            // 1. Deleted manually in Yalidine
            if ($isDeleted) {
                if ($prevStatusId === Constants::orderDeliveredStatus || $prevStatusId === Constants::orderCancelledStatus) {
                    $this->touchSyncTimestamp($lockedOrder);
                    $lockedOrder->save();
                    return ['changed' => $changed, 'order' => $lockedOrder];
                }

                $cancelReason = $reason !== '' ? $reason : 'Colis supprimé manuellement dans Yalidine.';
                $lockedOrder->order_status_id = Constants::orderCancelledStatus;
                $lockedOrder->yalidine_parcel_status = 'deleted';
                $lockedOrder->yalidine_status = 'Supprimé chez Yalidine';
                if (Schema::hasColumn('psx_orders', 'yalidine_delivery_attempt_failed')) {
                    $lockedOrder->yalidine_delivery_attempt_failed = 0;
                }
                if (Schema::hasColumn('psx_orders', 'yalidine_last_event')) {
                    $lockedOrder->yalidine_last_event = 'parcel.deleted';
                }
                $lockedOrder->status_reason = $cancelReason;
                $this->touchSyncTimestamp($lockedOrder);
                $lockedOrder->save();

                $this->refundBuyerIfApplicable($lockedOrder, $cancelReason);
                $this->restoreOrderedItemsIfEligible($lockedOrder);

                $postActions[] = [
                    'order_status' => 'cancelled',
                    'legacy_status' => 'cancelled',
                    'message' => "Commande #{$lockedOrder->order_code} annulée (colis supprimé sur Yalidine)",
                    'title' => "Commande #{$lockedOrder->order_code} annulée",
                    'recipient' => 'both',
                    'high_priority' => true,
                    'push_type' => 'yalidine_parcel_deleted',
                ];
                $changed = true;

                return ['changed' => true, 'order' => $lockedOrder];
            }

            // 2. Delivered & Paid
            if ($this->isDeliveredEvent($eventType, $cleanStatus)) {
                $wasAlreadySettled = ($prevStatusId === Constants::orderDeliveredStatus)
                    && (
                        (int) ($lockedOrder->is_wallet_credited ?? 0) === 1
                        || !empty($lockedOrder->wallet_credited_at)
                        || !empty($lockedOrder->vendor_credited_at)
                    );

                $creditRes = $this->walletService->creditForOrder($lockedOrder);
                $lockedOrder->refresh();

                if ($rawStatus !== '') {
                    $lockedOrder->yalidine_parcel_status = $rawStatus;
                    $lockedOrder->yalidine_status = $rawStatus;
                } elseif (empty($lockedOrder->yalidine_parcel_status)) {
                    $lockedOrder->yalidine_parcel_status = 'Livré';
                    $lockedOrder->yalidine_status = 'Livré';
                }
                if (Schema::hasColumn('psx_orders', 'yalidine_delivery_attempt_failed')) {
                    $lockedOrder->yalidine_delivery_attempt_failed = 0;
                }
                if (Schema::hasColumn('psx_orders', 'yalidine_last_event')) {
                    $lockedOrder->yalidine_last_event = 'parcel.delivered';
                }
                $this->touchSyncTimestamp($lockedOrder);
                $lockedOrder->save();

                if (!$wasAlreadySettled && !empty($creditRes['success']) && empty($creditRes['already_credited'])) {
                    $netAmount = (float) ($creditRes['credited_amount'] ?? 0);
                    $netFmt = number_format($netAmount, 0, '.', ' ');
                    $postActions[] = [
                        'order_status' => 'delivered',
                        'legacy_status' => 'delivered',
                        'message' => "Commande #{$lockedOrder->order_code} livrée et payée — {$netFmt} DA crédités au portefeuille vendeur",
                        'title' => "Commande #{$lockedOrder->order_code} livrée & payée",
                        'recipient' => 'both',
                        'high_priority' => true,
                        'push_type' => 'yalidine_delivered_paid',
                    ];
                    $changed = true;
                } elseif (!$wasAlreadySettled && $prevStatusId !== Constants::orderDeliveredStatus) {
                    $postActions[] = [
                        'order_status' => 'delivered',
                        'legacy_status' => 'delivered',
                        'message' => "Commande #{$lockedOrder->order_code} livrée et payée",
                        'title' => "Commande #{$lockedOrder->order_code} livrée",
                        'recipient' => 'both',
                        'high_priority' => true,
                        'push_type' => 'yalidine_delivered_paid',
                    ];
                    $changed = true;
                }

                return ['changed' => $changed, 'order' => $lockedOrder];
            }

            // 4. Returned Parcel
            if ($this->isReturnedEvent($eventType, $cleanStatus)) {
                $wasSameReturn = ($prevStatusId === Constants::orderReturnedStatus && $prevParcelStatus === $rawStatus);
                $returnReason = $reason !== '' ? $reason : "Colis retourné par Yalidine ({$rawStatus})";

                $lockedOrder->order_status_id = Constants::orderReturnedStatus;
                $lockedOrder->yalidine_parcel_status = $rawStatus !== '' ? $rawStatus : 'Retourné';
                $lockedOrder->yalidine_status = $lockedOrder->yalidine_parcel_status;
                if (Schema::hasColumn('psx_orders', 'yalidine_delivery_attempt_failed')) {
                    $lockedOrder->yalidine_delivery_attempt_failed = 0;
                }
                if (Schema::hasColumn('psx_orders', 'yalidine_last_event')) {
                    $lockedOrder->yalidine_last_event = 'parcel.returned';
                }
                if (empty($lockedOrder->status_reason)) {
                    $lockedOrder->status_reason = $returnReason;
                }
                $this->touchSyncTimestamp($lockedOrder);
                $lockedOrder->save();

                $this->refundBuyerIfApplicable($lockedOrder, $returnReason);
                $this->restoreOrderedItemsIfEligible($lockedOrder);

                if (!$wasSameReturn) {
                    $postActions[] = [
                        'order_status' => 'returned',
                        'legacy_status' => 'returned',
                        'message' => "Commande #{$lockedOrder->order_code} marquée comme retournée par Yalidine" . ($rawStatus !== '' ? " ({$rawStatus})" : ''),
                        'title' => "Colis retourné #{$lockedOrder->order_code}",
                        'recipient' => 'both',
                        'high_priority' => true,
                        'push_type' => 'yalidine_returned',
                    ];
                    $changed = true;
                }

                return ['changed' => $changed, 'order' => $lockedOrder];
            }

            // Cancelled explicitly by Yalidine status
            if ($this->isCancelledEvent($eventType, $cleanStatus)) {
                if ($prevStatusId === Constants::orderCancelledStatus || $prevStatusId === Constants::orderDeliveredStatus) {
                    $this->touchSyncTimestamp($lockedOrder);
                    $lockedOrder->save();
                    return ['changed' => $changed, 'order' => $lockedOrder];
                }

                $cancelReason = $reason !== '' ? $reason : "Annulation Yalidine ({$rawStatus})";
                $lockedOrder->order_status_id = Constants::orderCancelledStatus;
                $lockedOrder->yalidine_parcel_status = $rawStatus;
                $lockedOrder->yalidine_status = $rawStatus;
                if (Schema::hasColumn('psx_orders', 'yalidine_delivery_attempt_failed')) {
                    $lockedOrder->yalidine_delivery_attempt_failed = 0;
                }
                if (Schema::hasColumn('psx_orders', 'yalidine_last_event')) {
                    $lockedOrder->yalidine_last_event = 'parcel.cancelled';
                }
                $lockedOrder->status_reason = $cancelReason;
                $this->touchSyncTimestamp($lockedOrder);
                $lockedOrder->save();

                $this->refundBuyerIfApplicable($lockedOrder, $cancelReason);
                $this->restoreOrderedItemsIfEligible($lockedOrder);

                $postActions[] = [
                    'order_status' => 'cancelled',
                    'legacy_status' => 'cancelled',
                    'message' => "Commande #{$lockedOrder->order_code} annulée par Yalidine ({$rawStatus})",
                    'title' => "Commande #{$lockedOrder->order_code} annulée",
                    'recipient' => 'both',
                    'high_priority' => true,
                    'push_type' => 'yalidine_cancelled',
                ];
                $changed = true;

                return ['changed' => true, 'order' => $lockedOrder];
            }

            // Guard against overriding terminal orders with delayed non-terminal status webhooks
            if ($isTerminalAlready) {
                $this->touchSyncTimestamp($lockedOrder);
                $lockedOrder->save();
                return ['changed' => $changed, 'order' => $lockedOrder];
            }

            // 3. Buyer Not Answering / Failed Delivery Attempt
            if ($this->isDeliveryAttemptFailedEvent($eventType, $cleanStatus)) {
                $isNewAttemptAlert = ($prevLastEvent !== 'delivery_attempt_failed')
                    || ($rawStatus !== '' && mb_strtolower($prevParcelStatus, 'UTF-8') !== $cleanStatus);

                $lockedOrder->order_status_id = Constants::orderDeliveringStatus;
                $lockedOrder->yalidine_parcel_status = $rawStatus !== '' ? $rawStatus : 'Tentative échouée';
                $lockedOrder->yalidine_status = $lockedOrder->yalidine_parcel_status;
                if (Schema::hasColumn('psx_orders', 'yalidine_delivery_attempt_failed')) {
                    $lockedOrder->yalidine_delivery_attempt_failed = 1;
                }
                if (Schema::hasColumn('psx_orders', 'yalidine_last_event')) {
                    $lockedOrder->yalidine_last_event = 'delivery_attempt_failed';
                }
                if ($reason !== '') {
                    $lockedOrder->status_reason = $reason;
                }
                $this->touchSyncTimestamp($lockedOrder);
                $lockedOrder->save();

                if ($isNewAttemptAlert) {
                    $postActions[] = [
                        'order_status' => 'delivery_attempt_failed',
                        'legacy_status' => 'in_delivery',
                        'message' => "Yalidine a tenté de livrer la commande #{$lockedOrder->order_code}, mais vous n'étiez pas joignable. Veuillez garder votre téléphone disponible pour le prochain appel du livreur.",
                        'title' => "Tentative de livraison #{$lockedOrder->order_code}",
                        'recipient' => 'buyer',
                        'high_priority' => true,
                        'push_type' => 'yalidine_delivery_attempt_failed',
                    ];
                    $changed = true;
                }

                return ['changed' => $changed, 'order' => $lockedOrder];
            }

            // 5. In-Transit / Dispatched / Center / Preparing updates
            if ($rawStatus !== '') {
                $statusChanged = mb_strtolower($prevParcelStatus, 'UTF-8') !== $cleanStatus;
                $isTransitOrOut = $this->isDeliveringEvent($cleanStatus);
                $isPrep = $this->isPreparingEvent($cleanStatus);

                $lockedOrder->order_status_id = Constants::orderDeliveringStatus;
                $lockedOrder->yalidine_parcel_status = $rawStatus;
                $lockedOrder->yalidine_status = $rawStatus;
                if (Schema::hasColumn('psx_orders', 'yalidine_delivery_attempt_failed')) {
                    $lockedOrder->yalidine_delivery_attempt_failed = 0;
                }
                if (Schema::hasColumn('psx_orders', 'yalidine_last_event')) {
                    $lockedOrder->yalidine_last_event = $isTransitOrOut ? 'parcel.in_transit' : ($isPrep ? 'parcel.preparing' : 'parcel.status_updated');
                }
                $this->touchSyncTimestamp($lockedOrder);
                $lockedOrder->save();

                $chatStatus = ($isPrep && !empty($lockedOrder->yalidine_tracking) && !$isTransitOrOut)
                    ? 'accepted'
                    : 'delivering';

                if ($statusChanged && $this->isMajorMilestone($cleanStatus)) {
                    $postActions[] = [
                        'order_status' => $chatStatus,
                        'legacy_status' => 'in_delivery',
                        'message' => "Suivi Yalidine #{$lockedOrder->order_code} : {$rawStatus}" . (!empty($lockedOrder->yalidine_tracking) ? " ({$lockedOrder->yalidine_tracking})" : ''),
                        'title' => "Suivi commande #{$lockedOrder->order_code}",
                        'recipient' => 'buyer',
                        'high_priority' => false,
                        'push_type' => 'yalidine_transit_update',
                    ];
                    $changed = true;
                }

                return ['changed' => $changed, 'order' => $lockedOrder];
            }

            return ['changed' => $changed, 'order' => $lockedOrder];
        });

        // Dispatch post-commit chat events, legacy RTDB sync & FCM pushes
        $freshOrder = $txResult['order'] ?? $order->fresh(['orderItems.item', 'vendor']);
        foreach ($postActions as $act) {
            try {
                if (!empty($act['legacy_status']) && $freshOrder instanceof Order) {
                    $this->chatNotiService->updateOrderActionStatus($freshOrder, (string) $act['legacy_status']);
                }
                if ($freshOrder instanceof Order) {
                    $this->messagingService->appendOrderEvent(
                        $freshOrder,
                        (string) $act['order_status'],
                        (string) $act['message'],
                        (string) $act['title'],
                        (string) $act['message'],
                        (string) $act['recipient'],
                        (bool) ($act['high_priority'] ?? false),
                        (string) ($act['push_type'] ?? '')
                    );
                }
            } catch (\Throwable $e) {
                Log::warning("YalidineSyncService post-action notification error for order #{$order->id}: " . $e->getMessage());
            }
        }

        return [
            'changed' => $changed,
            'source' => $source,
            'notifications' => count($postActions),
        ];
    }

    protected function touchSyncTimestamp(Order $order): void
    {
        if (Schema::hasColumn('psx_orders', 'yalidine_last_synced_at')) {
            $order->yalidine_last_synced_at = now();
        }
    }

    protected function resolveChatStatusForOrder(Order $order): string
    {
        return match ((int) $order->order_status_id) {
            Constants::orderPendingStatus => 'pending',
            Constants::orderApprovedStatus => 'accepted',
            Constants::orderDeliveringStatus => ((int) ($order->yalidine_delivery_attempt_failed ?? 0) === 1) ? 'delivery_attempt_failed' : 'delivering',
            Constants::orderDeliveredStatus => 'delivered',
            Constants::orderReturnedStatus => 'returned',
            Constants::orderCancelledStatus => 'cancelled',
            default => 'accepted',
        };
    }

    protected function refundBuyerIfApplicable(Order $lockedOrder, string $reason): void
    {
        $walletUsed = max(
            (float) ($lockedOrder->wallet_amount_used ?? 0),
            (float) ($lockedOrder->wallet_paid ?? 0)
        );
        $wasSellerCredited = ((int) ($lockedOrder->is_wallet_credited ?? 0) === 1)
            || !empty($lockedOrder->wallet_credited_at)
            || !empty($lockedOrder->vendor_credited_at);

        if ($walletUsed > 0 || $wasSellerCredited) {
            $this->walletService->reverseOrderFunds($lockedOrder, $reason);
        } elseif ($lockedOrder->vendorTransaction) {
            $lockedOrder->vendorTransaction->vendor_payment_status_id = 3; // Cancelled / unpaid
            $lockedOrder->vendorTransaction->save();
        }
    }

    protected function restoreOrderedItemsIfEligible(Order $lockedOrder): void
    {
        try {
            $lockedOrder->loadMissing('orderItems');
            foreach ($lockedOrder->orderItems as $oi) {
                if (empty($oi->item_id)) {
                    continue;
                }
                $hasOtherActiveOrder = DB::table('psx_order_items as poi')
                    ->join('psx_orders as po', 'po.id', '=', 'poi.order_id')
                    ->where('poi.item_id', $oi->item_id)
                    ->where('po.id', '<>', $lockedOrder->id)
                    ->where('po.is_payment_fail', 0)
                    ->whereNotIn('po.order_status_id', [
                        Constants::orderCancelledStatus,
                        Constants::orderReturnedStatus,
                    ])
                    ->exists();

                if (!$hasOtherActiveOrder) {
                    DB::table('psx_items')
                        ->where('id', $oi->item_id)
                        ->update([
                            'is_sold_out' => 0,
                            'is_available' => 1,
                        ]);
                }
            }
        } catch (\Throwable $e) {
            Log::warning("restoreOrderedItemsIfEligible error for order #{$lockedOrder->id}: " . $e->getMessage());
        }
    }

    protected function isDeletedEvent(string $eventType, string $rawStatus, array $data, array $event): bool
    {
        if (in_array($eventType, ['parcel.deleted', 'parcel_deleted', 'deleted'], true)) {
            return true;
        }
        if (!empty($data['is_deleted']) || !empty($data['deleted']) || !empty($event['is_deleted'])) {
            return true;
        }
        $lower = mb_strtolower($rawStatus, 'UTF-8');
        return str_contains($lower, 'supprim') || $lower === 'deleted';
    }

    protected function isDeliveredEvent(string $eventType, string $cleanStatus): bool
    {
        if (in_array($eventType, ['parcel.delivered', 'parcel_delivered'], true)) {
            return true;
        }
        if ($cleanStatus === '') {
            return false;
        }
        return in_array($cleanStatus, ['livré', 'livre', 'delivered', 'recu', 'reçu', 'livré et payé'], true)
            || (str_contains($cleanStatus, 'livré') && !str_contains($cleanStatus, 'non livré') && !str_contains($cleanStatus, 'échec'))
            || (str_contains($cleanStatus, 'delivered') && !str_contains($cleanStatus, 'not delivered') && !str_contains($cleanStatus, 'fail'));
    }

    protected function isDeliveryAttemptFailedEvent(string $eventType, string $cleanStatus): bool
    {
        if (in_array($eventType, ['parcel.delivery_attempt_failed', 'delivery_attempt_failed'], true)) {
            return true;
        }
        foreach ([
            'tentative échouée',
            'tentative echouee',
            'echec livraison',
            'échec livraison',
            'client ne répond pas',
            'client ne repond pas',
            'ne répond pas',
            'ne repond pas',
            'pas de réponse',
            'pas de reponse',
            'injoignable',
            'non livré',
            'non livre',
            'delivery_attempt_failed',
            'failed attempt',
        ] as $kw) {
            if (str_contains($cleanStatus, $kw)) {
                return true;
            }
        }
        return false;
    }

    protected function isReturnedEvent(string $eventType, string $cleanStatus): bool
    {
        if (in_array($eventType, ['parcel.returned', 'parcel_returned'], true)) {
            return true;
        }
        foreach ([
            'retour prêt à récupérer',
            'retour pret a recuperer',
            'retour vers vendeur',
            'retourné au vendeur',
            'retourne au vendeur',
            'retour transfer',
            'retourné',
            'retourne',
            'returned',
            'retour',
        ] as $kw) {
            if (str_contains($cleanStatus, $kw)) {
                return true;
            }
        }
        return false;
    }

    protected function isCancelledEvent(string $eventType, string $cleanStatus): bool
    {
        if (in_array($eventType, ['parcel.cancelled', 'parcel_cancelled'], true)) {
            return true;
        }
        return in_array($cleanStatus, ['annulé', 'annule', 'cancelled', 'canceled'], true)
            || str_contains($cleanStatus, 'annul');
    }

    protected function isPreparingEvent(string $cleanStatus): bool
    {
        return in_array($cleanStatus, [
            'en préparation',
            'en preparation',
            'pas encore expédié',
            'pas encore expedie',
            'en attente',
            'pending',
            'confirmed',
            'dispatched',
        ], true);
    }

    protected function isDeliveringEvent(string $cleanStatus): bool
    {
        foreach ([
            'expédié',
            'expedie',
            'ramassé',
            'ramasse',
            'en transit',
            'centre',
            'vers wilaya',
            'reçu à wilaya',
            'recu a wilaya',
            'sorti en livraison',
            'in_transit',
            'delivering',
            'en cours',
            'en_cours',
        ] as $kw) {
            if (str_contains($cleanStatus, $kw)) {
                return true;
            }
        }
        return false;
    }

    protected function isMajorMilestone(string $cleanStatus): bool
    {
        foreach ([
            'ramassé',
            'ramasse',
            'expédié',
            'expedie',
            'centre',
            'reçu à wilaya',
            'recu a wilaya',
            'vers wilaya',
            'sorti en livraison',
            'en transit',
            'en préparation',
            'en preparation',
        ] as $kw) {
            if (str_contains($cleanStatus, $kw)) {
                return true;
            }
        }
        return false;
    }
}
