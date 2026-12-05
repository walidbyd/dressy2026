<?php

namespace App\Services;

use App\Models\DressyConversation;
use App\Models\DressyMessage;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;
use Modules\Core\Constants\Constants;
use Modules\Core\Entities\Item\Item;
use Modules\Core\Entities\Notification\ChatNoti;
use Modules\Core\Entities\Vendor\Vendor;
use Modules\StoreFront\VendorPanel\Entities\Order;
use Modules\StoreFront\VendorPanel\Transformers\Api\App\V1_0\Order\OrderHistoryApiResource;

class DressyMessagingService
{
    public function isAuthorizedMobileAdmin(int $userId): bool
    {
        if ($userId <= 0) {
            return false;
        }
        $user = DB::table('users')
            ->select('email', 'is_mobile_admin', 'is_banned')
            ->where('id', $userId)
            ->first();
        if (! $user || (int) ($user->is_banned ?? 0) === 1) {
            return false;
        }
        return (int) ($user->is_mobile_admin ?? 0) === 1
            || strtolower((string) ($user->email ?? '')) === 'biadwalid@gmail.com';
    }

    public function ensureDressySupportAccount(): array
    {
        $srcLogo = public_path('images/dressy_support_avatar.png');
        $dstDir = public_path(trim(Constants::originPath, '/'));
        $dstLogo = $dstDir . DIRECTORY_SEPARATOR . 'dressy_support_avatar.png';
        if (File::exists($srcLogo) && ! File::exists($dstLogo)) {
            if (! File::isDirectory($dstDir)) {
                File::makeDirectory($dstDir, 0755, true);
            }
            File::copy($srcLogo, $dstLogo);
        }

        $user = DB::table('users')->whereRaw('LOWER(email) = ?', ['support@dressy.dz'])->first();
        if (! $user) {
            $userId = (int) DB::table('users')->insertGetId([
                'name' => 'Dressy',
                'username' => 'dressy',
                'email' => 'support@dressy.dz',
                'email_verified_at' => Carbon::now(),
                'password' => Hash::make(Str::random(40)),
                'user_is_sys_admin' => 0,
                'user_cover_photo' => 'dressy_support_avatar.png',
                'role_id' => '1',
                'status' => 1,
                'is_banned' => 0,
                'verify_types' => '1',
                'added_date_timestamp' => (string) time(),
                'added_date' => Carbon::now(),
                'added_user_id' => 1,
            ]);
        } else {
            $userId = (int) $user->id;
        }

        $vendor = DB::table('psx_vendors')->where('owner_user_id', $userId)->first();
        if (! $vendor) {
            $vendorId = (int) DB::table('psx_vendors')->insertGetId([
                'owner_user_id' => $userId,
                'name' => 'Dressy',
                'email' => 'support@dressy.dz',
                'phone' => '',
                'address' => 'Alger, Algérie',
                'description' => 'Service client officiel Dressy',
                'status' => 2,
                'currency_id' => 16,
                'added_user_id' => $userId,
                'added_date' => Carbon::now(),
            ]);
        } else {
            $vendorId = (int) $vendor->id;
        }

        return ['user_id' => $userId, 'vendor_id' => $vendorId];
    }

    public function findOrCreateConversation(
        int $itemId,
        int $buyerUserId,
        int $vendorId,
        ?int $orderId = null
    ): DressyConversation {
        $conv = DressyConversation::where('item_id', $itemId)
            ->where('buyer_user_id', $buyerUserId)
            ->where('vendor_id', $vendorId)
            ->first();

        if (!$conv) {
            $conv = DressyConversation::create([
                'item_id' => $itemId,
                'buyer_user_id' => $buyerUserId,
                'vendor_id' => $vendorId,
                'last_order_id' => $orderId,
                'last_message_text' => '',
                'last_message_at' => Carbon::now(),
                'buyer_unread_count' => 0,
                'vendor_unread_count' => 0,
            ]);
        } elseif ($orderId && (int) $conv->last_order_id !== $orderId) {
            $conv->last_order_id = $orderId;
            $conv->save();
        }

        return $conv;
    }

