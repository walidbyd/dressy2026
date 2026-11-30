<?php

namespace App\Services;

use Illuminate\Support\Facades\DB;
use Modules\Core\Entities\Vendor\Vendor;

class VendorResolver
{
    /**
     * Ensure the given user has a canonical psx_vendors record and return it.
     */
    public static function ensureForUser(int $userId): ?Vendor
    {
        if ($userId <= 0) {
            return null;
        }

        $vendor = Vendor::where('owner_user_id', $userId)->orderBy('id')->first();
        if ($vendor) {
            return $vendor;
        }

        $user = DB::table('users')->where('id', $userId)->first();
        if (!$user) {
            return null;
        }

        $name = trim((string) ($user->name ?: $user->username ?: ('Boutique #' . $userId)));
        $vendor = new Vendor();
        $vendor->owner_user_id = $userId;
        $vendor->name = $name;
        $vendor->email = (string) ($user->email ?? '');
        $vendor->phone = (string) ($user->user_phone ?? '');
        $vendor->address = (string) ($user->user_address ?? '');
        $vendor->description = (string) ($user->user_about_me ?? '');
        $vendor->status = 2; // Active/Approved vendor profile
        $vendor->currency_id = 1;
        $vendor->added_user_id = $userId;
        $vendor->added_date = now();
        $vendor->save();

        return $vendor;
    }

    /**
     * Resolve canonical psx_vendors.id from either a vendor_id or an owner user_id.
     * When $fallbackUserId (actual item/entity owner) is provided, NEVER accept a $id
     * owned by a different user — always resolve or create the canonical vendor owned
     * by $fallbackUserId.
     */
    public static function resolveVendorId(?int $id, ?int $fallbackUserId = null): ?int
    {
        if (!empty($fallbackUserId) && $fallbackUserId > 0) {
            if (!empty($id) && $id > 0) {
                $ownedMatch = Vendor::where('id', $id)
                    ->where('owner_user_id', $fallbackUserId)
                    ->value('id');
                if ($ownedMatch) {
                    return (int) $ownedMatch;
                }
            }
            return self::ensureForUser($fallbackUserId)?->id;
        }

        if (!empty($id) && $id > 0) {
            $direct = Vendor::where('id', $id)->value('id');
            if ($direct) {
                return (int) $direct;
            }
            $byOwner = Vendor::where('owner_user_id', $id)->value('id');
            if ($byOwner) {
                return (int) $byOwner;
            }
        }

        return null;
    }

    /**
     * Resolve owner users.id from canonical psx_vendors.id.
     */
    public static function resolveOwnerUserId(?int $vendorId): ?int
    {
        if (empty($vendorId) || $vendorId <= 0) {
            return null;
        }
        $ownerId = Vendor::where('id', $vendorId)->value('owner_user_id');
        return $ownerId ? (int) $ownerId : null;
    }
}
