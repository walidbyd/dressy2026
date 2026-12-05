<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;
use Modules\Core\Constants\Constants;

class CleanDressyTestData extends Command
{
    /**
     * The name and signature of the console command.
     *
     * @var string
     */
    protected $signature = 'dressy:clean-test-data {--force : Execute without interactive confirmation}';

    /**
     * The console command description.
     *
     * @var string
     */
    protected $description = 'Wipe all test products, orders, wallets, chats, stories, and notifications while preserving all registered users and core app metadata';

    public function handle(): int
    {
        if (! $this->option('force') && ! $this->confirm('This will permanently wipe all products, orders, transactions, wallets, chats, stories, notifications, and reviews while preserving ALL registered users and app metadata. Continue?', false)) {
            $this->warn('Aborted cleanly.');
            return 0;
        }

        // Ensure official Dressy avatar is present in storage/uploads
        $srcLogo = public_path('images/dressy_support_avatar.png');
        $dstDir = public_path(trim(Constants::originPath, '/'));
        $dstLogo = $dstDir . DIRECTORY_SEPARATOR . 'dressy_support_avatar.png';
        if (File::exists($srcLogo)) {
            if (! File::isDirectory($dstDir)) {
                File::makeDirectory($dstDir, 0755, true);
            }
            File::copy($srcLogo, $dstLogo);
        }

        try {
            DB::statement('SET FOREIGN_KEY_CHECKS=0;');
            DB::beginTransaction();

            $wipeTables = [
                // Items, stories, engagement & uploads
                'psx_ad_boosts',
                'psx_video_chunks',
                'psx_video_uploads',
                'psx_vendor_story_views',
                'psx_vendor_stories',
                'psx_favourites',
                'psx_item_reports',
                'psx_item_discounts',
                'psx_item_infos',
                'psx_items',
                'psx_touches',
                'psx_search_histories',

                // Orders, checkout, shipments & payments
                'psx_order_disputes',
                'psx_order_items',
                'psx_orders',
                'psx_vendor_transactions',
                'psx_transaction_details',
                'psx_transaction_headers',
                'psx_transaction_counts',
                'psx_user_boughts',
                'psx_cart_items',
                'psx_carts',
                'psx_shipping_and_billings',
                'psx_silkpay_transactions',
                'psx_paid_item_histories',
                'psx_package_bought_transactions',
                'psx_subscription_bought_transactions',
                'psx_coupon_usages',
                'psx_affiliation_referrals',

                // Wallets & payouts
                'psx_wallet_transactions',
                'psx_withdraw_requests',

                // Chats, push notification logs & reviews
                'dressy_messages',
                'dressy_conversations',
                'psx_chat_histories',
                'psx_chat_notis',
                'chabit_messages',
                'chabit_threads',
                'psx_push_notification_users',
                'psx_ratings',

                // Cached dashboard stats
                'psx_dashboard_most_engaging_products',
                'psx_dashboard_highest_rated_buyers',
                'psx_dashboard_highest_rated_sellers',
                'psx_dashboard_most_purchased_packages',
                'psx_dashboard_most_revenue_from_packages',
                'psx_dashboard_most_revenue_from_promotions',
            ];

            foreach ($wipeTables as $table) {
                if (Schema::hasTable($table)) {
                    DB::table($table)->delete();
                }
            }

            // Reset user wallet balances to 0 while keeping wallet rows/structure safe
            if (Schema::hasTable('psx_wallets')) {
                DB::table('psx_wallets')->update([
                    'balance' => 0,
                    'updated_at' => now(),
                ]);
            }

            // Remove only item/story/chat images from psx_core_images (preserve category/blog/vendor/logo/payment assets)
            if (Schema::hasTable('psx_core_images')) {
                DB::table('psx_core_images')
                    ->whereIn('img_type', ['item', 'item-video', 'item-video-icon', 'video-icon', 'story', 'chat'])
                    ->delete();
            }

            // Reset user aggregate review scores (preserve accounts, FCM tokens & roles)
            if (Schema::hasTable('users')) {
                DB::table('users')->update([
                    'overall_rating' => 0,
                    'rating_count' => 0,
                ]);
            }

            // Ensure official "Dressy" system user & vendor exist
            $dressyUser = DB::table('users')->whereRaw('LOWER(email) = ?', ['support@dressy.dz'])->first();
            if (! $dressyUser) {
                $dressyUserId = DB::table('users')->insertGetId([
                    'name' => 'Dressy',
                    'username' => 'dressy',
                    'email' => 'support@dressy.dz',
                    'email_verified_at' => now(),
                    'password' => Hash::make(Str::random(40)),
                    'user_is_sys_admin' => 0,
                    'user_cover_photo' => 'dressy_support_avatar.png',
                    'role_id' => '1',
                    'status' => 1,
                    'is_banned' => 0,
                    'verify_types' => '1',
                    'added_date_timestamp' => (string) time(),
                    'added_date' => now(),
                    'added_user_id' => 1,
                ]);
            } else {
                $dressyUserId = (int) $dressyUser->id;
                DB::table('users')->where('id', $dressyUserId)->update([
                    'name' => 'Dressy',
                    'username' => 'dressy',
                    'user_cover_photo' => 'dressy_support_avatar.png',
                    'status' => 1,
                    'is_banned' => 0,
                ]);
            }

            if (Schema::hasTable('psx_vendors')) {
                $dressyVendor = DB::table('psx_vendors')->where('owner_user_id', $dressyUserId)->first();
                if (! $dressyVendor) {
                    DB::table('psx_vendors')->insert([
                        'owner_user_id' => $dressyUserId,
                        'name' => 'Dressy',
                        'email' => 'support@dressy.dz',
                        'phone' => '',
                        'address' => 'Alger, Algérie',
                        'description' => 'Service client officiel Dressy',
                        'status' => 2,
                        'currency_id' => 16,
                        'added_user_id' => $dressyUserId,
                        'added_date' => now(),
                    ]);
                } else {
                    DB::table('psx_vendors')->where('id', $dressyVendor->id)->update([
                        'name' => 'Dressy',
                        'status' => 2,
                    ]);
                }
            }

            DB::commit();
            DB::statement('SET FOREIGN_KEY_CHECKS=1;');
        } catch (\Throwable $e) {
            DB::rollBack();
            DB::statement('SET FOREIGN_KEY_CHECKS=1;');
            $this->error('Cleanup failed: ' . $e->getMessage());
            return 1;
        }

        $this->info('Dressy test data cleaned successfully. All registered users, metadata, and official Dressy support account are intact.');
        return 0;
    }
}
