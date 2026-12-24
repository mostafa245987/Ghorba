import 'board_page.dart' show reportButton;
import '../data/living.dart';
import 'living_page.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/session.dart';
import '../data/directory.dart';
import '../styles/global.dart';
import 'app_layout.dart';
import 'booking_request_screen.dart';

const labels = {
  'home': 'دليلك في المحافظة',
  'explore': 'استكشف',
  'map': 'الخريطة',
  'saved': 'المفضلة',
  'guide': 'دليل البداية',
  'mine': 'إدارة خدماتي',
  'moderation': 'مراجعة مقدمي الخدمات',
  'detail': 'التفاصيل',
  'approved': 'معتمد',
  'pending': 'قيد المراجعة',
  'rejected': 'مرفوض',
  'suspended': 'موقوف',
  'verified': 'مكان موثّق',
  'unverified': 'مكان غير موثّق',
  'available': 'متاح',
  'busy': 'مشغول',
  'offline': 'غير متاح',
  'place': 'أماكن',
  'provider': 'فنّيون',
  'name': 'الاسم',
  'rank': 'الأكثر صلة',
  'rating': 'التقييم',
};
Widget title(String s) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: Text(
    s,
    style: const TextStyle(
      color: AppColors.navy,
      fontWeight: FontWeight.w800,
      fontSize: 18,
    ),
  ),
);
Widget box(List<Widget> children) => Card(
  color: Colors.white,
  margin: const EdgeInsets.symmetric(vertical: 6),
  child: Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  ),
);
Widget choices(
  String selected,
  List<String> options,
  ValueChanged<String> select,
) => Wrap(
  spacing: 6,
  children: [
    for (final k in options)
      ChoiceChip(
        label: Text(labels[k]!),
        selected: k == selected,
        onSelected: (_) => select(k),
      ),
  ],
);
Widget select(
  String label,
  String value,
  List<Json> data,
  ValueChanged<String> update, {
  bool all = true,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: DropdownButtonFormField<String>(
      key: ValueKey((label, value)),
      decoration: InputDecoration(labelText: label),
      isExpanded: true,
      initialValue: data.any((x) => x['id'] == value)
          ? value
          : all
          ? ''
          : null,
      items: [
        if (all) const DropdownMenuItem(value: '', child: Text('الكل')),
        for (final e in data)
          DropdownMenuItem<String>(
            value: e['id'],
            child: Text(e['name'], overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => update(v!),
    ),
  );
}

Widget input(
  String label,
  String initial,
  ValueChanged<String> set, {
  Key? key,
  ValueChanged<String>? submit,
}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: TextFormField(
    key: key,
    initialValue: initial,
    onChanged: set,
    onFieldSubmitted: submit,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
  ),
);

class DirectoryPage extends StatefulWidget {
  final String tab;
  const DirectoryPage(this.tab, {super.key});
  @override
  State<DirectoryPage> createState() => _DirectoryPageState();
}

class _DirectoryPageState extends State<DirectoryPage> {
  late DirectoryController m;
  bool ready = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!ready) {
      ready = true;
      m = DirectoryController(DirectoryRepository(SessionScope.of(context)))
        ..open(widget.tab);
    }
  }

  @override
  void dispose() {
    m.dispose();
    super.dispose();
  }

  void open(String v) => m.open(v);
  void reload() => open(m.view);
  void back() {
    if (m.view == 'detail') {
      m.view = m.parent;
      m.load();
    } else {
      open(widget.tab);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: m,
    builder: (context, _) {
      final sub = m.view != widget.tab;
      return PopScope(
        canPop: !sub,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && !m.writing) back();
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            leading: sub
                ? IconButton(
                    onPressed: m.writing ? null : back,
                    icon: const Icon(Icons.arrow_back),
                  )
                : null,
            title: Text(
              labels[m.view]!,
              style: const TextStyle(fontSize: 17),
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                onPressed: m.busy ? null : () => m.load(),
                icon: const Icon(Icons.refresh),
              ),
            ],
            backgroundColor: AppColors.navy,
            foregroundColor: Colors.white,
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              key: ValueKey((m.view, m.offset)),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (m.busy)
                    const LinearProgressIndicator()
                  else if (m.error != null) ...[
                    Text(m.error!),
                    FilledButton(
                      onPressed: () => m.load(),
                      child: const Text('إعادة التحميل'),
                    ),
                    if (m.centers.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          m.locate(m.gov);
                          m.radius = '5000';
                          m.category = m.kind = m.query = m.availability =
                              m.minRating = '';
                          open(widget.tab);
                        },
                        child: const Text('مسح المرشحات'),
                      ),
                  ] else
                    ...content(),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  List<Widget> content() {
    final r = m.result;
    if (m.view == 'mine') return [ListingEditor(m)];
    if (m.view == 'detail') return [tile(r, true)];
    final items = records(r);
    if (m.view == 'moderation') {
      return [
        if (items.isEmpty) const Text('لا توجد طلبات'),
        for (final x in items)
          box([
            title(x['name']),
            Text(x['description']),
            Text("${labels[x['status']]} • ${x['fee']} ج.م"),
            Text("${x['lat']} ، ${x['lon']}"),
            for (final s in records(x, 'services'))
              Text("${s['name']} • ${s['price']} ج.م"),
            if (x['reason'] != null) Text(x['reason']),
            Wrap(
              children: [
                for (final k in ['approved', 'rejected', 'suspended'])
                  if (x['status'] != k)
                    TextButton(
                      onPressed: () => decide(x, k),
                      child: Text(
                        {
                          'approved': 'اعتماد',
                          'rejected': 'رفض',
                          'suspended': 'إيقاف',
                        }[k]!,
                      ),
                    ),
              ],
            ),
          ]),
        paging(),
      ];
    }
    return [
      if (m.view == 'home') ...[
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "أهلاً ${m.profile['fullName']}",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => open('explore'),
                icon: const Icon(Icons.search),
                label: const Text('ابحث في الدليل'),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final v in [
              'guide',
              'saved',
              if (m.profile['role'] == 'provider') 'mine',
              if (m.profile['role'] == 'admin') 'moderation',
            ])
              OutlinedButton(onPressed: () => open(v), child: Text(labels[v]!)),
            if (m.profile['role'] == 'user')
              for (final section in livingNames.entries)
                OutlinedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LivingPage(
                        LivingRepository(m.repo.session),
                        section.key,
                      ),
                    ),
                  ),
                  child: Text(section.value),
                ),
          ],
        ),
      ],
      select('المحافظة', m.gov, m.centers, (v) {
        m.locate(v);
        reload();
      }, all: false),
      if (m.view == 'home') ...[
        Wrap(
          spacing: 6,
          children: [
            for (final c in m.categories)
              ActionChip(
                label: Text(c['name']),
                onPressed: () {
                  m.category = c['id'];
                  m.kind = m.query = m.availability = m.minRating = '';
                  open('explore');
                },
              ),
          ],
        ),
        title('أماكن وخدمات مقترحة'),
      ],
      if (m.view == 'guide') ...[
        title('خطوات الاستقرار'),
        if (items.isEmpty) const Text('لا توجد خطوات حالياً'),
        for (final x in items)
          box([
            title(x['name']),
            Text(x['description']),
            FilledButton.tonal(
              onPressed: () =>
                  m.save("guide/${x['id']}", {'done': !flag(x['done'])}),
              child: Text(flag(x['done']) ? 'تم الإنجاز ✓' : 'تحديد كمكتمل'),
            ),
          ]),
        title('نصائح محلية'),
        if (records(r, 'tips').isEmpty) const Text('لا توجد نصائح حالياً'),
        for (final tip in records(r, 'tips'))
          box([
            title(tip['name']),
            Text(tip['description']),
            Text(tip['author']),
          ]),
        for (final c in records(r, 'contacts'))
          box([Text(c['name']), SelectableText(c['phone'])]),
      ] else ...[
        if (m.map || m.view == 'explore') ...[...directoryControls(m, reload)],
        if (m.map) ...[
          const Text('خريطة إحداثيات بلا خرائط شوارع • الشمال لأعلى'),
          Text('المركز ${m.lat} ، ${m.lon} • ${m.radius} م'),
          MarkerMap(
            items,
            double.parse(m.lat),
            double.parse(m.lon),
            double.parse(m.radius),
            m.detail,
          ),
        ],
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('لا توجد نتائج'),
          ),
        for (final x in items) tile(x, false),
        paging(),
      ],
    ];
  }

  Widget paging() => Wrap(
    children: [
      if (m.offset > 0)
        TextButton(
          onPressed: () => m.open(m.view, start: m.offset - 20),
          child: const Text('السابق'),
        ),
      if (m.result['next'] != null)
        TextButton(
          onPressed: () => m.open(m.view, start: m.result['next']),
          child: const Text('التالي'),
        ),
    ],
  );
  Widget tile(Json x, bool detail) {
    final saved = flag(x['saved']);
    return box([
      Text(
        "${x['category']} • ${x['neighborhood']}",
        style: const TextStyle(color: AppColors.terracotta),
      ),
      title(x['name']),
      Text(
        [
          labels[x['status']],
          labels[x['availability']],
          if (x['reviews'] > 0) "★ ${x['rating']}",
          if (x['distance'] != null) "${x['distance'].round()} م",
        ].whereType<String>().join(' • '),
      ),
      if (detail) ...[
        Text(x['description']),
        Text("${x['lat']} ، ${x['lon']}"),
        if (x['hours'] != null) Text(x['hours']),
        if (x['fee'] != null) Text("رسوم المعاينة ${x['fee']} ج.م"),
        if (x['services'] != null)
          for (final s in records(x, 'services'))
            Text("${s['name']} • ${s['price']} ج.م"),
      ],
      Wrap(
        children: [
          if (detail && x['kind'] == 'provider' && m.profile['role'] == 'user')
            FilledButton(
              key: ValueKey("book-${x['id']}"),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BookingRequestScreen(
                    providerId: '${x['id']}',
                    providerName: '${x['name']}',
                  ),
                ),
              ),
              child: const Text('طلب معاينة / حجز موعد'),
            ),
          if (detail) reportButton(context, x['kind'], x['id']),
          if (!detail)
            TextButton(
              onPressed: () => m.detail(x),
              child: const Text('التفاصيل'),
            ),
          TextButton.icon(
            onPressed: () =>
                m.save("saved/${x['kind']}/${x['id']}", {'saved': !saved}),
            icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
            label: Text(saved ? 'إزالة من المفضلة' : 'حفظ بالمفضلة'),
          ),
        ],
      ),
    ]);
  }

  Future<void> decide(Json x, String status) async {
    String reason = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(labels[status]!),
        content: input('سبب القرار', '', (s) => reason = s),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (reason.trim().isNotEmpty) Navigator.pop(ctx, true);
            },
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (mounted && ok == true) {
      await m.save("moderation/${x['id']}", {
        'status': status,
        'revision': x['revision'],
        'version': x['version'],
        'reason': reason,
      });
    }
  }
}

