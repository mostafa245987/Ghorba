import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../components/app_top_bar.dart';
import '../components/copy_button.dart';
import '../components/map_preview_card.dart';
import '../components/order_stepper.dart';
import '../components/primary_button.dart';
import '../models/tracking_models.dart';
import '../services/moghtareb_api_service.dart';
import '../services/tracking_socket_service.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';
import 'invoice_rating_screen.dart';

/// Screens 10 & 11: Live Technician Tracking & Order Status ("تتبع وصول الفني وحالة الطلب").
///
/// Preserves the exact original UI design while replacing hardcoded/mock data
/// with live MongoDB/Express REST APIs and real-time Socket.IO events.
class TrackingScreen extends StatefulWidget {
  const TrackingScreen({
    super.key,
    required this.orderId,
    required this.authToken,
    this.apiService,
  });

  /// MongoDB ObjectId or order number (e.g. "9284").
  final String orderId;

  /// Authenticated JWT returned by POST /api/auth/login.
  final String authToken;

  /// Optional injected API service (useful for testing or sharing a singleton).
  final MoghtarebApiService? apiService;

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  late final MoghtarebApiService _api;
  final TrackingSocketService _socket = TrackingSocketService();

  bool _isLoading = true;
  String? _errorMessage;
  bool _isCancelling = false;
  bool _isRefreshingLocation = false;

  OrderDetailsModel? _order;
  TechnicianInfo? _technician;
  TrackingInfo? _tracking;
  InvoiceSummaryModel? _invoice;
  List<OrderStepModel> _steps = [];
  List<ChatMessageModel> _messages = [];
  int _unreadCount = 0;

  // Keeps an open chat bottom sheet in sync when Socket.IO receives messages.
  VoidCallback? _onChatSheetUpdated;

  @override
  void initState() {
    super.initState();
    _api = widget.apiService ?? MoghtarebApiService(token: widget.authToken);
    _api.setAuthToken(widget.authToken);
    _loadInitialData();
  }

