import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../../config/ps_colors.dart';
import '../../../config/ps_config.dart';
import '../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../core/vendor/utils/utils.dart';
import '../../../core/vendor/viewobject/common/ps_value_holder.dart';
import '../dressy_chat/dressy_thread_view.dart';

class MobileAdminDashboardView extends StatefulWidget {
  const MobileAdminDashboardView({
    Key? key,
    this.initialTab = 0,
  }) : super(key: key);

  final int initialTab;

  @override
  State<MobileAdminDashboardView> createState() =>
      _MobileAdminDashboardViewState();
}

class _MobileAdminDashboardViewState extends State<MobileAdminDashboardView> {
  static const Color _canvasBg = Color(0xFFFBF8F3);
  static const Color _cardBg = Color(0xFFFFFFFF);
  static const Color _cardBorder = Color(0xFFEFEAE2);
  static const Color _coral = Color(0xFFED7768);

  late int _activeTab;
  bool _isLoading = true;
  String? _errorMsg;
  int? _openingChatOrderId;
  bool _updatingOrder = false;

  Map<String, int> _stats = <String, int>{
    'total_orders': 0,
    'pending_orders': 0,
    'total_users': 0,
    'active_listings': 0,
  };
  List<Map<String, dynamic>> _orders = <Map<String, dynamic>>[];
  String _statusFilter = 'all';
  final TextEditingController _searchCtrl = TextEditingController();