    protected function recordInAppNotification(
        int $itemId,
        int $buyerUserId,
        int $sellerUserId,
        string $recipient,
        string $type,
        string $messageText,
        string $title = '',
        int $addedByUserId = 0,
        ?int $orderId = null,
        ?string $orderCode = null,
        ?int $conversationId = null,
        string $messageType = 'order_event',
        string $actionStatus = 'none'
    ): void {
        try {
            $cleanMsg = trim($messageText);
            if ($cleanMsg === '' || $itemId <= 0 || $buyerUserId <= 0 || $sellerUserId <= 0) {
                return;
            }
            if (!Schema::hasTable('psx_chat_notis')) {
                return;
            }

            static $hasConvCol = null;
            static $hasTitleCol = null;
            if ($hasConvCol === null) {
                $hasConvCol = Schema::hasColumn('psx_chat_notis', 'conversation_id');
                $hasTitleCol = Schema::hasColumn('psx_chat_notis', 'notification_title');
            }

            $targets = [];
            if ($recipient === 'vendor' || $recipient === 'seller' || $recipient === 'both') {
                $targets[] = Constants::chatFromBuyer;
            }
            if ($recipient === 'buyer' || $recipient === 'both') {
                $targets[] = Constants::chatFromSeller;
            }

            foreach ($targets as $chatFlag) {
                $noti = new ChatNoti();
                $noti->item_id = $itemId;
                $noti->buyer_user_id = $buyerUserId;
                $noti->seller_user_id = $sellerUserId;
                $noti->order_id = $orderId;
                $noti->order_code = $orderCode;
                if ($hasConvCol && $conversationId) {
                    $noti->conversation_id = $conversationId;
                }
                if ($hasTitleCol && trim($title) !== '') {
                    $noti->notification_title = mb_substr(trim($title), 0, 250);
                }
                $noti->message_type = $messageType;
                $noti->action_status = $actionStatus;
                $noti->type = $type;
                $noti->chat_noti_message = mb_substr($cleanMsg, 0, 250);
                $noti->chat_flag = $chatFlag;
                $noti->is_read = 0;
                $noti->added_user_id = $addedByUserId > 0 ? $addedByUserId : $buyerUserId;
                $noti->save();
            }
        } catch (\Throwable $e) {
            \Illuminate\Support\Facades\Log::warning('recordInAppNotification failed: ' . $e->getMessage());
        }
    }

