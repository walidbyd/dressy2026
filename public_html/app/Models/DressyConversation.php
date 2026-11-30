<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Modules\Core\Entities\Item\Item;
use Modules\Core\Entities\Vendor\Vendor;
use Modules\StoreFront\VendorPanel\Entities\Order;

class DressyConversation extends Model
{
    protected $table = 'dressy_conversations';

    protected $fillable = [
        'item_id',
        'buyer_user_id',
        'vendor_id',
        'last_order_id',
        'last_message_text',
        'last_message_at',
        'buyer_unread_count',
        'vendor_unread_count',
    ];

    protected $casts = [
        'last_message_at' => 'datetime',
        'buyer_unread_count' => 'integer',
        'vendor_unread_count' => 'integer',
    ];

    public function item(): BelongsTo
    {
        return $this->belongsTo(Item::class, 'item_id');
    }

    public function buyer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'buyer_user_id');
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class, 'vendor_id');
    }

    public function lastOrder(): BelongsTo
    {
        return $this->belongsTo(Order::class, 'last_order_id');
    }

    public function messages(): HasMany
    {
        return $this->hasMany(DressyMessage::class, 'conversation_id')->orderBy('id', 'asc');
    }
}
