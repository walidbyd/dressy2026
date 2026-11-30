import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../../config/ps_config.dart';
import '../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../core/vendor/utils/utils.dart';
import '../../../core/vendor/viewobject/common/ps_value_holder.dart';
import 'dressy_thread_view.dart';

class DressyThreadOpenerView extends StatefulWidget {
  const DressyThreadOpenerView({
    Key? key,
    required this.itemId,
    required this.buyerUserId,
    required this.sellerUserId,
    this.orderId,
    this.fallbackTitle = 'Messages',
  }) : super(key: key);

  final String itemId;
  final String buyerUserId;
  final String sellerUserId;
  final String? orderId;
  final String fallbackTitle;

  @override
  State<DressyThreadOpenerView> createState() => _DressyThreadOpenerViewState();
}

class _DressyThreadOpenerViewState extends State<DressyThreadOpenerView> {
  int? _conversationId;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openConversation());
  }

  Future<void> _openConversation() async {
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String loginUserId = Utils.checkUserLoginId(vh);

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}dressy/conversations/open?login_user_id=$loginUserId',
      );
      final Map<String, dynamic> body = <String, dynamic>{
        'login_user_id': loginUserId,
        'item_id': widget.itemId,
        'buyer_user_id': widget.buyerUserId,
        'seller_user_id': widget.sellerUserId,
        if (widget.orderId != null && widget.orderId!.isNotEmpty)
          'order_id': widget.orderId,
      };
      final http.Response res = await http
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': PsConfig.ps_bearer_token,
              'header-token': vh.headerToken ?? '',
            },
            body: json.encode(body),
          )
          .timeout(const Duration(seconds: 12));

      if (!mounted) {
        return;
      }

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final dynamic decoded = json.decode(res.body);
        final int? cid = decoded is Map<String, dynamic>
            ? int.tryParse('${decoded['conversation_id'] ?? 0}')
            : null;
        if (cid != null && cid > 0) {
          setState(() => _conversationId = cid);
          return;
        }
      }
      setState(() => _error = 'HTTP ${res.statusCode}');
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_conversationId != null) {
      return DressyThreadView(conversationId: _conversationId!);
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.fallbackTitle)),
      body: Center(
        child: _error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(_error!, style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () {
                      setState(() => _error = null);
                      _openConversation();
                    },
                    child: Text('retry'.tr),
                  ),
                ],
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}
