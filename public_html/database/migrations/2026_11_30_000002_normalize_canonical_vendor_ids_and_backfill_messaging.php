<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // 1. Ensure every item / story owner has a canonical psx_vendors record
        DB::statement("
            INSERT INTO `psx_vendors` (`owner_user_id`, `name`, `email`, `phone`, `address`, `description`, `status`, `currency_id`, `added_user_id`, `added_date`)
            SELECT DISTINCT
              u.`id`,
              COALESCE(NULLIF(TRIM(u.`name`), ''), NULLIF(TRIM(u.`username`), ''), CONCAT('Boutique #', u.`id`)),
              COALESCE(u.`email`, ''),
              COALESCE(u.`user_phone`, ''),
              COALESCE(u.`user_address`, ''),
              COALESCE(u.`user_about_me`, ''),
              2,
              16,
              u.`id`,
              NOW()
            FROM `users` u
            WHERE (
                EXISTS (SELECT 1 FROM `psx_items` i WHERE i.`added_user_id` = u.`id`)
                OR EXISTS (SELECT 1 FROM `psx_vendor_stories` s WHERE s.`user_id` = u.`id`)
              )
              AND NOT EXISTS (SELECT 1 FROM `psx_vendors` v WHERE v.`owner_user_id` = u.`id`)
        ");

        // 2. Fix psx_items whose vendor_id pointed to a wrong vendor (e.g. default vendor 1)
        DB::statement("
            UPDATE `psx_items` i
            INNER JOIN `psx_vendors` v ON v.`owner_user_id` = i.`added_user_id`
            SET i.`vendor_id` = v.`id`
            WHERE i.`added_user_id` > 0 AND (i.`vendor_id` IS NULL OR i.`vendor_id` <> v.`id`)
        ");

        // 3. Fix psx_orders whose vendor_id did not match the ordered item's canonical vendor_id
        DB::statement("
            UPDATE `psx_orders` o
            INNER JOIN `psx_order_items` oi ON oi.`order_id` = o.`id`
            INNER JOIN `psx_items` i ON i.`id` = oi.`item_id`
            SET o.`vendor_id` = i.`vendor_id`
            WHERE i.`vendor_id` > 0 AND (o.`vendor_id` IS NULL OR o.`vendor_id` <> i.`vendor_id`)
        ");

        // 4. Backfill canonical dressy_conversations & dressy_messages for all valid orders
        if (Schema::hasTable('dressy_conversations') && Schema::hasTable('dressy_messages')) {
            DB::statement("
                INSERT IGNORE INTO `dressy_conversations`
                  (`item_id`, `buyer_user_id`, `vendor_id`, `last_order_id`, `last_message_text`, `last_message_at`, `buyer_unread_count`, `vendor_unread_count`, `created_at`, `updated_at`)
                SELECT
                  oi.`item_id`,
                  o.`user_id`,
                  o.`vendor_id`,
                  MAX(o.`id`),
                  CONCAT('Commande #', SUBSTRING_INDEX(GROUP_CONCAT(o.`order_code` ORDER BY o.`id` DESC), ',', 1)),
                  MAX(o.`added_date`),
                  0,
                  0,
                  NOW(),
                  NOW()
                FROM `psx_orders` o
                INNER JOIN `psx_order_items` oi ON oi.`order_id` = o.`id`
                WHERE o.`is_payment_fail` = 0 AND o.`user_id` > 0 AND o.`vendor_id` > 0 AND oi.`item_id` > 0
                GROUP BY oi.`item_id`, o.`user_id`, o.`vendor_id`
            ");

            DB::statement("
                INSERT INTO `dressy_messages`
                  (`conversation_id`, `sender_user_id`, `sender_role`, `message_type`, `message`, `order_id`, `order_status`, `created_at`, `updated_at`)
                SELECT
                  c.`id`,
                  o.`user_id`,
                  'system',
                  'order_event',
                  CONCAT('Commande #', o.`order_code`, ' (', o.`total_price`, ' DA)'),
                  o.`id`,
                  CASE o.`order_status_id`
                    WHEN 1 THEN 'pending'
                    WHEN 2 THEN 'accepted'
                    WHEN 3 THEN IF(o.`yalidine_tracking` IS NOT NULL AND o.`yalidine_tracking` <> '', 'accepted', 'delivering')
                    WHEN 4 THEN 'delivered'
                    WHEN 5 THEN 'cancelled'
                    ELSE 'pending'
                  END,
                  o.`added_date`,
                  o.`updated_date`
                FROM `psx_orders` o
                INNER JOIN `psx_order_items` oi ON oi.`order_id` = o.`id`
                INNER JOIN `dressy_conversations` c ON c.`item_id` = oi.`item_id` AND c.`buyer_user_id` = o.`user_id` AND c.`vendor_id` = o.`vendor_id`
                WHERE o.`is_payment_fail` = 0
                  AND NOT EXISTS (
                    SELECT 1 FROM `dressy_messages` dm WHERE dm.`conversation_id` = c.`id` AND dm.`order_id` = o.`id`
                  )
            ");
        }
    }

    public function down(): void
    {
        // Safe data backfill - no destructive rollback
    }
};
