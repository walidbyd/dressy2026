import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../config/ps_colors.dart';
import '../../../config/ps_config.dart';
import '../../../config/ps_theme_data.dart';
import '../../../config/route/route_paths.dart';
import '../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../core/vendor/utils/utils.dart';
import '../../../core/vendor/viewobject/common/ps_value_holder.dart';
import 'dressy_chat_models.dart';

class DressyThreadView extends StatefulWidget {
  const DressyThreadView({
    Key? key,
    required this.conversationId,
    this.actingAsDressy = false,
  }) : super(key: key);

  final int conversationId;
  final bool actingAsDressy;

  @override
  State<DressyThreadView> createState() => _DressyThreadViewState();
}

class _DressyThreadViewState extends State<DressyThreadView> {
  static final Map<String, ({List<Map<String, dynamic>> agencies, String wilayaName, DateTime cachedAt})>
      _wilayaAgenciesCache =
          <String, ({List<Map<String, dynamic>> agencies, String wilayaName, DateTime cachedAt})>{};

  final TextEditingController _textCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  DressyConversationModel? _conv;
  List<DressyMessageModel> _messages = <DressyMessageModel>[];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isActionLoading = false;
  int? _actionOrderId;
  Timer? _pollTimer;

  List<Map<String, dynamic>>? _yalidineAgencies;
  String? _loadedWilayaId;
  String _loadedWilayaName = '';
  bool _isLoadingAgencies = false;

