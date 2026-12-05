<?php

namespace App\Http\Controllers\Api\V1_0;

use App\Http\Controllers\Controller;
use App\Services\DressyMessagingService;
use App\Services\OrderChatNotificationService;
use App\Services\PushHelper;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Schema;
use Modules\Core\Constants\Constants;
use Modules\StoreFront\VendorPanel\Entities\Order;
use Modules\StoreFront\VendorPanel\Http\Services\WalletService;

class MobileAdminApiController extends Controller
{
    public function __construct(
        protected DressyMessagingService $messagingService
    ) {
    }

    protected function resolveUserId(Request $request): int
    {
        return (int) ($request->input('login_user_id') ?: $request->query('login_user_id') ?: Auth::id() ?: 0);
    }

    protected function ensureAuthorizedAdmin(Request $request): ?int
    {
        $userId = $this->resolveUserId($request);
        if ($userId <= 0) {
            return null;
        }

        if (! Schema::hasColumn('users', 'is_mobile_admin')) {
            try {
                DB::statement('ALTER TABLE `users` ADD COLUMN `is_mobile_admin` TINYINT(1) NOT NULL DEFAULT 0');
                DB::table('users')->whereRaw('LOWER(email) = ?', ['biadwalid@gmail.com'])->update(['is_mobile_admin' => 1]);
            } catch (\Throwable $e) {
            }
        }

        $user = DB::table('users')
            ->select('id', 'email', 'is_mobile_admin', 'status', 'is_banned')
            ->where('id', $userId)
            ->first();

        if (! $user || (int) $user->is_banned === 1) {
            return null;
        }

        $isAuthorized = (int) ($user->is_mobile_admin ?? 0) === 1
            || strtolower((string) ($user->email ?? '')) === 'biadwalid@gmail.com';

        return $isAuthorized ? $userId : null;
    }