class MarkerMap extends StatelessWidget {
  final List<Json> items;
  final double lat, lon, radius;
  final ValueChanged<Json> onTap;
  const MarkerMap(
    this.items,
    this.lat,
    this.lon,
    this.radius,
    this.onTap, {
    super.key,
  });
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: ColoredBox(
      color: AppColors.surfaceMuted,
      child: LayoutBuilder(
        builder: (context, c) {
          final half = c.maxWidth / 2;
          final scale = (half - 24) * 111195 / radius;
          return InteractiveViewer(
            maxScale: 8,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Positioned.fill(child: CustomPaint(painter: _Grid())),
                const Icon(Icons.add, color: AppColors.navy),
                for (final x in items)
                  Positioned(
                    left:
                        half -
                        24 +
                        (x['lon'] - lon) *
                            math.cos(lat * math.pi / 180) *
                            scale,
                    top: half - 24 - (x['lat'] - lat) * scale,
                    child: IconButton(
                      key: ValueKey("${x['kind']}-${x['id']}"),
                      tooltip: x['name'],
                      onPressed: () => onTap(x),
                      icon: Icon(
                        x['kind'] == 'place'
                            ? Icons.location_on
                            : Icons.handyman,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _Grid extends CustomPainter {
  const _Grid();
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke;
    for (int i = 1; i < 8; i++) {
      final v = s.width * i / 8;
      canvas.drawLine(Offset(v, 0), Offset(v, s.height), p);
      canvas.drawLine(Offset(0, v), Offset(s.width, v), p);
    }
    canvas.drawCircle(
      s.center(Offset.zero),
      s.width / 2 - 24,
      p..color = AppColors.gold,
    );
  }

  @override
  bool shouldRepaint(_Grid oldDelegate) => false;
}

class ListingEditor extends StatefulWidget {
  final DirectoryController model;
  const ListingEditor(this.model, {super.key});
  @override
  State<ListingEditor> createState() => _ListingEditorState();
}

class _ListingEditorState extends State<ListingEditor> {
  DirectoryController get m => widget.model;
  late final Json p = m.result['item'] ?? {};
  late final options = m.categories
      .where((c) => c['kind'] == 'provider_service')
      .toList();
  late String gov = p['governorateId'] ?? m.gov,
      district = p['neighborhoodId'] ?? '',
      category = p['categoryId'] ?? options.first['id'],
      availability = p['availability'] ?? 'offline',
      description = p['description'] ?? '',
      fee = p['fee'] ?? '',
      lat = (p['lat'] ?? m.center['lat']).toString(),
      lon = (p['lon'] ?? m.center['lon']).toString();
  late final List<Json> services = [
    if (p.isNotEmpty)
      for (final s in records(p, 'services'))
        {'id': s['id'], 'name': s['name'], 'price': s['price']},
  ];
  String? error;
  int ticket = 0;
  bool pending = false;
  Future<void> change(String id) async {
    final t = ++ticket;
    setState(() {
      gov = id;
      district = '';
      pending = true;
      error = null;
      m.districts = [];
    });
    try {
      final ns = await m.repo.get('/governorates/$id/neighborhoods');
      if (mounted && t == ticket) {
        setState(() {
          pending = false;
          m.districts = records(ns);
        });
      }
    } catch (e) {
      if (mounted && t == ticket) {
        setState(() {
          pending = false;
          error = ApiFailure.message(e);
        });
      }
    }
  }

  void save() {
    final a = double.tryParse(lat), b = double.tryParse(lon);
    bool money(String s) => RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(s);
    if (district.isEmpty ||
        description.trim().isEmpty ||
        !money(fee) ||
        a == null ||
        b == null ||
        !a.isFinite ||
        !b.isFinite ||
        a.abs() > 90 ||
        b.abs() > 180 ||
        services.any((x) => x['name'].trim().isEmpty || !money(x['price']))) {
      setState(() => error = 'راجع الحي والوصف والإحداثيات والأسعار');
      return;
    }
    m.save('mine', {
      'version': p['version'],
      'categoryId': category,
      'governorateId': gov,
      'neighborhoodId': district,
      'lat': a,
      'lon': b,
      'fee': fee,
      'description': description,
      'availability': availability,
      'services': services,
    });
  }

  @override
  Widget build(BuildContext context) => options.isEmpty
      ? const Text('لا توجد تصنيفات')
      : box([
          title(p.isEmpty ? 'إنشاء ملف الخدمة' : labels[p['status']]!),
          if (p['reason'] != null) Text(p['reason']),
          if (p['status'] == 'approved')
            choices(availability, [
              'available',
              'busy',
              'offline',
            ], (v) => setState(() => availability = v)),
          select(
            'نوع الخدمة',
            category,
            options,
            (v) => category = v,
            all: false,
          ),
          select('المحافظة', gov, m.centers, change, all: false),
          if (pending)
            const LinearProgressIndicator()
          else
            select(
              'الحي',
              district,
              m.districts,
              (v) => district = v,
              all: false,
            ),
          input('نبذة عامة', description, (v) => description = v),
          input('المعاينة بالجنيه', fee, (v) => fee = v),
          const Text('ضع إحداثيات موقع العمل العام فقط. لا تدخل عنوان منزلك.'),
          input('خط العرض', lat, (v) => lat = v),
          input('خط الطول', lon, (v) => lon = v),
          for (final s in services)
            Column(
              key: ObjectKey(s),
              children: [
                input('اسم الخدمة', s['name'], (v) => s['name'] = v),
                input('السعر بالجنيه', s['price'], (v) => s['price'] = v),
                TextButton(
                  onPressed: () => setState(() => services.remove(s)),
                  child: const Text('إيقاف الخدمة'),
                ),
              ],
            ),
          if (services.length < 20)
            TextButton(
              onPressed: () =>
                  setState(() => services.add({'name': '', 'price': ''})),
              child: const Text('إضافة خدمة'),
            ),
          if (error != null)
            Text(error!, style: const TextStyle(color: AppColors.danger)),
          FilledButton(
            onPressed: pending ? null : save,
            child: const Text('حفظ الملف'),
          ),
        ]);
}

List<Widget> directoryControls(DirectoryController m, VoidCallback reload) => [
  input(
    'ابحث بالاسم أو الخدمة',
    m.query,
    (v) => m.query = v.trim(),
    submit: (_) => reload(),
  ),
  FilledButton.icon(
    onPressed: reload,
    icon: const Icon(Icons.search),
    label: const Text('بحث'),
  ),
  if (m.minRating.isNotEmpty)
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: InputChip(
        label: Text('التقييم ${m.minRating} فأكثر'),
        deleteButtonTooltipMessage: 'مسح التقييم',
        onDeleted: () {
          m.minRating = '';
          reload();
        },
      ),
    ),
  ExpansionTile(
    title: const Text('تصفية النتائج'),
    children: [
      const Text('الحد الأدنى للتقييم'),
      Wrap(
        spacing: 6,
        children: [
          for (final rating in ['1', '2', '3', '4', '5'])
            ChoiceChip(
              label: Text(
                '$rating ★',
                semanticsLabel: 'التقييم $rating من 5 فأكثر',
              ),
              selected: m.minRating == rating,
              onSelected: (selected) {
                m.minRating = selected ? rating : '';
                reload();
              },
            ),
        ],
      ),
      select('الحي', m.district, m.districts, (v) {
        m.district = v;
        reload();
      }),
      select('التصنيف', m.category, m.categories, (v) {
        m.category = v;
        reload();
      }),
      choices(m.kind, ['place', 'provider'], (v) {
        m.kind = v == m.kind ? '' : v;
        reload();
      }),
      choices(m.availability, ['available', 'busy', 'offline'], (v) {
        m.availability = v == m.availability ? '' : v;
        reload();
      }),
      if (!m.map)
        choices(m.sort, ['rank', 'rating', 'name'], (v) {
          m.sort = v;
          reload();
        }),
      if (m.map) ...[
        input('خط العرض', m.lat, (v) => m.lat = v),
        input('خط الطول', m.lon, (v) => m.lon = v),
        input('النطاق بالمتر حتى 50000', m.radius, (v) => m.radius = v),
        FilledButton(onPressed: reload, child: const Text('تحديث النطاق')),
      ],
    ],
  ),
];
Widget filterPanel(DirectoryController m) => ExpansionTile(
  title: const Text('البحث والتصفية'),
  leading: const Icon(Icons.tune),
  children: [
    select('المحافظة', m.gov, m.centers, (v) {
      m.locate(v);
      m.open(m.view);
    }, all: false),
    ...directoryControls(m, () => m.open(m.view)),
  ],
);
Widget directoryPages(DirectoryController m) => Wrap(
  children: [
    if (m.offset > 0)
      TextButton(
        onPressed: () => m.open(m.view, start: (m.offset - 20).clamp(0, 5000)),
        child: const Text('السابق'),
      ),
    if (m.result['next'] != null)
      TextButton(
        onPressed: () => m.open(m.view, start: m.result['next']),
        child: const Text('التالي'),
      ),
  ],
);
