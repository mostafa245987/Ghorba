import '../components/app_top_bar.dart';

import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/session.dart';
import '../data/account.dart';
import '../data/booking.dart';
import '../data/directory.dart';
import '../styles/global.dart';
import 'app_layout.dart';

const bookingStatusLabels = {
  'pending': 'بانتظار القبول',
  'confirmed': 'مؤكد',
  'en_route': 'الفني في الطريق',
  'inspecting': 'جاري المعاينة',
  'in_progress': 'جاري الإصلاح',
  'completed': 'مكتمل',
  'cancelled': 'ملغي',
};
const invoiceStatusLabels = {
  'draft': 'مسودة',
  'unpaid': 'غير مدفوعة',
  'paid': 'مدفوعة',
  'disputed': 'قيد النزاع',
  'refunded': 'مستردة',
};
const warrantyStatusLabels = {
  'active': 'ساري',
  'claimed': 'تمت المطالبة',
  'expired': 'منتهي',
  'voided': 'ملغي',
};
const disputeStatusLabels = {
  'open': 'مفتوح',
  'resolved': 'محلول',
  'dismissed': 'مرفوض',
};
const slotStatusLabels = {'open': 'مفتوح', 'closed': 'مغلق'};
const paymentMethodLabels = {'cash': 'نقدي', 'instapay': 'إنستاباي'};
const urgencyLabels = {'scheduled': 'موعد مجدول', 'emergency': 'طوارئ'};
const lineTypeLabels = {
  'inspection': 'معاينة',
  'labor': 'أجرة يد',
  'parts': 'قطع غيار',
  'platform_fee': 'رسوم المنصة',
};
const problemTags = [
  'تسريب مياه',
  'انسداد',
  'كهرباء',
  'تكييف',
  'نجارة',
  'أخرى',
];

String _when(Object? value) => value == null
    ? ''
    : value
          .toString()
          .replaceFirst('T', ' ')
          .substring(
            0,
            value.toString().length >= 16 ? 16 : value.toString().length,
          );

num _n(Object? value) => value is num ? value : num.tryParse('$value') ?? 0;

String _slotRange(Json slot) {
  final a = slot['startsAt']?.toString() ?? '';
  final b = slot['endsAt']?.toString() ?? '';
  final start = a.length >= 16 ? a.substring(0, 16).replaceFirst('T', ' ') : a;
  final end = b.length >= 16 ? b.substring(11, 16) : b;
  return '$start — $end';
}

Widget _box(List<Widget> children) => Container(
  decoration: BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(AppRadius.xl),
    boxShadow: AppShadows.card,
    border: Border.all(color: AppColors.border),
  ),

  margin: const EdgeInsets.symmetric(vertical: 6),
  child: Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  ),
);

Widget _title(String s) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: Text(
    s,
    style: const TextStyle(
      color: AppColors.navy,
      fontWeight: FontWeight.w800,
      fontSize: 16,
    ),
  ),
);

Widget _select(
  String label,
  String value,
  Map<String, String> entries,
  ValueChanged<String> onChanged, {
  bool includeEmpty = false,
}) {
  final all = includeEmpty ? {'': 'الكل', ...entries} : entries;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: DropdownButtonFormField<String>(
      key: ValueKey((label, value)),
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      initialValue: all.containsKey(value) ? value : null,
      items: [
        for (final e in all.entries)
          DropdownMenuItem<String>(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    ),
  );
}

Widget _field(
  String label,
  TextEditingController controller, {
  int maxLines = 1,
  int? maxLength,
  String? hint,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: TextField(
    controller: controller,
    maxLines: maxLines,
    maxLength: maxLength,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      counterText: maxLength == null ? null : '',
    ),
  ),
);

Future<bool> _confirm(BuildContext context, String title, String body) async {
  final value = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('تأكيد'),
        ),
      ],
    ),
  );
  return value == true;
}

Future<String?> _promptText(BuildContext context, String title, String label) =>
    showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(title, label),
    );

class _TextPromptDialog extends StatefulWidget {
  final String title, label;
  const _TextPromptDialog(this.title, this.label);
  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: TextField(
      controller: controller,
      maxLines: 3,
      decoration: InputDecoration(labelText: widget.label),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () {
          final text = controller.text.trim();
          if (text.isNotEmpty) Navigator.pop(context, text);
        },
        child: const Text('إرسال'),
      ),
    ],
  );
}

class BookingPage extends StatefulWidget {
  const BookingPage({super.key});
  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  BookingRepository? _repo;
  final Map<String, String> _keys = {};
  Json _result = {};
  String _role = '', _section = '', _filter = '';
  String? _error;
  bool _busy = false, _writing = false, _closed = false;
  int _ticket = 0;

