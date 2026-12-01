<?php

namespace Modules\Core\Transformers\Api\App\V1_0\Notification;

use App\Models\User;
use Illuminate\Http\Resources\Json\JsonResource;
use Modules\Core\Constants\Constants;
use Modules\Core\Entities\Item\Item;
use Modules\Core\Entities\User\PushNotificationUser;
use Modules\Core\Transformers\Api\App\V1_0\CoreImage\CoreImageApiResource;

class PushNotificationMessageApiResource extends JsonResource
{
    public function toArray($request)
    {
        $handled = $this->handleNotification();
        $photo = $this->defaultPhoto ?? $this->item?->defaultPhoto ?? null;

        return [
            'id' => checkAndGetValue($this, 'id'),
            'type' => (string) $this->getType(),
            'title' => (string) $handled['title'],
            'message' => isset($this->id) ? (string) $handled['message'] : '',
            'description' => checkAndGetValue($this, 'description'),
            'is_read' => (string) $this->getIsRead($request),
            'default_photo' => new CoreImageApiResource($photo ?? []),
            'added_date' => checkAndGetValue($this, 'added_date'),
            'added_date_str' => $this->getAddedDateStr(),
            'chat_flag' => checkAndGetValue($this, 'chat_flag'),
            'buyer_user_id' => checkAndGetValue($this, 'buyer_user_id'),
            'seller_user_id' => checkAndGetValue($this, 'seller_user_id'),
            'sender_name' => (string) $handled['sender_name'],
            'sender_cover_photo' => (string) $handled['sender_cover_photo'],
            'item_id' => checkAndGetValue($this, 'item_id'),
            'order_id' => (string) (checkAndGetValue($this, 'order_id') ?? ''),
            'order_code' => (string) (checkAndGetValue($this, 'order_code') ?? ''),
            'conversation_id' => (string) (checkAndGetValue($this, 'conversation_id') ?? ''),
            'is_vendor_notification' => ($this->chat_flag === Constants::chatFromBuyer) ? '1' : '0',
            'message_type' => (string) (checkAndGetValue($this, 'message_type') ?? ''),
            'action_status' => (string) (checkAndGetValue($this, 'action_status') ?? 'none'),
            'is_empty_object' => checkAndGetValue($this, 'id', 1),
        ];
    }

    // //////////////////////////////////////////////////////////////////
    // / Private Functions
    // //////////////////////////////////////////////////////////////////

    public function getUserDetails()
    {
        if ($this->chat_flag == Constants::chatFromBuyer) {
            $user = $this->relationLoaded('buyer') ? $this->buyer : User::find($this->buyer_user_id);
        } else {
            $user = $this->relationLoaded('seller') ? $this->seller : User::find($this->seller_user_id);
        }

        return [
            'name' => ! empty($user) ? $user->name : 'Dressy',
            'cover_photo' => ! empty($user) ? ($user->user_cover_photo ?? '') : '',
        ];
    }

    public function buildMessage($userName)
    {
        $raw = trim((string) ($this->chat_noti_message ?? ''));
        if ($raw === '' || $raw === 'chatting__api_new_message_received') {
            return '';
        }

        // Only translate if it looks like an i18n translation key (no spaces)
        if (!str_contains($raw, ' ')) {
            switch ($this->type) {
                case Constants::chatMessageType:
                    return __($raw, ['name' => $userName]);
                case Constants::offerAcceptedType:
                case Constants::offerRejectedType:
                    $item = $this->relationLoaded('item') ? $this->item?->title : Item::find($this->item_id)?->title;
                    return __($raw, ['item' => $item]);
                default:
                    return __($raw);
            }
        }

        return $raw;
    }

    public function handleNotification()
    {
        $message = (string) ($this->message ?? '');
        $title = '';
        $sender_name = '';
        $sender_cover_photo = '';

        if (! isset($this->message) && isset($this->chat_noti_message)) {
            $userDetails = $this->getUserDetails();
            $message = $this->buildMessage($userDetails['name']);
            $sender_name = $userDetails['name'];
            $sender_cover_photo = $userDetails['cover_photo'];
            $title = trim((string) ($this->notification_title ?? ''));
            if ($title === '') {
                $title = !empty($this->order_code)
                    ? "Commande #{$this->order_code}"
                    : $sender_name;
            }
        } else {
            $title = $message;
        }

        return [
            'title' => $title,
            'message' => $message,
            'sender_name' => $sender_name,
            'sender_cover_photo' => $sender_cover_photo,
        ];
    }

    private function getAddedDateStr()
    {

        $date = checkAndGetValue($this, 'added_date');

        if ($date === '') {
            return '';
        }

        return $this->added_date->diffForHumans();
    }

    private function getIsRead($request)
    {
        if (isset($this->chat_flag)) {
            $is_read = $this->is_read;
        } else {

            $conds1[PushNotificationUser::noti_id] = $this->id;
            $conds1[PushNotificationUser::user_id] = $request->user_id;
            $conds1[PushNotificationUser::device_token] = $request->device_token;

            $noti_message = PushNotificationUser::where($conds1)->count();
            if ($noti_message > 0) {
                $is_read = 1;
            } else {
                $is_read = 0;
            }
        }

        return $is_read;
    }

    private function getType()
    {
        if (isset($this->chat_flag) && ! empty($this->chat_flag)) {
            $type = $this->type;
        } else {
            $type = Constants::pushNotiType;
        }

        return $type;
    }
}
