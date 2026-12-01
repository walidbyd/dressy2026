<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('psx_orders')) {
            return;
        }

        Schema::table('psx_orders', function (Blueprint $table) {
            if (!Schema::hasColumn('psx_orders', 'yalidine_synced_cod')) {
                $table->decimal('yalidine_synced_cod', 12, 2)->nullable()->after('yalidine_parcel_status');
            }
            if (!Schema::hasColumn('psx_orders', 'yalidine_delivery_attempt_failed')) {
                $table->boolean('yalidine_delivery_attempt_failed')->default(false)->after('yalidine_synced_cod');
            }
            if (!Schema::hasColumn('psx_orders', 'yalidine_last_event')) {
                $table->string('yalidine_last_event', 100)->nullable()->after('yalidine_delivery_attempt_failed');
            }
            if (!Schema::hasColumn('psx_orders', 'yalidine_last_synced_at')) {
                $table->timestamp('yalidine_last_synced_at')->nullable()->after('yalidine_last_event');
            }
            if (!Schema::hasColumn('psx_orders', 'vendor_credited_at')) {
                $table->timestamp('vendor_credited_at')->nullable()->after('wallet_credited_at');
            }
        });

        try {
            $indexes = collect(DB::select("SHOW INDEX FROM `psx_orders` WHERE Key_name = 'idx_psx_orders_yalidine_sync'"));
            if ($indexes->isEmpty()) {
                Schema::table('psx_orders', function (Blueprint $table) {
                    $table->index(['order_status_id', 'yalidine_tracking'], 'idx_psx_orders_yalidine_sync');
                });
            }
        } catch (\Throwable $e) {
            // Safe fallback if index inspection differs
        }

        DB::statement("
            UPDATE `psx_orders`
            SET `vendor_credited_at` = `wallet_credited_at`
            WHERE `is_wallet_credited` = 1
              AND `wallet_credited_at` IS NOT NULL
              AND `vendor_credited_at` IS NULL
        ");

        DB::statement("
            UPDATE `psx_orders`
            SET `yalidine_synced_cod` = GREATEST(
                0,
                ROUND(
                    `total_price` - COALESCE(`delivery_fee`, 0) - GREATEST(COALESCE(`wallet_amount_used`, 0), COALESCE(`wallet_paid`, 0)),
                    2
                )
            )
            WHERE `yalidine_synced_cod` IS NULL
              AND `yalidine_tracking` IS NOT NULL
              AND `yalidine_tracking` <> ''
        ");
    }

    public function down(): void
    {
        // Non-destructive migration
    }
};