  BookingRepository get repo => _repo!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      _repo = BookingRepository(SessionScope.of(context));
      _load();
    }
  }

  @override
  void dispose() {
    _closed = true;
    _ticket++;
    super.dispose();
  }

  String _key(String scope) =>
      _keys.putIfAbsent(scope, AccountRepository.newKey);

  Future<void> _load({String? section, String? filter}) async {
    if (_closed) return;
    if (section != null) _section = section;
    if (filter != null) _filter = filter;
    final ticket = ++_ticket;
    bool current() => !_closed && mounted && ticket == _ticket;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_role.isEmpty) {
        final me = await repo.session.request('GET', '/api/v1/me');
        if (!current()) return;
        _role = me['role'] is String ? me['role'] as String : 'user';
        _section = _role == 'admin' ? 'disputes' : 'bookings';
        _filter = _role == 'admin' ? 'open' : '';
      }
      Json data;
      if (_section == 'bookings') {
        data = await repo.read('/bookings', {
          if (_role == 'provider') 'role': 'provider',
          'offset': '0',
        });
      } else if (_section == 'slots') {
        data = await repo.read('/slots/mine', {'offset': '0'});
      } else if (_section == 'invoices') {
        data = await repo.read('/admin/invoices', {
          if (_filter.isNotEmpty) 'status': _filter,
          'offset': '0',
        });
      } else {
        data = await repo.read('/admin/disputes', {
          if (_filter.isNotEmpty) 'status': _filter,
          'offset': '0',
        });
      }
      if (current()) setState(() => _result = data);
    } catch (e) {
      if (current()) setState(() => _error = ApiFailure.message(e));
    } finally {
      if (current()) setState(() => _busy = false);
    }
  }

  Future<void> _saveSlot(Json payload) async {
    if (_writing) return;
    final scope = 'slot-${jsonEncode(payload)}';
    setState(() {
      _writing = true;
      _error = null;
    });
    try {
      await repo.send('/slots', payload, key: _key(scope));
      _keys.remove(scope);
      if (mounted) await _load(section: 'slots');
    } catch (e) {
      if (mounted) setState(() => _error = ApiFailure.message(e));
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _addSlot() async {
    final payload = await showDialog<Json>(
      context: context,
      builder: (_) => const _SlotDialog(),
    );
    if (payload != null && mounted) await _saveSlot(payload);
  }

  Future<void> _toggleSlot(Json slot) async {
    if (_writing) return;
    final next = slot['status'] == 'open' ? 'closed' : 'open';
    setState(() {
      _writing = true;
      _error = null;
    });
    try {
      await repo.send('/slots/${slot['id']}', {'status': next}, method: 'PUT');
      if (mounted) await _load(section: 'slots');
    } catch (e) {
      if (mounted) setState(() => _error = ApiFailure.message(e));
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _refund(Json invoice) async {
    final ok = await _confirm(
      context,
      'رد المبلغ',
      'سيتم رد ${invoice['total']} ج.م للفاتورة ${invoice['number']} (عملية محاكاة).',
    );
    if (!ok || !mounted || _writing) return;
    final scope = 'refund-${invoice['id']}';
    setState(() {
      _writing = true;
      _error = null;
    });
    try {
      await repo.send(
        '/invoices/${invoice['id']}/refund',
        {},
        key: _key(scope),
      );
      _keys.remove(scope);
      if (mounted) await _load(section: 'invoices');
    } catch (e) {
      if (mounted) setState(() => _error = ApiFailure.message(e));
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _resolve(Json dispute) async {
    final resolution = await _promptText(
      context,
      'مراجعة النزاع',
      'نتيجة المراجعة',
    );
    if (resolution == null || !mounted) return;
    final status = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('قرار النزاع'),
        content: Text(resolution),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'dismissed'),
            child: const Text('رفض النزاع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'resolved'),
            child: const Text('حل لصالح العميل'),
          ),
        ],
      ),
    );
    if (status == null || !mounted || _writing) return;
    setState(() {
      _writing = true;
      _error = null;
    });
    try {
      await repo.send('/admin/disputes/${dispute['id']}', {
        'status': status,
        'resolution': resolution,
      }, method: 'PUT');
      if (mounted) await _load(section: 'disputes');
    } catch (e) {
      if (mounted) setState(() => _error = ApiFailure.message(e));
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      flexibleSpace: const CustomPaint(painter: DottedHeaderPainter()),
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      title: const Text('الحجوزات والمدفوعات', style: TextStyle(fontSize: 16)),
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: _busy || _writing ? null : () => _load(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        key: ValueKey((_section, _filter)),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_busy || _writing) const LinearProgressIndicator(),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
              FilledButton(
                onPressed: _busy ? null : () => _load(),
                child: const Text('إعادة المحاولة'),
              ),
            ],
            ..._content(),
          ],
        ),
      ),
    ),
  );

  List<Widget> _content() {
    if (_role.isEmpty) return const [];
    final items = records(_result);
    return [
      if (_role == 'provider' || _role == 'admin')
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (_role == 'provider') ...[
              ChoiceChip(
                label: const Text('أعمالي'),
                selected: _section == 'bookings',
                onSelected: (_) => _load(section: 'bookings'),
              ),
              ChoiceChip(
                label: const Text('مواعيدي'),
                selected: _section == 'slots',
                onSelected: (_) => _load(section: 'slots'),
              ),
            ],
            if (_role == 'admin') ...[
              ChoiceChip(
                label: const Text('الفواتير'),
                selected: _section == 'invoices',
                onSelected: (_) => _load(section: 'invoices', filter: ''),
              ),
              ChoiceChip(
                label: const Text('النزاعات'),
                selected: _section == 'disputes',
                onSelected: (_) => _load(section: 'disputes', filter: 'open'),
              ),
            ],
          ],
        ),
      if (_section == 'invoices')
        _select(
          'حالة الفاتورة',
          _filter,
          invoiceStatusLabels,
          (v) => _load(filter: v),
          includeEmpty: true,
        ),
      if (_section == 'disputes')
        _select(
          'حالة النزاع',
          _filter,
          {'open': 'مفتوح', 'resolved': 'محلول', 'dismissed': 'مرفوض'},
          (v) => _load(filter: v),
          includeEmpty: true,
        ),
      if (_section == 'bookings') ..._bookingList(items),
      if (_section == 'slots') ..._slotList(items),
      if (_section == 'invoices') ..._invoices(items),
      if (_section == 'disputes') ..._disputes(items),
    ];
  }

  List<Widget> _bookingList(List<Json> items) {
    if (!_busy && items.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(16),
          child: Text('لا توجد حجوزات بعد. اطلب خدمة من دليل مقدمي الخدمات.'),
        ),
      ];
    }
    return [
      for (final x in items)
        _box([
          Text(
            "${x['code']} • ${bookingStatusLabels[x['status']] ?? x['status']}",
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Text(
            '${urgencyLabels[x['urgency']] ?? x['urgency']} • ${_when(x['created'])}',
          ),
          if (_role == 'provider')
            Text('العميل: ${x['customerName']}')
          else
            Text('الفني: ${x['technicianName']}'),
          Text(x['problemDescription'] ?? ''),
          Text('رسوم المعاينة: ${x['inspectionFee']} ج.م'),
          Wrap(
            children: [
              FilledButton(
                onPressed: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          BookingDetailPage(bookingId: '${x['id']}'),
                    ),
                  );
                  if (mounted) await _load();
                },
                child: const Text('التفاصيل'),
              ),
            ],
          ),
        ]),
    ];
  }

  List<Widget> _slotList(List<Json> items) => [
    Wrap(
      children: [
        FilledButton.icon(
          onPressed: _writing ? null : _addSlot,
          icon: const Icon(Icons.add),
          label: const Text('إضافة موعد'),
        ),
      ],
    ),
    if (!_busy && items.isEmpty)
      const Padding(
        padding: EdgeInsets.all(16),
        child: Text('لا توجد مواعيد. أضف موعداً لبدء استقبال الحجوزات.'),
      ),
    for (final s in items)
      _box([
        Text(
          _slotRange(s),
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        Text(
          "${slotStatusLabels[s['status']] ?? s['status']} • السعة ${s['capacity']} • المحجوز ${s['reserved']} • المتاح ${_n(s['capacity']) - _n(s['reserved'])}",
        ),
        Wrap(
          children: [
            OutlinedButton(
              onPressed: _writing ? null : () => _toggleSlot(s),
              child: Text(s['status'] == 'open' ? 'إغلاق' : 'فتح'),
            ),
          ],
        ),
      ]),
  ];

  List<Widget> _invoices(List<Json> items) {
    if (!_busy && items.isEmpty) {
      return const [
        Padding(padding: EdgeInsets.all(16), child: Text('لا توجد فواتير')),
      ];
    }
    return [
      for (final i in items)
        _box([
          Text(
            "${i['number']} • ${invoiceStatusLabels[i['paymentStatus']] ?? i['paymentStatus']}",
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Text('العميل: ${i['customerName']} • الفني: ${i['providerName']}'),
          Text('الإجمالي: ${i['total']} ج.م • الإصدار: ${_when(i['issued'])}'),
          Wrap(
            children: [
              OutlinedButton(
                onPressed: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          BookingDetailPage(bookingId: '${i['bookingId']}'),
                    ),
                  );
                  if (mounted) await _load();
                },
                child: const Text('الحجز'),
              ),
              if (i['paymentStatus'] == 'paid')
                FilledButton(
                  onPressed: _writing ? null : () => _refund(i),
                  child: const Text('رد المبلغ'),
                ),
            ],
          ),
        ]),
    ];
  }

  List<Widget> _disputes(List<Json> items) {
    if (!_busy && items.isEmpty) {
      return const [
        Padding(padding: EdgeInsets.all(16), child: Text('لا توجد نزاعات')),
      ];
    }
    return [
      for (final d in items)
        _box([
          Text(
            "نزاع #${d['id']} • ${disputeStatusLabels[d['status']] ?? d['status']}",
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Text('العميل: ${d['customerName']} • الإجمالي: ${d['total']} ج.م'),
          Text('السبب: ${d['reason']}'),
          if (d['resolution'] != null) Text('القرار: ${d['resolution']}'),
          if (d['status'] == 'open')
            Wrap(
              children: [
                FilledButton(
                  onPressed: _writing ? null : () => _resolve(d),
                  child: const Text('مراجعة النزاع'),
                ),
              ],
            ),
        ]),
    ];
  }
}

