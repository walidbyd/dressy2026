<template>
    <Head :title="$t('user_module')" />
    <ps-layout>
        <!-- breadcrumb start -->
        <ps-breadcrumb-2 :items="breadcrumb" class="mb-5 sm:mb-6 lg:mb-8" />
        <!-- breadcrumb end -->

        <!-- alert banner start -->
        <ps-banner-icon v-if="visible" :visible="visible"
            :theme="(status.flag) == 'danger' ? 'bg-red-500' : (status.flag) == 'warning' ? 'bg-yellow-500' : 'bg-green-500'"
            :iconName="(status.flag) == 'danger' ? 'close-circle' : (status.flag) == 'warning' ? 'alert-triangle' : 'rightalert'"
            class="text-white mb-5 sm:mb-6 lg:mb-8" iconColor="white">{{ status.msg }}</ps-banner-icon>
        <!-- alert banner end -->

        <!-- data table start -->
        <ps-table2 :customizeDetails="customizeDetails" :row="row" :search="search" :object="this.users" :colFilterOptions="colFilterOptions"
            :columns="columns" :sort_field="sort_field" :sort_order="sort_order"
            :globalSearchPlaceholder="$t('core__be_search_user')"
            @FilterOptionshandle="FilterOptionshandle" @handleSort="handleSorting" @handleSearch="handleSearching"
            @handleRow="handleRow" :searchable="showFilter">
            <template #button>
                    <ps-button v-if="can.createUser" @click="handleCreate()" rounded="rounded-lg" type="button" class="flex flex-wrap items-center"> <ps-icon name="plus" class="me-1 font-semibold" /> {{ $t('core__be_add_user') }}</ps-button>
            </template>
             <template #responsive_button>
                    <ps-button v-if="can.createUser" @click="handleCreate()" rounded="rounded-lg" type="button" class="flex flex-wrap items-center"> <ps-icon name="plus" class="me-1 font-semibold" /> {{ $t('core__be_add_user') }}</ps-button>
            </template>
            <template #searchRight>

                <!-- role filter -->
                <ps-dropdown align="" class="me-2 w-56 h-10">
                    <template #select>
                        <ps-dropdown-select :placeholder="$t('core__be_role')"
                            :selectedValue="(selected_role == '' || selected_role == 'all') ? '' : roles.filter(option => option.id == selected_role)[0].name" />
                    </template>
                    <template #list>
                        <div class="rounded-md shadow-xs w-56">
                            <div class="pt-2 z-30  ">
                                <div class="w-56 flex py-2 px-2 hover:bg-primary-000 dark:hover:bg-primary-900 cursor-pointer items-center"
                                    @click="handleRolefilter('all')">
                                    <ps-label class="text-gray-200 ms-2">{{$t('core__be_select_all')}}</ps-label>
                                </div>
                                <div v-for="role in roles" :key="role.id"
                                    class="w-56 flex py-2 px-2 hover:bg-primary-000 dark:hover:bg-primary-900 cursor-pointer items-center"
                                    @click="handleRolefilter(role.id)">
                                    <ps-label class="ms-2" :class="role.id == selected_role ? ' font-bold' : ''">
                                        {{ role.name }} </ps-label>
                                </div>
                            </div>
                        </div>
                    </template>
                </ps-dropdown>

                <!-- date filter -->
                <date-picker @datepick="handleDatefilter" class="rounded shadow-sm pt-0.5  focus:outline-none focus:ring-1 focus:ring-primary-500" :class="(selected_date == null || selected_date == '') ? 'w-full' :'w-full'" v-model:value="selected_date" :range="true" :inline="false" :autoApply="false"/>
            </template>

            <template #tableRow="rowProps">

                <div class="flex flex-row" v-if="rowProps.field == usrIsVerifyBlueMark ">
                    <ps-label class=" whitespace-nowrap dark:text-white">
                        <ps-label class="flex flex-row" v-if="rowProps.row[usrIsVerifyBlueMark] == 1 "
                            textColor="text-green-600">
                            <ps-label class="w-2 h-2 my-auto rounded-full me-2"
                                textColor="bg-green-600">
                            </ps-label>
                            {{ $t('bluemarkuser__be_applied_label') }}
                        </ps-label>

                        <ps-label class="flex flex-row" v-else
                            >
                            <ps-label class="w-2 h-2 my-auto rounded-full me-2"
                                 textColor="bg-secondary-800 dark:bg-secondary-100">
                            </ps-label>
                            {{ $t('core__be_nomal_user') }}
                        </ps-label>
                    </ps-label>
                </div>

                <div class="flex flex-row " v-if="rowProps.field == 'overall_rating'">
                    <ps-rating :grade="rowProps.row.overall_rating" :hasCounter="true" /> {{rowProps.row.overall_rating}}
                </div>

                <div v-if="rowProps.field == 'status'">
                    <ps-toggle :disabled="!rowProps.row.authorizations.update" v-if="rowProps.row.user_is_sys_admin != 1" :selectedValue="rowProps.row.status == 1 ? true : false"
                        @click="handlePublish(rowProps.row.id,rowProps.row.authorizations.update)" toggleOnTheme="bg-primary-500 border-primary-500 "></ps-toggle>
                    <ps-toggle v-if="rowProps.row.user_is_sys_admin == 1" :disabled="true" :selectedValue="rowProps.row.status == 1 ? true : false"></ps-toggle>
                </div>

                <div v-if="rowProps.field == 'can_generate_videos'">
                    <ps-toggle
                        :selectedValue="rowProps.row.can_generate_videos == 1 || rowProps.row.can_generate_videos === true"
                        @click="handleMobilePermission(rowProps.row.id, 'can_generate_videos', !(rowProps.row.can_generate_videos == 1 || rowProps.row.can_generate_videos === true))"
                        toggleOnTheme="bg-primary-500 border-primary-500" />
                </div>

                <div v-if="rowProps.field == 'is_mobile_admin'">
                    <ps-toggle
                        :selectedValue="rowProps.row.is_mobile_admin == 1 || rowProps.row.is_mobile_admin === true"
                        @click="handleMobilePermission(rowProps.row.id, 'is_mobile_admin', !(rowProps.row.is_mobile_admin == 1 || rowProps.row.is_mobile_admin === true))"
                        toggleOnTheme="bg-primary-500 border-primary-500" />
                </div>

                <span  v-if="rowProps.field == 'is_banned'" class="">
                    <ps-button :disabled="!rowProps.row.authorizations.update || rowProps.row.user_is_sys_admin == 1" @click="handleBanUser(rowProps.row.id)" v-if="rowProps.row.is_banned != 1" class="w-16" border="border border-red-500" rounded="rounded" colors="bg-white text-red-500" padding="px-10 py-1" hover="hover:bg-red-500 hover:text-white" focus=""> {{$t('core__be_user_ban')}} </ps-button>
                    <ps-button :disabled="!rowProps.row.authorizations.update || rowProps.row.user_is_sys_admin == 1" v-else class="w-16" border="border border-red-400" rounded="rounded" colors="bg-red-400 text-white" padding="px-10 py-1" hover="" focus="" cursor="cursor-not-allowed"> {{$t('core__be_unban_lbl')}} </ps-button>
                </span>
            </template>
            <template #tableActionRow="rowProps">

                <div class="flex flex-row" v-if="rowProps.field == 'action'">
                    <ps-button :disabled="!rowProps.row.authorizations.update" v-if="rowProps.row.user_is_sys_admin != 1" @click="handleEdit(rowProps.row.id)" class="me-2" rounded="rounded-lg" colors="bg-green-400 text-white"
                        padding="p-1.5" hover="hover:outline-none hover:ring hover:ring-green-100"
                        focus="focus:outline-none focus:ring focus:ring-green-200">
                        <ps-icon theme="text-white dark:text-primary-900" name="editPencil" w="16" h="16" />
                    </ps-button>
                    <ps-button :disabled="!rowProps.row.authorizations.delete" v-if="rowProps.row.user_is_sys_admin != 1" @click="confirmDeleteClicked(rowProps.row.id)" rounded="rounded-lg" colors="bg-red-400 text-white"
                        padding="p-1.5" hover="hover:outline-none hover:ring hover:ring-red-100"
                        focus="focus:outline-none focus:ring focus:ring-red-200">
                        <ps-icon theme="text-white dark:text-primary-900" name="trash" w="16" h="16" />
                    </ps-button>

                    <ps-button :disabled="authUser.id != 1" v-if="rowProps.row.user_is_sys_admin == 1" @click="handleEdit(rowProps.row.id)" class="me-2" rounded="rounded-lg" colors="bg-green-400 text-white"
                        padding="p-1.5" hover="hover:outline-none hover:ring hover:ring-green-100"
                        focus="focus:outline-none focus:ring focus:ring-green-200">
                        <ps-icon theme="text-white dark:text-primary-900" name="editPencil" w="16" h="16" />
                    </ps-button>
                    <ps-button :disabled="true" v-if="rowProps.row.user_is_sys_admin == 1" @click="confirmDeleteClicked(rowProps.row.id)" rounded="rounded-lg" colors="bg-red-400 text-white"
                        padding="p-1.5" hover="hover:outline-none hover:ring hover:ring-red-100"
                        focus="focus:outline-none focus:ring focus:ring-red-200">
                        <ps-icon theme="text-white dark:text-primary-900" name="trash" w="16" h="16" />
                    </ps-button>
                    <ps-danger-dialog ref="ps_danger_dialog" />
                </div>
            </template>
        </ps-table2>
        <!-- data table end -->

    </ps-layout>