    public function appendOrderEvent(
        Order $order,
        string $orderStatus,
        string $messageText,
        string $pushTitle = '',
        string $pushBody = '',
        string $recipient = 'both',
        bool $highPriority = false,
        string $pushType = ''
    ): ?DressyMessage {
        if (!Schema::hasTable('dressy_conversations') || !Schema::hasTable('dressy_messages')) {
            return null;
        }

        $order->loadMissing(['orderItems.item', 'vendor']);
        $buyerUserId = (int) ($order->user_id ?: $order->added_user_id ?: 0);
        $firstItem = $order->orderItems->first();
        $itemId = (int) ($firstItem?->item_id ?? 0);
        $vendorId = VendorResolver::resolveVendorId(
            $order->vendor_id ? (int) $order->vendor_id : null,
            $firstItem?->item?->added_user_id ? (int) $firstItem->item->added_user_id : null
        );

        if ($buyerUserId <= 0 || $itemId <= 0 || !$vendorId) {
            return null;
        }

        $conv = $this->findOrCreateConversation($itemId, $buyerUserId, $vendorId, (int) $order->id);
        $vendorOwnerId = VendorResolver::resolveOwnerUserId($vendorId);

        // Keep all existing order_event cards for this order in sync with live status
        DressyMessage::where('order_id', $order->id)
            ->where('message_type', 'order_event')
            ->update(['order_status' => $orderStatus]);

        $msg = DressyMessage::create([
            'conversation_id' => $conv->id,
            'sender_user_id' => $buyerUserId,
            'sender_role' => 'system',
            'message_type' => 'order_event',
            'message' => $messageText,
            'order_id' => $order->id,
            'order_status' => $orderStatus,
        ]);

        $conv->last_order_id = $order->id;
        $conv->last_message_text = $messageText;
        $conv->last_message_at = Carbon::now();
        if ($recipient === 'buyer' || $recipient === 'both') {
            $conv->buyer_unread_count = (int) $conv->buyer_unread_count + 1;
        }
        if ($recipient === 'vendor' || $recipient === 'seller' || $recipient === 'both') {
            $conv->vendor_unread_count = (int) $conv->vendor_unread_count + 1;
        }
        $conv->save();

        $title = $pushTitle !== '' ? $pushTitle : "Commande #{$order->order_code}";
        $body = $pushBody !== '' ? $pushBody : $messageText;
        $priorityPayload = $highPriority ? ['priority' => 'high'] : [];
        $notiType = ($orderStatus === 'pending') ? 'ORDER_PLACED' : 'ORDER_UPDATE';

        if ($vendorOwnerId) {
            $this->recordInAppNotification(
                itemId: $itemId,
                buyerUserId: $buyerUserId,
                sellerUserId: (int) $vendorOwnerId,
                recipient: $recipient,
                type: $notiType,
                messageText: $body,
                title: $title,
                addedByUserId: $buyerUserId,
                orderId: (int) $order->id,
                orderCode: (string) $order->order_code,
                conversationId: (int) $conv->id,
                messageType: 'order_event',
                actionStatus: $orderStatus
            );
        }

        if (($recipient === 'vendor' || $recipient === 'seller' || $recipient === 'both') && $vendorOwnerId && $vendorOwnerId !== $buyerUserId) {
            PushHelper::sendToUser($vendorOwnerId, $body, Constants::chatNotiFlag, array_merge($priorityPayload, [
                'title' => $title,
                'sender_name' => $title,
                'sender_profile_photo' => '',
                'type' => $pushType !== '' ? $pushType : 'order_sale',
                'order_id' => (string) $order->id,
                'order_code' => (string) $order->order_code,
                'order_status' => $orderStatus,
                'conversation_id' => (string) $conv->id,
                'item_id' => (string) $itemId,
                'buyer_user_id' => (string) $buyerUserId,
                'seller_user_id' => (string) $vendorOwnerId,
            ]));
        }
        if (($recipient === 'buyer' || $recipient === 'both') && $buyerUserId > 0) {
            PushHelper::sendToUser($buyerUserId, $body, Constants::chatNotiFlag, array_merge($priorityPayload, [
                'title' => $title,
                'sender_name' => $title,
                'sender_profile_photo' => '',
                'type' => $pushType !== '' ? $pushType : 'order_purchase',
                'order_id' => (string) $order->id,
                'order_code' => (string) $order->order_code,
                'order_status' => $orderStatus,
                'conversation_id' => (string) $conv->id,
                'item_id' => (string) $itemId,
                'buyer_user_id' => (string) $buyerUserId,
                'seller_user_id' => (string) ($vendorOwnerId ?? ''),
            ]));
        }

        return $msg;
    }

