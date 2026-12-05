<template>
    <Head title="Mobile Staff & Permissions" />
    <ps-layout>
        <div class="mb-6 flex flex-col md:flex-row md:items-center md:justify-between gap-4">
            <div>
                <h1 class="text-2xl font-bold text-secondary-800 dark:text-white">
                    Mobile Staff &amp; Permissions
                </h1>
                <p class="text-sm text-secondary-500 dark:text-secondary-400 mt-1">
                    Grant or revoke per-user access to the Dressy Mobile Video Generator and the Mobile Mini-Admin Dashboard.
                </p>
            </div>
        </div>

        <ps-banner-icon v-if="$page.props.status"
            :theme="$page.props.status.flag === 'danger' ? 'bg-red-500' : 'bg-green-500'"
            iconName="rightalert" class="text-white mb-5">
            {{ typeof $page.props.status === 'object' ? $page.props.status.msg : $page.props.status }}
        </ps-banner-icon>

        <!-- Summary Cards -->
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4 mb-6">
            <div @click="applyFilter('all')"
                :class="{ 'ring-2 ring-primary-500': filters.filter === 'all' }"
                class="bg-white dark:bg-secondary-800 rounded-xl p-4 border border-gray-100 dark:border-secondary-700 shadow-sm cursor-pointer">
                <div class="text-xs uppercase font-medium text-secondary-500 dark:text-secondary-400">All Registered Users</div>
                <div class="text-2xl font-bold text-secondary-800 dark:text-white mt-1">{{ stats.total_users }}</div>
            </div>
            <div @click="applyFilter('video')"
                :class="{ 'ring-2 ring-primary-500': filters.filter === 'video' }"
                class="bg-white dark:bg-secondary-800 rounded-xl p-4 border border-gray-100 dark:border-secondary-700 shadow-sm cursor-pointer">
                <div class="text-xs uppercase font-medium text-rose-600 dark:text-rose-400">Mobile Video Generator Access</div>
                <div class="text-2xl font-bold text-rose-600 dark:text-rose-400 mt-1">{{ stats.video_admins }}</div>
            </div>
            <div @click="applyFilter('mobile_admin')"
                :class="{ 'ring-2 ring-primary-500': filters.filter === 'mobile_admin' }"
                class="bg-white dark:bg-secondary-800 rounded-xl p-4 border border-gray-100 dark:border-secondary-700 shadow-sm cursor-pointer">
                <div class="text-xs uppercase font-medium text-emerald-600 dark:text-emerald-400">Mobile Admin Access</div>
                <div class="text-2xl font-bold text-emerald-600 dark:text-emerald-400 mt-1">{{ stats.mobile_admins }}</div>
            </div>
        </div>

        <!-- Search Bar -->
        <div class="bg-white dark:bg-secondary-800 rounded-xl p-4 border border-gray-100 dark:border-secondary-700 shadow-sm mb-6 flex flex-col sm:flex-row gap-3 items-center justify-between">
            <form @submit.prevent="applySearch" class="flex w-full sm:max-w-md gap-2">
                <input v-model="searchQuery" type="text"
                    placeholder="Search name, username, email, or phone..."
                    class="w-full rounded-lg border-gray-300 dark:border-secondary-600 dark:bg-secondary-900 dark:text-white text-sm focus:ring-primary-500 focus:border-primary-500" />
                <button type="submit" class="px-4 py-2 bg-primary-500 hover:bg-primary-600 text-white rounded-lg text-sm font-medium whitespace-nowrap">
                    Search
                </button>
            </form>
            <div class="flex gap-2">
                <button @click="applyFilter('all')" :class="filters.filter === 'all' ? 'bg-primary-500 text-white' : 'bg-gray-100 dark:bg-secondary-700 text-secondary-700 dark:text-secondary-200'" class="px-3 py-1.5 rounded-lg text-xs font-medium">All</button>
                <button @click="applyFilter('video')" :class="filters.filter === 'video' ? 'bg-primary-500 text-white' : 'bg-gray-100 dark:bg-secondary-700 text-secondary-700 dark:text-secondary-200'" class="px-3 py-1.5 rounded-lg text-xs font-medium">Video Access</button>
                <button @click="applyFilter('mobile_admin')" :class="filters.filter === 'mobile_admin' ? 'bg-primary-500 text-white' : 'bg-gray-100 dark:bg-secondary-700 text-secondary-700 dark:text-secondary-200'" class="px-3 py-1.5 rounded-lg text-xs font-medium">Mobile Admins</button>
            </div>
        </div>

        <!-- Users Table -->
        <div class="bg-white dark:bg-secondary-800 rounded-xl border border-gray-100 dark:border-secondary-700 shadow-sm overflow-x-auto">
            <table class="w-full text-sm text-left">
                <thead class="bg-gray-50 dark:bg-secondary-900/50 text-xs uppercase text-secondary-500 dark:text-secondary-400">
                    <tr>
                        <th class="px-4 py-3">User</th>
                        <th class="px-4 py-3">Email / Phone</th>
                        <th class="px-4 py-3 text-center">Mobile Video Generator Access</th>
                        <th class="px-4 py-3 text-center">Mobile Admin Access</th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-gray-100 dark:divide-secondary-700">
                    <tr v-for="u in users.data" :key="u.id" class="hover:bg-gray-50/70 dark:hover:bg-secondary-900/30">
                        <td class="px-4 py-3">
                            <div class="font-semibold text-secondary-800 dark:text-white">{{ u.name }}</div>
                            <div class="text-xs text-secondary-500">#{{ u.id }} <span v-if="u.username">· @{{ u.username }}</span></div>
                        </td>
                        <td class="px-4 py-3">
                            <div class="text-secondary-700 dark:text-secondary-200">{{ u.email || '—' }}</div>
                            <div class="text-xs text-secondary-500">{{ u.user_phone || '—' }}</div>
                        </td>
                        <td class="px-4 py-3 text-center">
                            <ps-toggle
                                :selectedValue="u.can_generate_videos"
                                @click="togglePermission(u.id, 'can_generate_videos', !u.can_generate_videos)"
                                toggleOnTheme="bg-primary-500 border-primary-500" />
                        </td>
                        <td class="px-4 py-3 text-center">
                            <ps-toggle
                                :selectedValue="u.is_mobile_admin"
                                @click="togglePermission(u.id, 'is_mobile_admin', !u.is_mobile_admin)"
                                toggleOnTheme="bg-primary-500 border-primary-500" />
                        </td>
                    </tr>
                    <tr v-if="!users.data || users.data.length === 0">
                        <td colspan="4" class="px-4 py-8 text-center text-secondary-500">
                            No users match this filter.
                        </td>
                    </tr>
                </tbody>
            </table>
        </div>

        <!-- Pagination -->
        <div v-if="users.links && users.links.length > 3" class="mt-4 flex flex-wrap gap-1 justify-end">
            <template v-for="(link, idx) in users.links" :key="idx">
                <Link v-if="link.url" :href="link.url"
                    v-html="link.label"
                    :class="link.active ? 'bg-primary-500 text-white border-primary-500' : 'bg-white dark:bg-secondary-800 text-secondary-700 dark:text-secondary-200 border-gray-200 dark:border-secondary-700'"
                    class="px-3 py-1.5 text-xs rounded-lg border" />
            </template>
        </div>
    </ps-layout>
