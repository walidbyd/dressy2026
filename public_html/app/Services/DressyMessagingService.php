<?php

namespace App\Services;

use App\Models\DressyConversation;
use App\Models\DressyMessage;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Modules\Core\Constants\Constants;
use Modules\Core\Entities\Item\Item;
use Modules\Core\Entities\Vendor\Vendor;
use Modules\StoreFront\VendorPanel\Entities\Order;
use Modules\StoreFront\VendorPanel\Transformers\Api\App\V1_0\Order\OrderHistoryApiResource;

class DressyMessagingService
{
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

    public function appendOrderEvent(
        Order $order,
        string $orderStatus,
        string $messageText,
        string $pushTitle = '',
        string $pushBody = '',
        string $recipient = 'both'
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
        if ($recipient === 'vendor' || $recipient === 'both') {
            $conv->vendor_unread_count = (int) $conv->vendor_unread_count + 1;
        }
        $conv->save();

        $title = $pushTitle !== '' ? $pushTitle : "Commande #{$order->order_code}";
        $body = $pushBody !== '' ? $pushBody : $messageText;

        if (($recipient === 'vendor' || $recipient === 'both') && $vendorOwnerId && $vendorOwnerId !== $buyerUserId) {
            PushHelper::sendToUser($vendorOwnerId, $body, Constants::chatNotiFlag, [
                'title' => $title,
                'type' => 'order_sale',
                'order_id' => (string) $order->id,
                'order_code' => (string) $order->order_code,
                'conversation_id' => (string) $conv->id,
                'item_id' => (string) $itemId,
                'buyer_user_id' => (string) $buyerUserId,
                'seller_user_id' => (string) $vendorOwnerId,
            ]);
        }
        if (($recipient === 'buyer' || $recipient === 'both') && $buyerUserId > 0) {
            PushHelper::sendToUser($buyerUserId, $body, Constants::chatNotiFlag, [
                'title' => $title,
                'type' => 'order_purchase',
                'order_id' => (string) $order->id,
                'order_code' => (string) $order->order_code,
                'conversation_id' => (string) $conv->id,
                'item_id' => (string) $itemId,
                'buyer_user_id' => (string) $buyerUserId,
                'seller_user_id' => (string) ($vendorOwnerId ?? ''),
            ]);
        }

        return $msg;
    }

    public function sendChatMessage(
        int $conversationId,
        int $senderUserId,
        ?string $message = null,
        ?string $imageUrl = null
    ): DressyMessage {
        $conv = DressyConversation::findOrFail($conversationId);
        $vendorOwnerId = VendorResolver::resolveOwnerUserId((int) $conv->vendor_id);

        if ($senderUserId === (int) $conv->buyer_user_id) {
            $senderRole = 'buyer';
            $recipientUserId = $vendorOwnerId;
        } elseif ($vendorOwnerId && $senderUserId === (int) $vendorOwnerId) {
            $senderRole = 'vendor';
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
            'sender_user_id' => $senderUserId,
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

        if ($recipientUserId && (int) $recipientUserId !== $senderUserId) {
            $senderName = DB::table('users')->where('id', $senderUserId)->value('name') ?: 'Dressy';
            $preview = $cleanText !== '' ? mb_substr($cleanText, 0, 80) : '📷';
            PushHelper::sendToUser((int) $recipientUserId, "{$senderName}: {$preview}", Constants::chatNotiFlag, [
                'title' => $senderName,
                'type' => 'chat_message',
                'conversation_id' => (string) $conv->id,
                'item_id' => (string) $conv->item_id,
                'order_id' => (string) ($conv->last_order_id ?? ''),
                'buyer_user_id' => (string) $conv->buyer_user_id,
                'seller_user_id' => (string) ($vendorOwnerId ?? ''),
                'sender_id' => (string) $senderUserId,
                'receiver_id' => (string) $recipientUserId,
            ]);
        }

        return $msg;
    }

    public function getInbox(int $currentUserId): array
    {
        $currentVendorId = Vendor::where('owner_user_id', $currentUserId)->value('id');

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

        return $convs->map(function (DressyConversation $c) use ($currentUserId, $currentVendorId) {
            $isBuyer = ((int) $c->buyer_user_id === $currentUserId);
            $myRole = $isBuyer ? 'buyer' : 'vendor';
            $otherUser = $isBuyer ? ($c->vendor?->owner ?? null) : $c->buyer;
            $otherName = $isBuyer
                ? ($c->vendor?->name ?: ($otherUser?->name ?? ''))
                : ($otherUser?->name ?? '');
            $otherAvatar = $otherUser?->user_cover_photo ?? '';
            $itemCover = $c->item?->cover?->first()?->img_path ?? '';

            return [
                'id' => (int) $c->id,
                'item_id' => (int) $c->item_id,
                'item_title' => (string) ($c->item?->title ?? ''),
                'item_photo' => (string) $itemCover,
                'item_wilaya_id' => (string) ($c->item?->item_location_id ?? ''),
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

    public function getMessages(int $conversationId, int $currentUserId): array
    {
        $conv = DressyConversation::with(['item.cover', 'buyer', 'vendor.owner', 'lastOrder'])
            ->findOrFail($conversationId);

        $vendorOwnerId = (int) ($conv->vendor?->owner_user_id ?? VendorResolver::resolveOwnerUserId((int) $conv->vendor_id) ?? 0);
        if ($currentUserId === (int) $conv->buyer_user_id) {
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

        $msgs = DressyMessage::with('order')
            ->where('conversation_id', $conv->id)
            ->orderBy('id', 'asc')
            ->get()
            ->map(function (DressyMessage $m) use ($myRole) {
                $ord = $m->order;
                return [
                    'id' => (int) $m->id,
                    'conversation_id' => (int) $m->conversation_id,
                    'sender_user_id' => (int) $m->sender_user_id,
                    'sender_role' => (string) $m->sender_role,
                    'message_type' => (string) $m->message_type,
                    'message' => (string) ($m->message ?? ''),
                    'image_url' => (string) ($m->image_url ?? ''),
                    'order_id' => $m->order_id ? (int) $m->order_id : null,
                    'order_status' => (string) ($m->order_status ?? ''),
                    'order_code' => (string) ($ord?->order_code ?? ''),
                    'yalidine_tracking' => (string) ($ord?->yalidine_tracking ?? ''),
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
                'item_wilaya_id' => (string) ($conv->item?->item_location_id ?? ''),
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