    public function sendChatMessage(
        int $conversationId,
        int $senderUserId,
        ?string $message = null,
        ?string $imageUrl = null,
        bool $asDressySupport = false
    ): DressyMessage {
        $conv = DressyConversation::findOrFail($conversationId);
        $vendorOwnerId = VendorResolver::resolveOwnerUserId((int) $conv->vendor_id);
        $support = $this->ensureDressySupportAccount();
        $isSupportConv = ((int) $conv->vendor_id === (int) $support['vendor_id']);
        $isAdminSender = $isSupportConv && $this->isAuthorizedMobileAdmin($senderUserId)
            && ($asDressySupport || $senderUserId !== (int) $conv->buyer_user_id);

        if ($isAdminSender) {
            $senderRole = 'vendor';
            $effectiveSenderUserId = (int) $support['user_id'];
            $recipientUserId = (int) $conv->buyer_user_id;
        } elseif ($senderUserId === (int) $conv->buyer_user_id) {
            $senderRole = 'buyer';
            $effectiveSenderUserId = $senderUserId;
            $recipientUserId = $vendorOwnerId;
        } elseif ($vendorOwnerId && $senderUserId === (int) $vendorOwnerId) {
            $senderRole = 'vendor';
            $effectiveSenderUserId = $senderUserId;
            $recipientUserId = (int) $conv->buyer_user_id;
        } else {
            abort(403, 'Non autorisé pour cette conversation.');
        }

        $cleanText = trim((string) ($message ?? ''));
        $cleanImg = trim((string) ($imageUrl ?? ''));
        if ($cleanText === '' && $cleanImg === '') {
            abort(422, 'Le message ne peut pas être vide.');
        }

        $msgType = ($cleanImg !== '' && $cleanText === '') ? 'image' : 'text';

        $msg = DressyMessage::create([
            'conversation_id' => $conv->id,
            'sender_user_id' => $effectiveSenderUserId,
            'sender_role' => $senderRole,
            'message_type' => $msgType,
            'message' => $cleanText,
            'image_url' => $cleanImg !== '' ? $cleanImg : null,
        ]);

        $conv->last_message_text = $cleanText;
        $conv->last_message_at = $msg->created_at ?? Carbon::now();
        if ($senderRole === 'buyer') {
            $conv->vendor_unread_count = (int) $conv->vendor_unread_count + 1;
        } else {
            $conv->buyer_unread_count = (int) $conv->buyer_unread_count + 1;
        }
        $conv->save();

        $senderRow = DB::table('users')->select('name', 'user_cover_photo')->where('id', $effectiveSenderUserId)->first();
        $senderName = $isSupportConv && $senderRole === 'vendor'
            ? 'Dressy'
            : (trim((string) ($senderRow?->name ?? '')) ?: 'Dressy');
        $senderAvatar = $isSupportConv && $senderRole === 'vendor'
            ? 'dressy_support_avatar.png'
            : (string) ($senderRow?->user_cover_photo ?? '');
        $preview = $cleanText !== '' ? mb_substr($cleanText, 0, 80) : '📷 Photo';
        $formattedPreview = "{$senderName}: {$preview}";

        if ($isSupportConv && $senderRole === 'buyer') {
            $adminIds = DB::table('users')
                ->where('status', 1)
                ->where('is_banned', 0)
                ->where(function ($q) {
                    $q->where('is_mobile_admin', 1)
                        ->orWhereRaw('LOWER(email) = ?', ['biadwalid@gmail.com']);
                })
                ->pluck('id');
            foreach ($adminIds as $aid) {
                $aid = (int) $aid;
                if ($aid > 0 && $aid !== $senderUserId) {
                    PushHelper::sendToUser($aid, $formattedPreview, Constants::chatNotiFlag, [
                        'title' => $senderName,
                        'sender_name' => $senderName,
                        'sender_profile_photo' => $senderAvatar,
                        'type' => 'chat_message',
                        'as_dressy_support' => '1',
                        'conversation_id' => (string) $conv->id,
                        'item_id' => (string) $conv->item_id,
                        'order_id' => (string) ($conv->last_order_id ?? ''),
                        'buyer_user_id' => (string) $conv->buyer_user_id,
                        'seller_user_id' => (string) ($vendorOwnerId ?? ''),
                    ]);
                }
            }
        } elseif ($recipientUserId && (int) $recipientUserId !== $effectiveSenderUserId) {
            if ($vendorOwnerId) {
                $this->recordInAppNotification(
                    itemId: (int) $conv->item_id,
                    buyerUserId: (int) $conv->buyer_user_id,
                    sellerUserId: (int) $vendorOwnerId,
                    recipient: $senderRole === 'buyer' ? 'vendor' : 'buyer',
                    type: Constants::chatMessageType,
                    messageText: $formattedPreview,
                    title: $senderName,
                    addedByUserId: $effectiveSenderUserId,
                    orderId: $conv->last_order_id ? (int) $conv->last_order_id : null,
                    orderCode: $conv->lastOrder?->order_code,
                    conversationId: (int) $conv->id,
                    messageType: $msgType,
                    actionStatus: 'chat'
                );
            }

            PushHelper::sendToUser((int) $recipientUserId, $formattedPreview, Constants::chatNotiFlag, [
                'title' => $senderName,
                'sender_name' => $senderName,
                'sender_profile_photo' => $senderAvatar,
                'type' => 'chat_message',
                'conversation_id' => (string) $conv->id,
                'item_id' => (string) $conv->item_id,
                'order_id' => (string) ($conv->last_order_id ?? ''),
                'buyer_user_id' => (string) $conv->buyer_user_id,
                'seller_user_id' => (string) ($vendorOwnerId ?? ''),
                'sender_id' => (string) $effectiveSenderUserId,
                'receiver_id' => (string) $recipientUserId,
            ]);
        }

        return $msg;
    }

