<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="margin:0;padding:24px 12px;background-color:#FBF8F3;color:#1C1B1A;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;line-height:1.55;">
<div style="max-width:620px;margin:0 auto;background-color:#FFFFFF;border:1px solid #EFEAE2;border-radius:16px;padding:28px;">
    <div style="border-bottom:1px solid #EFEAE2;padding-bottom:14px;margin-bottom:18px;">
        <span style="font-family:Georgia,'Times New Roman',serif;font-size:22px;font-weight:700;color:#1C1B1A;letter-spacing:0.6px;">DRESSY</span>
        <span style="display:inline-block;margin-left:8px;background-color:#FDF1EF;color:#ED7768;border:1px solid #F5C7C0;border-radius:999px;padding:2px 10px;font-size:12px;font-weight:700;">#{{ $data->order_code }}</span>
    </div>

    <p style="margin:0 0 12px;font-size:15px;">Hi {{ $mail['to_name'] }},</p>

    <p style="margin:0 0 14px;font-size:14px;color:#1C1B1A;">
        {{ __('new_order_is_received') }}
    </p>
    <div style="background-color:#FBF8F3;border:1px solid #EFEAE2;border-radius:12px;padding:14px 16px;margin-bottom:18px;font-size:13.5px;">
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('order_code') }} :</span> {{ $data->order_code }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('order_status') }} :</span> <strong style="color:#ED7768;">{{ $data->orderStatus->name }}</strong></p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('payment_method') }} :</span> {{ $data->vendorTransaction->payment_method }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('shipping_customer_name') }} :</span> {{ $data->shippingAndBilling->shipping_first_name." ".$data->shippingAndBilling->shipping_last_name }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('shipping_phone') }} :</span> {{ $data->shippingAndBilling->shipping_phone_no }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('shipping_email') }} :</span> {{ $data->shippingAndBilling->shipping_email }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('shipping_address') }} :</span> {{ $data->shippingAndBilling->shipping_address }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('shipping_country') }} :</span> {{ $data->shippingAndBilling->shipping_country }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('shipping_city') }} :</span> {{ $data->shippingAndBilling->shipping_city }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('shipping_state') }} :</span> {{ $data->shippingAndBilling->shipping_state }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('shipping_postal_code') }} :</span> {{ $data->shippingAndBilling->shipping_postal_code }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('billing_customer_name') }} :</span> {{ $data->shippingAndBilling->billing_first_name." ".$data->shippingAndBilling->billing_last_name }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('billing_phone') }} :</span> {{ $data->shippingAndBilling->billing_phone_no }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('billing_email') }} :</span> {{ $data->shippingAndBilling->billing_email }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('billing_address') }} :</span> {{ $data->shippingAndBilling->billing_address }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('billing_country') }} :</span> {{ $data->shippingAndBilling->billing_country }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('billing_city') }} :</span> {{ $data->shippingAndBilling->billing_city }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('billing_state') }} :</span> {{ $data->shippingAndBilling->billing_state }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('billing_postal_code') }} :</span> {{ $data->shippingAndBilling->billing_postal_code }}</p>
    </div>

    <h3 style="font-family:Georgia,'Times New Roman',serif;font-size:17px;color:#1C1B1A;margin:16px 0 10px;">
        {{ __('product_detail_information_at_below') }} :
    </h3>

    <ol style="padding-left:20px;margin:0 0 16px;">
        @php
            $currencySymbol = $data->vendorTransaction?->currency?->currency_symbol;
            $totalDiscount = 0;
            foreach ($data->orderItems as $key => $orderItem) {
                $totalDiscount = $totalDiscount + $orderItem->discount_price;
            }
        @endphp
        @foreach ($data->orderItems as $key => $orderItem)

        <li style="margin-bottom:8px;">
            <p style="margin:0;font-size:13.5px;">
                {{ __('order_product_name') }} : <strong>{{ $orderItem->item->title }}</strong> <br>
                {{ __('order_product_price')}} : {{  $currencySymbol }}{{ $orderItem->sale_price }} <br>
                {{ __('order_product_quantity')}} : {{ $orderItem->quantity }} <br>
                {{ __('order_product_discount')}} : -{{  $currencySymbol }}{{ $orderItem->discount_price }} <br>
                {{ __('order_product_sub_total')}} : {{  $currencySymbol }}{{ $orderItem->sub_total }} <br>
            </p>
        </li>
        @endforeach
    </ol>
    <div style="border-top:1px solid #EFEAE2;padding-top:12px;font-size:14px;">
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('total_discount') }} :</span> -{{ $currencySymbol . $totalDiscount }}</p>
        <p style="margin:4px 0;"><span style="color:#7A756E;">{{ __('delivery_charges') }} :</span> {{ $currencySymbol . $data->delivery_fee }}</p>
        <p style="margin:8px 0 0;font-size:16px;font-weight:800;color:#ED7768;">
            {{ __('total_price') }} : {{ $currencySymbol . $data->vendorTransaction?->payment_amount }}
        </p>
    </div>

    <p style="margin:20px 0 4px;font-size:13.5px;color:#7A756E;">Best Regards,</p>
    <p style="margin:0;font-size:14px;font-weight:700;color:#1C1B1A;">{{ $data->vendorTransaction?->vendor->name }}</p>
</div>
</body>
</html>