</template>

<script>
import { ref, defineComponent } from "vue";
import PsLayout from "@/Components/PsLayout.vue";
import { Head } from "@inertiajs/vue3";
import { router } from '@inertiajs/vue3';
import PsButton from "@/Components/Core/Buttons/PsButton.vue";
import PsTextButton from "@/Components/Core/Buttons/PsTextButton.vue";
import PsBannerIcon from "@/Components/Core/Banners/PsBannerIcon.vue";
import PsBreadcrumb2 from "@/Components/Core/Breadcrumbs/PsBreadcrumb2.vue";
import PsDangerDialog from "@/Components/Core/Dialog/PsDangerDialog.vue";
import PsIcon from "@/Components/Core/Icons/PsIcon.vue";
import PsDropdown from "@/Components/Core/Dropdown/PsDropdown.vue";
import PsDropdownSelect from "@/Components/Core/Dropdown/PsDropdownSelect.vue";
import Dropdown from "@/Components/Core/DropdownModal/Dropdown.vue";
import PsIconButton from "@/Components/Core/Buttons/PsIconButton.vue";
import PsLabel from "@/Components/Core/Label/PsLabel.vue";
import PsLink1 from '@/Components/Core/Link/PsLink1.vue';
import PsToggle from '@/Components/Core/Toggle/PsToggle.vue';
import PsTable2 from "@/Components/Core/Table/PsTable2.vue";
import PsRating from "@/Components/Core/Rating/PsRating.vue";
import DatePicker from "@/Components/Core/DateTime/DatePicker.vue";
import { trans } from 'laravel-vue-i18n';