    protected function resolveLiveOrderStatus(?Order $order, ?string $storedStatus = null): string
    {
        if (!$order) {
            return (string) ($storedStatus ?? '');
        }

        $statusId = (int) $order->order_status_id;
        if ($statusId === (int) Constants::orderPendingStatus) {
            return 'pending';
        }
        if ($statusId === (int) Constants::orderApprovedStatus) {
            return 'accepted';
        }
        if ($statusId === (int) Constants::orderDeliveringStatus) {
            if ((int) ($order->yalidine_delivery_attempt_failed ?? 0) === 1) {
                return 'delivery_attempt_failed';
            }
            $parcelStatus = mb_strtolower(trim((string) ($order->yalidine_parcel_status ?: ($order->yalidine_status ?? ''))), 'UTF-8');
            if ($parcelStatus !== '' && !in_array($parcelStatus, ['dispatched', 'en préparation', 'en preparation', 'confirmed', 'en attente', 'pending'], true)) {
                return 'delivering';
            }
            return !empty($order->yalidine_tracking) ? 'accepted' : 'delivering';
        }
        if ($statusId === (int) Constants::orderDeliveredStatus) {
            return 'delivered';
        }
        if ($statusId === (int) Constants::orderCancelledStatus) {
            return 'cancelled';
        }
        if ($statusId === (int) Constants::orderReturnedStatus) {
            return 'returned';
        }

        return (string) ($storedStatus ?: 'pending');
    }

    protected function resolveItemWilayaInfo(DressyConversation $conv, ?YalidineService $yalidine = null): array
    {
        try {
            $yalidine = $yalidine ?? app(YalidineService::class);
            $explicitFrom = $conv->lastOrder?->from_wilaya_id ?: $conv->item?->location_city_id;
            $wilayaId = $yalidine->resolveItemFromWilaya(
                $conv->item_id ? (int) $conv->item_id : null,
                $conv->vendor_id ? (int) $conv->vendor_id : null,
                $explicitFrom
            );
            $wilayaName = $wilayaId > 0 ? $yalidine->getWilayaNameFr($wilayaId) : '';
            return [
                'id' => $wilayaId > 0 ? (string) $wilayaId : '',
                'name' => (string) $wilayaName,
            ];
        } catch (\Throwable $e) {
            $fallbackId = (string) ($conv->lastOrder?->from_wilaya_id ?: $conv->item?->location_city_id ?? '');
            return ['id' => $fallbackId, 'name' => ''];
        }
    }

