<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Synchronize Dressy editorial light palette tokens while strictly keeping #ED7768.
     */
    public function up(): void
    {
        if (!Schema::hasTable('psx_colors')) {
            return;
        }

        $palette = [
            'primary_50' => '#FDF1EF',
            'primary_500' => '#ED7768',
            'text_400' => '#A39E96',
            'text_500' => '#7A756E',
            'text_600' => '#615C56',
            'text_700' => '#423F3B',
            'text_800' => '#1C1B1A',
            'text_900' => '#1C1B1A',
        ];

        $now = now()->format('Y-m-d H:i:s');
        foreach ($palette as $key => $hex) {
            DB::table('psx_colors')
                ->where('key', $key)
                ->update([
                    'value' => $hex,
                    'updated_date' => $now,
                ]);
        }
    }

    public function down(): void
    {
        if (!Schema::hasTable('psx_colors')) {
            return;
        }

        $previous = [
            'primary_50' => '#FDF3F2',
            'primary_500' => '#ED7768',
            'text_400' => '#ACB0B9',
            'text_500' => '#6B7280',
            'text_600' => '#545964',
            'text_700' => '#41454E',
            'text_800' => '#33363D',
            'text_900' => '#272A2F',
        ];

        foreach ($previous as $key => $hex) {
            DB::table('psx_colors')
                ->where('key', $key)
                ->update(['value' => $hex]);
        }
    }
};
