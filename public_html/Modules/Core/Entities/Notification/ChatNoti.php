<?php

namespace Modules\Core\Entities\Notification;

use App\Models\PsModel;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Modules\Core\Entities\Item\Item;

class ChatNoti extends PsModel
{
    use HasFactory;

    protected $fillable = ['id', 'item_id', 'buyer_user_id', 'seller_user_id', 'order_id', 'order_code', 'conversation_id', 'notification_title', 'message_type', 'action_status', 'type', 'chat_noti_message', 'chat_flag', 'is_read', 'added_date', 'added_user_id', 'updated_user_id', 'updated_date', 'updated_flag'];

    protected $table = 'psx_chat_notis';

    public function item()
    {
        return $this->belongsTo(Item::class, 'item_id');
    }

    public function buyer()
    {
        return $this->belongsTo(User::class, 'buyer_user_id');
    }

    public function seller()
    {
        return $this->belongsTo(User::class, 'seller_user_id');
    }

    const CREATED_AT = 'added_date';

    const UPDATED_AT = 'updated_date';

    const tableName = 'psx_chat_notis';

    const id = 'id';

    const itemId = 'item_id';

    const buyerUserId = 'buyer_user_id';

    const sellerUserId = 'seller_user_id';

    const orderId = 'order_id';

    const orderCode = 'order_code';

    const messageType = 'message_type';

    const actionStatus = 'action_status';

    const type = 'type';

    const chatNotiMessage = 'chat_noti_message';

    const chatFlag = 'chat_flag';

    const isRead = 'is_read';

    const addedDate = 'added_date';

    protected static function newFactory()
    {
        // return \Modules\Chat\Database\factories\ChatNotiFactory::new();
    }
}