  @override
  void initState() {
    super.initState();
    Utils.activeConversationId = widget.conversationId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchMessages();
      _pollTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _fetchMessages(silent: true),
      );
    });
  }

  @override
  void dispose() {
    if (Utils.activeConversationId == widget.conversationId) {
      Utils.activeConversationId = null;
    }
    _pollTimer?.cancel();
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToLatest({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) {
        return;
      }
      if (animated) {
        _scrollCtrl.animateTo(
          0.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      } else {
        _scrollCtrl.jumpTo(0.0);
      }
    });
  }

  Future<void> _fetchMessages({
    bool silent = false,
    bool forceScrollToBottom = false,
  }) async {
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);
    if (userId.isEmpty || userId == 'nologinuser') {
      return;
    }

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}dressy/conversations/${widget.conversationId}/messages?login_user_id=$userId${widget.actingAsDressy ? '&as_dressy_support=1' : ''}',
      );
      final http.Response res = await http.get(
        uri,
        headers: <String, String>{
          'Accept': 'application/json',
          'Authorization': PsConfig.ps_bearer_token,
          'header-token': vh.headerToken ?? '',
        },
      ).timeout(const Duration(seconds: 12));

      if (!mounted) {
        return;
      }

      if (res.statusCode == 200) {
        final dynamic decoded = json.decode(res.body);
        if (decoded is Map<String, dynamic>) {
          final Map<String, dynamic>? convJson =
              decoded['conversation'] as Map<String, dynamic>?;
          final List<dynamic> rawMsgs =
              decoded['messages'] as List<dynamic>? ?? <dynamic>[];
          final List<DressyMessageModel> nextMsgs = rawMsgs
              .whereType<Map<String, dynamic>>()
              .map(DressyMessageModel.fromJson)
              .toList();

          final bool hadNoMessages = _messages.isEmpty;
          final int prevLastId = _messages.isNotEmpty ? _messages.last.id : 0;
          final int nextLastId = nextMsgs.isNotEmpty ? nextMsgs.last.id : 0;
          final bool hasNewMessages =
              nextMsgs.length > _messages.length || nextLastId != prevLastId;
          final bool nearBottom =
              !_scrollCtrl.hasClients || _scrollCtrl.offset < 180;

          setState(() {
            if (convJson != null) {
              _conv = DressyConversationModel.fromJson(convJson);
            }
            _messages = nextMsgs;
            _isLoading = false;
          });

          if (hadNoMessages && nextMsgs.isNotEmpty) {
            _scrollToLatest(animated: false);
          } else if (forceScrollToBottom || (hasNewMessages && nearBottom)) {
            _scrollToLatest(animated: true);
          }

          if (_conv?.myRole == 'vendor') {
            final DressyMessageModel? acceptedEvent = _messages
                .cast<DressyMessageModel?>()
                .lastWhere(
                  (DressyMessageModel? m) =>
                      m != null &&
                      m.messageType == 'order_event' &&
                      m.orderStatus == 'accepted',
                  orElse: () => null,
                );
            if (acceptedEvent != null) {
              final String targetWilaya = acceptedEvent.fromWilayaId.isNotEmpty
                  ? acceptedEvent.fromWilayaId
                  : (_conv?.itemWilayaId ?? '');
              _loadWilayaAgenciesIfNeeded(targetWilaya);
            }
          }
        }
      } else if (!silent) {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (!silent && mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _sendText() async {
    final String txt = _textCtrl.text.trim();
    if (txt.isEmpty || _isSending) {
      return;
    }
    setState(() => _isSending = true);
    _textCtrl.clear();

    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}dressy/conversations/${widget.conversationId}/messages?login_user_id=$userId${widget.actingAsDressy ? '&as_dressy_support=1' : ''}',
      );
      await http
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': PsConfig.ps_bearer_token,
              'header-token': vh.headerToken ?? '',
            },
            body: json.encode(<String, dynamic>{
              'login_user_id': userId,
              'message': txt,
              if (widget.actingAsDressy) 'as_dressy_support': '1',
            }),
          )
          .timeout(const Duration(seconds: 15));
      await _fetchMessages(silent: true, forceScrollToBottom: true);
    } catch (_) {}

    if (mounted) {
      setState(() => _isSending = false);
    }
  }

  Future<void> _sendImage() async {
    if (_isSending) {
      return;
    }
    final ImagePicker picker = ImagePicker();
    final XFile? picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null || !mounted) {
      return;
    }

    setState(() => _isSending = true);
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}dressy/conversations/${widget.conversationId}/messages?login_user_id=$userId${widget.actingAsDressy ? '&as_dressy_support=1' : ''}',
      );
      final http.MultipartRequest req = http.MultipartRequest('POST', uri)
        ..headers.addAll(<String, String>{
          'Accept': 'application/json',
          'Authorization': PsConfig.ps_bearer_token,
          'header-token': vh.headerToken ?? '',
        })
        ..fields['login_user_id'] = userId
        ..fields['as_dressy_support'] = widget.actingAsDressy ? '1' : '0'
        ..files.add(await http.MultipartFile.fromPath(
          'image',
          File(picked.path).path,
        ));
      await req.send().timeout(const Duration(seconds: 25));
      await _fetchMessages(silent: true, forceScrollToBottom: true);
    } catch (_) {}

    if (mounted) {
      setState(() => _isSending = false);
    }
  }

  Future<void> _loadWilayaAgenciesIfNeeded(String wilayaId) async {
    final String clean = wilayaId.trim().isNotEmpty ? wilayaId.trim() : '16';
    if (_loadedWilayaId == clean || _isLoadingAgencies) {
      return;
    }
    _loadedWilayaId = clean;

    final ({List<Map<String, dynamic>> agencies, String wilayaName, DateTime cachedAt})?
        cached = _wilayaAgenciesCache[clean];
    if (cached != null &&
        DateTime.now().difference(cached.cachedAt) <
            const Duration(minutes: 15)) {
      if (mounted) {
        setState(() {
          _loadedWilayaName = cached.wilayaName;
          _yalidineAgencies = cached.agencies;
          _isLoadingAgencies = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() => _isLoadingAgencies = true);
    }

    try {
      final PsValueHolder vh =
          Provider.of<PsValueHolder>(context, listen: false);
      final Uri uri =
          Uri.parse('${PsConfig.ps_app_url}yalidine/centers/$clean');
      final http.Response res = await http.get(
        uri,
        headers: <String, String>{
          'Accept': 'application/json',
          'Authorization': PsConfig.ps_bearer_token,
          'header-token': vh.headerToken ?? '',
        },
      ).timeout(const Duration(seconds: 12));

      if (res.statusCode == 200 && mounted) {
        final dynamic decoded = json.decode(res.body);
        if (decoded is Map<String, dynamic>) {
          final List<dynamic> list =
              (decoded['all_wilaya_centers'] as List<dynamic>?) ??
                  (decoded['centers'] as List<dynamic>?) ??
                  <dynamic>[];
          final String wName = (decoded['wilaya_name_fr'] ??
                  decoded['wilaya_name'] ??
                  _conv?.itemWilayaName ??
                  '')
              .toString();
          final List<Map<String, dynamic>> agencies =
              list.whereType<Map<String, dynamic>>().take(12).toList();
          _wilayaAgenciesCache[clean] = (
            agencies: agencies,
            wilayaName: wName,
            cachedAt: DateTime.now(),
          );
          setState(() {
            _loadedWilayaName = wName;
            _yalidineAgencies = agencies;
            _isLoadingAgencies = false;
          });
          return;
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _yalidineAgencies ??= <Map<String, dynamic>>[];
        _isLoadingAgencies = false;
      });
    }
  }

  Future<void> _sellerAction(int orderId, String action) async {
    if (_isActionLoading) {
      return;
    }
    setState(() {
      _isActionLoading = true;
      _actionOrderId = orderId;
    });
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}orders/$orderId/seller-action?login_user_id=$userId',
      );
      final http.Response res = await http
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': PsConfig.ps_bearer_token,
              'header-token': vh.headerToken ?? '',
            },
            body: json.encode(<String, dynamic>{
              'login_user_id': userId,
              'action': action,
            }),
          )
          .timeout(const Duration(seconds: 25));

      dynamic decoded;
      try {
        decoded = json.decode(res.body);
      } catch (_) {}

      final bool ok = res.statusCode >= 200 &&
          res.statusCode < 300 &&
          (decoded is! Map<String, dynamic> || decoded['status'] != 'error');

      if (!mounted) {
        return;
      }

      if (ok) {
        final String tracking = decoded is Map<String, dynamic>
            ? (decoded['tracking'] ?? '').toString()
            : '';
        final String labelUrl = decoded is Map<String, dynamic>
            ? (decoded['label_url'] ?? '').toString()
            : '';
        final bool isAccept = action == 'accept' || action == 'confirm';
        final String nextStatus = isAccept ? 'accepted' : 'cancelled';

        setState(() {
          _messages = _messages.map((DressyMessageModel m) {
            if (m.orderId == orderId && m.messageType == 'order_event') {
              return m.copyWith(
                orderStatus: nextStatus,
                yalidineTracking: tracking.isNotEmpty ? tracking : null,
                yalidineLabelUrl: labelUrl.isNotEmpty ? labelUrl : null,
              );
            }
            return m;
          }).toList();
          _isActionLoading = false;
          _actionOrderId = null;
        });

        if (isAccept) {
          final String targetWilaya = (_conv?.itemWilayaId ?? '').trim();
          _loadWilayaAgenciesIfNeeded(targetWilaya);
        }

        Fluttertoast.showToast(
          msg: isAccept
              ? 'order_chat__order_accepted_toast'.tr
              : 'order_chat__order_declined_toast'.tr,
        );

        await _fetchMessages(silent: true, forceScrollToBottom: true);
        return;
      }

      final String errMsg = decoded is Map<String, dynamic> &&
              (decoded['message'] ?? '').toString().isNotEmpty
          ? decoded['message'].toString()
          : 'order_chat__action_error'.tr;
      Fluttertoast.showToast(msg: errMsg);
    } catch (_) {
      if (mounted) {
        Fluttertoast.showToast(msg: 'order_chat__action_error'.tr);
      }
    }

    if (mounted) {
      setState(() {
        _isActionLoading = false;
        _actionOrderId = null;
      });
    }
  }

  void _openOrderDetail(int orderId, bool isVendor) {
    Navigator.pushNamed(
      context,
      isVendor ? RoutePaths.sellerOrderDetail : RoutePaths.orderDetail,
      arguments: <String, dynamic>{'orderId': '$orderId'},
    );
  }

  String _resolveImg(String path) {
    if (path.isEmpty) {
      return '';
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    return '${PsConfig.ps_app_image_url}$path';
  }

  Widget _buildSingleLineLabel(
    String text, {
    TextStyle? style,
  }) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'accepted':
        return 'order_chat__status_accepted'.tr;
      case 'delivering':
        return 'order_chat__status_delivering'.tr;
      case 'delivery_attempt_failed':
        return 'order_chat__status_attempt_failed'.tr;
      case 'delivered':
        return 'order_chat__status_delivered_paid'.tr;
      case 'returned':
        return 'order_chat__status_returned'.tr;
      case 'cancelled':
        return 'order_chat__status_cancelled'.tr;
      case 'pending':
      default:
        return 'order_chat__status_pending'.tr;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'accepted':
      case 'delivered':
        return const Color(0xFF059669);
      case 'delivering':
        return const Color(0xFF2563EB);
      case 'delivery_attempt_failed':
      case 'returned':
        return const Color(0xFFD97706);
      case 'cancelled':
        return const Color(0xFFC62828);
      case 'pending':
      default:
        return const Color(0xFFB45309);
    }
  }

  Widget _buildYalidineTrackingBadge(String tracking) {
    return InkWell(
      onTap: () {
        Clipboard.setData(ClipboardData(text: tracking));
        Fluttertoast.showToast(msg: 'order_chat__yalidine_ref_copied'.tr);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF10B981)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(
              child: Text(
                'Yalidine : $tracking',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF065F46),
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.copy_rounded, size: 14, color: Color(0xFF059669)),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderEventCard(
    DressyMessageModel m, {
    required bool isLatestForOrder,
  }) {
    final bool isVendor = (_conv?.myRole == 'vendor');
    final String st = m.orderStatus;
    final int oid = m.orderId ?? 0;
    final String effectiveWilayaId = m.fromWilayaId.isNotEmpty
        ? m.fromWilayaId
        : ((_conv?.itemWilayaId ?? '').isNotEmpty ? _conv!.itemWilayaId : '16');

    if (isVendor &&
        isLatestForOrder &&
        st == 'accepted' &&
        _loadedWilayaId != effectiveWilayaId &&
        !_isLoadingAgencies) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadWilayaAgenciesIfNeeded(effectiveWilayaId);
        }
      });
    }

    final Color stColor = _statusColor(st);
    final String wilayaDisplay = _loadedWilayaName.isNotEmpty
        ? _loadedWilayaName
        : (_conv?.itemWilayaName ?? '');
    final String trackingRef = m.yalidineTracking.isNotEmpty
        ? m.yalidineTracking
        : 'order_chat__yalidine_ref_pending'.tr;

    final bool isLight = Utils.isLightMode(context);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isLight ? PsColors.surfaceColor : PsColors.achromatic800,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLight ? PsColors.cardBorderColor : PsColors.achromatic700,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.local_mall_outlined,
                  color: PsColors.burgundy, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  m.orderCode.isNotEmpty
                      ? '#${m.orderCode}'
                      : 'order_chat__order_placed'.tr,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: isLight
                          ? PsColors.primaryInk
                          : PsColors.achromatic50),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: stColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _statusLabel(st),
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: stColor,
                  ),
                ),
              ),
              if (m.createdAt != null)
                Text(
                  DateFormat('dd/MM HH:mm').format(m.createdAt!),
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                ),
            ],
          ),
          if (m.message.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(m.message, style: const TextStyle(fontSize: 13.5, height: 1.4)),
          ],
          if (isLatestForOrder && st == 'pending' && isVendor && oid > 0) ...<Widget>[
            const SizedBox(height: 12),
            if (_isActionLoading && _actionOrderId == oid)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: PsColors.burgundy,
                    ),
                  ),
                ),
              )
            else
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isActionLoading
                          ? null
                          : () => _sellerAction(oid, 'cancel'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade300),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 11),
                        minimumSize: const Size(0, 42),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: _buildSingleLineLabel(
                        'seller_order__decline'.tr,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isActionLoading
                          ? null
                          : () => _sellerAction(oid, 'accept'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: PsColors.burgundy,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 11),
                        minimumSize: const Size(0, 42),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: _buildSingleLineLabel(
                        'seller_order__accept'.tr,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
          ] else if (isLatestForOrder &&
              st == 'pending' &&
              !isVendor &&
              oid > 0) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'order_chat__waiting_vendor_confirmation'.tr,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E)),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openOrderDetail(oid, false),
                icon: const Icon(Icons.local_shipping_outlined, size: 17),
                label: _buildSingleLineLabel(
                  'order_chat__track_order'.tr,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PsColors.burgundy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 11),
                  minimumSize: const Size(0, 42),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ] else if (isLatestForOrder &&
              st == 'accepted' &&
              isVendor &&
              oid > 0) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBF2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('order_chat__deposit_title'.tr,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Color(0xFF92400E))),
                  const SizedBox(height: 6),
                  if (m.yalidineTracking.isNotEmpty)
                    _buildYalidineTrackingBadge(m.yalidineTracking),
                  Text('order_chat__deposit_step_1'.tr,
                      style: const TextStyle(
                          fontSize: 12, height: 1.35, color: Color(0xFF78350F))),
                  const SizedBox(height: 4),
                  Text(
                      'order_chat__deposit_step_2'
                          .tr
                          .replaceAll('{ref}', trackingRef)
                          .replaceAll('{code}', trackingRef),
                      style: const TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF78350F))),
                  const SizedBox(height: 4),
                  Text('order_chat__deposit_step_3'.tr,
                      style: const TextStyle(
                          fontSize: 12, height: 1.35, color: Color(0xFF78350F))),
                  const SizedBox(height: 10),
                  Text(
                    '${'order_chat__yalidine_agencies_title'.tr}${wilayaDisplay.isNotEmpty ? ' ($wilayaDisplay)' : ''}:',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF92400E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (_isLoadingAgencies)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: <Widget>[
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFFB45309),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'order_chat__yalidine_agencies_loading'.tr,
                              style: const TextStyle(
                                  fontSize: 11.5, color: Color(0xFF78350F)),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_yalidineAgencies != null &&
                      _yalidineAgencies!.isNotEmpty)
                    ..._yalidineAgencies!.map((Map<String, dynamic> ag) {
                      final String name = (ag['name'] ?? '').toString();
                      final String commune =
                          (ag['commune_name'] ?? '').toString();
                      final String addr = (ag['address'] ?? '').toString();
                      final String info = <String>[
                        if (commune.isNotEmpty) commune,
                        if (addr.isNotEmpty) addr,
                      ].join(' • ');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(Icons.location_on_outlined,
                                  size: 13, color: Color(0xFFB45309)),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                info.isNotEmpty ? '$name ($info)' : name,
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    height: 1.3,
                                    color: Color(0xFF78350F)),
                              ),
                            ),
                          ],
                        ),
                      );
                    })
                  else
                    Text(
                      'order_chat__yalidine_agencies_empty'.tr,
                      style: const TextStyle(
                          fontSize: 11.5, color: Color(0xFF78350F)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openOrderDetail(oid, true),
                    icon: const Icon(Icons.local_shipping_outlined, size: 16),
                    label: _buildSingleLineLabel(
                      'order_chat__track_order'.tr,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PsColors.burgundy,
                      side: BorderSide(color: PsColors.burgundy),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 10),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _openOrderDetail(oid, true),
                    icon: const Icon(Icons.print_outlined, size: 16),
                    label: _buildSingleLineLabel(
                      'order_chat__print_bordereau'.tr,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PsColors.burgundy,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 10),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (isLatestForOrder && oid > 0) ...<Widget>[
            // Buyer after acceptance / any subsequent status update: ONLY Track Order + Tracking Ref (NEVER Print Bordereau)
            const SizedBox(height: 10),
            if (st == 'delivery_attempt_failed') ...<Widget>[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.warning_amber_rounded,
                        size: 16, color: Color(0xFFD97706)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'order_chat__attempt_failed_banner'.tr,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (!isVendor && m.yalidineTracking.isNotEmpty)
              _buildYalidineTrackingBadge(m.yalidineTracking),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openOrderDetail(oid, isVendor),
                icon: const Icon(Icons.local_shipping_outlined, size: 17),
                label: _buildSingleLineLabel(
                  'order_chat__track_order'.tr,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: PsColors.burgundy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 11),
                  minimumSize: const Size(0, 42),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBubble(
    DressyMessageModel m,
    String currentUserId, {
    required bool isLatestForOrder,
  }) {
    if (m.messageType == 'order_event') {
      return _buildOrderEventCard(m, isLatestForOrder: isLatestForOrder);
    }

    final bool isMine = widget.actingAsDressy
        ? (m.senderRole == 'vendor')
        : (m.senderUserId.toString() == currentUserId);
    final bool isLight = Utils.isLightMode(context);
    final String imgUrl = _resolveImg(m.imageUrl);
    final String timeStr = m.createdAt != null
        ? DateFormat('HH:mm').format(m.createdAt!)
        : '';

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMine
              ? PsColors.burgundy
              : (isLight ? PsColors.surfaceColor : PsColors.achromatic800),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMine ? 18 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 18),
          ),
          border: isMine
              ? null
              : Border.all(
                  color: isLight
                      ? PsColors.cardBorderColor
                      : PsColors.achromatic700,
                ),
        ),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: <Widget>[
            if (imgUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  imgUrl,
                  width: 200,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            if (m.message.isNotEmpty) ...<Widget>[
              if (imgUrl.isNotEmpty) const SizedBox(height: 6),
              Text(
                m.message,
                style: TextStyle(
                  color: isMine
                      ? Colors.white
                      : (isLight
                          ? PsColors.primaryInk
                          : PsColors.achromatic50),
                  fontSize: 14.5,
                  height: 1.38,
                ),
              ),
            ],
            if (timeStr.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                timeStr,
                style: TextStyle(
                  fontSize: 10,
                  color: isMine
                      ? Colors.white70
                      : (isLight ? PsColors.secondaryInk : PsColors.text400),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String currentUserId = Utils.checkUserLoginId(vh);
    final bool isLight = Utils.isLightMode(context);
    final Map<int, int> latestIdxByOrder = <int, int>{};
    for (int i = 0; i < _messages.length; i++) {
      final DressyMessageModel msg = _messages[i];
      if (msg.messageType == 'order_event' && (msg.orderId ?? 0) > 0) {
        latestIdxByOrder[msg.orderId!] = i;
      }
    }

    return Scaffold(
      backgroundColor:
          isLight ? PsColors.backgroundColor : PsColors.achromatic900,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor:
            isLight ? PsColors.backgroundColor : PsColors.achromatic900,
        iconTheme: IconThemeData(
          color: isLight ? PsColors.primaryInk : PsColors.achromatic50,
        ),
        title: Text(
          widget.actingAsDressy && (_conv?.otherUserName.isNotEmpty == true)
              ? 'Dressy → ${_conv!.otherUserName}'
              : (_conv?.otherUserName.isNotEmpty == true
                  ? _conv!.otherUserName
                  : (_conv?.itemTitle.isNotEmpty == true
                      ? _conv!.itemTitle
                      : 'dashboard__bottom_navigation_message'.tr)),
          style: editorialSerifStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: isLight ? PsColors.primaryInk : PsColors.achromatic50,
          ),
        ),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(color: PsColors.burgundy))
                : _messages.isEmpty
                    ? Center(
                        child: Text(
                          'chat_view__no_messages'.tr,
                          style: TextStyle(
                            color: isLight
                                ? PsColors.secondaryInk
                                : PsColors.text400,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        reverse: true,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        itemCount: _messages.length,
                        itemBuilder: (_, int i) {
                          final int chronIdx = _messages.length - 1 - i;
                          final DressyMessageModel msg = _messages[chronIdx];
                          final bool isLatest = msg.orderId == null ||
                              latestIdxByOrder[msg.orderId!] == chronIdx;
                          return _buildBubble(
                            msg,
                            currentUserId,
                            isLatestForOrder: isLatest,
                          );
                        },
                      ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isLight ? PsColors.surfaceColor : PsColors.achromatic800,
                border: Border(
                  top: BorderSide(
                    color: isLight
                        ? PsColors.cardBorderColor
                        : PsColors.achromatic700,
                  ),
                ),
              ),
              child: Row(
                children: <Widget>[
                  IconButton(
                    icon: Icon(
                      Icons.image_outlined,
                      color: isLight
                          ? PsColors.secondaryInk
                          : PsColors.achromatic100,
                    ),
                    onPressed: _isSending ? null : _sendImage,
                  ),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: isLight
                            ? PsColors.backgroundColor
                            : PsColors.achromatic900,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isLight
                              ? PsColors.searchBorderColor
                              : PsColors.achromatic700,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: TextField(
                        controller: _textCtrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendText(),
                        decoration: InputDecoration(
                          hintText: 'chat_view__message_hint_text'.tr,
                          hintStyle: TextStyle(
                            color: isLight
                                ? PsColors.secondaryInk
                                : PsColors.text400,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.send_rounded, color: PsColors.burgundy),
                    onPressed: _isSending ? null : _sendText,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
