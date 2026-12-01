import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../config/ps_colors.dart';
import '../../../config/ps_config.dart';
import '../../../core/vendor/provider/language/app_localization_provider.dart';
import '../../../core/vendor/utils/utils.dart';
import '../../../core/vendor/viewobject/common/ps_value_holder.dart';
import 'dressy_chat_models.dart';
import 'dressy_thread_view.dart';

class DressyInboxView extends StatefulWidget {
  const DressyInboxView({Key? key}) : super(key: key);

  @override
  State<DressyInboxView> createState() => _DressyInboxViewState();
}

class _DressyInboxViewState extends State<DressyInboxView> {
  List<DressyConversationModel> _conversations = <DressyConversationModel>[];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Utils.inboxRefreshNotifier.addListener(_onInboxRefreshTick);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInbox());
  }

  @override
  void dispose() {
    Utils.inboxRefreshNotifier.removeListener(_onInboxRefreshTick);
    super.dispose();
  }

  void _onInboxRefreshTick() {
    if (mounted) {
      _loadInbox();
    }
  }

  Future<void> _loadInbox() async {
    final PsValueHolder vh = Provider.of<PsValueHolder>(context, listen: false);
    final String userId = Utils.checkUserLoginId(vh);
    if (userId.isEmpty || userId == 'nologinuser') {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _conversations = <DressyConversationModel>[];
        });
      }
      return;
    }

    try {
      final Uri uri = Uri.parse(
        '${PsConfig.ps_app_url}dressy/conversations?login_user_id=$userId',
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
        final List<dynamic> raw = decoded is Map<String, dynamic> &&
                decoded['conversations'] is List
            ? decoded['conversations'] as List<dynamic>
            : <dynamic>[];
        setState(() {
          _conversations = raw
              .whereType<Map<String, dynamic>>()
              .map(DressyConversationModel.fromJson)
              .toList();
          _isLoading = false;
          _error = null;
        });
      } else {
        setState(() {
          _isLoading = false;
          _error = 'HTTP ${res.statusCode}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = e.toString();
        });
      }
    }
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _conversations.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadInbox,
              child: Text('retry'.tr),
            ),
          ],
        ),
      );
    }

    if (_conversations.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadInbox,
        child: ListView(
          children: <Widget>[
            const SizedBox(height: 120),
            Icon(Icons.chat_bubble_outline,
                size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'chat_view__no_messages'.tr,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadInbox,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _conversations.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (BuildContext context, int index) {
          final DressyConversationModel c = _conversations[index];
          final String avatarUrl = _resolveImg(c.otherUserAvatar);
          final String itemImgUrl = _resolveImg(c.itemPhoto);
          final String timeLabel = c.lastMessageAt != null
              ? DateFormat('dd/MM HH:mm').format(c.lastMessageAt!)
              : '';

          return ListTile(
            key: ValueKey<int>(c.id),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: CircleAvatar(
              radius: 24,
              backgroundColor: PsColors.primary500.withValues(alpha: 0.12),
              backgroundImage: avatarUrl.isNotEmpty
                  ? CachedNetworkImageProvider(
                      avatarUrl,
                      maxWidth: 144,
                      maxHeight: 144,
                    )
                  : null,
              child: avatarUrl.isEmpty
                  ? Text(
                      c.otherUserName.isNotEmpty
                          ? c.otherUserName[0].toUpperCase()
                          : 'D',
                      style: TextStyle(
                        color: PsColors.primary500,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            title: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    c.otherUserName.isNotEmpty ? c.otherUserName : c.itemTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (timeLabel.isNotEmpty)
                  Text(
                    timeLabel,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (c.itemTitle.isNotEmpty)
                  Text(
                    c.lastOrderCode.isNotEmpty
                        ? '${c.itemTitle} • #${c.lastOrderCode}'
                        : c.itemTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: PsColors.primary500,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (c.lastMessageText.isNotEmpty)
                  Text(
                    c.lastMessageText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (c.unreadCount > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: PsColors.primary500,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${c.unreadCount}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                if (itemImgUrl.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                      imageUrl: itemImgUrl,
                      width: 44,
                      height: 44,
                      memCacheWidth: 132,
                      memCacheHeight: 132,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
            onTap: () async {
              await Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => DressyThreadView(conversationId: c.id),
                ),
              );
              _loadInbox();
            },
          );
        },
      ),
    );
  }
}