    public function getInbox(int $currentUserId): array
    {
        $currentVendorId = Vendor::where('owner_user_id', $currentUserId)->value('id');
        $yalidine = app(YalidineService::class);
        $wilayaCache = [];

        $convs = DressyConversation::with(['item.cover', 'buyer', 'vendor.owner', 'lastOrder'])
            ->where(function ($q) use ($currentUserId, $currentVendorId) {
                $q->where('buyer_user_id', $currentUserId);
                if ($currentVendorId) {
                    $q->orWhere('vendor_id', $currentVendorId);
                }
            })
            ->orderByDesc('last_message_at')
            ->orderByDesc('id')
            ->limit(100)
            ->get();

        return $convs->map(function (DressyConversation $c) use ($currentUserId, $yalidine, &$wilayaCache) {
            $isBuyer = ((int) $c->buyer_user_id === $currentUserId);
            $myRole = $isBuyer ? 'buyer' : 'vendor';
            $otherUser = $isBuyer ? ($c->vendor?->owner ?? null) : $c->buyer;
            $otherName = $isBuyer
                ? ($c->vendor?->name ?: ($otherUser?->name ?? ''))
                : ($otherUser?->name ?? '');
            $otherAvatar = $otherUser?->user_cover_photo ?? '';
            $itemCover = $c->item?->cover?->first()?->img_path ?? '';
            $cacheKey = (int) $c->item_id . '_' . (int) $c->vendor_id;
            if (!isset($wilayaCache[$cacheKey])) {
                $wilayaCache[$cacheKey] = $this->resolveItemWilayaInfo($c, $yalidine);
            }
            $wilayaInfo = $wilayaCache[$cacheKey];

            return [
                'id' => (int) $c->id,
                'item_id' => (int) $c->item_id,
                'item_title' => (string) ($c->item?->title ?? ''),
                'item_photo' => (string) $itemCover,
                'item_wilaya_id' => $wilayaInfo['id'],
                'item_wilaya_name' => $wilayaInfo['name'],
                'buyer_user_id' => (int) $c->buyer_user_id,
                'vendor_id' => (int) $c->vendor_id,
                'vendor_owner_user_id' => (int) ($c->vendor?->owner_user_id ?? 0),
                'my_role' => $myRole,
                'other_user_name' => (string) $otherName,
                'other_user_avatar' => (string) $otherAvatar,
                'last_order_id' => $c->last_order_id ? (int) $c->last_order_id : null,
                'last_order_code' => (string) ($c->lastOrder?->order_code ?? ''),
                'last_message_text' => (string) ($c->last_message_text ?? ''),
                'last_message_at' => $c->last_message_at?->toIso8601String(),
                'unread_count' => $isBuyer ? (int) $c->buyer_unread_count : (int) $c->vendor_unread_count,
            ];
        })->values()->all();
    }

