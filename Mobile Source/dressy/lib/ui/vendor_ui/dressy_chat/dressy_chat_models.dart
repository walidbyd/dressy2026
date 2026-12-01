class DressyConversationModel {
  DressyConversationModel({
    required this.id,
    required this.itemId,
    required this.itemTitle,
    required this.itemPhoto,
    required this.itemWilayaId,
    required this.itemWilayaName,
    required this.buyerUserId,
    required this.vendorId,
    required this.vendorOwnerUserId,
    required this.myRole,
    required this.otherUserName,
    required this.otherUserAvatar,
    required this.lastOrderId,
    required this.lastOrderCode,
    required this.lastMessageText,
    required this.lastMessageAt,
    required this.unreadCount,
    this.yalidineStatus = '',
    this.yalidineDeliveryAttemptFailed = false,
  });

  factory DressyConversationModel.fromJson(Map<String, dynamic> json) {
    final dynamic attemptRaw = json['yalidine_delivery_attempt_failed'];
    final bool attemptFailed = attemptRaw == true ||
        attemptRaw == 1 ||
        attemptRaw?.toString() == '1';
    return DressyConversationModel(
      id: int.tryParse('${json['id'] ?? 0}') ?? 0,
      itemId: int.tryParse('${json['item_id'] ?? 0}') ?? 0,
      itemTitle: (json['item_title'] ?? '').toString(),
      itemPhoto: (json['item_photo'] ?? '').toString(),
      itemWilayaId: (json['item_wilaya_id'] ?? '').toString(),
      itemWilayaName: (json['item_wilaya_name'] ?? '').toString(),
      buyerUserId: int.tryParse('${json['buyer_user_id'] ?? 0}') ?? 0,
      vendorId: int.tryParse('${json['vendor_id'] ?? 0}') ?? 0,
      vendorOwnerUserId: int.tryParse('${json['vendor_owner_user_id'] ?? 0}') ?? 0,
      myRole: (json['my_role'] ?? 'buyer').toString(),
      otherUserName: (json['other_user_name'] ?? '').toString(),
      otherUserAvatar: (json['other_user_avatar'] ?? '').toString(),
      lastOrderId: json['last_order_id'] != null
          ? int.tryParse('${json['last_order_id']}')
          : null,
      lastOrderCode: (json['last_order_code'] ?? '').toString(),
      lastMessageText: (json['last_message_text'] ?? '').toString(),
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.tryParse(json['last_message_at'].toString())?.toLocal()
          : null,
      unreadCount: int.tryParse('${json['unread_count'] ?? 0}') ?? 0,
      yalidineStatus: (json['yalidine_status'] ?? '').toString(),
      yalidineDeliveryAttemptFailed: attemptFailed,
    );
  }

  final int id;
  final int itemId;
  final String itemTitle;
  final String itemPhoto;
  final String itemWilayaId;
  final String itemWilayaName;
  final int buyerUserId;
  final int vendorId;
  final int vendorOwnerUserId;
  final String myRole; // 'buyer' | 'vendor'
  final String otherUserName;
  final String otherUserAvatar;
  final int? lastOrderId;
  final String lastOrderCode;
  final String lastMessageText;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final String yalidineStatus;
  final bool yalidineDeliveryAttemptFailed;
}

class DressyMessageModel {
  DressyMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderUserId,
    required this.senderRole,
    required this.messageType,
    required this.message,
    required this.imageUrl,
    required this.orderId,
    required this.orderStatus,
    required this.orderCode,
    required this.fromWilayaId,
    required this.yalidineTracking,
    required this.yalidineLabelUrl,
    required this.createdAt,
  });

  factory DressyMessageModel.fromJson(Map<String, dynamic> json) {
    return DressyMessageModel(
      id: int.tryParse('${json['id'] ?? 0}') ?? 0,
      conversationId: int.tryParse('${json['conversation_id'] ?? 0}') ?? 0,
      senderUserId: int.tryParse('${json['sender_user_id'] ?? 0}') ?? 0,
      senderRole: (json['sender_role'] ?? 'buyer').toString(),
      messageType: (json['message_type'] ?? 'text').toString(),
      message: (json['message'] ?? '').toString(),
      imageUrl: (json['image_url'] ?? '').toString(),
      orderId:
          json['order_id'] != null ? int.tryParse('${json['order_id']}') : null,
      orderStatus: (json['order_status'] ?? '').toString(),
      orderCode: (json['order_code'] ?? '').toString(),
      fromWilayaId: (json['from_wilaya_id'] ?? '').toString(),
      yalidineTracking: (json['yalidine_tracking'] ?? '').toString(),
      yalidineLabelUrl: (json['yalidine_label_url'] ?? '').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }

  final int id;
  final int conversationId;
  final int senderUserId;
  final String senderRole; // 'buyer' | 'vendor' | 'system'
  final String messageType; // 'text' | 'image' | 'order_event'
  final String message;
  final String imageUrl;
  final int? orderId;
  final String orderStatus;
  final String orderCode;
  final String fromWilayaId;
  final String yalidineTracking;
  final String yalidineLabelUrl;
  final DateTime? createdAt;

  DressyMessageModel copyWith({
    String? message,
    String? orderStatus,
    String? fromWilayaId,
    String? yalidineTracking,
    String? yalidineLabelUrl,
  }) {
    return DressyMessageModel(
      id: id,
      conversationId: conversationId,
      senderUserId: senderUserId,
      senderRole: senderRole,
      messageType: messageType,
      message: message ?? this.message,
      imageUrl: imageUrl,
      orderId: orderId,
      orderStatus: orderStatus ?? this.orderStatus,
      orderCode: orderCode,
      fromWilayaId: fromWilayaId ?? this.fromWilayaId,
      yalidineTracking: yalidineTracking ?? this.yalidineTracking,
      yalidineLabelUrl: yalidineLabelUrl ?? this.yalidineLabelUrl,
      createdAt: createdAt,
    );
  }
}