  @override
  void dispose() {
    _onChatSheetUpdated = null;
    _socket.disconnect();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _api.getOrderDetails(widget.orderId),
        _api.getOrderTechnician(widget.orderId),
        _api.getOrderTracking(widget.orderId),
        _api.getInvoiceSummary(widget.orderId),
        _api.getMessages(widget.orderId),
      ]);

      if (!mounted) return;
      final order = results[0] as OrderDetailsModel;
      setState(() {
        _order = order;
        _steps = order.steps;
        _unreadCount = order.unreadCount;
        _technician = results[1] as TechnicianInfo;
        _tracking = results[2] as TrackingInfo;
        _invoice = results[3] as InvoiceSummaryModel;
        _messages = results[4] as List<ChatMessageModel>;
        _isLoading = false;
      });

      _connectSocket(order.id);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'حدث خطأ غير متوقع أثناء تحميل بيانات الطلب.';
        _isLoading = false;
      });
    }
  }

  void _connectSocket(String resolvedOrderId) {
    _socket.connect(
      token: widget.authToken,
      orderId: resolvedOrderId,
      onReconnected: () {
        if (!mounted) return;
        _syncAfterReconnect();
      },
      onTrackingUpdated: (tracking) {
        if (!mounted) return;
        setState(() => _tracking = tracking);
      },
      onOrderStatusUpdated: (payload) {
        if (!mounted) return;
        final rawSteps = payload['steps'] as List<dynamic>?;
        final nextStatus = (payload['status'] ?? _order?.status ?? '').toString();
        final pricing = payload['pricing'] as Map<dynamic, dynamic>?;
        final inv = payload['invoice'] as Map<dynamic, dynamic>?;
        setState(() {
          if (rawSteps != null) {
            _steps = rawSteps
                .map((e) => OrderStepModel.fromJson(
                    Map<String, dynamic>.from(e as Map)))
                .toList();
          }
          if (_order != null) {
            _order = OrderDetailsModel(
              id: _order!.id,
              orderNumber: _order!.orderNumber,
              status: nextStatus,
              activeStepIndex: (payload['activeStepIndex'] as num?)?.toInt() ??
                  _order!.activeStepIndex,
              canCancel:
                  nextStatus == 'confirmed' || nextStatus == 'on_the_way',
              orderTypeLabel: _order!.orderTypeLabel,
              neighborhood: _order!.neighborhood,
              addressLabel: _order!.addressLabel,
              supportSupervisorSubtitleAr: _order!.supportSupervisorSubtitleAr,
              steps: _steps,
              unreadCount: _unreadCount,
              isCancelled: nextStatus == 'cancelled' || _order!.isCancelled,
              cancellationReason: _order!.cancellationReason,
            );
          }
          if (_invoice != null && (pricing != null || inv != null)) {
            _invoice = _invoice!.copyWith(
              selectedPaymentMethod:
                  pricing?['selectedPaymentMethod']?.toString(),
              finalRepairCostEgp:
                  (pricing?['finalRepairCostEgp'] as num?)?.toDouble(),
              totalPayableEgp: (inv?['totalPayableEgp'] as num?)?.toDouble(),
            );
          }
        });
        AppNotifications.showToast(context, 'تم تحديث حالة الطلب');
      },
      onOrderCancelled: (payload) {
        if (!mounted) return;
        final cancellation =
            (payload['cancellation'] as Map<dynamic, dynamic>?) ?? {};
        final reason = cancellation['reason']?.toString();
        setState(() {
          if (_order != null) {
            _order = OrderDetailsModel(
              id: _order!.id,
              orderNumber: _order!.orderNumber,
              status: 'cancelled',
              activeStepIndex: -1,
              canCancel: false,
              orderTypeLabel: _order!.orderTypeLabel,
              neighborhood: _order!.neighborhood,
              addressLabel: _order!.addressLabel,
              supportSupervisorSubtitleAr: _order!.supportSupervisorSubtitleAr,
              steps: _steps,
              unreadCount: _unreadCount,
              isCancelled: true,
              cancellationReason: reason ?? _order!.cancellationReason,
            );
          }
        });
        AppNotifications.showToast(
          context,
          'تم إلغاء الطلب رقم #${_order?.orderNumber ?? widget.orderId}',
        );
      },
      onChatMessage: (message) {
        if (!mounted) return;
        final alreadyExists = _messages.any((m) => m.id == message.id);
        if (alreadyExists) return;
        final isChatOpen = _onChatSheetUpdated != null;
        setState(() {
          _messages = [..._messages, message];
          if (message.isFromTechnician && !isChatOpen) {
            _unreadCount += 1;
          }
        });
        if (message.isFromTechnician && isChatOpen) {
          _api.markMessagesRead(widget.orderId).catchError((_) {});
        }
        _onChatSheetUpdated?.call();
      },
      onChatReadReceipt: (payload) {
        if (!mounted) return;
        final readBy = payload['readBy']?.toString();
        final readAt = DateTime.tryParse(payload['readAt']?.toString() ?? '') ??
            DateTime.now();
        setState(() {
          _messages = _messages.map((m) {
            if (m.readAt == null && readBy != null && m.receiverId == readBy) {
              return m.copyWith(readAt: readAt);
            }
            return m;
          }).toList();
        });
        _onChatSheetUpdated?.call();
      },
      onInvoiceUpdated: (payload) {
        if (!mounted || _invoice == null) return;
        final pricing = (payload['pricing'] as Map<String, dynamic>?) ?? {};
        final inv = (payload['invoice'] as Map<String, dynamic>?) ?? {};
        setState(() {
          _invoice = _invoice!.copyWith(
            selectedPaymentMethod: pricing['selectedPaymentMethod']?.toString(),
            finalRepairCostEgp:
                (pricing['finalRepairCostEgp'] as num?)?.toDouble(),
            totalPayableEgp: (inv['totalPayableEgp'] as num?)?.toDouble(),
          );
        });
      },
      onSecurityCodeVerified: (_) {
        if (!mounted) return;
        AppNotifications.showToast(
          context,
          'تم التحقق من كود الأمان وهوية الفني بنجاح',
        );
      },
      onError: (msg) {
        debugPrint('[TrackingSocket] $msg');
      },
    );
  }

  Future<void> _syncAfterReconnect() async {
    try {
      final results = await Future.wait([
        _api.getOrderDetails(widget.orderId),
        _api.getOrderTracking(widget.orderId),
        _api.getMessages(widget.orderId),
      ]);
      if (!mounted) return;
      final order = results[0] as OrderDetailsModel;
      setState(() {
        _order = order;
        _steps = order.steps;
        _unreadCount = order.unreadCount;
        _tracking = results[1] as TrackingInfo;
        _messages = results[2] as List<ChatMessageModel>;
      });
      _onChatSheetUpdated?.call();
    } catch (_) {
      // Keep current rendered data; next user pull-to-refresh or event will resync.
    }
  }

  Future<void> _refreshLiveLocation() async {
    if (_isRefreshingLocation) return;
    setState(() => _isRefreshingLocation = true);
    try {
      final tracking = await _api.getOrderTracking(widget.orderId);
      if (!mounted) return;
      setState(() => _tracking = tracking);
      AppNotifications.showToast(context, 'تم تحديث موقع الفني المباشر');
    } on ApiException catch (e) {
      if (!mounted) return;
      AppNotifications.showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _isRefreshingLocation = false);
    }
  }

  Future<void> _callTechnician(TechnicianInfo tech) async {
    final phone = tech.phone.trim();
    if (phone.isEmpty) {
      AppNotifications.showToast(
        context,
        'رقم هاتف الفني غير متوفر حالياً',
        icon: Icons.call_outlined,
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      AppNotifications.showToast(
        context,
        'لا يمكن فتح تطبيق الاتصال على هذا الجهاز ($phone)',
        icon: Icons.call_outlined,
      );
    }
  }

  String _formatRelativeTime(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inSeconds < 60) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} د';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} س';
    return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  IconData _iconForStep(String key) {
    switch (key) {
      case 'confirmed':
        return Icons.check_rounded;
      case 'on_the_way':
        return Icons.near_me_rounded;
      case 'inspection':
        return Icons.search_rounded;
      case 'completed':
      default:
        return Icons.verified_user_outlined;
    }
  }

  Color? _badgeColorForStep(String key) {
    switch (key) {
      case 'on_the_way':
        return AppColors.orangeSoft;
      case 'completed':
        return AppColors.goldSoft;
      default:
        return null;
    }
  }

  String _supportStatusLabelAr(String status) {
    switch (status) {
      case 'open':
        return 'مفتوحة';
      case 'in_progress':
        return 'قيد المعالجة';
      case 'resolved':
        return 'تم الحل';
      case 'closed':
        return 'مغلقة';
      default:
        return status;
    }
  }

  Future<void> _openChatSheet(BuildContext context, TechnicianInfo tech) async {
    final msgCtrl = TextEditingController();
    final scrollCtrl = ScrollController();
    bool isSending = false;

    void scrollToBottom() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scrollCtrl.hasClients) {
          scrollCtrl.jumpTo(scrollCtrl.position.maxScrollExtent);
        }
      });
    }

    // Mark incoming messages as read when opening chat.
    if (_unreadCount > 0) {
      setState(() => _unreadCount = 0);
      _api.markMessagesRead(widget.orderId).catchError((_) {});
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              _onChatSheetUpdated = () {
                if (ctx.mounted) {
                  setSheetState(() {});
                  scrollToBottom();
                }
              };

              scrollToBottom();

              Future<void> send() async {
                final text = msgCtrl.text.trim();
                if (text.isEmpty || isSending) return;
                setSheetState(() => isSending = true);
                try {
                  final saved = await _api.sendMessage(widget.orderId, text);
                  msgCtrl.clear();
                  if (!mounted) return;
                  if (!_messages.any((m) => m.id == saved.id)) {
                    setState(() => _messages = [..._messages, saved]);
                  }
                  if (ctx.mounted) {
                    setSheetState(() {});
                    scrollToBottom();
                  }
                } on ApiException catch (e) {
                  if (mounted) AppNotifications.showToast(context, e.message);
                } finally {
                  if (ctx.mounted) setSheetState(() => isSending = false);
                }
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'محادثة فورية مع ${tech.name}',
                    style: AppTextStyles.h3,
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: _messages.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                'لا توجد رسائل بعد. ابدأ المحادثة مع الفني الآن.',
                                style: AppTextStyles.caption,
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            shrinkWrap: true,
                            itemCount: _messages.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final message = _messages[idx];
                              return Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: message.isFromTechnician
                                      ? AppColors.surfaceMuted
                                      : AppColors.infoSoft,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                ),
                                child: Text(
                                  message.content,
                                  style: AppTextStyles.body,
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: msgCtrl,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => send(),
                          decoration: const InputDecoration(
                            hintText: 'اكتب رسالتك للفني...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.navy,
                        ),
                        onPressed: isSending ? null : send,
                        icon: isSending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    _onChatSheetUpdated = null;
    scrollCtrl.dispose();
    msgCtrl.dispose();
  }

  Future<void> _openSupportRequestSheet(
    BuildContext context,
    OrderDetailsModel order,
  ) async {
    final subjectCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String selectedCategory = 'technician_delay';
    bool isSubmitting = false;
    bool isLoadingTickets = true;
    String? ticketsError;
    List<SupportRequestModel> existingTickets = [];
    bool startedFetch = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              if (!startedFetch) {
                startedFetch = true;
                _api.getOrderSupportRequests(widget.orderId).then((tickets) {
                  if (!ctx.mounted) return;
                  setSheetState(() {
                    existingTickets = tickets;
                    isLoadingTickets = false;
                  });
                }).catchError((Object err) {
                  if (!ctx.mounted) return;
                  setSheetState(() {
                    ticketsError = err is ApiException
                        ? err.message
                        : 'تعذر تحميل طلبات الدعم السابقة.';
                    isLoadingTickets = false;
                  });
                });
              }

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'تحدث فوراً مع مشرف الدعم المحلي',
                      style: AppTextStyles.h3,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      order.supportSupervisorSubtitleAr,
                      style: AppTextStyles.caption,
                    ),
                    if (isLoadingTickets) ...[
                      const SizedBox(height: 10),
                      const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                    ] else if (ticketsError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        ticketsError!,
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.terracotta),
                      ),
                    ] else if (existingTickets.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ...existingTickets.take(2).map(
                            (t) => Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${t.ticketNumber} • ${t.subject}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _supportStatusLabelAr(t.status),
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.navy,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedCategory,
                      decoration:
                          const InputDecoration(labelText: 'نوع المشكلة'),
                      items: const [
                        DropdownMenuItem(
                            value: 'technician_delay',
                            child: Text('تأخر وصول الفني')),
                        DropdownMenuItem(
                            value: 'pricing_dispute',
                            child: Text('استفسار أو خلاف حول التكلفة')),
                        DropdownMenuItem(
                            value: 'safety_concern', child: Text('ملاحظة أمان')),
                        DropdownMenuItem(
                            value: 'service_quality',
                            child: Text('جودة الخدمة')),
                        DropdownMenuItem(
                            value: 'other', child: Text('مشكلة أخرى')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setSheetState(() => selectedCategory = val);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: subjectCtrl,
                      decoration: const InputDecoration(
                        labelText: 'عنوان المشكلة',
                        hintText: 'مثال: الفني لم يصل في الموعد المحدد',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'تفاصيل المشكلة',
                        hintText: 'اشرح المشكلة ليتمكن المشرف من مساعدتك فوراً...',
                      ),
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label:
                          isSubmitting ? 'جارٍ الإرسال...' : 'إرسال طلب الدعم',
                      trailingIcon: Icons.headset_mic_outlined,
                      backgroundColor: AppColors.navy,
                      height: 46,
                      onPressed: isSubmitting
                          ? () {}
                          : () async {
                              final subject = subjectCtrl.text.trim();
                              final desc = descCtrl.text.trim();
                              if (subject.length < 3 || desc.length < 5) {
                                AppNotifications.showToast(
                                  context,
                                  'يرجى إدخال عنوان ووصف واضح للمشكلة',
                                );
                                return;
                              }
                              setSheetState(() => isSubmitting = true);
                              try {
                                final ticket = await _api.createSupportRequest(
                                  widget.orderId,
                                  category: selectedCategory,
                                  subject: subject,
                                  description: desc,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  AppNotifications.showToast(
                                    context,
                                    'تم فتح تذكرة الدعم رقم ${ticket.ticketNumber}',
                                  );
                                }
                              } on ApiException catch (e) {
                                if (mounted) {
                                  AppNotifications.showToast(
                                      context, e.message);
                                }
                              } finally {
                                if (ctx.mounted) {
                                  setSheetState(() => isSubmitting = false);
                                }
                              }
                            },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );

    subjectCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _confirmCancelOrder(BuildContext context) async {
    if (_isCancelling) return;
    final reasonCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد إلغاء الطلب'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'الإلغاء متاح مجاناً قبل وصول الفني لموقعك.',
                style: AppTextStyles.body,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  hintText: 'سبب الإلغاء (اختياري)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('تراجع'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.terracotta,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إلغاء الطلب'),
            ),
          ],
        ),
      ),
    );

    final reason = reasonCtrl.text.trim().isEmpty
        ? 'إلغاء الطلب قبل وصول الفني'
        : reasonCtrl.text.trim();
    reasonCtrl.dispose();

    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      await _api.cancelOrder(widget.orderId, reason: reason);
      if (!mounted) return;
      Navigator.pop(context);
      AppNotifications.showToast(
        context,
        'تم إلغاء الطلب مجاناً قبل وصول الفني',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      AppNotifications.showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppTopBar(
          title: '10 تتبع وصول الفني وحالة...',
          showSpeedometer: true,
        ),
        body: Center(
          child: CircularProgressIndicator(color: AppColors.navy),
        ),
      );
    }

    if (_errorMessage != null ||
        _order == null ||
        _technician == null ||
        _tracking == null ||
        _invoice == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: const AppTopBar(
          title: '10 تتبع وصول الفني وحالة...',
          showSpeedometer: true,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded,
                    size: 48, color: AppColors.terracotta),
                const SizedBox(height: 12),
                Text(
                  _errorMessage ?? 'تعذر تحميل بيانات الطلب.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body,
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'إعادة المحاولة',
                  backgroundColor: AppColors.navy,
                  height: 44,
                  onPressed: _loadInitialData,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final order = _order!;
    final tech = _technician!;
    final tracking = _tracking!;
    final invoice = _invoice!;
    final securityCode = tech.securityCode ?? '—';
    final latestMessage = _messages.isNotEmpty ? _messages.last : null;

    final steps = _steps
        .map(
          (step) => OrderStepData(
            title: step.title,
            subtitle: step.subtitle,
            badgeText: step.badgeText,
            badgeColor: _badgeColorForStep(step.key),
            icon: _iconForStep(step.key),
          ),
        )
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(
        title: '10 تتبع وصول الفني وحالة...',
        showSpeedometer: true,
      ),
      body: RefreshIndicator(
        onRefresh: _loadInitialData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Live Map Header with Floating ETA Pill
              Stack(
                children: [
                  MapPreviewCard(
                    height: 210,
                    showRouteAndCourier: true,
                    locationBadgeText: 'موقعك: ${tracking.customerAddressLabel}',
                    onRecenterTap: _refreshLiveLocation,
                  ),
                  Positioned(
                    top: 12,
                    left: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        boxShadow: AppShadows.elevated,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: AppColors.orangeSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.navigation_rounded,
                              size: 13,
                              color: AppColors.terracotta,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tracking.bannerTextAr,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.goldSoft,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.access_time_rounded,
                                    size: 12, color: AppColors.navyDark),
                                const SizedBox(width: 4),
                                Text(
                                  tracking.etaFormattedAr,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.navyDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Technician Card + Security Code
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: AppColors.navy,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                ),
                                child: const Icon(Icons.engineering_rounded,
                                    color: Colors.white, size: 26),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tech.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      tech.ratingSummaryAr,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (tech.securityCode != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceWarm,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.sm),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    children: [
                                      const Text('كود الأمان',
                                          style: AppTextStyles.caption),
                                      Text(
                                        securityCode,
                                        textDirection: TextDirection.ltr,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w900,
                                          color: AppColors.navyDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Safety Note
                          if (tech.securityCode != null)
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.shield_outlined,
                                      size: 16, color: AppColors.navy),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      tech.safetyNoticeAr ??
                                          'أمانك أولاً: اطلب من الفني تطابق كود التحقق $securityCode وبطاقة الهوية قبل دخوله للمنزل.',
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  CopyButton(
                                    textToCopy: securityCode,
                                    compact: true,
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),

                          // Call & Chat Actions
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () => _callTechnician(tech),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.navyDark,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.md),
                                    ),
                                  ),
                                  icon:
                                      const Icon(Icons.call_outlined, size: 17),
                                  label: const Text(
                                    'اتصال هاتفي',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _openChatSheet(context, tech),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: AppColors.surfaceMuted,
                                    side: const BorderSide(
                                        color: AppColors.border),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.md),
                                    ),
                                  ),
                                  icon: const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 17,
                                      color: AppColors.navy),
                                  label: Text(
                                    _unreadCount > 0
                                        ? 'محادثة فورية ($_unreadCount)'
                                        : 'محادثة فورية',
                                    style: const TextStyle(
                                      color: AppColors.navy,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Latest Message Preview
                          InkWell(
                            onTap: () => _openChatSheet(context, tech),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceWarm,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.circle,
                                      size: 7, color: AppColors.orangeAction),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      latestMessage != null
                                          ? '${latestMessage.isFromTechnician ? 'رسالة الفني' : 'رسالتك'}: "${latestMessage.content}"'
                                          : 'لا توجد رسائل بعد — اضغط لبدء المحادثة',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    latestMessage != null
                                        ? _formatRelativeTime(
                                            latestMessage.createdAt)
                                        : 'الآن',
                                    style: AppTextStyles.caption,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Order Execution Stages Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'مراحل تنفيذ الطلب',
                                  style: AppTextStyles.h3,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.orangeSoft,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  '${order.orderTypeLabel} #${order.orderNumber}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.terracotta,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          OrderStepper(
                            activeIndex: order.activeStepIndex < 0
                                ? 0
                                : order.activeStepIndex,
                            steps: steps,
                          ),
                          const SizedBox(height: 14),
                          PrimaryButton(
                            label: 'إتمام الإصلاح والانتقال للفاتورة والتقييم',
                            trailingIcon: Icons.receipt_long_rounded,
                            backgroundColor: AppColors.navy,
                            height: 46,
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const InvoiceRatingScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Cost & Protection Summary Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'ملخص التكلفة والحماية',
                                  style: AppTextStyles.h3,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.goldSoft,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.lock_outline_rounded,
                                        size: 12, color: AppColors.navyDark),
                                    SizedBox(width: 4),
                                    Text(
                                      'تسعير عادل محمي',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.navyDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'رسوم الكشف والمعاينة الميدانية',
                                  style: AppTextStyles.body,
                                ),
                              ),
                              Text(
                                invoice.inspectionFeeFormattedAr,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.navyDark,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            invoice.inspectionFeeNoteAr,
                            style: AppTextStyles.caption,
                          ),
                          if (invoice.totalPayableEgp > 0) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'إجمالي الفاتورة المستحق بعد الخصم',
                                    style: AppTextStyles.body,
                                  ),
                                ),
                                Text(
                                  '${invoice.totalPayableEgp.toStringAsFixed(invoice.totalPayableEgp.truncateToDouble() == invoice.totalPayableEgp ? 0 : 2)} ج.م',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.navyDark,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Text('طرق الدفع المدعومة:',
                                  style: AppTextStyles.caption),
                              const Spacer(),
                              ...invoice.paymentMethods.map((method) {
                                final isDigital =
                                    method.code == 'instapay_wallet';
                                final isSelected =
                                    invoice.selectedPaymentMethod ==
                                        method.code;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: InkWell(
                                    onTap: () async {
                                      try {
                                        await _api.selectPaymentMethod(
                                            widget.orderId, method.code);
                                        if (!mounted) return;
                                        setState(() {
                                          _invoice = _invoice!.copyWith(
                                            selectedPaymentMethod: method.code,
                                          );
                                        });
                                        AppNotifications.showToast(
                                          context,
                                          'تم اختيار طريقة الدفع: ${method.labelAr}',
                                        );
                                      } on ApiException catch (e) {
                                        if (mounted) {
                                          AppNotifications.showToast(
                                              context, e.message);
                                        }
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDigital
                                            ? AppColors.navyDark
                                            : AppColors.surfaceMuted,
                                        borderRadius: BorderRadius.circular(6),
                                        border: isSelected
                                            ? Border.all(
                                                color: AppColors.orangeAction,
                                                width: 1.5,
                                              )
                                            : null,
                                      ),
                                      child: Text(
                                        isDigital
                                            ? '📱 ${method.labelAr}'
                                            : '💵 ${method.labelAr}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: isDigital
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              invoice.warrantyLabelAr,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.navyDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWarm,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.verified_user_outlined,
                                    size: 17, color: AppColors.terracotta),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'ميثاق حماية المغترب من الاستغلال',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        invoice.consumerProtectionAr,
                                        style: AppTextStyles.caption,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Local Support Supervisor Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                      child: Column(
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.support_agent_rounded,
                                  color: AppColors.navy, size: 28),
                              SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'هل تواجه أي لبس أو مشكلة؟',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      'فريق رعاية مغترب متواجد على الخط معك خطوة بخطوة للتدخل الفوري وحل أي استفسار مع الفني.',
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _openSupportRequestSheet(context, order),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: AppColors.surface,
                                side: const BorderSide(color: AppColors.border),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                ),
                              ),
                              icon: const Icon(Icons.headset_mic_outlined,
                                  size: 17, color: AppColors.navy),
                              label: const Text(
                                'تحدث فوراً مع مشرف الدعم المحلي',
                                style: TextStyle(
                                  color: AppColors.navy,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Cancel Request Link
                    Center(
                      child: InkWell(
                        onTap: order.canCancel && !_isCancelling
                            ? () => _confirmCancelOrder(context)
                            : null,
                        child: Column(
                          children: [
                            Text(
                              order.canCancel
                                  ? 'إلغاء الطلب (متاح مجاناً قبل وصول الفني لموقعك)'
                                  : order.isCancelled
                                      ? 'تم إلغاء هذا الطلب'
                                      : 'لا يمكن إلغاء الطلب في المرحلة الحالية',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: order.canCancel
                                    ? AppColors.terracotta
                                    : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'تطبق شروط الخدمة لضمان وقت ومجهود الفنيين الشركاء',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
