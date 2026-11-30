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
import '../../../config/route/route_paths.dart';
import '../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../core/vendor/utils/utils.dart';
import '../../../core/vendor/viewobject/common/ps_value_holder.dart';
import 'dressy_chat_models.dart';

class DressyThreadView extends StatefulWidget {
  const DressyThreadView({Key? key, required this.conversationId})
      : super(key: key);

  final int conversationId;

  @override
  State<DressyThreadView> createState() => _DressyThreadViewState();
}

class _DressyThreadViewState extends State<DressyThreadView> {
  final TextEditingController _textCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  DressyConversationModel? _conv;
  List<DressyMessageModel> _messages = <DressyMessageModel>[];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isActionLoading = false;
  Timer? _pollTimer;

  List<Map<String, dynamic>>? _yalidineAgencies;
  String? _loadedWilayaId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchMessages();
      _pollTimer = Timer.periodic(
        const Duration(seconds: 4),
        (_) => _fetchMessages(silent: true),
      );
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchMessages({bool silent = false}) async {
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);
    if (userId.isEmpty || userId == 'nologinuser') {
      return;
    }

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}dressy/conversations/${widget.conversationId}/messages?login_user_id=$userId',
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
          setState(() {
            if (convJson != null) {
              _conv = DressyConversationModel.fromJson(convJson);
            }
            _messages = rawMsgs
                .whereType<Map<String, dynamic>>()
                .map(DressyMessageModel.fromJson)
                .toList();
            _isLoading = false;
          });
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
        '${PsConfig.ps_app_url}dressy/conversations/${widget.conversationId}/messages?login_user_id=$userId',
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
            }),
          )
          .timeout(const Duration(seconds: 15));
      await _fetchMessages(silent: true);
    } catch (_) {}

    if (mounted) {
      setState(() => _isSending = false);
    }
  }

  Future<void> _sendImage() async {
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
        '${PsConfig.ps_app_url}dressy/conversations/${widget.conversationId}/messages?login_user_id=$userId',
      );
      final http.MultipartRequest req = http.MultipartRequest('POST', uri)
        ..headers.addAll(<String, String>{
          'Accept': 'application/json',
          'Authorization': PsConfig.ps_bearer_token,
          'header-token': vh.headerToken ?? '',
        })
        ..fields['login_user_id'] = userId
        ..files.add(await http.MultipartFile.fromPath(
          'image',
          File(picked.path).path,
        ));
      await req.send().timeout(const Duration(seconds: 25));
      await _fetchMessages(silent: true);
    } catch (_) {}

    if (mounted) {
      setState(() => _isSending = false);
    }
  }

  Future<void> _loadWilayaAgenciesIfNeeded(String wilayaId) async {
    final String clean = wilayaId.trim();
    if (clean.isEmpty || _loadedWilayaId == clean) {
      return;
    }
    _loadedWilayaId = clean;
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
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && mounted) {
        final dynamic decoded = json.decode(res.body);
        final List<dynamic> list = decoded is Map<String, dynamic> &&
                decoded['centers'] is List
            ? decoded['centers'] as List<dynamic>
            : <dynamic>[];
        setState(() {
          _yalidineAgencies =
              list.whereType<Map<String, dynamic>>().take(6).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _sellerAction(int orderId, String action) async {
    if (_isActionLoading) {
      return;
    }
    setState(() => _isActionLoading = true);
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}orders/$orderId/seller-action?login_user_id=$userId',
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
              'action': action,
            }),
          )
          .timeout(const Duration(seconds: 20));
      await _fetchMessages(silent: true);
    } catch (_) {}

    if (mounted) {
      setState(() => _isActionLoading = false);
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

  Widget _buildOrderEventCard(DressyMessageModel m) {
    final bool isVendor = (_conv?.myRole == 'vendor');
    final String st = m.orderStatus;
    final int oid = m.orderId ?? 0;

    if (isVendor && st == 'accepted' && (_conv?.itemWilayaId ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadWilayaAgenciesIfNeeded(_conv!.itemWilayaId);
      });
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8E0D5)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
              color: Color(0x0C000000), blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.local_mall_outlined,
                  color: Color(0xFF5C1A2B), size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  m.orderCode.isNotEmpty ? '#${m.orderCode}' : 'Commande',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: Color(0xFF2D2424)),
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
          if (st == 'pending' && isVendor && oid > 0) ...<Widget>[
            const SizedBox(height: 12),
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
                    ),
                    child: Text('seller_order__decline'.tr),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isActionLoading
                        ? null
                        : () => _sellerAction(oid, 'accept'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5C1A2B),
                      foregroundColor: Colors.white,
                    ),
                    child: Text('seller_order__accept'.tr),
                  ),
                ),
              ],
            ),
          ] else if (st == 'pending' && !isVendor && oid > 0) ...<Widget>[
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
                label: Text('order_chat__track_order'.tr),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5C1A2B),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ] else if (st == 'accepted' && isVendor && oid > 0) ...<Widget>[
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
                    InkWell(
                      onTap: () {
                        Clipboard.setData(
                            ClipboardData(text: m.yalidineTracking));
                        Fluttertoast.showToast(
                            msg: 'order_chat__yalidine_ref_copied'.tr);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF10B981)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text('Yalidine : ${m.yalidineTracking}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF065F46))),
                            const SizedBox(width: 6),
                            const Icon(Icons.copy_rounded,
                                size: 14, color: Color(0xFF059669)),
                          ],
                        ),
                      ),
                    ),
                  Text('order_chat__deposit_step_1'.tr,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF78350F))),
                  const SizedBox(height: 3),
                  Text(
                      'order_chat__deposit_step_2'
                          .tr
                          .replaceAll('{code}', m.orderCode),
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF78350F))),
                  const SizedBox(height: 3),
                  Text('order_chat__deposit_step_3'.tr,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF78350F))),
                  if (_yalidineAgencies != null &&
                      _yalidineAgencies!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Text('order_chat__yalidine_agencies_title'.tr,
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E))),
                    const SizedBox(height: 4),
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
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(info.isNotEmpty ? '$name ($info)' : name,
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF78350F))),
                      );
                    }),
                  ],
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
                    label: Text('order_chat__track_order'.tr,
                        style: const TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _openOrderDetail(oid, true),
                    icon: const Icon(Icons.print_outlined, size: 16),
                    label: Text('order_chat__print_bordereau'.tr,
                        style: const TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5C1A2B),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (oid > 0) ...<Widget>[
            // Buyer after acceptance / any subsequent status update: ONLY Track Order + Tracking Ref (NEVER Print Bordereau)
            const SizedBox(height: 10),
            if (!isVendor && m.yalidineTracking.isNotEmpty)
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: m.yalidineTracking));
                  Fluttertoast.showToast(
                      msg: 'order_chat__yalidine_ref_copied'.tr);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF10B981)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text('Yalidine : ${m.yalidineTracking}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF065F46))),
                      const SizedBox(width: 6),
                      const Icon(Icons.copy_rounded,
                          size: 14, color: Color(0xFF059669)),
                    ],
                  ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openOrderDetail(oid, isVendor),
                icon: const Icon(Icons.local_shipping_outlined, size: 17),
                label: Text('order_chat__track_order'.tr),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5C1A2B),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBubble(DressyMessageModel m, String currentUserId) {
    if (m.messageType == 'order_event') {
      return _buildOrderEventCard(m);
    }

    final bool isMine = m.senderUserId.toString() == currentUserId;
    final String imgUrl = _resolveImg(m.imageUrl);
    final String timeStr = m.createdAt != null
        ? DateFormat('HH:mm').format(m.createdAt!)
        : '';

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMine ? PsColors.primary500 : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(14),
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
                  color: isMine ? Colors.white : Colors.black87,
                  fontSize: 14.5,
                ),
              ),
            ],
            if (timeStr.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                timeStr,
                style: TextStyle(
                  fontSize: 10,
                  color: isMine ? Colors.white70 : Colors.grey.shade600,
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

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _conv?.otherUserName.isNotEmpty == true
              ? _conv!.otherUserName
              : (_conv?.itemTitle ?? 'Messages'),
        ),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(child: Text('chat_view__no_messages'.tr))
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        itemCount: _messages.length,
                        itemBuilder: (_, int i) =>
                            _buildBubble(_messages[i], currentUserId),
                      ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: Border(top: BorderSide(color: Colors.grey.shade300)),
              ),
              child: Row(
                children: <Widget>[
                  IconButton(
                    icon: const Icon(Icons.image_outlined),
                    onPressed: _isSending ? null : _sendImage,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendText(),
                      decoration: InputDecoration(
                        hintText: 'chat_view__message_hint_text'.tr,
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.send_rounded, color: PsColors.primary500),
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
