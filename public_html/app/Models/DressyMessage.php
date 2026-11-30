<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Modules\StoreFront\VendorPanel\Entities\Order;

class DressyMessage extends Model
{
    protected $table = 'dressy_messages';

    protected $fillable = [
        'conversation_id',
        'sender_user_id',
        'sender_role',
        'message_type',
        'message',
        'image_url',
        'order_id',
        'order_status',
    ];

    public function conversation(): BelongsTo
    {
        return $this->belongsTo(DressyConversation::class, 'conversation_id');
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class, 'order_id');
    }
}
