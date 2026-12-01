<?php

namespace Modules\StoreFront\VendorPanel\Transformers\Api\App\V1_0\Order;

use Illuminate\Http\Resources\Json\JsonResource;
use Modules\Core\Transformers\Api\App\V1_0\CoreImage\CoreImageApiResource;
use stdClass;

class OrderHistoryApiResource extends JsonResource
{
    public function toArray($request)
    {

        $itemInfoArr = [];
        $currencySymbol = $this->vendorTransaction?->currency?->currency_symbol;
        $totalAmount = $currencySymbol.$this->total_price;

        $discountPriceArr = [];
        $subTotalPriceArr = [];

        foreach ($this->orderItems as $orderItem) {
            $itemInfoObj = new stdClass;
            $itemInfoObj->item_id = (string) $orderItem->item_id;
            $itemInfoObj->item_name = (string) $orderItem->item_name;
            $itemInfoObj->original_price = (string) $currencySymbol.$orderItem->original_price;
            $itemInfoObj->sale_price = (string) $currencySymbol.$orderItem->sale_price;
            $itemInfoObj->discount_price = (string) $this->vendorTransaction?->currency?->currency_symbol.$orderItem->discount_price;
            $itemInfoObj->quantity = (string) $orderItem->quantity;
            $itemInfoObj->sub_total = (string) $this->vendorTransaction?->currency?->currency_symbol.$orderItem->sub_total;
            $itemInfoObj->default_photo = new CoreImageApiResource(isset($orderItem->item->cover[0]) && $orderItem->item->cover[0] ? $orderItem->item->cover[0] : []);
            array_push($itemInfoArr, $itemInfoObj);
            array_push($discountPriceArr, $orderItem->discount_price);
            array_push($subTotalPriceArr, $orderItem->sub_total);
        }

        $isDelivered = ((int) $this->order_status_id === 4);
        $isPaid = ($this->vendorTransaction?->vendor_payment_status_id == 2)
            || (($this->payment_status ?? '') === 'paid')
            || ((int) ($this->is_wallet_credited ?? 0) === 1);
        $isDeliveredAndPaid = ($isDelivered && $isPaid);

        $locale = app()->getLocale() ?: ($request->language_symbol ?? 'fr');
        $lang2 = strtolower(substr($locale, 0, 2));
        $deliveredAndPaidLabel = match ($lang2) {
            'ar' => 'تم التوصيل والدفع',
            'en' => 'Delivered & Paid',
            default => 'Livré et payé',
        };
        $fallbackStatusLabel = match ((int) $this->order_status_id) {
            1 => match ($lang2) { 'ar' => 'قيد الانتظار', 'en' => 'Pending', default => 'En attente' },
            2 => match ($lang2) { 'ar' => 'مقبول', 'en' => 'Approved', default => 'Acceptée' },
            3 => match ($lang2) { 'ar' => 'قيد التوصيل', 'en' => 'Delivering', default => 'En livraison' },
            4 => $deliveredAndPaidLabel,
            5 => match ($lang2) { 'ar' => 'ملغى', 'en' => 'Cancelled', default => 'Annulée' },
            6 => match ($lang2) { 'ar' => 'مرتجع', 'en' => 'Returned', default => 'Retournée' },
            default => '',
        };
        $fallbackStatusColor = match ((int) $this->order_status_id) {
            1 => '#F59E0B',
            2 => '#059669',
            3 => ((int) ($this->yalidine_delivery_attempt_failed ?? 0) === 1) ? '#D97706' : '#3B82F6',
            4 => '#10B981',
            5 => '#DC2626',
            6 => '#EA580C',
            default => '#F59E0B',
        };
        $resolvedStatusName = (string) ($this->orderStatus?->name ?: $fallbackStatusLabel);
        $resolvedStatusColor = (string) ($this->orderStatus?->colour ?: $fallbackStatusColor);
        if ((int) $this->order_status_id === 6) {
            $resolvedStatusName = $fallbackStatusLabel;
            $resolvedStatusColor = '#EA580C';
        }

        $requestingUserId = $request->login_user_id
            ?? $request->user_id
            ?? $request->header('login-user-id')
            ?? ($request->user()?->id);

        $vendorOwnerId = $this->vendor?->owner_user_id;
        if (!$vendorOwnerId && $this->vendor_id) {
            $vendorOwnerId = \Modules\Core\Entities\Vendor\Vendor::where('id', $this->vendor_id)->value('owner_user_id');
        }

        $isSeller = (!empty($requestingUserId) && !empty($vendorOwnerId) && (int) $vendorOwnerId === (int) $requestingUserId);
        $isAdmin = false;
        if ($request->user() && ($request->user()->is_admin || $request->user()->role_id == 1)) {
            $isAdmin = true;
        }

        // Bordereau d'envoi privacy: ONLY vendor owner and admin can see the shipping label URL.
        // Buyers can only see the tracking number and delivery status.
        $labelUrl = ($isSeller || $isAdmin) ? (string) ($this->yalidine_label_url ?? '') : '';

        return [
            'id' => (string) $this->id,
            'order_status_id' => (string) $this->order_status_id,
            'order_code' => (string) $this->order_code,
            'order_date' => (string) \Carbon\Carbon::parse($this->order_date)->format('M d, Y'),
            'payment_status' => (string) ($this->payment_status ?: $this->vendorTransaction?->vendorPaymentStatus?->name),
            'payment_status_color' => $isDeliveredAndPaid ? '#10B981' : (string) $this->vendorTransaction?->vendorPaymentStatus?->colour,
            'order_status' => $isDeliveredAndPaid ? $deliveredAndPaidLabel : $resolvedStatusName,
            'order_status_color' => $isDeliveredAndPaid ? '#10B981' : $resolvedStatusColor,
            'is_delivered_and_paid' => $isDeliveredAndPaid ? '1' : '0',
            'delivered_and_paid_label' => $isDeliveredAndPaid ? $deliveredAndPaidLabel : $resolvedStatusName,
            'is_wallet_credited' => (string) ($this->is_wallet_credited ?? '0'),
            'wallet_credited_at' => isset($this->wallet_credited_at) ? (string) \Carbon\Carbon::parse($this->wallet_credited_at)->format('M d, Y H:i') : '',
            'vendor_credited_at' => isset($this->vendor_credited_at) ? (string) \Carbon\Carbon::parse($this->vendor_credited_at)->format('M d, Y H:i') : '',
            'status_reason' => (string) ($this->status_reason ?? ''),
            'payment_date' => isset($this->vendorTransaction?->payment_date) ? (string) \Carbon\Carbon::parse($this->vendorTransaction?->payment_date)->format('M d, Y') : '',
            'vendor_name' => (string) $this->vendor?->name,
            'item_info' => $itemInfoArr,
            'item_count' => count($itemInfoArr),
            'total' => (string) $totalAmount,
            'delivery_fee' => (string) ($this->delivery_fee ?? '0'),
            'delivery_type' => (string) ($this->delivery_type ?? 'home'),
            'yalidine_tracking' => (string) ($this->yalidine_tracking ?? ''),
            'yalidine_label_url' => $labelUrl,
            'yalidine_status' => (string) ($this->yalidine_parcel_status ?? $this->yalidine_status ?? ''),
            'yalidine_parcel_status' => (string) ($this->yalidine_parcel_status ?? $this->yalidine_status ?? ''),
            'yalidine_delivery_attempt_failed' => (string) ((int) ($this->yalidine_delivery_attempt_failed ?? 0)),
            'yalidine_synced_cod' => $this->yalidine_synced_cod !== null ? (string) $this->yalidine_synced_cod : '',
            'from_wilaya_id' => (string) ($this->from_wilaya_id ?? ''),
            'to_wilaya_id' => (string) ($this->to_wilaya_id ?? ''),
            'to_commune_name' => (string) ($this->to_commune_name ?? ''),
            'yalidine_stop_desk_id' => (string) ($this->yalidine_stop_desk_id ?? ''),
            'user_id' => (string) $this->user_id,
            'buyer_user_id' => (string) $this->user_id,
            'seller_user_id' => (string) ($this->vendor?->owner_user_id ?? ''),
            'vendor_id' => (string) ($this->vendor_id ?? ''),
            'is_reviewed' => (string) ($this->is_reviewed ?? '0'),
            'review_rating' => (string) ($this->review_rating ?? ''),
        ];

    }

    // public function toResponse($request)
    // {
    //     return $this->resource->response()->getData(true);
    // }
}