export default defineComponent({
    name: "Index",
    components: {
        Head,
        PsButton,
        PsTextButton,
        PsBannerIcon,
        PsBreadcrumb2,
        PsDangerDialog,
        PsIcon,
        PsDropdown,
        PsDropdownSelect,
        Dropdown,
        PsIconButton,
        PsLabel,
        PsLink1,
        PsToggle,
        PsTable2,
        PsRating,
        DatePicker
    },
    layout: PsLayout,
    props: {
        can: Object,
        status: Object,
        users: Object,
        roles: Object,
        customizeHeaders: Object,
        customizeDetails: Object,
        hideShowFieldForFilterArr: Object,
        showCoreAndCustomFieldArr: Object,
        selectedRole: { type: String, default: '' },
        authUser: Object,
        usrIsVerifyBlueMark : String,
        uis: Object,
        sort_field: {
            type: String,
            default: "",
        },
        sort_order: {
            type: String,
            default: 'desc',
        },
        search: String,
    },
    methods: {
        handleCreate() {
            this.$inertia.get(route("user.create"));
        },
        handleEdit(id){
            this.$inertia.get(route('user.edit',id));
        },
        handlePublish(id,hasPermission) {
            if(hasPermission){
                this.$inertia.put(route('user.statusChange', id), {}, {
                    onSuccess: () => {
                        this.visible = true;
                        setTimeout(() => {
                            this.visible = false;
                        }, 3000);
                    },
                    onError: () => {
                        this.visible = true;
                        setTimeout(() => {
                            this.visible = false;
                        }, 3000);
                    },
                });
            }

        },
        handleMobilePermission(id, permission, nextValue) {
            this.$inertia.post(route('admin.mobile_staff.toggle', id), {
                permission,
                value: nextValue ? 1 : 0,
            }, {
                preserveScroll: true,
                onSuccess: () => {
                    this.visible = true;
                    setTimeout(() => {
                        this.visible = false;
                    }, 3000);
                },
            });
        },
        FilterOptionshandle(value) {
            router.post(route('user.screenDisplayUiSetting.store'),
                {
                    value,
                    sort_field: this.sort_field,
                    sort_order: this.sort_order,
                    row: this.users.per_page,
                    search: this.search.value,
                    current_page: this.users.current_page
                },
                {
                    preserveScroll: true,
                    preserveState: true,
                });
        },
    },
    created(){
        this.columns = [
            ...this.showCoreAndCustomFieldArr.map(column => {
                return {
                    action: column.action,
                    field: column.field,
                    label: trans(column.label),
                    sort: column.sort,
                    type: column.type,
                };
            }),
            {
                action: 'Action',
                field: 'can_generate_videos',
                label: 'Video Gen',
                sort: false,
                type: 'Boolean',
            },
            {
                action: 'Action',
                field: 'is_mobile_admin',
                label: 'Mobile Admin',
                sort: false,
                type: 'Boolean',
            },
        ];

        this.colFilterOptions = this.hideShowFieldForFilterArr.map(columnFilterOption => {
            return {
                hidden: columnFilterOption.hidden,
                id: columnFilterOption.id,
                key: trans(columnFilterOption.key),
                key_id: columnFilterOption.key_id,
                label: trans(columnFilterOption.label),
                module_name: columnFilterOption.module_name
            };
        });
    },
    computed: {
        breadcrumb() {
            return [
                {
                    label: trans('core__be_dashboard_label'),
                    url: route('admin.index')
                },
                {
                    label: trans('user_module'),
                    color: "text-primary-500"
                }
            ]
        }
    },
    setup(props){
        const showFilter = ref(false);
        const clearFilter = ref(false);

        let visible = ref(false)

        let search = props.search ? ref(props.search) : ref('');
        let sort_field = props.sort_field ? ref(props.sort_field) : ref('');
        let sort_order = props.sort_order ? ref(props.sort_order) : ref('desc');
        let selected_role = props.selectedRole ? ref(props.selectedRole) : ref('');
        let selected_date = props.selectedDate ? ref(props.selectedDate) : ref('');

        const colFilterOptions = ref();
        let columns = ref();

        const ps_danger_dialog = ref();

        function confirmDeleteClicked(id) {
            ps_danger_dialog.value.openModal(
                trans('core__be_delete_user'),
                trans('delete_user_msg'),
                trans('core__be_btn_confirm'),
                trans('core__be_btn_cancel'),
                () => {
                    router.delete(route("user.destroy", id), {
                        onSuccess: () => {
                            visible.value = true;
                            setTimeout(() => {
                                visible.value = false;
                            }, 3000);
                        },
                        onError: () => {
                            visible.value = true;
                            setTimeout(() => {
                                visible.value = false;
                            }, 3000);
                        },
                    })
                },
                () => { }
            );
        }
        function handleBanUser(id){
            this.$inertia.put(route('user.ban',id));
        }

        function handleSorting(value) {
            sort_field.value = value.field
            sort_order.value = value.sort_order
            handleSearchingSorting()
        }

        function handleRolefilter(value) {
            selected_role.value = value
            let page = 1;
            handleSearchingSorting(page);
        }

        function handleDatefilter(value) {
            selected_date.value = value
            let page = 1;
            handleSearchingSorting(page);
        }

        function handleSearching(value) {
            search.value = value;
            let page = 1;
            handleSearchingSorting(page);
        }

        function handleRow(value) {
            handleSearchingSorting(1, value);
        }

        function handleSearchingSorting(page = null, row = null) {
            router.get(route('user.index'),
                {
                    sort_field: sort_field.value,
                    sort_order: sort_order.value,
                    page: page ?? props.users.meta.current_page,
                    row: row ?? props.users.meta.per_page,
                    search: search.value,
                    role_filter: selected_role.value,
                    date_filter: selected_date.value,
                },
                {
                    preserveScroll: true,
                    preserveState: true,
                })
        }

        return{
            handleBanUser,
            showFilter,
            clearFilter,
            columns,
            confirmDeleteClicked,
            ps_danger_dialog,
            colFilterOptions,
            visible,
            handleSorting,
            handleSearchingSorting,
            handleRolefilter,
            handleDatefilter,
            handleRow,
            handleSearching,
            selected_role,
            selected_date,
        }
    }
})
</script>
