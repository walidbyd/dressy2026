<?php

namespace App\Console\Commands;

use App\Services\YalidineSyncService;
use Illuminate\Console\Command;

class SyncYalidineActiveOrdersCommand extends Command
{
    protected $signature = 'yalidine:sync-active-orders {--limit=100 : Maximum active orders to reconcile}';

    protected $description = 'Reconcile active Yalidine parcels (deleted parcels, delivery status, failed attempts, COD changes, and wallet payouts).';

    public function handle(YalidineSyncService $syncService): int
    {
        $limit = max(1, (int) $this->option('limit'));
        $stats = $syncService->syncAllActiveOrders($limit);

        $this->info("Checked {$stats['checked']} active parcel(s); synced {$stats['updated']} order update(s).");

        return Command::SUCCESS;
    }
}
