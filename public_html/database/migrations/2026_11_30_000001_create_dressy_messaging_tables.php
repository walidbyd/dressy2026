<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('dressy_conversations')) {
            Schema::create('dressy_conversations', function (Blueprint $table) {
                $table->id();
                $table->unsignedBigInteger('item_id')->index();
                $table->unsignedBigInteger('buyer_user_id')->index();
                $table->unsignedBigInteger('vendor_id')->index();
                $table->unsignedBigInteger('last_order_id')->nullable()->index();
                $table->text('last_message_text')->nullable();
                $table->timestamp('last_message_at')->nullable()->index();
                $table->unsignedInteger('buyer_unread_count')->default(0);
                $table->unsignedInteger('vendor_unread_count')->default(0);
                $table->timestamps();

                $table->unique(['item_id', 'buyer_user_id', 'vendor_id'], 'uq_conv_item_buyer_vendor');
            });
        }

        if (!Schema::hasTable('dressy_messages')) {
            Schema::create('dressy_messages', function (Blueprint $table) {
                $table->id();
                $table->unsignedBigInteger('conversation_id')->index();
                $table->unsignedBigInteger('sender_user_id')->index();
                $table->enum('sender_role', ['buyer', 'vendor', 'system'])->default('buyer');
                $table->enum('message_type', ['text', 'image', 'order_event'])->default('text');
                $table->text('message')->nullable();
                $table->string('image_url', 500)->nullable();
                $table->unsignedBigInteger('order_id')->nullable()->index();
                $table->string('order_status', 32)->nullable();
                $table->timestamps();

                $table->foreign('conversation_id')
                    ->references('id')
                    ->on('dressy_conversations')
                    ->onDelete('cascade');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('dressy_messages');
        Schema::dropIfExists('dressy_conversations');
    }
};
