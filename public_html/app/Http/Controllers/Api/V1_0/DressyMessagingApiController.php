<?php

namespace App\Http\Controllers\Api\V1_0;

use App\Http\Controllers\Controller;
use App\Services\DressyMessagingService;
use App\Services\VendorResolver;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Modules\Core\Entities\Item\Item;

class DressyMessagingApiController extends Controller
{
    public function __construct(protected DressyMessagingService $messagingService)
    {
    }

    protected function resolveUserId(Request $request): int
    {
        return (int) ($request->input('login_user_id') ?: $request->query('login_user_id') ?: Auth::id() ?: 0);
    }

    public function inbox(Request $request): JsonResponse
    {
        $userId = $this->resolveUserId($request);
        if ($userId <= 0) {
            return response()->json(['status' => 'error', 'message' => 'Unauthenticated', 'conversations' => []], 401);
        }

        return response()->json([
            'status' => 'success',
            'conversations' => $this->messagingService->getInbox($userId),
        ]);
    }

    public function open(Request $request): JsonResponse
    {
        $userId = $this->resolveUserId($request);
        if ($userId <= 0) {
            return response()->json(['status' => 'error', 'message' => 'Unauthenticated'], 401);
        }

        $itemId = (int) $request->input('item_id', 0);
        $buyerUserId = (int) $request->input('buyer_user_id', $userId);
        $vendorId = (int) $request->input('vendor_id', 0);
        $sellerUserId = (int) $request->input('seller_user_id', 0);
        $orderId = $request->filled('order_id') ? (int) $request->input('order_id') : null;

        if ($itemId <= 0) {
            return response()->json(['status' => 'error', 'message' => 'item_id requis'], 422);
        }

        $item = Item::find($itemId);
        $ownerUserId = (int) ($item?->added_user_id ?: $sellerUserId ?: 0);
        $vendorId = (int) (VendorResolver::resolveVendorId(
            $vendorId > 0 ? $vendorId : ($item?->vendor_id ? (int) $item->vendor_id : null),
            $ownerUserId > 0 ? $ownerUserId : null
        ) ?? 0);

        // Ensure buyerUserId is the non-vendor participant if buyerUserId == ownerUserId was accidentally swapped
        $resolvedOwner = (int) (VendorResolver::resolveOwnerUserId($vendorId) ?? 0);
        if ($buyerUserId <= 0 || ($resolvedOwner > 0 && $buyerUserId === $resolvedOwner && $userId !== $resolvedOwner)) {
            $buyerUserId = $userId;
        }

        if ($vendorId <= 0) {
            return response()->json(['status' => 'error', 'message' => 'Vendeur introuvable'], 422);
        }

        $conv = $this->messagingService->findOrCreateConversation($itemId, $buyerUserId, $vendorId, $orderId);

        return response()->json([
            'status' => 'success',
            'conversation_id' => (int) $conv->id,
        ]);
    }

    public function messages(Request $request, int $id): JsonResponse
    {
        $userId = $this->resolveUserId($request);
        if ($userId <= 0) {
            return response()->json(['status' => 'error', 'message' => 'Unauthenticated'], 401);
        }

        $asDressySupport = filter_var($request->input('as_dressy_support', $request->query('as_dressy_support', false)), FILTER_VALIDATE_BOOLEAN);
        $payload = $this->messagingService->getMessages($id, $userId, $asDressySupport);

        return response()->json(array_merge(['status' => 'success'], $payload));
    }

    public function sendMessage(Request $request, int $id): JsonResponse
    {
        $userId = $this->resolveUserId($request);
        if ($userId <= 0) {
            return response()->json(['status' => 'error', 'message' => 'Unauthenticated'], 401);
        }

        $imageUrl = $request->input('image_url');
        if ($request->hasFile('image')) {
            $file = $request->file('image');
            $filename = 'chat_' . $id . '_' . time() . '_' . uniqid() . '.' . $file->getClientOriginalExtension();
            $file->move(public_path('uploads'), $filename);
            $imageUrl = $filename;
        }

        $asDressySupport = filter_var($request->input('as_dressy_support', $request->query('as_dressy_support', false)), FILTER_VALIDATE_BOOLEAN);

        $msg = $this->messagingService->sendChatMessage(
            $id,
            $userId,
            $request->input('message'),
            $imageUrl ? (string) $imageUrl : null,
            $asDressySupport
        );

        return response()->json([
            'status' => 'success',
            'message_data' => [
                'id' => (int) $msg->id,
                'conversation_id' => (int) $msg->conversation_id,
                'sender_user_id' => (int) $msg->sender_user_id,
                'sender_role' => (string) $msg->sender_role,
                'message_type' => (string) $msg->message_type,
                'message' => (string) ($msg->message ?? ''),
                'image_url' => (string) ($msg->image_url ?? ''),
                'created_at' => $msg->created_at?->toIso8601String(),
                'created_at_ms' => $msg->created_at ? ($msg->created_at->getTimestamp() * 1000) : 0,
            ],
        ], 201);
    }

    public function myPurchases(Request $request): JsonResponse
    {
        $userId = $this->resolveUserId($request);
        if ($userId <= 0) {
            return response()->json(['status' => 'error', 'data' => []], 401);
        }

        return response()->json($this->messagingService->getMyPurchases($userId));
    }

    public function mySales(Request $request): JsonResponse
    {
        $userId = $this->resolveUserId($request);
        if ($userId <= 0) {
            return response()->json(['status' => 'error', 'data' => []], 401);
        }

        return response()->json($this->messagingService->getMySales($userId));
    }
}
