<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\YalidineSyncService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Log;

class YalidineWebhookController extends Controller
{
    /**
     * Handle Yalidine Webhook (GET crc_token verification + POST parcel events).
     *
     * GET|POST /api/v1/yalidine/webhook
     * GET|POST /api/v1.0/delivery/yalidine/webhook
     * GET|POST /api/v1.0/yalidine/webhook
     */
    public function handle(Request $request, YalidineSyncService $syncService): JsonResponse|Response
    {
        // Handle Yalidine webhook URL ownership / CRC handshake on registration
        if ($request->isMethod('GET') || $request->isMethod('HEAD')) {
            $crcToken = (string) ($request->query('crc_token') ?? $request->input('crc_token') ?? '');
            if ($crcToken !== '') {
                return response($crcToken, 200)->header('Content-Type', 'text/plain');
            }

            return response()->json([
                'status' => 'active',
                'webhook' => 'yalidine',
            ], 200);
        }

        $rawBody = (string) $request->getContent();
        $verification = $syncService->verifyWebhookRequest($request, $rawBody);
        if (empty($verification['ok'])) {
            return response()->json(
                ['error' => $verification['error'] ?? 'Unauthorized'],
                $verification['status'] ?? 401
            );
        }

        $payload = json_decode($rawBody, true);
        if (!is_array($payload)) {
            $payload = $request->all();
        }

        Log::info('Yalidine webhook received:', [
            'type' => $payload['type'] ?? $payload['event'] ?? null,
            'event_count' => isset($payload['events']) && is_array($payload['events']) ? count($payload['events']) : 1,
        ]);

        $result = $syncService->processWebhookPayload(is_array($payload) ? $payload : []);

        return response()->json($result);
    }
}