class _SlotDialog extends StatefulWidget {
  const _SlotDialog();
  @override
  State<_SlotDialog> createState() => _SlotDialogState();
}

class _SlotDialogState extends State<_SlotDialog> {
  final capacity = TextEditingController(text: '1');
  late DateTime start;
  late DateTime end;
  String? error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    start = DateTime(now.year, now.month, now.day + 1, 10);
    end = start.add(const Duration(hours: 2));
  }

  @override
  void dispose() {
    capacity.dispose();
    super.dispose();
  }

  String _label(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _iso(DateTime d) => '${d.toUtc().toIso8601String().substring(0, 19)}Z';

  Future<void> _pick({required bool startTime}) async {
    final current = startTime ? start : end;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 120)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    final picked = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (startTime) {
        start = picked;
        if (!end.isAfter(start)) end = start.add(const Duration(hours: 1));
      } else {
        end = picked;
      }
    });
  }

  void _save() {
    final cap = int.tryParse(capacity.text.trim());
    if (!start.isAfter(DateTime.now())) {
      setState(() => error = 'اختر موعداً في المستقبل');
      return;
    }
    if (!end.isAfter(start)) {
      setState(() => error = 'يجب أن ينتهي الموعد بعد بدايته');
      return;
    }
    if (cap == null || cap < 1 || cap > 50) {
      setState(() => error = 'السعة من 1 إلى 50');
      return;
    }
    Navigator.pop(context, {
      'startsAt': _iso(start),
      'endsAt': _iso(end),
      'capacity': cap,
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('موعد جديد'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: () => _pick(startTime: true),
          child: Text('البداية: ${_label(start)}'),
        ),
        OutlinedButton(
          onPressed: () => _pick(startTime: false),
          child: Text('النهاية: ${_label(end)}'),
        ),
        _field('السعة', capacity, maxLength: 2),
        if (error != null)
          Text(error!, style: const TextStyle(color: AppColors.danger)),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(onPressed: _save, child: const Text('حفظ')),
    ],
  );
}

class BookingRequestPage extends StatefulWidget {
  final String providerId;
  final String? providerName;
  const BookingRequestPage({
    super.key,
    required this.providerId,
    this.providerName,
  });
  @override
  State<BookingRequestPage> createState() => _BookingRequestPageState();
}

class _BookingRequestPageState extends State<BookingRequestPage> {
  BookingRepository? _repo;
  final desc = TextEditingController();
  final note = TextEditingController();
  final Map<String, String> _keys = {};
  Json _provider = {};
  List<Json> _addresses = [], _slots = [];
  String _serviceId = '', _addressId = '', _slotId = '';
  String _urgency = 'scheduled', _payment = 'cash';
  final List<String> _tags = [];
  String? _error;
  bool _loading = true, _writing = false, _closed = false;
  int _ticket = 0;