</template>

<script>
import { defineComponent, ref } from 'vue';
import { Head, Link, router } from '@inertiajs/vue3';
import PsLayout from '@/Components/PsLayout.vue';
import PsBannerIcon from '@/Components/Core/Banners/PsBannerIcon.vue';
import PsToggle from '@/Components/Core/Toggle/PsToggle.vue';

export default defineComponent({
    name: 'MobileStaffIndex',
    components: { Head, Link, PsBannerIcon, PsToggle },
    layout: PsLayout,
    props: {
        users: Object,
        stats: Object,
        filters: Object,
    },
    setup(props) {
        const searchQuery = ref(props.filters?.search || '');

        function applySearch() {
            router.get(route('admin.mobile_staff.index'), {
                search: searchQuery.value,
                filter: props.filters?.filter || 'all',
            }, { preserveState: true, preserveScroll: true });
        }

        function applyFilter(filterName) {
            router.get(route('admin.mobile_staff.index'), {
                search: searchQuery.value,
                filter: filterName,
            }, { preserveState: true, preserveScroll: true });
        }

        function togglePermission(userId, permission, nextValue) {
            router.post(route('admin.mobile_staff.toggle', userId), {
                permission,
                value: nextValue ? 1 : 0,
            }, { preserveScroll: true });
        }

        return {
            searchQuery,
            applySearch,
            applyFilter,
            togglePermission,
        };
    },
});
</script>