    protected function ensureNotificationGroupTables(): void
    {
        if (! Schema::hasTable('admin_notification_groups')) {
            DB::statement("
                CREATE TABLE IF NOT EXISTS `admin_notification_groups` (
                  `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
                  `name` varchar(120) NOT NULL,
                  `description` varchar(255) DEFAULT NULL,
                  `created_by` bigint(20) UNSIGNED DEFAULT NULL,
                  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
                  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                  PRIMARY KEY (`id`)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
            ");
        }
        if (! Schema::hasTable('admin_notification_group_members')) {
            DB::statement("
                CREATE TABLE IF NOT EXISTS `admin_notification_group_members` (
                  `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
                  `group_id` bigint(20) UNSIGNED NOT NULL,
                  `user_id` bigint(20) UNSIGNED NOT NULL,
                  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
                  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                  PRIMARY KEY (`id`),
                  UNIQUE KEY `uq_admin_noti_group_user` (`group_id`, `user_id`),
                  KEY `idx_admin_noti_group_id` (`group_id`),
                  KEY `idx_admin_noti_user_id` (`user_id`),
                  CONSTRAINT `fk_admin_noti_group` FOREIGN KEY (`group_id`) REFERENCES `admin_notification_groups` (`id`) ON DELETE CASCADE
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
            ");
        }
    }

    public function dashboard(Request $request): JsonResponse
    {
        $adminId = $this->ensureAuthorizedAdmin($request);
        if (! $adminId) {
            return response()->json(['status' => 'error', 'message' => 'Accès administrateur mobile requis.'], 403);
        }

        $statusFilter = trim((string) $request->input('status', $request->query('status', 'all')));
        $search = trim((string) $request->input('search', $request->query('search', '')));
        $limit = max(1, min(50, (int) ($request->input('limit') ?: $request->query('limit', 25))));

        $stats = [
            'total_orders' => Order::count(),
            'pending_orders' => Order::whereIn('order_status_id', [
                Constants::orderPendingStatus,
                Constants::orderApprovedStatus,
                Constants::orderDeliveringStatus,
            ])->count(),
            'total_users' => DB::table('users')
                ->where(function ($q) {
                    $q->whereNull('email')->orWhereRaw('LOWER(email) != ?', ['support@dressy.dz']);
                })
                ->count(),
            'active_listings' => DB::table('psx_items')
                ->where('status', 1)
                ->where('is_sold_out', 0)
                ->count(),
        ];

        $ordersQuery = Order::with(['orderItems.item.cover', 'shippingAndBilling', 'user', 'vendor.owner'])
            ->orderByDesc('id');

        if ($statusFilter !== '' && $statusFilter !== 'all' && is_numeric($statusFilter)) {
            $ordersQuery->where('order_status_id', (int) $statusFilter);
        }

        if ($search !== '') {
            $ordersQuery->where(function ($q) use ($search) {
                $q->where('order_code', 'like', "%{$search}%")
                    ->orWhere('id', 'like', "%{$search}%")
                    ->orWhereHas('user', function ($uq) use ($search) {
                        $uq->where('name', 'like', "%{$search}%")
                            ->orWhere('user_phone', 'like', "%{$search}%");
                    })
                    ->orWhereHas('vendor', function ($vq) use ($search) {
                        $vq->where('name', 'like', "%{$search}%");
                    })
                    ->orWhereHas('orderItems.item', function ($iq) use ($search) {
                        $iq->where('title', 'like', "%{$search}%");
                    });
            });
        }

        $orders = $ordersQuery->paginate($limit);

        $transformedOrders = $orders->getCollection()->map(function (Order $order) {
            $firstOrderItem = $order->orderItems?->first();
            $item = $firstOrderItem?->item;
            $itemCover = $item?->cover?->first()?->img_path ?? '';
            $sellerOwner = $order->vendor?->owner;
            $buyerName = $order->shippingAndBilling?->shipping_first_name
                ? trim($order->shippingAndBilling->shipping_first_name . ' ' . $order->shippingAndBilling->shipping_last_name)
                : ($order->user?->name ?: 'Client #' . $order->user_id);

            return [
                'id' => (int) $order->id,
                'order_code' => (string) ($order->order_code ?? ('#' . $order->id)),
                'total_price' => (float) ($order->total_price ?? 0),
                'delivery_fee' => (float) ($order->delivery_fee ?? 0),
                'order_status_id' => (int) ($order->order_status_id ?? 1),
                'status_reason' => (string) ($order->status_reason ?? ''),
                'yalidine_tracking' => (string) ($order->yalidine_tracking ?? ''),
                'created_at' => $order->order_date
                    ? Carbon::parse($order->order_date)->format('d/m/Y H:i')
                    : ($order->added_date ? Carbon::parse($order->added_date)->format('d/m/Y H:i') : ''),
                'item_id' => (int) ($firstOrderItem?->item_id ?? 0),
                'item_title' => (string) ($item?->title ?: ($firstOrderItem?->item_name ?: ('Commande #' . $order->order_code))),
                'item_photo' => (string) $itemCover,
                'buyer_user_id' => (int) ($order->user_id ?? 0),
                'buyer_name' => (string) $buyerName,
                'buyer_phone' => (string) ($order->shippingAndBilling?->shipping_phone_no ?: ($order->user?->user_phone ?? '')),
                'vendor_id' => (int) ($order->vendor_id ?? 0),
                'vendor_owner_user_id' => (int) ($sellerOwner?->id ?? 0),
                'vendor_name' => (string) ($sellerOwner?->name ?: ($order->vendor?->name ?? 'Vendeur')),
                'vendor_phone' => (string) ($sellerOwner?->user_phone ?? ''),
            ];
        })->values()->all();

        return response()->json([
            'status' => 'success',
            'stats' => $stats,
            'orders' => $transformedOrders,
            'pagination' => [
                'current_page' => $orders->currentPage(),
                'last_page' => $orders->lastPage(),
                'total' => $orders->total(),
            ],
        ]);
    }

    public function updateOrderStatus(Request $request, int $id): JsonResponse
    {
        $adminId = $this->ensureAuthorizedAdmin($request);
        if (! $adminId) {
            return response()->json(['status' => 'error', 'message' => 'Accès administrateur mobile requis.'], 403);
        }

        $validated = $request->validate([
            'order_status_id' => 'required|in:1,2,3,4,5,6',
            'status_reason' => 'nullable|string|max:500',
        ]);

        $order = Order::findOrFail($id);
        $newStatusId = (int) $validated['order_status_id'];
        $reason = trim((string) ($validated['status_reason'] ?? ''));

        $order->order_status_id = $newStatusId;
        if ($reason !== '') {
            $order->status_reason = $reason;
        }
        $order->updated_user_id = $adminId;
        $order->save();

        if ($newStatusId === (int) Constants::orderDeliveredStatus) {
            try {
                app(WalletService::class)->creditForOrder($order, $adminId);
            } catch (\Throwable $e) {
                Log::error('MobileAdmin auto wallet credit failed: ' . $e->getMessage());
            }
        } elseif (in_array($newStatusId, [(int) Constants::orderCancelledStatus, (int) Constants::orderReturnedStatus], true)) {
            try {
                app(WalletService::class)->reverseOrderFunds($order, $reason !== '' ? $reason : null, $adminId);
            } catch (\Throwable $e) {
                Log::error('MobileAdmin auto wallet reversal failed: ' . $e->getMessage());
            }
        }

        try {
            $statusLabels = [
                1 => 'En attente',
                2 => 'Confirmée par Dressy',
                3 => 'En cours de livraison' . (! empty($order->yalidine_tracking) ? " (Suivi: {$order->yalidine_tracking})" : ''),
                4 => 'Livrée avec succès !',
                5 => 'Annulée' . ($reason !== '' ? " (Motif: {$reason})" : ''),
                6 => 'Retournée' . ($reason !== '' ? " (Motif: {$reason})" : ''),
            ];
            $statusLabel = $statusLabels[$newStatusId] ?? "Statut mis à jour (#{$newStatusId})";
            $orderChat = app(OrderChatNotificationService::class);
            $orderChat->sendOrderStatusUpdate($order, $statusLabel, 'both');
            if ($newStatusId === 2) {
                $orderChat->updateOrderActionStatus($order, 'accepted');
            } elseif ($newStatusId === 4) {
                $orderChat->updateOrderActionStatus($order, 'delivered');
            } elseif ($newStatusId === 5) {
                $orderChat->updateOrderActionStatus($order, 'cancelled');
            }
        } catch (\Throwable $e) {
            Log::warning('MobileAdmin status noti warning: ' . $e->getMessage());
        }

        return response()->json([
            'status' => 'success',
            'order_id' => (int) $order->id,
            'order_status_id' => $newStatusId,
            'message' => 'Statut de la commande mis à jour.',
        ]);
    }

    public function openSupportChat(Request $request, int $id): JsonResponse
    {
        $adminId = $this->ensureAuthorizedAdmin($request);
        if (! $adminId) {
            return response()->json(['status' => 'error', 'message' => 'Accès administrateur mobile requis.'], 403);
        }

        $validated = $request->validate([
            'target' => 'required|in:buyer,vendor',
        ]);

        $order = Order::with(['orderItems.item', 'vendor.owner', 'user'])->findOrFail($id);
        $targetUserId = $validated['target'] === 'buyer'
            ? (int) $order->user_id
            : (int) ($order->vendor?->owner_user_id ?? 0);

        if ($targetUserId <= 0) {
            return response()->json(['status' => 'error', 'message' => 'Destinataire introuvable pour cette commande.'], 422);
        }

        $support = $this->messagingService->ensureDressySupportAccount();
        $itemId = (int) ($order->orderItems?->first()?->item_id ?? 0);

        $conv = $this->messagingService->findOrCreateConversation(
            $itemId,
            $targetUserId,
            $support['vendor_id'],
            (int) $order->id
        );

        $targetUser = DB::table('users')->select('id', 'name', 'username')->where('id', $targetUserId)->first();

        return response()->json([
            'status' => 'success',
            'conversation_id' => (int) $conv->id,
            'target_user_id' => $targetUserId,
            'target_name' => (string) ($targetUser?->name ?: ($targetUser?->username ?: 'Utilisateur #' . $targetUserId)),
        ]);
    }

    public function users(Request $request): JsonResponse
    {
        $adminId = $this->ensureAuthorizedAdmin($request);
        if (! $adminId) {
            return response()->json(['status' => 'error', 'message' => 'Accès administrateur mobile requis.'], 403);
        }

        $search = trim((string) $request->input('search', $request->query('search', '')));
        $limit = max(1, min(100, (int) ($request->input('limit') ?: $request->query('limit', 40))));

        $query = DB::table('users')
            ->select('id', 'name', 'username', 'email', 'user_phone', 'user_cover_photo')
            ->where('status', 1)
            ->where('is_banned', 0)
            ->where(function ($q) {
                $q->whereNull('email')->orWhereRaw('LOWER(email) != ?', ['support@dressy.dz']);
            });

        if ($search !== '') {
            $query->where(function ($q) use ($search) {
                $q->where('name', 'like', "%{$search}%")
                    ->orWhere('username', 'like', "%{$search}%")
                    ->orWhere('email', 'like', "%{$search}%")
                    ->orWhere('user_phone', 'like', "%{$search}%");
            });
        }

        $rows = $query->orderByDesc('id')->limit($limit)->get();

        return response()->json([
            'status' => 'success',
            'users' => $rows->map(fn ($u) => [
                'id' => (int) $u->id,
                'name' => (string) ($u->name ?: ($u->username ?: 'Utilisateur #' . $u->id)),
                'email' => (string) ($u->email ?? ''),
                'user_phone' => (string) ($u->user_phone ?? ''),
                'avatar' => (string) ($u->user_cover_photo ?? ''),
            ])->values()->all(),
        ]);
    }

    public function notificationGroups(Request $request): JsonResponse
    {
        $adminId = $this->ensureAuthorizedAdmin($request);
        if (! $adminId) {
            return response()->json(['status' => 'error', 'message' => 'Accès administrateur mobile requis.'], 403);
        }

        $this->ensureNotificationGroupTables();

        $groups = DB::table('admin_notification_groups')->orderByDesc('id')->get();
        $membersByGroup = DB::table('admin_notification_group_members as m')
            ->join('users as u', 'u.id', '=', 'm.user_id')
            ->select('m.group_id', 'm.user_id', 'u.name', 'u.username', 'u.email')
            ->get()
            ->groupBy('group_id');

        $payload = $groups->map(function ($g) use ($membersByGroup) {
            $members = ($membersByGroup[$g->id] ?? collect())->map(fn ($m) => [
                'user_id' => (int) $m->user_id,
                'name' => (string) ($m->name ?: ($m->username ?: 'Utilisateur #' . $m->user_id)),
                'email' => (string) ($m->email ?? ''),
            ])->values()->all();

            return [
                'id' => (int) $g->id,
                'name' => (string) $g->name,
                'description' => (string) ($g->description ?? ''),
                'members_count' => count($members),
                'member_ids' => array_map(fn ($m) => $m['user_id'], $members),
                'members' => $members,
            ];
        })->values()->all();

        return response()->json([
            'status' => 'success',
            'groups' => $payload,
        ]);
    }

    public function saveNotificationGroup(Request $request): JsonResponse
    {
        $adminId = $this->ensureAuthorizedAdmin($request);
        if (! $adminId) {
            return response()->json(['status' => 'error', 'message' => 'Accès administrateur mobile requis.'], 403);
        }

        $this->ensureNotificationGroupTables();

        $validated = $request->validate([
            'id' => 'nullable|integer|min:1',
            'name' => 'required|string|max:120',
            'description' => 'nullable|string|max:255',
            'member_ids' => 'nullable|array',
            'member_ids.*' => 'integer|min:1',
        ]);

        $now = Carbon::now();
        $groupId = ! empty($validated['id']) ? (int) $validated['id'] : 0;

        if ($groupId > 0) {
            DB::table('admin_notification_groups')->where('id', $groupId)->update([
                'name' => trim($validated['name']),
                'description' => trim((string) ($validated['description'] ?? '')),
                'updated_at' => $now,
            ]);
        } else {
            $groupId = DB::table('admin_notification_groups')->insertGetId([
                'name' => trim($validated['name']),
                'description' => trim((string) ($validated['description'] ?? '')),
                'created_by' => $adminId,
                'created_at' => $now,
                'updated_at' => $now,
            ]);
        }

        if (array_key_exists('member_ids', $validated)) {
            $memberIds = collect($validated['member_ids'] ?? [])
                ->map(fn ($uid) => (int) $uid)
                ->filter(fn ($uid) => $uid > 0)
                ->unique()
                ->values();

            DB::table('admin_notification_group_members')->where('group_id', $groupId)->delete();
            $insertRows = $memberIds->map(fn ($uid) => [
                'group_id' => $groupId,
                'user_id' => $uid,
                'created_at' => $now,
                'updated_at' => $now,
            ])->all();
            if (! empty($insertRows)) {
                DB::table('admin_notification_group_members')->insert($insertRows);
            }
        }

        return response()->json([
            'status' => 'success',
            'group_id' => $groupId,
            'message' => 'Groupe enregistré avec succès.',
        ]);
    }

    public function deleteNotificationGroup(Request $request, int $id): JsonResponse
    {
        $adminId = $this->ensureAuthorizedAdmin($request);
        if (! $adminId) {
            return response()->json(['status' => 'error', 'message' => 'Accès administrateur mobile requis.'], 403);
        }

        $this->ensureNotificationGroupTables();

        DB::table('admin_notification_group_members')->where('group_id', $id)->delete();
        DB::table('admin_notification_groups')->where('id', $id)->delete();

        return response()->json([
            'status' => 'success',
            'message' => 'Groupe supprimé.',
        ]);
    }

    public function sendBroadcastNotification(Request $request): JsonResponse
    {
        $adminId = $this->ensureAuthorizedAdmin($request);
        if (! $adminId) {
            return response()->json(['status' => 'error', 'message' => 'Accès administrateur mobile requis.'], 403);
        }

        $validated = $request->validate([
            'title' => 'required|string|max:140',
            'message' => 'required|string|max:500',
            'audience' => 'required|in:all,vendors,inactive,buyers,custom_group',
            'group_id' => 'nullable|integer|min:1',
        ]);

        $this->ensureNotificationGroupTables();

        $audience = $validated['audience'];
        $baseUsers = DB::table('users')
            ->where('status', 1)
            ->where('is_banned', 0)
            ->where(function ($q) {
                $q->whereNull('email')->orWhereRaw('LOWER(email) != ?', ['support@dressy.dz']);
            });

        $recipientIds = collect();

        if ($audience === 'all') {
            $recipientIds = $baseUsers->pluck('id');
        } elseif ($audience === 'vendors') {
            $recipientIds = $baseUsers
                ->whereIn('id', function ($q) {
                    $q->select('added_user_id')->from('psx_items')->distinct();
                })
                ->pluck('id');
        } elseif ($audience === 'buyers') {
            $recipientIds = $baseUsers
                ->whereIn('id', function ($q) {
                    $q->select('user_id')->from('psx_orders')->distinct();
                })
                ->pluck('id');
        } elseif ($audience === 'inactive') {
            $recipientIds = $baseUsers
                ->whereNotIn('id', function ($q) {
                    $q->select('added_user_id')->from('psx_items')->whereNotNull('added_user_id');
                })
                ->whereNotIn('id', function ($q) {
                    $q->select('user_id')->from('psx_orders')->whereNotNull('user_id');
                })
                ->pluck('id');
        } elseif ($audience === 'custom_group') {
            $groupId = (int) ($validated['group_id'] ?? 0);
            if ($groupId <= 0) {
                return response()->json(['status' => 'error', 'message' => 'Veuillez sélectionner un groupe personnalisé.'], 422);
            }
            $recipientIds = $baseUsers
                ->whereIn('id', function ($q) use ($groupId) {
                    $q->select('user_id')
                        ->from('admin_notification_group_members')
                        ->where('group_id', $groupId);
                })
                ->pluck('id');
        }

        $targetUserIds = $recipientIds->map(fn ($id) => (int) $id)->filter(fn ($id) => $id > 0)->unique()->values();

        if ($targetUserIds->isEmpty()) {
            return response()->json([
                'status' => 'success',
                'recipients_targeted' => 0,
                'users_with_tokens' => 0,
                'message' => 'Aucun utilisateur correspondant à cette audience.',
            ]);
        }

        $usersWithTokens = DB::table('psx_push_notification_tokens')
            ->whereIn('user_id', $targetUserIds->all())
            ->whereNotNull('device_token')
            ->where('device_token', '!=', '')
            ->where('device_token', '!=', 'errorToken')
            ->distinct()
            ->pluck('user_id')
            ->map(fn ($uid) => (int) $uid)
            ->values();

        $title = trim($validated['title']);
        $body = trim($validated['message']);

        foreach ($usersWithTokens as $uid) {
            PushHelper::sendToUser($uid, $body, Constants::approvalNotiFlag, [
                'title' => $title,
                'type' => 'admin_broadcast',
                'audience' => $audience,
            ]);
        }

        return response()->json([
            'status' => 'success',
            'recipients_targeted' => $targetUserIds->count(),
            'users_with_tokens' => $usersWithTokens->count(),
            'message' => "Notification envoyée à {$usersWithTokens->count()} appareil(s).",
        ]);
    }
}
