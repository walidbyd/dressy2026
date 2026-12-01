<?php

namespace App\Services;

use Illuminate\Support\Facades\Log;
use Modules\Core\Constants\Constants;
use Modules\Core\Entities\Authorization\PushNotificationToken;
use Modules\Core\Http\Services\Notification\FirebaseCloudMessagingService;

class PushHelper
{
    public static function sendToUser(int $userId, string $message, string $flag = Constants::approvalNotiFlag, array $extraData = []): void
    {
        try {
            if ($userId <= 0 || trim($message) === '') {
                return;
            }

            $tokens = PushNotificationToken::where('user_id', $userId)->get();
            if ($tokens->isEmpty()) {
                return;
            }

            $deviceMap = [];
            foreach ($tokens as $token) {
                $tok = trim((string) $token->device_token);
                if ($tok !== '' && $tok !== 'errorToken') {
                    $deviceMap[$tok] = $token->platform_name ?: 'android';
                }
            }

            if (empty($deviceMap)) {
                return;
            }

            $fcmService = app(FirebaseCloudMessagingService::class);
            $payload = array_merge($extraData, [
                'message' => $message,
                'flag' => $flag,
            ]);

            foreach ($deviceMap as $deviceId => $platformName) {
                $fcmService->sendAndroidFcm($deviceId, $payload, [$platformName]);
            }
        } catch (\Throwable $e) {
            Log::warning("PushHelper failed for user {$userId}: " . $e->getMessage());
        }
    }
}