  BookingRepository get repo => _repo!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      _repo = BookingRepository(SessionScope.of(context));
      _load();
    }
  }

  @override
  void dispose() {
    _closed = true;
    _ticket++;
    desc.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ticket = ++_ticket;
    bool current() => !_closed && mounted && ticket == _ticket;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        repo.session.request(
          'GET',
          '/api/v1/directory/items/provider/${widget.providerId}',
        ),
        repo.session.request('GET', '/api/v1/me/addresses'),
        repo.read('/providers/${widget.providerId}/slots'),
      ]);
      if (!current()) return;
      final p = results[0];
      final addresses = records(results[1]);
      final slots = records(results[2]);
      _provider = p;
      _addresses = addresses;
      _slots = slots;
      final services = records(p, 'services');
      if (!services.any((s) => s['id'] == _serviceId)) {
        _serviceId = services.isEmpty ? '' : '${services.first['id']}';
      }
      if (!_addresses.any((a) => a['id'] == _addressId)) {
        final preferred = _addresses.where((a) => a['isDefault'] == true);
        _addressId = preferred.isNotEmpty
            ? '${preferred.first['id']}'
            : _addresses.isEmpty
            ? ''
            : '${_addresses.first['id']}';
      }
      if (!_slots.any((s) => s['id'] == _slotId && _n(s['available']) > 0)) {
        final open = _slots.where((s) => _n(s['available']) > 0);
        _slotId = open.isEmpty ? '' : '${open.first['id']}';
      }
    } catch (e) {
      if (current()) _error = ApiFailure.message(e);
    } finally {
      if (current()) setState(() => _loading = false);
    }
  }

  // Provider details live on the directory route; call it through the session.
  Json _payload() {
    final text = desc.text.trim();
    return {
      'providerId': widget.providerId,
      'serviceId': _serviceId,
      'addressId': _addressId,
      'issueTags': _tags,
      'problemDescription': text,
      'urgency': _urgency,
      'slotId': _urgency == 'scheduled' ? _slotId : null,
      'paymentMethod': _payment,
      'note': note.text.trim().isEmpty ? null : note.text.trim(),
    };
  }

  String _key(String scope) =>
      _keys.putIfAbsent(scope, AccountRepository.newKey);

  Future<void> _submit() async {
    if (_writing || _loading) return;
    final payload = _payload();
    if (_serviceId.isEmpty ||
        _addressId.isEmpty ||
        _slotId.isEmpty && _urgency == 'scheduled') {
      setState(() => _error = 'اختر الخدمة والعنوان والموعد المناسب');
      return;
    }
    if (desc.text.trim().isEmpty) {
      setState(() => _error = 'اكتب وصفاً قصيراً للمشكلة');
      return;
    }
    final scope = 'book-${jsonEncode(payload)}';
    setState(() {
      _writing = true;
      _error = null;
    });
    try {
      final created = await repo.send('/bookings', payload, key: _key(scope));
      _keys.remove(scope);
      if (!mounted) return;
      await Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute(
          builder: (_) => BookingDetailPage(bookingId: '${created['id']}'),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = ApiFailure.message(e));
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = records(_provider, 'services');
    final serviceOptions = {
      for (final s in services)
        '${s['id']}': "${s['name']} • ${s['price']} ج.م",
    };
    final addressOptions = {
      for (final a in _addresses)
        '${a['id']}': "${a['label']} — ${a['streetDetails']}",
    };
    final openSlots = _slots.where((s) => _n(s['available']) > 0).toList();
    final slotOptions = {
      for (final s in openSlots)
        '${s['id']}': "${_slotRange(s)} • متاح ${s['available']}",
    };
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(title: 'طلب معاينة وحجز', showShare: false),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: AbsorbPointer(
            absorbing: _writing,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loading || _writing) const LinearProgressIndicator(),
                _box([
                  _title(widget.providerName ?? '${_provider['name'] ?? ''}'),
                  if (_provider['category'] != null)
                    Text(
                      '${_provider['category']} • ${_provider['neighborhood'] ?? ''}',
                    ),
                  if (_provider['description'] != null)
                    Text('${_provider['description']}'),
                  Text(
                    'رسوم المعاينة: ${_provider['fee'] ?? '—'} ج.م • الدفع التجريبي بعد إتمام الخدمة',
                  ),
                ]),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppColors.danger),
                    ),
                  ),
                if (!_loading && _error != null)
                  OutlinedButton(
                    onPressed: _load,
                    child: const Text('إعادة المحاولة'),
                  ),
                if (_addresses.isEmpty && !_loading)
                  _box([
                    const Text('أضف عنواناً من حسابي قبل إنشاء الحجز.'),
                    OutlinedButton(
                      onPressed: _load,
                      child: const Text('تحديث'),
                    ),
                  ]),
                _box([
                  _select(
                    'الخدمة',
                    _serviceId,
                    serviceOptions,
                    (v) => _serviceId = v,
                  ),
                  _select(
                    'عنوان المعاينة',
                    _addressId,
                    addressOptions,
                    (v) => _addressId = v,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('موعد مجدول'),
                        selected: _urgency == 'scheduled',
                        onSelected: (_) =>
                            setState(() => _urgency = 'scheduled'),
                      ),
                      ChoiceChip(
                        label: const Text('طوارئ / فوري'),
                        selected: _urgency == 'emergency',
                        onSelected: (_) =>
                            setState(() => _urgency = 'emergency'),
                      ),
                    ],
                  ),
                  if (_urgency == 'scheduled')
                    openSlots.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'لا توجد مواعيد متاحة حالياً. اختر طوارئ أو عد لاحقاً.',
                            ),
                          )
                        : _select(
                            'الموعد',
                            _slotId,
                            slotOptions,
                            (v) => _slotId = v,
                          ),
                  _title('أوسمة المشكلة'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in problemTags)
                        FilterChip(
                          label: Text(t),
                          selected: _tags.contains(t),
                          onSelected: (yes) => setState(() {
                            if (yes) {
                              if (_tags.length < 8) _tags.add(t);
                            } else {
                              _tags.remove(t);
                            }
                          }),
                        ),
                    ],
                  ),
                  _field(
                    'وصف المشكلة',
                    desc,
                    maxLines: 3,
                    maxLength: 200,
                    hint: 'مثال: تسريب مياه تحت حوض المطبخ',
                  ),
                  _title('طريقة الدفع'),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final e in paymentMethodLabels.entries)
                        ChoiceChip(
                          label: Text(e.value),
                          selected: _payment == e.key,
                          onSelected: (_) => setState(() => _payment = e.key),
                        ),
                    ],
                  ),
                  _field('ملاحظة للفني (اختياري)', note, maxLength: 300),
                ]),
                FilledButton(
                  key: const Key('createBooking'),
                  onPressed: _writing || _loading ? null : _submit,
                  child: Text(
                    _writing ? 'جارٍ إرسال الطلب' : 'تأكيد طلب المعاينة',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BookingDetailPage extends StatefulWidget {
  final String bookingId;
  final bool focusInvoice;
  const BookingDetailPage({
    super.key,
    required this.bookingId,
    this.focusInvoice = false,
  });
  @override
  State<BookingDetailPage> createState() => _BookingDetailPageState();
}

class _BookingDetailPageState extends State<BookingDetailPage> {
  BookingRepository? _repo;
  final msg = TextEditingController();
  final pinCtrl = TextEditingController();
  final lat = TextEditingController(text: '30.05');
  final lon = TextEditingController(text: '31.05');
  final eta = TextEditingController(text: '12');
  final Map<String, String> _keys = {};
  Json? _booking, _invoice, _tracking;
  List<Json> _messages = [];
  String? _error, _actionError, _pin, _pinExpires;
  bool _busy = false, _writing = false, _closed = false;
  int _ticket = 0;

  BookingRepository get repo => _repo!;
  String get id => widget.bookingId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      _repo = BookingRepository(SessionScope.of(context));
      _load();
    }
  }

  @override
  void dispose() {
    _closed = true;
    _ticket++;
    msg.dispose();
    pinCtrl.dispose();
    lat.dispose();
    lon.dispose();
    eta.dispose();
    super.dispose();
  }

  String _key(String scope) =>
      _keys.putIfAbsent(scope, AccountRepository.newKey);

  Future<void> _load() async {
    if (_closed) return;
    final ticket = ++_ticket;
    bool current() => !_closed && mounted && ticket == _ticket;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final booking = await repo.read('/bookings/$id');
      Json? invoice;
      if (booking['invoiceId'] != null) {
        try {
          invoice = await repo.read('/bookings/$id/invoice');
        } on ApiFailure catch (e) {
          if (e.code != 'not_found') rethrow;
        }
      }
      final messages = await repo.read('/bookings/$id/messages', {
        'offset': '0',
      });
      Json? tracking;
      if (booking['status'] == 'en_route') {
        final result = await repo.read('/bookings/$id/tracking');
        tracking = result['tracking'] is Json
            ? result['tracking'] as Json
            : null;
      }
      if (!current()) return;
      setState(() {
        _booking = booking;
        _invoice = invoice;
        _messages = records(messages);
        _tracking = tracking;
        if (tracking != null) {
          lat.text = '${tracking['lat']}';
          lon.text = '${tracking['lon']}';
          eta.text = '${tracking['etaMinutes']}';
        }
      });
    } catch (e) {
      if (current()) setState(() => _error = ApiFailure.message(e));
    } finally {
      if (current()) setState(() => _busy = false);
    }
  }

  Future<void> _write(Future<void> Function() action) async {
    if (_writing) return;
    setState(() {
      _writing = true;
      _actionError = null;
    });
    try {
      await action();
      if (mounted) await _load();
    } catch (e) {
      if (mounted) setState(() => _actionError = ApiFailure.message(e));
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _transition(String target, {String? note}) => _write(() async {
    await repo.send('/bookings/$id/status', {
      'status': target,
      'note': ?note,
    }, method: 'PUT');
  });

  Future<void> _cancel() async {
    final ok = await _confirm(
      context,
      'إلغاء الحجز',
      'هل تريد إلغاء هذا الحجز؟ لا يمكن التراجع.',
    );
    if (ok && mounted) await _transition('cancelled', note: 'إلغاء الحجز');
  }

  Future<void> _requestPin() => _write(() async {
    final result = await repo.send(
      '/bookings/$id/arrival-pin',
      {},
      method: 'POST',
    );
    if (mounted && result['pin'] is String) {
      setState(() {
        _pin = result['pin'] as String;
        _pinExpires = result['expiresAt']?.toString();
      });
    }
  });

  Future<void> _verifyPin() async {
    final value = pinCtrl.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(value)) {
      setState(() => _actionError = 'أدخل كود وصول من 6 أرقام');
      return;
    }
    if (_writing) return;
    setState(() {
      _writing = true;
      _actionError = null;
    });
    try {
      final result = await repo.send('/bookings/$id/pin', {
        'pin': value,
      }, method: 'POST');
      if (result['verified'] == false) {
        if (mounted) {
          setState(() {
            _actionError =
                'الكود غير صحيح. المحاولات المتبقية: ${result['remaining']}';
            _writing = false;
          });
        }
        return;
      }
      pinCtrl.clear();
      if (mounted) await _load();
    } catch (e) {
      if (mounted) setState(() => _actionError = ApiFailure.message(e));
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _sendMessage() async {
    final body = msg.text.trim();
    if (body.isEmpty || _writing) return;
    await _write(() async {
      final result = await repo.send('/bookings/$id/messages', {'body': body});
      if (mounted) {
        msg.clear();
        setState(() => _messages = records(result));
      }
    });
  }

  Future<void> _markRead() => _write(() async {
    await repo.send('/bookings/$id/messages/read', {}, method: 'PUT');
  });

  Future<void> _saveTracking() async {
    final la = double.tryParse(lat.text.trim());
    final lo = double.tryParse(lon.text.trim());
    final minutes = int.tryParse(eta.text.trim());
    if (la == null ||
        la < -90 ||
        la > 90 ||
        lo == null ||
        lo < -180 ||
        lo > 180) {
      setState(() => _actionError = 'أدخل إحداثيات صحيحة');
      return;
    }
    if (minutes == null || minutes < 0 || minutes > 600) {
      setState(() => _actionError = 'أدخل زمن وصول من 0 إلى 600 دقيقة');
      return;
    }
    await _write(() async {
      await repo.send('/bookings/$id/tracking', {
        'lat': la,
        'lon': lo,
        'etaMinutes': minutes,
      }, method: 'PUT');
    });
  }

  Future<void> _issueInvoice() async {
    if (_invoice == null) return;
    await _write(() async {
      await repo.send('/bookings/$id/invoice/issue', {});
    });
  }

  Future<void> _editLines() async {
    final invoice = _invoice;
    if (invoice == null) return;
    final existing = records(
      invoice,
      'lines',
    ).where((l) => l['type'] != 'inspection').toList();
    final lines = await showDialog<List<Json>>(
      context: context,
      builder: (_) => _LinesDialog(existing),
    );
    if (lines == null || !mounted) return;
    await _write(() async {
      await repo.send('/bookings/$id/invoice/lines', {
        'lines': lines,
      }, method: 'PUT');
    });
  }

  Future<void> _pay(String simulate) async {
    final invoice = _invoice;
    if (invoice == null) return;
    final scope = 'pay-${invoice['id']}-$simulate';
    await _write(() async {
      await repo.send('/invoices/${invoice['id']}/pay', {
        'simulate': simulate,
      }, key: _key(scope));
      _keys.remove(scope);
    });
  }

  Future<void> _claimWarranty() async {
    final invoice = _invoice;
    if (invoice == null) return;
    await _write(() async {
      await repo.send('/invoices/${invoice['id']}/warranty/claim', {});
    });
  }

  Future<void> _openDispute() async {
    final invoice = _invoice;
    if (invoice == null) return;
    final reason = await _promptText(
      context,
      'فتح نزاع',
      'سبب الاعتراض على الفاتورة',
    );
    if (reason == null || !mounted) return;
    await _write(() async {
      await repo.send('/invoices/${invoice['id']}/disputes', {
        'reason': reason,
      });
    });
  }

  Future<void> _review() async {
    final value = await showDialog<Json>(
      context: context,
      builder: (_) => const _ReviewDialog(),
    );
    if (value == null || !mounted) return;
    await _write(() async {
      await repo.send('/bookings/$id/review', value);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      flexibleSpace: const CustomPaint(painter: DottedHeaderPainter()),
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      title: const Text('تفاصيل الحجز', style: TextStyle(fontSize: 16)),
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: _busy || _writing ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        key: ValueKey(_booking?['version']),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null && _booking == null) ...[
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
              FilledButton(
                onPressed: _busy ? null : _load,
                child: const Text('إعادة المحاولة'),
              ),
            ],
            if (_booking != null) ..._body(_booking!),
          ],
        ),
      ),
    ),
  );

  List<Widget> _body(Json b) {
    final status = b['status'] as String? ?? '';
    final role = b['role'] as String? ?? '';
    final closed = status == 'completed' || status == 'cancelled';
    return [
      _box([
        Text(
          "${b['code']} • ${bookingStatusLabels[status] ?? status}",
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
        ),
        Text(
          "${urgencyLabels[b['urgency']] ?? b['urgency']} • ${paymentMethodLabels[b['paymentMethod']] ?? b['paymentMethod']}",
        ),
        Text('الفني: ${b['technicianName']} • العميل: ${b['customerName']}'),
        Text('الخدمة: ${_serviceName(b)}'),
        Text('العنوان: ${_address(b)}'),
        Text('المشكلة: ${b['problemDescription'] ?? ''}'),
        Text('رسوم المعاينة: ${b['inspectionFee']} ج.م'),
        if (b['note'] != null) Text('ملاحظة: ${b['note']}'),
        Text('أُنشئ: ${_when(b['created'])}'),
        if (b['completed'] != null) Text('اكتمل: ${_when(b['completed'])}'),
      ]),
      if (_actionError != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            _actionError!,
            style: const TextStyle(
              color: AppColors.danger,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      if (_writing) const LinearProgressIndicator(),
      _box([_title('الإجراءات'), ..._actions(b, role, status, closed)]),
      if (status == 'en_route') _trackingBox(b, role),
      _historyBox(b),
      _messagesBox(closed),
      if (_invoice != null) ..._invoiceWidgets(_invoice!, role),
      if (role == 'customer' && status == 'completed')
        _box([
          _title('تقييم الخدمة'),
          const Text('يمكنك تقييم مقدم الخدمة مرة واحدة بعد إكمال الحجز.'),
          Wrap(
            children: [
              FilledButton(
                onPressed: _writing ? null : _review,
                child: const Text('تقييم الخدمة'),
              ),
            ],
          ),
        ]),
    ];
  }

  String _serviceName(Json b) {
    final service = b['service'];
    if (service is Map && service['name'] != null) return '${service['name']}';
    return 'خدمة صيانة';
  }

  String _address(Json b) {
    final address = b['address'];
    if (address is Map) {
      return [
        address['label'],
        address['streetDetails'],
        address['building'],
      ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' — ');
    }
    return '';
  }

  List<Widget> _actions(Json b, String role, String status, bool closed) {
    final buttons = <Widget>[];
    void add(String label, VoidCallback? tap) => buttons.add(
      Padding(
        padding: const EdgeInsets.only(left: 6, bottom: 6),
        child: FilledButton(
          onPressed: _writing ? null : tap,
          child: Text(label),
        ),
      ),
    );
    if (role == 'customer') {
      if (['pending', 'confirmed', 'en_route'].contains(status)) {
        add('إلغاء الحجز', _cancel);
      }
      if (status == 'en_route') {
        add('طلب كود الوصول', _requestPin);
        if (_pin != null) {
          buttons.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWarm,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('كود الوصول لمرة واحدة'),
                    Text(
                      _pin!,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (_pinExpires != null)
                      Text('ينتهي: ${_when(_pinExpires)}'),
                    const Text(
                      'أعطِ الكود للفني عند الوصول. لا تشاركه قبل ذلك.',
                    ),
                  ],
                ),
              ),
            ),
          );
        }
      }
    } else if (role == 'technician') {
      if (status == 'pending') {
        add('قبول الحجز', () => _transition('confirmed', note: 'قبول الحجز'));
      }
      if (status == 'confirmed') {
        add('بدء التوجه', () => _transition('en_route'));
      }
      if (status == 'en_route') {
        buttons.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _field('كود وصول العميل', pinCtrl, maxLength: 6),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: _writing ? null : _verifyPin,
                  child: const Text('تحقق'),
                ),
              ],
            ),
          ),
        );
      }
      if (status == 'inspecting') {
        add('بدء الإصلاح', () => _transition('in_progress'));
      }
      if (status == 'in_progress') {
        add('إكمال العمل', () => _transition('completed'));
      }
      if (['pending', 'confirmed', 'en_route'].contains(status)) {
        add('إلغاء الحجز', _cancel);
      }
    }
    if (buttons.isEmpty) {
      return [
        Text(
          closed
              ? 'الحجز مغلق. يمكنك مراجعة التفاصيل والفواتير أدناه.'
              : 'لا توجد إجراءات متاحة الآن.',
        ),
      ];
    }
    return [Wrap(children: buttons)];
  }

  Widget _trackingBox(Json b, String role) {
    if (role == 'technician') {
      return _box([
        _title('موقع الفني والوصول'),
        Row(
          children: [
            Expanded(child: _field('خط العرض', lat)),
            const SizedBox(width: 6),
            Expanded(child: _field('خط الطول', lon)),
          ],
        ),
        _field('الوصول بالدقائق', eta, maxLength: 3),
        Wrap(
          children: [
            FilledButton(
              onPressed: _writing ? null : _saveTracking,
              child: const Text('تحديث الموقع'),
            ),
          ],
        ),
        if (_tracking != null)
          Text(
            "آخر إرسال: ${_tracking!['lat']} ، ${_tracking!['lon']} • ${_tracking!['etaMinutes']} دقيقة",
          ),
      ]);
    }
    return _box([
      _title('تتبع الفني'),
      if (_tracking == null) ...[
        const Text('لم يرسل الفني موقعه بعد.'),
        Wrap(
          children: [
            OutlinedButton(
              onPressed: _busy ? null : _load,
              child: const Text('تحديث الموقع'),
            ),
          ],
        ),
      ] else ...[
        Text(
          "موقع الفني: ${_tracking!['lat']} ، ${_tracking!['lon']}",
          textDirection: TextDirection.ltr,
        ),
        Text("الوصول المتوقع خلال ${_tracking!['etaMinutes']} دقيقة"),
        if (_tracking!['updated'] != null)
          Text('آخر تحديث: ${_when(_tracking!['updated'])}'),
      ],
    ]);
  }

  Widget _historyBox(Json b) {
    final history = records(b, 'history');
    return _box([
      _title('سجل الحالة'),
      for (final h in history)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.check_circle,
                color: AppColors.terracotta,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "${bookingStatusLabels[h['toStatus']] ?? h['toStatus']} • ${h['actor'] == 'customer' ? 'العميل' : 'الفني'} • ${_when(h['created'])}",
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (h['note'] != null) Text('${h['note']}'),
                  ],
                ),
              ),
            ],
          ),
        ),
    ]);
  }

  Widget _messagesBox(bool closed) => _box([
    _title('المحادثة (${_messages.length})'),
    if (_messages.isEmpty) const Text('لا توجد رسائل بعد.'),
    for (final m in _messages)
      Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: m['sender'] == _booking?['role']
              ? AppColors.infoSoft
              : AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${m['sender'] == 'customer' ? 'العميل' : 'الفني'} • ${_when(m['created'])}",
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
            Text('${m['body']}'),
          ],
        ),
      ),
    if ((_booking?['unread'] as num? ?? 0) > 0)
      Wrap(
        children: [
          OutlinedButton(
            onPressed: _writing ? null : _markRead,
            child: const Text('تحديد كمقروء'),
          ),
        ],
      ),
    if (!closed) ...[
      _field('رسالة', msg, maxLength: 1000),
      Wrap(
        children: [
          FilledButton.icon(
            onPressed: _writing ? null : _sendMessage,
            icon: const Icon(Icons.send),
            label: const Text('إرسال'),
          ),
        ],
      ),
    ],
  ]);

  List<Widget> _invoiceWidgets(Json inv, String role) {
    final statusLabel =
        invoiceStatusLabels[inv['paymentStatus']] ?? '${inv['paymentStatus']}';
    final lines = records(inv, 'lines');
    final payments = records(inv, 'payments');
    final warranty = inv['warranty'] is Json ? inv['warranty'] as Json : null;
    final dispute = inv['dispute'] is Json ? inv['dispute'] as Json : null;
    final isDraft = inv['paymentStatus'] == 'draft';
    final actions = <Widget>[];
    if (role == 'technician' && isDraft) {
      actions.addAll([
        OutlinedButton(
          onPressed: _writing ? null : _editLines,
          child: const Text('تعديل البنود'),
        ),
        FilledButton(
          onPressed: _writing ? null : _issueInvoice,
          child: const Text('إصدار الفاتورة'),
        ),
      ]);
    }
    if (role == 'customer' && inv['paymentStatus'] == 'unpaid') {
      actions.addAll([
        FilledButton(
          onPressed: _writing ? null : () => _pay('succeeded'),
          child: const Text('دفع محاكى'),
        ),
        OutlinedButton(
          onPressed: _writing ? null : () => _pay('declined'),
          child: const Text('محاكاة رفض الدفع'),
        ),
      ]);
    }
    if (role == 'customer' && inv['paymentStatus'] == 'paid') {
      if (warranty != null &&
          warranty['status'] == 'active' &&
          warranty['claimedAt'] == null) {
        actions.add(
          OutlinedButton(
            onPressed: _writing ? null : _claimWarranty,
            child: const Text('المطالبة بالضمان'),
          ),
        );
      }
      if (dispute == null) {
        actions.add(
          OutlinedButton(
            onPressed: _writing ? null : _openDispute,
            child: const Text('فتح نزاع'),
          ),
        );
      }
    }
    return [
      _box([
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              const Icon(Icons.receipt_long, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'الفاتورة ${inv['number']}',
                  style: AppTextStyles.h3.copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        const Divider(),
        Text('الحالة: $statusLabel'),
        if (isDraft)
          const Text('مسودة قابلة للتعديل. تُحسب المبالغ النهائية عند الإصدار.')
        else ...[
          Text(
            'المعاينة: ${inv['inspection']} • أجرة اليد: ${inv['labor']} • قطع الغيار: ${inv['parts']}',
          ),
          Text(
            'رسوم المنصة: ${inv['platformFee']} • الخصم: ${inv['discount']}',
          ),
          Text(
            'الإجمالي: ${inv['total']} ج.م',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
          if (inv['issued'] != null)
            Text('تاريخ الإصدار: ${_when(inv['issued'])}'),
        ],
        const SizedBox(height: 6),
        for (final l in lines)
          Text(
            "${lineTypeLabels[l['type']] ?? l['type']}: ${l['description']} • ${l['quantity']} × ${l['unitPrice']} = ${l['total']} ج.م",
          ),
        if (payments.isNotEmpty) ...[
          const Divider(),
          const Text(
            'المدفوعات (محاكاة):',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          for (final p in payments)
            Text(
              "${p['operation'] == 'refund'
                  ? 'استرداد'
                  : p['operation'] == 'zero_settlement'
                  ? 'تسوية صفرية'
                  : 'دفع'} • ${p['amount']} ج.م • ${p['result'] == 'succeeded' ? 'ناجح' : 'مرفوض'} • ${_when(p['created'])}",
            ),
        ],
        if (warranty != null) ...[
          const Divider(),
          Text(
            "الضمان: ${warrantyStatusLabels[warranty['status']] ?? warranty['status']} • ${warranty['code']}",
          ),
          if (warranty['expiresAt'] != null)
            Text('ينتهي: ${_when(warranty['expiresAt'])}'),
          if (warranty['claimedAt'] != null)
            Text('المطالبة: ${_when(warranty['claimedAt'])}'),
        ],
        if (dispute != null) ...[
          const Divider(),
          Text(
            "النزاع: ${disputeStatusLabels[dispute['status']] ?? dispute['status']} • ${dispute['reason']}",
          ),
          if (dispute['resolution'] != null)
            Text('القرار: ${dispute['resolution']}'),
        ],
        if (inv['paymentStatus'] == 'disputed')
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('الفاتورة قيد مراجعة النزاع من الإدارة.'),
          ),
        if (inv['paymentStatus'] == 'unpaid' || role == 'technician' && isDraft)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'المدفوعات تجريبية بالكامل ولا توجد أي عملية مالية حقيقية.',
            ),
          ),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: actions),
        ],
      ]),
    ];
  }
}

