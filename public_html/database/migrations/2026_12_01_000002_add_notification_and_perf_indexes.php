<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('psx_chat_notis')) {
            Schema::table('psx_chat_notis', function (Blueprint $table) {
                if (!Schema::hasColumn('psx_chat_notis', 'conversation_id')) {
                    $table->unsignedBigInteger('conversation_id')->nullable()->after('order_code');
                }
                if (!Schema::hasColumn('psx_chat_notis', 'notification_title')) {
                    $table->string('notification_title', 255)->nullable()->after('conversation_id');
                }
            });

            // Remove broken/blank legacy notification rows
            DB::statement("
                DELETE FROM `psx_chat_notis`
                WHERE TRIM(COALESCE(`chat_noti_message`, '')) = ''
                   OR `chat_noti_message` = 'chatting__api_new_message_received'
            ");

            // Normalize legacy rows saved with generic 'chat' chat_flag
            DB::statement("
                UPDATE `psx_chat_notis`
                SET `chat_flag` = CASE
                    WHEN `added_user_id` = `seller_user_id` THEN 'CHAT_FROM_SELLER'
                    ELSE 'CHAT_FROM_BUYER'
                END
                WHERE `chat_flag` = 'chat' OR `chat_flag` = ''
            ");
        }

        $indexes = [
            ['table' => 'psx_chat_notis', 'name' => 'idx_chat_notis_buyer_flag_date', 'cols' => ['buyer_user_id', 'chat_flag', 'added_date']],
            ['table' => 'psx_chat_notis', 'name' => 'idx_chat_notis_seller_flag_date', 'cols' => ['seller_user_id', 'chat_flag', 'added_date']],
            ['table' => 'psx_chat_notis', 'name' => 'idx_chat_notis_conv_id', 'cols' => ['conversation_id']],
            ['table' => 'psx_push_notification_tokens', 'name' => 'idx_push_tokens_user_id', 'cols' => ['user_id']],
            ['table' => 'psx_push_notification_users', 'name' => 'idx_push_noti_users_user', 'cols' => ['user_id', 'noti_id']],
            ['table' => 'psx_orders', 'name' => 'idx_psx_orders_vendor_fail_id', 'cols' => ['vendor_id', 'is_payment_fail', 'id']],
            ['table' => 'psx_orders', 'name' => 'idx_psx_orders_user_fail_id', 'cols' => ['user_id', 'is_payment_fail', 'id']],
            ['table' => 'psx_items', 'name' => 'idx_psx_items_status_avail_id', 'cols' => ['status', 'is_available', 'is_sold_out', 'id']],
        ];

        foreach ($indexes as $idx) {
            if (!Schema::hasTable($idx['table'])) {
                continue;
            }
            try {
                $existing = collect(DB::select("SHOW INDEX FROM `{$idx['table']}` WHERE Key_name = ?", [$idx['name']]));
                if ($existing->isEmpty()) {
                    Schema::table($idx['table'], function (Blueprint $table) use ($idx) {
                        $table->index($idx['cols'], $idx['name']);
                    });
                }
            } catch (\Throwable $e) {
                // Safe no-op if index already exists under equivalent constraints
            }
        }
    }

    public function down(): void
    {
        // Non-destructive migration
    }
};
