<?php

namespace App\Http\Controllers\Api\V1_0;

use App\Http\Controllers\Controller;
use App\Services\OrderChatNotificationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;

class ChatMessagesApiController extends Controller
{
    public function __construct(protected OrderChatNotificationService $chatService)
    {
    }

    public function index(Request $request): JsonResponse
    {
        $sessionId = trim((string) ($request->query('session_id') ?? ''));
        if ($sessionId === '' || !preg_match('/^[a-zA-Z0-9_\-]+$/', $sessionId)) {
            return response()->json(['status' => 'error', 'messages' => []], 422);
        }

        $fallbackSessionId = trim((string) ($request->query('fallback_session_id') ?? ''));
        if ($fallbackSessionId !== '' && !preg_match('/^[a-zA-Z0-9_\-]+$/', $fallbackSessionId)) {
            $fallbackSessionId = '';
        }

        $buyerId = trim((string) ($request->query('buyer_user_id') ?? ''));
        $sellerId = trim((string) ($request->query('seller_user_id') ?? ''));
        $itemId = trim((string) ($request->query('item_id') ?? ''));
        $orderId = null;
        if (preg_match('/_order_(\d+)$/', $sessionId, $m)) {
            $orderId = (int) $m[1];
        }
        if (($buyerId === '' || $sellerId === '') && preg_match('/^(\d+)_(\d+)/', $sessionId, $m)) {
            $buyerId = $m[1];
            $sellerId = $m[2];
        }

        $merged = [];
        $seenSignatures = [];

        $addMsg = function (string $key, array $msg) use (&$merged, &$seenSignatures) {
            $textKey = trim((string) ($msg['message'] ?? ''));
            $orderKey = (string) ($msg['orderId'] ?? '');
            $senderKey = (string) ($msg['sendByUserId'] ?? '');
            $tsBucket = (int) floor(((int) ($msg['addedDateTimeStamp'] ?? 0)) / 5000);
            $sig = md5($senderKey . '|' . $orderKey . '|' . $textKey . '|' . $tsBucket);
            if ($textKey !== '' && isset($seenSignatures[$sig])) {
                return;
            }
            $seenSignatures[$sig] = true;
            $merged[$key] = $msg;
        };

        // 1. Fetch from Firebase RTDB (primary session + fallback non-order session)
        $token = $this->chatService->getFirebaseOAuthToken();
        if ($token) {
            $sessionsToFetch = [$sessionId];
            if ($fallbackSessionId !== '' && $fallbackSessionId !== $sessionId) {
                $sessionsToFetch[] = $fallbackSessionId;
            }
            foreach ($sessionsToFetch as $idx => $sid) {
                $url = "https://dressydz-default-rtdb.firebaseio.com/Message/{$sid}.json";
                $response = Http::withToken($token)->timeout(10)->get($url);
                if ($response->successful()) {
                    $rtdbData = $response->json();
                    if (is_array($rtdbData)) {
                        foreach ($rtdbData as $msgKey => $msgVal) {
                            if (!is_array($msgVal)) {
                                continue;
                            }
                            if ($idx > 0 && $itemId !== '' && !empty($msgVal['itemId']) && (string) $msgVal['itemId'] !== $itemId) {
                                continue;
                            }
                            $addMsg((string) $msgKey, $msgVal);
                        }
                    }
                }
            }
        }

        // 2. Always merge MySQL psx_chat_notis (bidirectional participant match) so neither side ever misses a message
        if ($buyerId !== '' && $sellerId !== '') {
            $q = DB::table('psx_chat_notis')
                ->where(function ($sub) use ($buyerId, $sellerId) {
                    $sub->where(function ($s1) use ($buyerId, $sellerId) {
                        $s1->where('buyer_user_id', $buyerId)->where('seller_user_id', $sellerId);
                    })->orWhere(function ($s2) use ($buyerId, $sellerId) {
                        $s2->where('buyer_user_id', $sellerId)->where('seller_user_id', $buyerId);
                    });
                });
            if ($orderId !== null) {
                $q->where(function ($oq) use ($orderId, $itemId) {
                    $oq->where('order_id', $orderId);
                    if ($itemId !== '') {
                        $oq->orWhere(function ($iq) use ($itemId) {
                            $iq->whereNull('order_id')->where('item_id', $itemId);
                        });
                    }
                });
            } elseif ($itemId !== '') {
                $q->where('item_id', $itemId);
            }
            $rows = $q->orderBy('added_date')->get();

            foreach ($rows as $r) {
                $tsMs = !empty($r->added_date) ? strtotime($r->added_date) * 1000 : time() * 1000;
                $sendBy = (string) ($r->added_user_id ?: ($r->chat_flag === 'CHAT_FROM_SELLER' ? $r->seller_user_id : $r->buyer_user_id));
                $addMsg('db_' . $r->id, [
                    'id' => 'db_' . $r->id,
                    'sessionId' => $sessionId,
                    'itemId' => (string) ($r->item_id ?? ''),
                    'sendByUserId' => $sendBy,
                    'message' => (string) ($r->chat_noti_message ?? ''),
                    'type' => 0,
                    'offerStatus' => 0,
                    'addedDateTimeStamp' => $tsMs,
                    'orderId' => $r->order_id ? (string) $r->order_id : '',
                    'orderCode' => (string) ($r->order_code ?? ''),
                    'messageType' => (string) ($r->message_type ?? ''),
                    'actionStatus' => (string) ($r->action_status ?? ''),
                ]);
            }

            // 3. Fallback to psx_chat_histories.latest_chat_message if still empty
            if (empty($merged)) {
                $histQuery = DB::table('psx_chat_histories')
                    ->where(function ($sub) use ($buyerId, $sellerId) {
                        $sub->where(function ($s1) use ($buyerId, $sellerId) {
                            $s1->where('buyer_user_id', $buyerId)->where('seller_user_id', $sellerId);
                        })->orWhere(function ($s2) use ($buyerId, $sellerId) {
                            $s2->where('buyer_user_id', $sellerId)->where('seller_user_id', $buyerId);
                        });
                    })
                    ->whereNotNull('latest_chat_message')
                    ->where('latest_chat_message', '!=', '');
                if ($orderId !== null) {
                    $histQuery->where('order_id', $orderId);
                } elseif ($itemId !== '') {
                    $histQuery->where('item_id', $itemId);
                }
                foreach ($histQuery->orderBy('updated_date')->get() as $h) {
                    $tsMs = !empty($h->updated_date) ? strtotime($h->updated_date) * 1000 : time() * 1000;
                    $sendBy = (string) ($h->updated_user_id ?: $h->added_user_id ?: $h->buyer_user_id);
                    $addMsg('hist_' . $h->id, [
                        'id' => 'hist_' . $h->id,
                        'sessionId' => $sessionId,
                        'itemId' => (string) ($h->item_id ?? ''),
                        'sendByUserId' => $sendBy,
                        'message' => (string) $h->latest_chat_message,
                        'type' => 0,
                        'offerStatus' => (int) ($h->offer_status ?? 0),
                        'addedDateTimeStamp' => $tsMs,
                        'orderId' => $h->order_id ? (string) $h->order_id : '',
                        'orderCode' => (string) ($h->order_code ?? ''),
                        'actionStatus' => (string) ($h->action_status ?? ''),
                    ]);
                }
            }
        }

        return response()->json([
            'status' => 'success',
            'messages' => $merged,
        ]);
    }
}
