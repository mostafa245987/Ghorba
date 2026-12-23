class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;

  const ApiException(this.message, {this.statusCode, this.code});

  @override
  String toString() => message;
}

class GeoPoint {
  final double lat;
  final double lng;
  final DateTime? updatedAt;

  const GeoPoint({
    required this.lat,
    required this.lng,
    this.updatedAt,
  });

  factory GeoPoint.fromJson(Map<String, dynamic> json) {
    return GeoPoint(
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}

class TechnicianInfo {
  final String id;
  final String? userId;
  final String name;
  final String phone;
  final String title;
  final List<String> skills;
  final String bio;
  final String neighborhood;
  final double rating;
  final int reviewsCount;
  final bool nationalIdVerified;
  final String? securityCode;
  final String? safetyNoticeAr;
  final DateTime? securityCodeVerifiedAt;

  const TechnicianInfo({
    required this.id,
    this.userId,
    required this.name,
    required this.phone,
    required this.title,
    required this.skills,
    required this.bio,
    required this.neighborhood,
    required this.rating,
    required this.reviewsCount,
    required this.nationalIdVerified,
    this.securityCode,
    this.safetyNoticeAr,
    this.securityCodeVerifiedAt,
  });

  String get ratingSummaryAr =>
      '★ ${rating.toStringAsFixed(1)} في $title ($reviewsCount تقييم حقيقي)';

  factory TechnicianInfo.fromJson(Map<String, dynamic> json) {
    return TechnicianInfo(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      userId: json['userId']?.toString(),
      name: (json['name'] ?? json['displayName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      title: (json['title'] ?? 'سباكة وكهرباء معتمد').toString(),
      skills: (json['skills'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      bio: (json['bio'] ?? '').toString(),
      neighborhood: (json['neighborhood'] ?? 'المعادي').toString(),
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      reviewsCount: (json['reviewsCount'] as num?)?.toInt() ?? 0,
      nationalIdVerified: json['nationalIdVerified'] == true,
      securityCode: json['securityCode']?.toString(),
      safetyNoticeAr: json['safetyNoticeAr']?.toString(),
      securityCodeVerifiedAt: json['securityCodeVerifiedAt'] != null
          ? DateTime.tryParse(json['securityCodeVerifiedAt'].toString())
          : null,
    );
  }
}

class TrackingInfo {
  final String orderId;
  final String orderNumber;
  final String status;
  final String neighborhood;
  final String customerAddressLabel;
  final GeoPoint customerLocation;
  final GeoPoint technicianLocation;
  final int distanceMeters;
  final String distanceFormattedAr;
  final int etaMinutes;
  final String etaFormattedAr;
  final DateTime? estimatedArrivalAt;
  final String bannerTextAr;

  const TrackingInfo({
    required this.orderId,
    required this.orderNumber,
    required this.status,
    required this.neighborhood,
    required this.customerAddressLabel,
    required this.customerLocation,
    required this.technicianLocation,
    required this.distanceMeters,
    required this.distanceFormattedAr,
    required this.etaMinutes,
    required this.etaFormattedAr,
    this.estimatedArrivalAt,
    required this.bannerTextAr,
  });

  factory TrackingInfo.fromJson(Map<String, dynamic> json) {
    return TrackingInfo(
      orderId: (json['orderId'] ?? '').toString(),
      orderNumber: (json['orderNumber'] ?? '').toString(),
      status: (json['status'] ?? 'confirmed').toString(),
      neighborhood: (json['neighborhood'] ?? 'المعادي').toString(),
      customerAddressLabel: (json['customerAddressLabel'] ?? 'ش 10').toString(),
      customerLocation:
          GeoPoint.fromJson(json['customerLocation'] as Map<String, dynamic>),
      technicianLocation:
          GeoPoint.fromJson(json['technicianLocation'] as Map<String, dynamic>),
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      distanceFormattedAr: (json['distanceFormattedAr'] ?? '—').toString(),
      etaMinutes: (json['etaMinutes'] as num?)?.toInt() ?? 0,
      etaFormattedAr: (json['etaFormattedAr'] ?? 'جارٍ الحساب').toString(),
      estimatedArrivalAt: json['estimatedArrivalAt'] != null
          ? DateTime.tryParse(json['estimatedArrivalAt'].toString())
          : null,
      bannerTextAr: (json['bannerTextAr'] ?? '').toString(),
    );
  }
}

class OrderStepModel {
  final String key;
  final int stepIndex;
  final String title;
  final String subtitle;
  final String? badgeText;
  final String state;
  final DateTime? timestamp;
  final String note;

  const OrderStepModel({
    required this.key,
    required this.stepIndex,
    required this.title,
    required this.subtitle,
    this.badgeText,
    required this.state,
    this.timestamp,
    required this.note,
  });

  factory OrderStepModel.fromJson(Map<String, dynamic> json) {
    return OrderStepModel(
      key: (json['key'] ?? '').toString(),
      stepIndex: (json['stepIndex'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      badgeText: json['badgeText']?.toString(),
      state: (json['state'] ?? 'upcoming').toString(),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())
          : null,
      note: (json['note'] ?? '').toString(),
    );
  }
}

class ChatMessageModel {
  final String id;
  final String orderId;
  final String senderId;
  final String? senderName;
  final String receiverId;
  final String senderRole;
  final String content;
  final DateTime createdAt;
  final DateTime? readAt;

  const ChatMessageModel({
    required this.id,
    required this.orderId,
    required this.senderId,
    this.senderName,
    required this.receiverId,
    required this.senderRole,
    required this.content,
    required this.createdAt,
    this.readAt,
  });

  bool get isFromTechnician => senderRole == 'technician';

  ChatMessageModel copyWith({DateTime? readAt}) {
    return ChatMessageModel(
      id: id,
      orderId: orderId,
      senderId: senderId,
      senderName: senderName,
      receiverId: receiverId,
      senderRole: senderRole,
      content: content,
      createdAt: createdAt,
      readAt: readAt ?? this.readAt,
    );
  }

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      orderId: (json['orderId'] ?? json['order'] ?? '').toString(),
      senderId: (json['senderId'] ?? json['sender'] ?? '').toString(),
      senderName: json['senderName']?.toString(),
      receiverId: (json['receiverId'] ?? json['receiver'] ?? '').toString(),
      senderRole: (json['senderRole'] ?? 'customer').toString(),
      content: (json['content'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      readAt: json['readAt'] != null
          ? DateTime.tryParse(json['readAt'].toString())
          : null,
    );
  }
}

class PaymentMethodModel {
  final String code;
  final String labelAr;
  final String labelEn;
  final bool enabled;

  const PaymentMethodModel({
    required this.code,
    required this.labelAr,
    required this.labelEn,
    required this.enabled,
  });

  factory PaymentMethodModel.fromJson(Map<String, dynamic> json) {
    return PaymentMethodModel(
      code: (json['code'] ?? '').toString(),
      labelAr: (json['labelAr'] ?? '').toString(),
      labelEn: (json['labelEn'] ?? '').toString(),
      enabled: json['enabled'] != false,
    );
  }
}

class InvoiceSummaryModel {
  final double inspectionFeeEgp;
  final String inspectionFeeFormattedAr;
  final String inspectionFeeNoteAr;
  final List<PaymentMethodModel> paymentMethods;
  final String? selectedPaymentMethod;
  final double? finalRepairCostEgp;
  final double totalPayableEgp;
  final int warrantyDays;
  final String warrantyLabelAr;
  final String consumerProtectionAr;

  const InvoiceSummaryModel({
    required this.inspectionFeeEgp,
    required this.inspectionFeeFormattedAr,
    required this.inspectionFeeNoteAr,
    required this.paymentMethods,
    this.selectedPaymentMethod,
    this.finalRepairCostEgp,
    required this.totalPayableEgp,
    required this.warrantyDays,
    required this.warrantyLabelAr,
    required this.consumerProtectionAr,
  });

  InvoiceSummaryModel copyWith({
    String? selectedPaymentMethod,
    double? finalRepairCostEgp,
    double? totalPayableEgp,
  }) {
    return InvoiceSummaryModel(
      inspectionFeeEgp: inspectionFeeEgp,
      inspectionFeeFormattedAr: inspectionFeeFormattedAr,
      inspectionFeeNoteAr: inspectionFeeNoteAr,
      paymentMethods: paymentMethods,
      selectedPaymentMethod:
          selectedPaymentMethod ?? this.selectedPaymentMethod,
      finalRepairCostEgp: finalRepairCostEgp ?? this.finalRepairCostEgp,
      totalPayableEgp: totalPayableEgp ?? this.totalPayableEgp,
      warrantyDays: warrantyDays,
      warrantyLabelAr: warrantyLabelAr,
      consumerProtectionAr: consumerProtectionAr,
    );
  }

  factory InvoiceSummaryModel.fromJson(Map<String, dynamic> json) {
    final pricing = (json['pricing'] as Map<String, dynamic>?) ?? {};
    final invoice = (json['invoice'] as Map<String, dynamic>?) ?? {};
    final warranty = (json['warranty'] as Map<String, dynamic>?) ?? {};
    final fee = (pricing['inspectionFeeEgp'] as num?)?.toDouble() ?? 50.0;
    final days = (warranty['durationDays'] as num?)?.toInt() ?? 14;

    return InvoiceSummaryModel(
      inspectionFeeEgp: fee,
      inspectionFeeFormattedAr:
          (pricing['inspectionFeeFormattedAr'] ?? '${fee.toInt()} ج.م')
              .toString(),
      inspectionFeeNoteAr: (pricing['inspectionFeeNoteAr'] ??
              '(تُخصم تلقائياً من قيمة الفاتورة النهائية في حال تم الإصلاح)')
          .toString(),
      paymentMethods: (json['paymentMethods'] as List<dynamic>? ?? [])
          .map((e) => PaymentMethodModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      selectedPaymentMethod: pricing['selectedPaymentMethod']?.toString(),
      finalRepairCostEgp: (pricing['finalRepairCostEgp'] as num?)?.toDouble(),
      totalPayableEgp: (invoice['totalPayableEgp'] as num?)?.toDouble() ?? 0.0,
      warrantyDays: days,
      warrantyLabelAr: (warranty['labelAr'] ?? 'ضمان $days يوم').toString(),
      consumerProtectionAr: (json['consumerProtectionAr'] ??
              'يُمنع على الفني البدء في أي عمل صيانة أو تركيب قطع غيار قبل إعلامك بتكلفتها وتسجيلها في شاشة التطبيق وموافقتك الصريحة عليها أولاً.')
          .toString(),
    );
  }
}

class SupportRequestModel {
  final String id;
  final String ticketNumber;
  final String category;
  final String subject;
  final String description;
  final String status;
  final String neighborhood;
  final DateTime createdAt;

  const SupportRequestModel({
    required this.id,
    required this.ticketNumber,
    required this.category,
    required this.subject,
    required this.description,
    required this.status,
    required this.neighborhood,
    required this.createdAt,
  });

  factory SupportRequestModel.fromJson(Map<String, dynamic> json) {
    return SupportRequestModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      ticketNumber: (json['ticketNumber'] ?? '').toString(),
      category: (json['category'] ?? 'other').toString(),
      subject: (json['subject'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      status: (json['status'] ?? 'open').toString(),
      neighborhood: (json['neighborhood'] ?? 'المعادي').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class OrderDetailsModel {
  final String id;
  final String orderNumber;
  final String status;
  final int activeStepIndex;
  final bool canCancel;
  final String orderTypeLabel;
  final String neighborhood;
  final String addressLabel;
  final String supportSupervisorSubtitleAr;
  final List<OrderStepModel> steps;
  final int unreadCount;
  final bool isCancelled;
  final String? cancellationReason;

  const OrderDetailsModel({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.activeStepIndex,
    required this.canCancel,
    required this.orderTypeLabel,
    required this.neighborhood,
    required this.addressLabel,
    required this.supportSupervisorSubtitleAr,
    required this.steps,
    required this.unreadCount,
    this.isCancelled = false,
    this.cancellationReason,
  });

  factory OrderDetailsModel.fromJson(Map<String, dynamic> json) {
    final addr = (json['customerAddress'] as Map<String, dynamic>?) ?? {};
    final supervisor =
        (json['supportSupervisor'] as Map<String, dynamic>?) ?? {};
    final chatSummary = (json['chatSummary'] as Map<String, dynamic>?) ?? {};
    final cancellation =
        (json['cancellation'] as Map<String, dynamic>?) ?? {};

    return OrderDetailsModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      orderNumber: (json['orderNumber'] ?? '').toString(),
      status: (json['status'] ?? 'confirmed').toString(),
      activeStepIndex: (json['activeStepIndex'] as num?)?.toInt() ?? 0,
      canCancel: json['canCancel'] == true,
      orderTypeLabel: (json['orderTypeLabel'] ?? 'طلب صيانة طارئة').toString(),
      neighborhood: (addr['neighborhood'] ?? 'المعادي').toString(),
      addressLabel: (addr['label'] ?? 'ش 10').toString(),
      supportSupervisorSubtitleAr: (supervisor['areaLabelAr'] ??
              'مشرف دعم حي المعادي جاهز للتواصل فوراً.')
          .toString(),
      steps: (json['steps'] as List<dynamic>? ?? [])
          .map((e) => OrderStepModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      unreadCount: (chatSummary['unreadCount'] as num?)?.toInt() ?? 0,
      isCancelled: cancellation['isCancelled'] == true ||
          json['status']?.toString() == 'cancelled',
      cancellationReason: cancellation['reason']?.toString(),
    );
  }
}
