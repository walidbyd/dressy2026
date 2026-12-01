<?php

namespace Modules\Core\Http\Controllers\Backend\Rests\App\V1_0\Notification;

use App\Exceptions\PsApiException;
use App\Http\Contracts\Configuration\MobileSettingServiceInterface;
use App\Http\Contracts\Notification\ChatNotiServiceInterface;
use App\Http\Contracts\Notification\PushNotificationMessageServiceInterface;
use App\Http\Contracts\User\PushNotificationUserServiceInterface;
use App\Http\Controllers\PsApiController;
use Illuminate\Http\Request;
use Modules\Core\Constants\Constants;
use Modules\Core\Transformers\Api\App\V1_0\Notification\PushNotificationMessageApiResource;

class PushNotificationMessageApiController extends PsApiController
{
    protected $pushNotiMessageApiRelation;

    public function __construct(
        protected PushNotificationUserServiceInterface $pushNotificationUserService,
        protected PushNotificationMessageServiceInterface $pushNotificationMessageService,
        protected ChatNotiServiceInterface $chatNotiService,
        protected MobileSettingServiceInterface $mobileSettingService
    ) {
        parent::__construct();
        $this->pushNotiMessageApiRelation = ['defaultPhoto'];
        parent::__construct();
    }

    public function allNotis(Request $request)
    {
        $response = collect();
        $chatMessages = collect();
        [$limit, $offset] = $this->getLimitOffsetFromSetting($request);
        $limit = max(1, (int) $limit);
        $offset = max(0, (int) ($offset ?? 0));
        $fetchWindow = $offset + $limit;

        $loginUserID = trim((string) ($request->login_user_id ?: $request->user_id ?: ''));
        if ($loginUserID !== '' && $loginUserID !== 'nologinuser') {
            $chatMessages = $this->chatNotiService->getAll(
                conds: ['login_user_id' => $loginUserID],
                relation: ['item.defaultPhoto', 'buyer', 'seller'],
                limit: $fetchWindow,
                noPagination: Constants::yes
            );
        }

        $targetUserId = $request->user_id ?: $loginUserID;
        $notiIds = $this->pushNotificationUserService->getAll(
            $targetUserId,
            Constants::yes,
            Constants::yes
        )->pluck('noti_id');

        $pushNotis = $this->pushNotificationMessageService->getAll(
            relation: $this->pushNotiMessageApiRelation,
            limit: $fetchWindow,
            conds: [
                'non_empty' => true,
                'order_by' => 'added_date',
                'order_type' => 'desc',
            ],
            notIds: $notiIds,
            noPagination: Constants::yes
        );

        foreach ($pushNotis as $pushNoti) {
            if (trim((string) ($pushNoti->message ?? '')) !== '') {
                $response->push($pushNoti);
            }
        }
        foreach ($chatMessages as $chatMessage) {
            if (trim((string) ($chatMessage->chat_noti_message ?? '')) !== '') {
                $response->push($chatMessage);
            }
        }

        $sorted = $response->sortByDesc(function ($item) {
            $ts = $item->added_date ? strtotime((string) $item->added_date) : 0;
            return sprintf('%012d_%010d', $ts ?: 0, (int) ($item->id ?? 0));
        })->values();

        $paged = $sorted->slice($offset, $limit)->values();
        $data = PushNotificationMessageApiResource::collection($paged);

        return $this->handleNoDataResponse($offset, $data);
    }

    public function getNotiDetail(Request $request)
    {
        // Get Noti Id
        $id = $this->getPushNotificationMessageId($request);

        // Get PushNotification Message Data
        $noti = $this->pushNotificationMessageService->get($id, $this->pushNotiMessageApiRelation);

        return responseDataApi(new PushNotificationMessageApiResource($noti));
    }

    // //////////////////////////////////////////////////////////////////
    // / Private Functions
    // //////////////////////////////////////////////////////////////////

    private function getPushNotificationMessageId($request)
    {
        $pushNotificationMessage = $this->pushNotificationMessageService->get($request->id);
        if (! empty($pushNotificationMessage)) {
            return $request->id;
        }

        $_err_message = __('core__api_record_not_found', [], $request->language_symbol);
        throw new PsApiException($_err_message, Constants::notFoundStatusCode);
    }

    private function getLimitOffsetFromSetting($request)
    {
        $offset = $request->offset;
        $limit = $request->limit ?: $this->getDefaultLimit();

        return [$limit, $offset];
    }

    private function getDefaultLimit()
    {
        $defaultLimit = $this->mobileSettingService->get()->default_loading_limit;

        return $defaultLimit ?: 9;
    }
}