  // Notification composer state
  final TextEditingController _notiTitleCtrl = TextEditingController();
  final TextEditingController _notiBodyCtrl = TextEditingController();
  String _selectedAudience = 'all';
  int? _selectedGroupId;
  List<Map<String, dynamic>> _groups = <Map<String, dynamic>>[];
  bool _isLoadingGroups = false;
  bool _isSendingNoti = false;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDashboard();
      _loadGroups();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _notiTitleCtrl.dispose();
    _notiBodyCtrl.dispose();
    super.dispose();
  }

  Map<String, String> _headers(PsValueHolder vh) => <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': PsConfig.ps_bearer_token,
        'header-token': vh.headerToken ?? '',
      };

  Future<void> _loadDashboard() async {
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);
    if (userId.isEmpty || userId == 'nologinuser') {
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMsg = null;
      });
    }

    try {
      final String q = Uri.encodeQueryComponent(_searchCtrl.text.trim());
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}mobile_admin/dashboard?login_user_id=$userId&status=$_statusFilter&search=$q&limit=30',
      );
      final http.Response res =
          await http.get(uri, headers: _headers(vh)).timeout(const Duration(seconds: 15));

      if (!mounted) {
        return;
      }

      final dynamic decoded = json.decode(res.body);
      if (res.statusCode == 200 && decoded is Map<String, dynamic>) {
        final Map<String, dynamic> rawStats =
            (decoded['stats'] as Map<String, dynamic>?) ?? <String, dynamic>{};
        final List<dynamic> rawOrders =
            (decoded['orders'] as List<dynamic>?) ?? <dynamic>[];
        setState(() {
          _stats = <String, int>{
            'total_orders': (rawStats['total_orders'] as num?)?.toInt() ?? 0,
            'pending_orders': (rawStats['pending_orders'] as num?)?.toInt() ?? 0,
            'total_users': (rawStats['total_users'] as num?)?.toInt() ?? 0,
            'active_listings': (rawStats['active_listings'] as num?)?.toInt() ?? 0,
          };
          _orders = rawOrders.whereType<Map<String, dynamic>>().toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMsg = (decoded is Map<String, dynamic> && decoded['message'] != null)
              ? decoded['message'].toString()
              : 'mobile_admin__error_load'.tr;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMsg = 'mobile_admin__error_load'.tr;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadGroups() async {
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);
    if (userId.isEmpty || userId == 'nologinuser') {
      return;
    }

    setState(() => _isLoadingGroups = true);
    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}mobile_admin/notification_groups?login_user_id=$userId',
      );
      final http.Response res =
          await http.get(uri, headers: _headers(vh)).timeout(const Duration(seconds: 12));
      if (!mounted) {
        return;
      }
      if (res.statusCode == 200) {
        final dynamic decoded = json.decode(res.body);
        if (decoded is Map<String, dynamic>) {
          final List<dynamic> raw =
              (decoded['groups'] as List<dynamic>?) ?? <dynamic>[];
          setState(() {
            _groups = raw.whereType<Map<String, dynamic>>().toList();
            if (_selectedGroupId == null && _groups.isNotEmpty) {
              _selectedGroupId = (_groups.first['id'] as num?)?.toInt();
            }
          });
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _isLoadingGroups = false);
    }
  }

  Future<void> _openSupportChat(int orderId, String target) async {
    if (_openingChatOrderId != null) {
      return;
    }
    setState(() => _openingChatOrderId = orderId);
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}mobile_admin/orders/$orderId/open_chat?login_user_id=$userId',
      );
      final http.Response res = await http
          .post(
            uri,
            headers: _headers(vh),
            body: json.encode(<String, dynamic>{
              'login_user_id': userId,
              'target': target,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (!mounted) {
        return;
      }

      final dynamic decoded = json.decode(res.body);
      if (res.statusCode == 200 &&
          decoded is Map<String, dynamic> &&
          decoded['conversation_id'] != null) {
        final int convId = (decoded['conversation_id'] as num).toInt();
        setState(() => _openingChatOrderId = null);
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => DressyThreadView(
              conversationId: convId,
              actingAsDressy: true,
            ),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (decoded is Map<String, dynamic> && decoded['message'] != null)
                ? decoded['message'].toString()
                : 'mobile_admin__error_load'.tr,
          ),
          backgroundColor: _coral,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('mobile_admin__error_load'.tr),
            backgroundColor: _coral,
          ),
        );
      }
    }
    if (mounted) {
      setState(() => _openingChatOrderId = null);
    }
  }

  Future<void> _showUpdateStatusSheet(Map<String, dynamic> order) async {
    final int orderId = (order['id'] as num).toInt();
    int selectedStatus = (order['order_status_id'] as num?)?.toInt() ?? 1;
    final TextEditingController reasonCtrl = TextEditingController(
      text: (order['status_reason'] ?? '').toString(),
    );

    final List<({int id, String label})> statuses = <({int id, String label})>[
      (id: 1, label: 'mobile_admin__status_pending'.tr),
      (id: 2, label: 'mobile_admin__status_confirmed'.tr),
      (id: 3, label: 'mobile_admin__status_delivering'.tr),
      (id: 4, label: 'mobile_admin__status_delivered'.tr),
      (id: 5, label: 'mobile_admin__status_cancelled'.tr),
      (id: 6, label: 'mobile_admin__status_returned'.tr),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                18,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${'mobile_admin__update_status'.tr} · ${order['order_code']}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: statuses.map((({int id, String label}) st) {
                      final bool active = st.id == selectedStatus;
                      return ChoiceChip(
                        label: Text(st.label),
                        selected: active,
                        selectedColor: const Color(0xFFFDF1EF),
                        backgroundColor: _canvasBg,
                        side: BorderSide(
                          color: active ? _coral : _cardBorder,
                        ),
                        labelStyle: TextStyle(
                          color: active ? _coral : PsColors.primaryInk,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        ),
                        onSelected: (_) {
                          setModalState(() => selectedStatus = st.id);
                        },
                      );
                    }).toList(),
                  ),
                  if (selectedStatus == 5 || selectedStatus == 6) ...<Widget>[
                    const SizedBox(height: 14),
                    TextField(
                      controller: reasonCtrl,
                      decoration: InputDecoration(
                        labelText: 'mobile_admin__status_reason_hint'.tr,
                        filled: true,
                        fillColor: _canvasBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _cardBorder),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _coral,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _updatingOrder
                          ? null
                          : () async {
                              Navigator.pop(ctx);
                              await _submitStatusUpdate(
                                orderId,
                                selectedStatus,
                                reasonCtrl.text.trim(),
                              );
                            },
                      child: Text(
                        'mobile_admin__save_btn'.tr,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    reasonCtrl.dispose();
  }

  Future<void> _submitStatusUpdate(
    int orderId,
    int statusId,
    String reason,
  ) async {
    setState(() => _updatingOrder = true);
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}mobile_admin/orders/$orderId/status?login_user_id=$userId',
      );
      final http.Response res = await http
          .post(
            uri,
            headers: _headers(vh),
            body: json.encode(<String, dynamic>{
              'login_user_id': userId,
              'order_status_id': statusId,
              if (reason.isNotEmpty) 'status_reason': reason,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (mounted && res.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('mobile_admin__status_updated'.tr),
            backgroundColor: const Color(0xFF059669),
          ),
        );
        await _loadDashboard();
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _updatingOrder = false);
    }
  }

  Future<void> _sendBroadcastNotification() async {
    final String title = _notiTitleCtrl.text.trim();
    final String body = _notiBodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('mobile_admin__noti_required'.tr),
          backgroundColor: _coral,
        ),
      );
      return;
    }
    if (_selectedAudience == 'custom_group' && _selectedGroupId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('mobile_admin__select_group_required'.tr),
          backgroundColor: _coral,
        ),
      );
      return;
    }

    setState(() => _isSendingNoti = true);
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}mobile_admin/notifications/send?login_user_id=$userId',
      );
      final http.Response res = await http
          .post(
            uri,
            headers: _headers(vh),
            body: json.encode(<String, dynamic>{
              'login_user_id': userId,
              'title': title,
              'message': body,
              'audience': _selectedAudience,
              if (_selectedAudience == 'custom_group' &&
                  _selectedGroupId != null)
                'group_id': _selectedGroupId,
            }),
          )
          .timeout(const Duration(seconds: 25));

      if (!mounted) {
        return;
      }
      final dynamic decoded = json.decode(res.body);
      if (res.statusCode == 200 && decoded is Map<String, dynamic>) {
        _notiTitleCtrl.clear();
        _notiBodyCtrl.clear();
        final int sentDevices =
            (decoded['users_with_tokens'] as num?)?.toInt() ?? 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${'mobile_admin__noti_sent'.tr} ($sentDevices)',
            ),
            backgroundColor: const Color(0xFF059669),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (decoded is Map<String, dynamic> && decoded['message'] != null)
                  ? decoded['message'].toString()
                  : 'mobile_admin__error_load'.tr,
            ),
            backgroundColor: _coral,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('mobile_admin__error_load'.tr),
            backgroundColor: _coral,
          ),
        );
      }
    }
    if (mounted) {
      setState(() => _isSendingNoti = false);
    }
  }

  Future<void> _openGroupEditorSheet({Map<String, dynamic>? existing}) async {
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);
    final TextEditingController nameCtrl = TextEditingController(
      text: existing != null ? (existing['name'] ?? '').toString() : '',
    );
    final TextEditingController userSearchCtrl = TextEditingController();
    final Set<int> selectedUserIds = <int>{
      if (existing != null && existing['member_ids'] is List)
        ...(existing['member_ids'] as List<dynamic>)
            .map((dynamic e) => (e as num).toInt()),
    };

    List<Map<String, dynamic>> searchResults = <Map<String, dynamic>>[];
    bool loadingUsers = true;
    bool saving = false;

    Future<void> fetchUsers(StateSetter setModalState) async {
      setModalState(() => loadingUsers = true);
      try {
        final String q = Uri.encodeQueryComponent(userSearchCtrl.text.trim());
        final Uri uri = Uri.parse(
          '${PsConfig.ps_app_url}mobile_admin/users?login_user_id=$userId&search=$q&limit=40',
        );
        final http.Response res =
            await http.get(uri, headers: _headers(vh)).timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          final dynamic decoded = json.decode(res.body);
          if (decoded is Map<String, dynamic>) {
            final List<dynamic> list =
                (decoded['users'] as List<dynamic>?) ?? <dynamic>[];
            searchResults = list.whereType<Map<String, dynamic>>().toList();
          }
        }
      } catch (_) {}
      setModalState(() => loadingUsers = false);
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        bool initialized = false;
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            if (!initialized) {
              initialized = true;
              fetchUsers(setModalState);
            }
            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.82,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 18,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          existing == null
                              ? 'mobile_admin__new_group'.tr
                              : 'mobile_admin__edit_group'.tr,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (existing != null)
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: _coral),
                            onPressed: () async {
                              final int gid = (existing['id'] as num).toInt();
                              await http.delete(
                                Uri.parse(
                                  '${PsConfig.ps_app_url}mobile_admin/notification_groups/$gid?login_user_id=$userId',
                                ),
                                headers: _headers(vh),
                              );
                              if (_selectedGroupId == gid) {
                                _selectedGroupId = null;
                              }
                              if (ctx.mounted) {
                                Navigator.pop(ctx);
                              }
                              await _loadGroups();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'mobile_admin__group_name_hint'.tr,
                        filled: true,
                        fillColor: _canvasBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _cardBorder),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: userSearchCtrl,
                      onSubmitted: (_) => fetchUsers(setModalState),
                      decoration: InputDecoration(
                        hintText: 'mobile_admin__search_users_hint'.tr,
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: () => fetchUsers(setModalState),
                        ),
                        filled: true,
                        fillColor: _canvasBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _cardBorder),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${'mobile_admin__selected_members'.tr}: ${selectedUserIds.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _coral,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: loadingUsers
                          ? const Center(
                              child: CircularProgressIndicator(color: _coral),
                            )
                          : ListView.separated(
                              itemCount: searchResults.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1, color: _cardBorder),
                              itemBuilder: (_, int idx) {
                                final Map<String, dynamic> u = searchResults[idx];
                                final int uid = (u['id'] as num).toInt();
                                final bool checked = selectedUserIds.contains(uid);
                                return CheckboxListTile(
                                  dense: true,
                                  activeColor: _coral,
                                  value: checked,
                                  title: Text(
                                    (u['name'] ?? '').toString(),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text(
                                    ((u['email'] ?? '').toString().isNotEmpty
                                            ? u['email']
                                            : (u['user_phone'] ?? ''))
                                        .toString(),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onChanged: (bool? val) {
                                    setModalState(() {
                                      if (val == true) {
                                        selectedUserIds.add(uid);
                                      } else {
                                        selectedUserIds.remove(uid);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _coral,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: saving
                            ? null
                            : () async {
                                final String gName = nameCtrl.text.trim();
                                if (gName.isEmpty) {
                                  return;
                                }
                                setModalState(() => saving = true);
                                try {
                                  final http.Response res = await http.post(
                                    Uri.parse(
                                      '${PsConfig.ps_app_url}mobile_admin/notification_groups?login_user_id=$userId',
                                    ),
                                    headers: _headers(vh),
                                    body: json.encode(<String, dynamic>{
                                      'login_user_id': userId,
                                      if (existing != null) 'id': existing['id'],
                                      'name': gName,
                                      'member_ids': selectedUserIds.toList(),
                                    }),
                                  );
                                  if (res.statusCode == 200) {
                                    final dynamic decoded = json.decode(res.body);
                                    if (decoded is Map<String, dynamic> &&
                                        decoded['group_id'] != null) {
                                      _selectedGroupId =
                                          (decoded['group_id'] as num).toInt();
                                    }
                                    if (ctx.mounted) {
                                      Navigator.pop(ctx);
                                    }
                                    await _loadGroups();
                                  }
                                } catch (_) {}
                                if (ctx.mounted) {
                                  setModalState(() => saving = false);
                                }
                              },
                        child: Text(
                          'mobile_admin__save_btn'.tr,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    nameCtrl.dispose();
    userSearchCtrl.dispose();
  }

  ({String label, Color bg, Color fg}) _statusBadge(int statusId) {
    switch (statusId) {
      case 2:
        return (
          label: 'mobile_admin__status_confirmed'.tr,
          bg: const Color(0xFFEFF6FF),
          fg: const Color(0xFF1D4ED8),
        );
      case 3:
        return (
          label: 'mobile_admin__status_delivering'.tr,
          bg: const Color(0xFFEEF2FF),
          fg: const Color(0xFF4338CA),
        );
      case 4:
        return (
          label: 'mobile_admin__status_delivered'.tr,
          bg: const Color(0xFFECFDF5),
          fg: const Color(0xFF047857),
        );
      case 5:
        return (
          label: 'mobile_admin__status_cancelled'.tr,
          bg: const Color(0xFFFEF2F2),
          fg: const Color(0xFFB91C1C),
        );
      case 6:
        return (
          label: 'mobile_admin__status_returned'.tr,
          bg: const Color(0xFFF3F4F6),
          fg: const Color(0xFF4B5563),
        );
      case 1:
      default:
        return (
          label: 'mobile_admin__status_pending'.tr,
          bg: const Color(0xFFFFFBEB),
          fg: const Color(0xFFB45309),
        );
    }
  }

  String _formatDa(dynamic rawPrice) {
    final double val = double.tryParse((rawPrice ?? '0').toString()) ?? 0.0;
    return '${val.toStringAsFixed(0)} DA';
  }

  Widget _buildStatCard(String label, int value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 16, color: _coral),
            const SizedBox(height: 6),
            Text(
              value.toString(),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: PsColors.primaryInk,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: PsColors.secondaryInk,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrdersTab() {
    final List<({String id, String label})> filterOpts =
        <({String id, String label})>[
      (id: 'all', label: 'mobile_admin__filter_all'.tr),
      (id: '1', label: 'mobile_admin__status_pending'.tr),
      (id: '2', label: 'mobile_admin__status_confirmed'.tr),
      (id: '3', label: 'mobile_admin__status_delivering'.tr),
      (id: '4', label: 'mobile_admin__status_delivered'.tr),
      (id: '5', label: 'mobile_admin__status_cancelled'.tr),
    ];

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            onSubmitted: (_) => _loadDashboard(),
            decoration: InputDecoration(
              hintText: 'mobile_admin__search_orders_hint'.tr,
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward, size: 18),
                onPressed: _loadDashboard,
              ),
              filled: true,
              fillColor: _cardBg,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _cardBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _coral),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: filterOpts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, int idx) {
              final ({String id, String label}) f = filterOpts[idx];
              final bool selected = _statusFilter == f.id;
              return ChoiceChip(
                label: Text(f.label),
                selected: selected,
                selectedColor: const Color(0xFFFDF1EF),
                backgroundColor: _cardBg,
                side: BorderSide(color: selected ? _coral : _cardBorder),
                labelStyle: TextStyle(
                  fontSize: 12,
                  color: selected ? _coral : PsColors.primaryInk,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                onSelected: (_) {
                  setState(() => _statusFilter = f.id);
                  _loadDashboard();
                },
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: RefreshIndicator(
            color: _coral,
            onRefresh: _loadDashboard,
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: _coral))
                : _errorMsg != null
                    ? ListView(
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.all(32),
                            child: Center(child: Text(_errorMsg!)),
                          ),
                        ],
                      )
                    : _orders.isEmpty
                        ? ListView(
                            children: <Widget>[
                              Padding(
                                padding: const EdgeInsets.all(40),
                                child: Center(
                                  child: Text(
                                    'mobile_admin__no_orders'.tr,
                                    style: TextStyle(
                                      color: PsColors.secondaryInk,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: _orders.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, int idx) {
                              final Map<String, dynamic> order = _orders[idx];
                              final int orderId = (order['id'] as num).toInt();
                              final int stId =
                                  (order['order_status_id'] as num?)?.toInt() ??
                                      1;
                              final ({String label, Color bg, Color fg}) badge =
                                  _statusBadge(stId);
                              final String photo =
                                  (order['item_photo'] ?? '').toString();
                              final String imgUrl = photo.isNotEmpty
                                  ? '${PsConfig.ps_app_image_url}$photo'
                                  : '';
                              final bool openingHere =
                                  _openingChatOrderId == orderId;

                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: _cardBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: _cardBorder),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: <Widget>[
                                        Text(
                                          '#${order['order_code']}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                            color: PsColors.primaryInk,
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () =>
                                              _showUpdateStatusSheet(order),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: badge.bg,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                Text(
                                                  badge.label,
                                                  style: TextStyle(
                                                    color: badge.fg,
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(
                                                  Icons.edit_outlined,
                                                  size: 12,
                                                  color: badge.fg,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: imgUrl.isNotEmpty
                                              ? Image.network(
                                                  imgUrl,
                                                  width: 54,
                                                  height: 54,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      Container(
                                                    width: 54,
                                                    height: 54,
                                                    color: _canvasBg,
                                                    child: const Icon(
                                                      Icons.shopping_bag_outlined,
                                                      color: _coral,
                                                    ),
                                                  ),
                                                )
                                              : Container(
                                                  width: 54,
                                                  height: 54,
                                                  color: _canvasBg,
                                                  child: const Icon(
                                                    Icons.shopping_bag_outlined,
                                                    color: _coral,
                                                  ),
                                                ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                (order['item_title'] ?? '')
                                                    .toString(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                  color: PsColors.primaryInk,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                _formatDa(order['total_price']),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 14,
                                                  color: _coral,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '${'mobile_admin__buyer_label'.tr}: ${order['buyer_name']}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: PsColors.secondaryInk,
                                                ),
                                              ),
                                              Text(
                                                '${'mobile_admin__vendor_label'.tr}: ${order['vendor_name']}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: PsColors.secondaryInk,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  PsColors.primaryInk,
                                              side: const BorderSide(
                                                  color: _cardBorder),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 9),
                                            ),
                                            onPressed: openingHere
                                                ? null
                                                : () => _openSupportChat(
                                                    orderId, 'vendor'),
                                            icon: const Icon(
                                                Icons.storefront_outlined,
                                                size: 16,
                                                color: _coral),
                                            label: Text(
                                              'mobile_admin__msg_vendor'.tr,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  PsColors.primaryInk,
                                              side: const BorderSide(
                                                  color: _cardBorder),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 9),
                                            ),
                                            onPressed: openingHere
                                                ? null
                                                : () => _openSupportChat(
                                                    orderId, 'buyer'),
                                            icon: const Icon(
                                                Icons.person_outline,
                                                size: 16,
                                                color: _coral),
                                            label: Text(
                                              'mobile_admin__msg_buyer'.tr,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationsTab() {
    final List<({String id, String label})> audiences =
        <({String id, String label})>[
      (id: 'all', label: 'mobile_admin__aud_all'.tr),
      (id: 'vendors', label: 'mobile_admin__aud_vendors'.tr),
      (id: 'inactive', label: 'mobile_admin__aud_inactive'.tr),
      (id: 'buyers', label: 'mobile_admin__aud_buyers'.tr),
      (id: 'custom_group', label: 'mobile_admin__aud_custom'.tr),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'mobile_admin__send_noti_title'.tr,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: PsColors.primaryInk,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _notiTitleCtrl,
                decoration: InputDecoration(
                  labelText: 'mobile_admin__noti_title_hint'.tr,
                  filled: true,
                  fillColor: _canvasBg,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _cardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _coral),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notiBodyCtrl,
                minLines: 3,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: 'mobile_admin__noti_body_hint'.tr,
                  alignLabelWithHint: true,
                  filled: true,
                  fillColor: _canvasBg,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _cardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _coral),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'mobile_admin__audience_label'.tr,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: PsColors.primaryInk,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: audiences.map((({String id, String label}) aud) {
                  final bool active = _selectedAudience == aud.id;
                  return ChoiceChip(
                    label: Text(aud.label),
                    selected: active,
                    selectedColor: const Color(0xFFFDF1EF),
                    backgroundColor: _canvasBg,
                    side: BorderSide(color: active ? _coral : _cardBorder),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      color: active ? _coral : PsColors.primaryInk,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                    onSelected: (_) {
                      setState(() => _selectedAudience = aud.id);
                    },
                  );
                }).toList(),
              ),
              if (_selectedAudience == 'custom_group') ...<Widget>[
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'mobile_admin__custom_groups_title'.tr,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: PsColors.primaryInk,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _openGroupEditorSheet(),
                      icon: const Icon(Icons.add_circle_outline,
                          size: 16, color: _coral),
                      label: Text(
                        'mobile_admin__new_group'.tr,
                        style: const TextStyle(
                            color: _coral, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if (_isLoadingGroups)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator(color: _coral)),
                  )
                else if (_groups.isEmpty)
                  Text(
                    'mobile_admin__no_groups'.tr,
                    style:
                        TextStyle(fontSize: 12.5, color: PsColors.secondaryInk),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _groups.map((Map<String, dynamic> g) {
                      final int gid = (g['id'] as num).toInt();
                      final bool active = _selectedGroupId == gid;
                      final int count = (g['members_count'] as num?)?.toInt() ?? 0;
                      return InputChip(
                        label: Text('${g['name']} ($count)'),
                        selected: active,
                        selectedColor: const Color(0xFFFDF1EF),
                        backgroundColor: _canvasBg,
                        side: BorderSide(color: active ? _coral : _cardBorder),
                        onPressed: () {
                          setState(() => _selectedGroupId = gid);
                        },
                        onDeleted: () => _openGroupEditorSheet(existing: g),
                        deleteIcon: const Icon(Icons.edit_outlined, size: 15),
                      );
                    }).toList(),
                  ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _coral,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isSendingNoti ? null : _sendBroadcastNotification,
                  icon: _isSendingNoti
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    'mobile_admin__send_noti_btn'.tr,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _canvasBg,
      appBar: AppBar(
        backgroundColor: _canvasBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: PsColors.primaryInk),
        title: Text(
          'mobile_admin__title'.tr,
          style: TextStyle(
            color: PsColors.primaryInk,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: <Widget>[
          IconButton(
            onPressed: () {
              _loadDashboard();
              _loadGroups();
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: <Widget>[
                _buildStatCard('mobile_admin__stat_orders'.tr,
                    _stats['total_orders'] ?? 0, Icons.receipt_long_outlined),
                const SizedBox(width: 8),
                _buildStatCard('mobile_admin__stat_pending'.tr,
                    _stats['pending_orders'] ?? 0, Icons.hourglass_top_rounded),
                const SizedBox(width: 8),
                _buildStatCard('mobile_admin__stat_users'.tr,
                    _stats['total_users'] ?? 0, Icons.group_outlined),
                const SizedBox(width: 8),
                _buildStatCard('mobile_admin__stat_listings'.tr,
                    _stats['active_listings'] ?? 0, Icons.checkroom_outlined),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _cardBorder),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeTab = 0),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _activeTab == 0 ? _coral : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            'mobile_admin__tab_orders'.tr,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: _activeTab == 0
                                  ? Colors.white
                                  : PsColors.primaryInk,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeTab = 1),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _activeTab == 1 ? _coral : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            'mobile_admin__tab_notifications'.tr,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: _activeTab == 1
                                  ? Colors.white
                                  : PsColors.primaryInk,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _activeTab == 0 ? _buildOrdersTab() : _buildNotificationsTab(),
          ),
        ],
      ),
    );
  }
}
