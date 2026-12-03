<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta http-equiv="X-UA-Compatible" content="ie=edge">
    <title>Order #{{ $order->order_code }}</title>
    <style>
        body {
            margin: 0;
            padding: 24px 16px;
            background-color: #FBF8F3;
            color: #1C1B1A;
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
            line-height: 1.55;
        }
        .card {
            max-width: 680px;
            margin: 0 auto;
            background-color: #FFFFFF;
            border: 1px solid #EFEAE2;
            border-radius: 16px;
            padding: 28px;
        }
        .brand-bar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            padding-bottom: 18px;
            border-bottom: 1px solid #EFEAE2;
            margin-bottom: 20px;
        }
        .brand-title {
            font-family: Georgia, "Times New Roman", serif;
            font-size: 22px;
            font-weight: 700;
            color: #1C1B1A;
            margin: 0;
        }
        .badge {
            display: inline-block;
            background-color: #FDF1EF;
            color: #ED7768;
            border: 1px solid #F5C7C0;
            border-radius: 999px;
            padding: 4px 12px;
            font-size: 12px;
            font-weight: 700;
        }
        h3, h4, h5 {
            font-family: Georgia, "Times New Roman", serif;
            color: #1C1B1A;
            margin-top: 18px;
            margin-bottom: 8px;
        }
        .meta p {
            margin: 6px 0;
            font-size: 14px;
            color: #1C1B1A;
        }
        .meta-label {
            color: #7A756E;
        }
        ul {
            margin: 8px 0 14px;
            padding: 12px 16px 12px 32px;
            background-color: #FBF8F3;
            border: 1px solid #EFEAE2;
            border-radius: 12px;
            font-size: 14px;
        }
        hr {
            border: 0;
            border-top: 1px solid #EFEAE2;
            margin: 16px 0;
        }
        .total-line {
            font-size: 17px;
            font-weight: 800;
            color: #ED7768;
            margin: 6px 0 0;
        }
    </style>
</head>
<body>
    <?php
        $currencySymbol = $order->vendorTransaction?->currency?->currency_symbol;
        $totalAmount = 0;
        $totalDiscount = 0;
        foreach ($order->orderItems as $key => $item) {
            $totalAmount = $totalAmount + $item->sub_total;
            $totalDiscount = $totalDiscount + $item->discount_price;
        }
    ?>
    <div class="card">
        <div class="brand-bar">
            <h3 class="brand-title">{{ __('order_details') }}</h3>
            <span class="badge">{{ $order->orderStatus?->name }}</span>
        </div>
        <h4>{{ __('order_summary') }}</h4>
        <div class="meta">
            <p><span class="meta-label">{{ __('order_code') }} :</span> {{ $order->order_code }}</p>
            <p><span class="meta-label">{{ __('order_status') }} :</span> {{ $order->orderStatus?->name }}</p>
            <p><span class="meta-label">{{ __('order_date') }} :</span> {{ $order->order_date }}</p>
            <p><span class="meta-label">{{ __('order_name') }} :</span> {{ $order->shippingAndBilling->shipping_first_name}} {{ $order->shippingAndBilling->shipping_last_name }}</p>
            <p><span class="meta-label">{{ __('order_email') }} :</span> {{ $order->shippingAndBilling->shipping_email }}</p>
            <p><span class="meta-label">{{ __('shipping_address') }} :</span> {{ $order->shippingAndBilling->shipping_first_name}} {{ $order->shippingAndBilling->shipping_last_name }} ,
                {{ $order->shippingAndBilling->shipping_phone_no }},
                {{ $order->shippingAndBilling->shipping_email }},
                {{ $order->shippingAndBilling->shipping_address }},
                {{ $order->shippingAndBilling->shipping_country }},
                {{ $order->shippingAndBilling->shipping_state }},
                {{ $order->shippingAndBilling->shipping_city }}
            </p>
            <p><span class="meta-label">{{ __('payment_method') }} :</span> {{ $order->vendorTransaction->payment_method }}</p>
            <p><span class="meta-label">{{ __('order_payment_status') }} :</span> {{ $order->vendorTransaction->vendorPaymentStatus->name }}</p>
            {{-- <p>{{ __('total_order_amount') }} : {{ $order->vendorTransaction->currency->currency_symbol }}{{ $order->vendorTransaction->payment_amount }}</p> --}}
            <p><span class="meta-label">{{ __('billing_address') }} :</span> {{ $order->shippingAndBilling->billing_first_name}} {{ $order->shippingAndBilling->billing_last_name }} ,
                {{ $order->shippingAndBilling->billing_phone_no }},
                {{ $order->shippingAndBilling->billing_email }},
                {{ $order->shippingAndBilling->billing_address }},
                {{ $order->shippingAndBilling->billing_country }},
                {{ $order->shippingAndBilling->billing_state }},
                {{ $order->shippingAndBilling->billing_city }}
            </p>
        </div>
        <h4>{{ $order->vendor->name }}</h4>
        <div class="meta">
            <h5>{{ __('product_info') }}</h5>
            @foreach ($order->orderItems as $item)
                <ul>
                    <li>{{ __('order_product_name') }}: {{ $item->item->title }}</li>
                    <li>{{ __('order_product_quantity')}}: {{ $item->quantity }}</li>
                    <li>{{ __('order_product_price')}}: {{ $currencySymbol }}{{ $item->sale_price }}</li>
                    <li>{{ __('order_product_discount')}}: {{ $currencySymbol }}{{ $item->discount_price }}</li>
                    <li>{{ __('order_product_sub_total')}}: {{ $currencySymbol }}{{ $item->sub_total }}</li>
                </ul>
            @endforeach
            <hr>
            <p><span class="meta-label">{{ __('order_product_sub_total')}} :</span> {{ $currencySymbol }}{{ $totalAmount }}</p>
            <p><span class="meta-label">{{ __('total_discount') }} :</span> {{ $currencySymbol }}{{ $totalDiscount }}</p>
            <p><span class="meta-label">{{ __('delivery_charges') }} :</span> {{ $currencySymbol }}{{ $order->delivery_fee }}</p>
            <hr>
            <p class="total-line">{{ __('total_price') }} : {{ $currencySymbol }}{{ $order->total_price }}</p>
        </div>
    </div>
</body>
</html>
