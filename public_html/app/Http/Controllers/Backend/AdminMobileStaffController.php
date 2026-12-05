<?php

namespace App\Http\Controllers\Backend;

use App\Http\Controllers\PsController;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Modules\Core\Constants\Constants;

class AdminMobileStaffController extends PsController
{
    protected function ensurePermissionColumns(): void
    {
        if (! Schema::hasColumn('users', 'can_generate_videos')) {
            DB::statement('ALTER TABLE `users` ADD COLUMN `can_generate_videos` TINYINT(1) NOT NULL DEFAULT 0');
            DB::table('users')->whereRaw('LOWER(email) = ?', ['biadwalid@gmail.com'])->update(['can_generate_videos' => 1]);
        }
        if (! Schema::hasColumn('users', 'is_mobile_admin')) {
            DB::statement('ALTER TABLE `users` ADD COLUMN `is_mobile_admin` TINYINT(1) NOT NULL DEFAULT 0');
            DB::table('users')->whereRaw('LOWER(email) = ?', ['biadwalid@gmail.com'])->update(['is_mobile_admin' => 1]);
        }
    }

    public function index(Request $request)
    {
        $this->ensurePermissionColumns();

        $search = trim((string) $request->input('search', ''));
        $filter = (string) $request->input('filter', 'all');

        $query = User::query()
            ->where(function ($q) {
                $q->whereNull('email')
                    ->orWhereRaw('LOWER(email) != ?', ['support@dressy.dz']);
            });

        if ($filter === 'video') {
            $query->where('can_generate_videos', 1);
        } elseif ($filter === 'mobile_admin') {
            $query->where('is_mobile_admin', 1);
        }

        if ($search !== '') {
            $query->where(function ($q) use ($search) {
                $q->where('name', 'like', "%{$search}%")
                    ->orWhere('username', 'like', "%{$search}%")
                    ->orWhere('email', 'like', "%{$search}%")
                    ->orWhere('user_phone', 'like', "%{$search}%");
            });
        }

        $users = $query
            ->orderByDesc('is_mobile_admin')
            ->orderByDesc('can_generate_videos')
            ->orderByDesc('id')
            ->paginate(20)
            ->withQueryString();

        $users->getCollection()->transform(function ($u) {
            $isSeedAdmin = strtolower((string) $u->email) === 'biadwalid@gmail.com';
            return [
                'id' => (int) $u->id,
                'name' => (string) ($u->name ?: ($u->username ?: 'User #' . $u->id)),
                'username' => (string) ($u->username ?? ''),
                'email' => (string) ($u->email ?? ''),
                'user_phone' => (string) ($u->user_phone ?? ''),
                'status' => (int) ($u->status ?? 1),
                'can_generate_videos' => (bool) ($u->can_generate_videos || $isSeedAdmin),
                'is_mobile_admin' => (bool) ($u->is_mobile_admin || $isSeedAdmin),
                'is_super_admin_email' => $isSeedAdmin,
            ];
        });

        $stats = [
            'total_users' => User::where(function ($q) {
                $q->whereNull('email')->orWhereRaw('LOWER(email) != ?', ['support@dressy.dz']);
            })->count(),
            'video_admins' => User::where('can_generate_videos', 1)->count(),
            'mobile_admins' => User::where('is_mobile_admin', 1)->count(),
        ];

        return renderView('admin/mobile_staff/Index', [
            'users' => $users,
            'stats' => $stats,
            'filters' => [
                'search' => $search,
                'filter' => $filter,
            ],
        ]);
    }

    public function toggle(Request $request, int $id)
    {
        $this->ensurePermissionColumns();

        $validated = $request->validate([
            'permission' => 'required|in:can_generate_videos,is_mobile_admin',
            'value' => 'nullable|boolean',
        ]);

        $user = User::findOrFail($id);
        $col = $validated['permission'];

        if (array_key_exists('value', $validated) && $validated['value'] !== null) {
            $newValue = $validated['value'] ? 1 : 0;
        } else {
            $newValue = ((int) $user->{$col} === 1) ? 0 : 1;
        }

        $user->{$col} = $newValue;
        $user->save();

        $label = $col === 'can_generate_videos'
            ? 'Mobile Video Generator Access'
            : 'Mobile Admin Access';
        $state = $newValue === 1 ? 'enabled' : 'disabled';
        $msg = "{$label} {$state} for {$user->name}.";

        if ($request->wantsJson()) {
            return response()->json([
                'status' => 'success',
                'message' => $msg,
                'user_id' => (int) $user->id,
                'can_generate_videos' => (bool) $user->can_generate_videos,
                'is_mobile_admin' => (bool) $user->is_mobile_admin,
            ]);
        }

        return redirect()->back()->with('status', [
            'flag' => Constants::success,
            'msg' => $msg,
        ]);
    }
}