    public function getMessages(int $conversationId, int $currentUserId, bool $asDressySupport = false): array
    {
        $conv = DressyConversation::with(['item.cover', 'buyer', 'vendor.owner', 'lastOrder'])
            ->findOrFail($conversationId);

        $vendorOwnerId = (int) ($conv->vendor?->owner_user_id ?? VendorResolver::resolveOwnerUserId((int) $conv->vendor_id) ?? 0);
        $support = $this->ensureDressySupportAccount();
        $isSupportConv = ((int) $conv->vendor_id === (int) $support['vendor_id']);
        $isAdminViewer = $isSupportConv && $this->isAuthorizedMobileAdmin($currentUserId)
            && ($asDressySupport || $currentUserId !== (int) $conv->buyer_user_id);

        if ($isAdminViewer) {
            $myRole = 'vendor';
            if ($conv->vendor_unread_count > 0) {
                $conv->vendor_unread_count = 0;
                $conv->save();
            }
        } elseif ($currentUserId === (int) $conv->buyer_user_id) {
            $myRole = 'buyer';
            if ($conv->buyer_unread_count > 0) {
                $conv->buyer_unread_count = 0;
                $conv->save();
            }
        } elseif ($vendorOwnerId > 0 && $currentUserId === $vendorOwnerId) {
            $myRole = 'vendor';
            if ($conv->vendor_unread_count > 0) {
                $conv->vendor_unread_count = 0;
                $conv->save();
            }
        } else {
            abort(403, 'Non autorisé.');
        }

        $yalidine = app(YalidineService::class);
        $wilayaInfo = $this->resolveItemWilayaInfo($conv, $yalidine);

        try {
            if ($conv->lastOrder) {
                app(YalidineSyncService::class)->syncOrderIfDue($conv->lastOrder, 60);
            }
        } catch (\Throwable $e) {}

        $msgs = DressyMessage::with('order')
            ->where('conversation_id', $conv->id)
            ->orderBy('id', 'asc')
            ->get()
            ->map(function (DressyMessage $m) use ($myRole, $wilayaInfo) {
                $ord = $m->order;
                $liveStatus = ($m->message_type === 'order_event' && $ord)
                    ? $this->resolveLiveOrderStatus($ord, $m->order_status)
                    : (string) ($m->order_status ?? '');

                return [
                    'id' => (int) $m->id,
                    'conversation_id' => (int) $m->conversation_id,
                    'sender_user_id' => (int) $m->sender_user_id,
                    'sender_role' => (string) $m->sender_role,
                    'message_type' => (string) $m->message_type,
                    'message' => (string) ($m->message ?? ''),
                    'image_url' => (string) ($m->image_url ?? ''),
                    'order_id' => $m->order_id ? (int) $m->order_id : null,
                    'order_status' => $liveStatus,
                    'order_code' => (string) ($ord?->order_code ?? ''),
                    'from_wilaya_id' => (string) ($ord?->from_wilaya_id ?: $wilayaInfo['id']),
                    'yalidine_tracking' => (string) ($ord?->yalidine_tracking ?? ''),
                    'yalidine_status' => (string) ($ord?->yalidine_parcel_status ?: ($ord?->yalidine_status ?? '')),
                    'yalidine_delivery_attempt_failed' => (bool) ($ord?->yalidine_delivery_attempt_failed ?? false),
                    'yalidine_label_url' => ($myRole === 'vendor') ? (string) ($ord?->yalidine_label_url ?? '') : '',
                    'created_at' => $m->created_at?->toIso8601String(),
                    'created_at_ms' => $m->created_at ? ($m->created_at->getTimestamp() * 1000) : 0,
                ];
            })
            ->values()
            ->all();

        $otherUser = ($myRole === 'buyer') ? $conv->vendor?->owner : $conv->buyer;

        return [
            'conversation' => [
                'id' => (int) $conv->id,
                'item_id' => (int) $conv->item_id,
                'item_title' => (string) ($conv->item?->title ?? ''),
                'item_photo' => (string) ($conv->item?->cover?->first()?->img_path ?? ''),
                'item_wilaya_id' => $wilayaInfo['id'],
                'item_wilaya_name' => $wilayaInfo['name'],
                'buyer_user_id' => (int) $conv->buyer_user_id,
                'vendor_id' => (int) $conv->vendor_id,
                'vendor_owner_user_id' => $vendorOwnerId,
                'my_role' => $myRole,
                'other_user_name' => (string) ($myRole === 'buyer' ? ($conv->vendor?->name ?: ($otherUser?->name ?? '')) : ($otherUser?->name ?? '')),
                'other_user_avatar' => (string) ($otherUser?->user_cover_photo ?? ''),
                'last_order_id' => $conv->last_order_id ? (int) $conv->last_order_id : null,
                'last_order_code' => (string) ($conv->lastOrder?->order_code ?? ''),
            ],
            'messages' => $msgs,
        ];
    }

    public function getMyPurchases(int $currentUserId): array
    {
        $orders = Order::with(['vendor', 'orderStatus', 'shippingAndBilling', 'vendorTransaction.currency', 'orderItems.item.cover'])
            ->where('is_payment_fail', 0)
            ->where('user_id', $currentUserId)
            ->orderByDesc('id')
            ->paginate(20);

        return OrderHistoryApiResource::collection($orders)->response()->getData(true);
    }

    public function getMySales(int $currentUserId): array
    {
        $vendorId = Vendor::where('owner_user_id', $currentUserId)->value('id');
        if (!$vendorId) {
            return ['data' => []];
        }

        $orders = Order::with(['vendor', 'orderStatus', 'shippingAndBilling', 'vendorTransaction.currency', 'orderItems.item.cover'])
            ->where('is_payment_fail', 0)
            ->where('vendor_id', $vendorId)
            ->where('user_id', '!=', $currentUserId)
            ->orderByDesc('id')
            ->paginate(20);

        return OrderHistoryApiResource::collection($orders)->response()->getData(true);
    }
}