class _LinesDialog extends StatefulWidget {
  final List<Json> existing;
  const _LinesDialog(this.existing);
  @override
  State<_LinesDialog> createState() => _LinesDialogState();
}

class _LineRow {
  String type;
  final TextEditingController description, quantity, unitPrice;
  _LineRow(this.type, String d, String q, String p)
    : description = TextEditingController(text: d),
      quantity = TextEditingController(text: q),
      unitPrice = TextEditingController(text: p);
  void dispose() {
    description.dispose();
    quantity.dispose();
    unitPrice.dispose();
  }
}

class _LinesDialogState extends State<_LinesDialog> {
  final List<_LineRow> rows = [];
  String? error;

  @override
  void initState() {
    super.initState();
    for (final l in widget.existing) {
      rows.add(
        _LineRow(
          ['labor', 'parts', 'platform_fee'].contains(l['type'])
              ? '${l['type']}'
              : 'labor',
          '${l['description'] ?? ''}',
          '${l['quantity'] ?? '1'}',
          '${l['unitPrice'] ?? ''}',
        ),
      );
    }
    if (rows.isEmpty) rows.add(_LineRow('labor', '', '1', ''));
  }

  @override
  void dispose() {
    for (final r in rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _save() {
    final price = RegExp(r'^\d{1,8}(\.\d{1,2})?$');
    final result = <Json>[];
    for (final r in rows) {
      final d = r.description.text.trim();
      final q = r.quantity.text.trim();
      final u = r.unitPrice.text.trim();
      if (d.isEmpty && u.isEmpty) continue;
      if (d.isEmpty ||
          !price.hasMatch(q) ||
          !price.hasMatch(u) ||
          double.parse(q) <= 0) {
        setState(() => error = 'أكمل وصف وكمية وسعراً صحيحاً لكل بند');
        return;
      }
      result.add({
        'type': r.type,
        'description': d,
        'quantity': q,
        'unitPrice': u,
      });
    }
    if (result.length > 10) {
      setState(() => error = 'الحد الأقصى 10 بنود');
      return;
    }
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('بنود الفاتورة'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'رسوم المعاينة ثابتة ولا تُعدل. أضف أجرة اليد وقطع الغيار ورسوم المنصة.',
        ),
        for (var i = 0; i < rows.length; i++) ...[
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('type-$i-${rows[i].type}'),
                  isExpanded: true,
                  initialValue: rows[i].type,
                  decoration: const InputDecoration(labelText: 'النوع'),
                  items: [
                    for (final e in ['labor', 'parts', 'platform_fee'])
                      DropdownMenuItem(
                        value: e,
                        child: Text(lineTypeLabels[e]!),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => rows[i].type = v);
                  },
                ),
              ),
              IconButton(
                tooltip: 'حذف البند',
                onPressed: rows.length == 1
                    ? null
                    : () => setState(() => rows.removeAt(i).dispose()),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          _field('الوصف', rows[i].description, maxLength: 250),
          Row(
            children: [
              Expanded(child: _field('الكمية', rows[i].quantity, maxLength: 8)),
              const SizedBox(width: 6),
              Expanded(
                child: _field('سعر الوحدة', rows[i].unitPrice, maxLength: 11),
              ),
            ],
          ),
          const Divider(),
        ],
        if (rows.length < 10)
          OutlinedButton.icon(
            onPressed: () =>
                setState(() => rows.add(_LineRow('parts', '', '1', ''))),
            icon: const Icon(Icons.add),
            label: const Text('إضافة بند'),
          ),
        if (error != null)
          Text(error!, style: const TextStyle(color: AppColors.danger)),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(onPressed: _save, child: const Text('حفظ البنود')),
    ],
  );
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog();
  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final comment = TextEditingController();
  int rating = 5;
  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('تقييم مقدم الخدمة'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _select('التقييم', '$rating', {
          for (var i = 1; i <= 5; i++) '$i': '$i من 5',
        }, (v) => setState(() => rating = int.parse(v))),
        _field('تعليق (اختياري)', comment, maxLines: 3, maxLength: 1000),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () {
          final c = comment.text.trim();
          Navigator.pop(context, {
            'rating': rating,
            'comment': c.isEmpty ? null : c,
            'tags': <String>[],
          });
        },
        child: const Text('إرسال التقييم'),
      ),
    ],
  );
}
