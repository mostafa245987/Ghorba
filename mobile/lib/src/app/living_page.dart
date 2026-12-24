import 'board_page.dart' show reportButton;

import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/session.dart';
import '../data/account.dart';
import '../data/directory.dart';
import '../data/living.dart';
import '../styles/global.dart';
import 'directory_page.dart' show title, box, input, select;

const livingNames = {
  'housing': 'السكن',
  'roommates': 'زملاء السكن',
  'expenses': 'المصروفات',
};
const types = {
  'apartment': 'شقة',
  'studio': 'استوديو',
  'room': 'غرفة',
  'shared_room': 'غرفة مشتركة',
  'house': 'منزل',
};
const furnishings = {
  'unfurnished': 'بدون فرش',
  'partial': 'نصف مفروش',
  'furnished': 'مفروش',
};
const states = {
  'draft': 'مسودة',
  'published': 'منشور',
  'rented': 'تم التأجير',
  'archived': 'مؤرشف',
  'hidden': 'محجوب إدارياً',
};
const privacy = {
  'private': 'خاص',
  'visible': 'متاح للمطابقة',
  'paused': 'متوقف',
};
List<Json> options(Map<String, String> entries) => [
  for (final e in entries.entries) {'id': e.key, 'name': e.value},
];
AppBar bar(String name) => AppBar(
  title: Text(name, overflow: TextOverflow.ellipsis),
  backgroundColor: AppColors.navy,
  foregroundColor: Colors.white,
);
String rent(Json x) => "${x['minimum']} – ${x['maximum']} ج.م";
Widget homeInfo(Json x) => box([
  title(x['title']),
  Text("${x['governorate']} • ${x['neighborhood']}"),
  Text("${types[x['propertyType']]} • ${furnishings[x['furnishing']]}"),
  Text("${x['rent']} ج.م شهرياً"),
  Text("من ${x['availableFrom']} إلى ${x['availableUntil'] ?? 'أجل مفتوح'}"),
  if (x['distanceKm'] != null)
    Text("مركز الحي يبعد حوالي ${x['distanceKm']} كم"),
]);

class LivingPage extends StatefulWidget {
  final LivingRepository repo;
  final String section;
  const LivingPage(this.repo, this.section, {super.key});
  @override
  State<LivingPage> createState() => _LivingPageState();
}

class _LivingPageState extends State<LivingPage> {
  late final m = LivingController(widget.repo, widget.section);
  @override
  void initState() {
    super.initState();
    m.load();
  }

  @override
  void dispose() {
    m.dispose();
    super.dispose();
  }

  Future<void> edit([Json? value]) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => LivingForm(m, widget.section, value)),
    );
    if (!mounted || result == null) return;
    if (widget.section == 'expenses') m.month = result;
    await m.open(m.view);
  }

  Future<void> confirm(String label, Future<void> Function() execute) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(label),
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
    if (mounted && yes == true) await execute();
  }

  Future<void> details(Json item) async {
    final path = "housing/${item['id']}";
    Future<Json> fetch() => widget.repo.read('living/$path');
    var future = fetch();
    final choice = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          content: FutureBuilder<Json>(
            future: future,
            builder: (_, s) {
              if (s.hasError) {
                return Column(
                  children: [
                    Text(ApiFailure.message(s.error)),
                    TextButton(
                      onPressed: () => update(() => future = fetch()),
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                );
              }
              if (!s.hasData) return const LinearProgressIndicator();
              final x = s.data!;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  homeInfo(x),
                  reportButton(context, 'housing', x['id']),
                  const Text('يظهر الحي فقط لحماية الخصوصية'),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, !x['saved']),
                    child: Text(
                      x['saved'] ? 'إزالة من المحفوظات' : 'حفظ السكن',
                    ),
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('رجوع'),
            ),
          ],
        ),
      ),
    );
    if (mounted && choice != null) {
      await m.mutate('$path/saved', {'saved': choice});
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: bar(livingNames[widget.section]!),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: m,
        builder: (context, _) => SingleChildScrollView(
          key: ValueKey((m.view, m.offset, m.month)),
          padding: const EdgeInsets.all(14),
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
                TextButton(
                  onPressed: () {
                    m.filters.clear();
                    m.open(widget.section);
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
  List<Widget> content() {
    final items = records(m.data);
    return [
      if (widget.section == 'housing')
        ...housing(items)
      else if (widget.section == 'roommates')
        ...roommates(items)
      else
        ...expenses(items),
      if (items.isEmpty)
        const Padding(
          padding: EdgeInsets.all(14),
          child: Text('لا توجد نتائج'),
        ),
      Wrap(
        children: [
          if (m.offset > 0)
            TextButton(
              onPressed: () => m.open(m.view, start: m.offset - 20),
              child: const Text('السابق'),
            ),
          if (m.data['next'] != null)
            TextButton(
              onPressed: () => m.open(m.view, start: m.data['next']),
              child: const Text('التالي'),
            ),
          TextButton.icon(
            onPressed: () => m.load(),
            icon: const Icon(Icons.refresh),
            label: const Text('تحديث'),
          ),
        ],
      ),
    ];
  }

  List<Widget> housing(List<Json> items) {
    final f = m.filters;
    void reset() {
      f.clear();
      m.open('housing');
    }

    return [
      Wrap(
        spacing: 6,
        children: [
          for (final v in {
            'housing': 'تصفح',
            'mine': 'إعلاناتي',
            'saved': 'المحفوظات',
          }.entries)
            ChoiceChip(
              label: Text(v.value),
              selected: m.view == v.key,
              onSelected: (_) => m.open(v.key),
            ),
        ],
      ),
      if (m.view == 'mine')
        FilledButton(onPressed: () => edit(), child: const Text('إضافة سكن'))
      else
        select('المحافظة', m.gov, m.centers, (id) {
          m.gov = id;
          f.clear();
          m.open(m.view);
        }, all: false),
      if (m.view == 'housing') ...[
        input(
          'ابحث بعنوان الإعلان',
          f['q'] ?? '',
          (v) => f['q'] = v.trim(),
          submit: (_) => m.open('housing'),
        ),
        ExpansionTile(
          title: const Text('تصفية السكن'),
          children: [
            select(
              'الحي',
              f['neighborhoodId'] ?? '',
              m.districts,
              (v) => f['neighborhoodId'] = v,
            ),
            select(
              'نوع السكن',
              f['propertyType'] ?? '',
              options(types),
              (v) => f['propertyType'] = v,
            ),
            select(
              'الفرش',
              f['furnishing'] ?? '',
              options(furnishings),
              (v) => f['furnishing'] = v,
            ),
            input(
              'أقل إيجار',
              f['minRent'] ?? '',
              (v) => f['minRent'] = v.trim(),
            ),
            input(
              'أعلى إيجار',
              f['maxRent'] ?? '',
              (v) => f['maxRent'] = v.trim(),
            ),
            input(
              'تاريخ التوفر YYYY-MM-DD',
              f['on'] ?? '',
              (v) => f['on'] = v.trim(),
            ),
            select(
              'الترتيب',
              f['sort'] ?? 'recent',
              options({
                'recent': 'الأحدث',
                'rent': 'الأقل إيجاراً',
                'distance': 'الأقرب لمركز المحافظة',
              }),
              (v) => setState(() => f['sort'] = v),
              all: false,
            ),
            if (f['sort'] == 'distance')
              input(
                'النطاق ١–١٠٠ كم',
                f['radiusKm'] ?? '50',
                (v) => f['radiusKm'] = v.trim(),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            FilledButton(
              onPressed: () => m.open('housing'),
              child: const Text('بحث'),
            ),
            TextButton(onPressed: reset, child: const Text('مسح المرشحات')),
          ],
        ),
      ],
      for (final x in items) ...[
        homeInfo(x),
        if (m.view == 'mine') ...[
          Text(states[x['status']]!),
          Text("خاص • ${x['address']}"),
          Text(x['description']),
          if (!['archived', 'hidden'].contains(x['status']))
            Wrap(
              children: [
                TextButton(
                  onPressed: () => edit(x),
                  child: const Text('تعديل'),
                ),
                for (final e in {
                  'published': 'نشر',
                  'draft': 'إخفاء',
                  'rented': 'تم التأجير',
                  'archived': 'أرشفة نهائية',
                }.entries)
                  if (x['status'] != e.key)
                    TextButton(
                      onPressed: () {
                        Future<void> apply() => m.mutate(
                          "housing/${x['id']}/status",
                          {'status': e.key, 'version': x['version']},
                        );
                        if (e.key == 'archived') {
                          confirm(e.value, apply);
                        } else {
                          apply();
                        }
                      },
                      child: Text(e.value),
                    ),
              ],
            ),
        ] else
          Wrap(
            children: [
              TextButton(
                onPressed: () => details(x),
                child: const Text('التفاصيل'),
              ),
              TextButton.icon(
                onPressed: () => m.mutate("housing/${x['id']}/saved", {
                  'saved': !x['saved'],
                }),
                icon: Icon(x['saved'] ? Icons.favorite : Icons.favorite_border),
                label: Text(x['saved'] ? 'إزالة' : 'حفظ'),
              ),
            ],
          ),
        const Divider(),
      ],
    ];
  }

  List<Widget> roommates(List<Json> items) {
    final p = m.profile;
    return [
      if (p != null)
        box([
          title(privacy[p['visibility']]!),
          Text(rent(p)),
          Text("موعد الانتقال ${p['moveIn']}"),
        ]),
      FilledButton(
        onPressed: () => edit(p),
        child: Text(p == null ? 'إنشاء ملفي' : 'تعديل ملفي'),
      ),
      const Text(
        'تظهر النتائج عند تفعيل المطابقة فقط. نشترط نفس المحافظة وتقاطع الميزانية وتوافق الهدوء وكل الصفات المطلوبة من الطرفين. نرتّب حسب الحي ثم قرب موعد الانتقال.',
      ),
      title('زملاء متوافقون'),
      for (final x in items)
        box([
          title(x['neighborhood']),
          Text('ميزانية مشتركة • ${rent(x)}'),
          Text("الهدوء ${x['quiet']} من 5"),
          Text("الانتقال ${x['moveIn']}"),
          Text((x['traits'] as List).join(' • ')),
        ]),
    ];
  }

  List<Widget> expenses(List<Json> items) {
    void shift(int delta) {
      final d = DateTime.parse('${m.month}-01');
      m.month = isoDay(DateTime(d.year, d.month + delta)).substring(0, 7);
      m.open('expenses');
    }

    return [
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          IconButton(
            tooltip: 'الشهر السابق',
            onPressed: () => shift(-1),
            icon: const Icon(Icons.arrow_forward),
          ),
          title(m.month),
          IconButton(
            tooltip: 'الشهر التالي',
            onPressed: () => shift(1),
            icon: const Icon(Icons.arrow_back),
          ),
        ],
      ),
      box([
        title("الإجمالي ${m.data['total']} ج.م"),
        for (final c in records(m.data, 'categories'))
          Text("${c['name']} • ${c['total']} ج.م"),
      ]),
      FilledButton(onPressed: () => edit(), child: const Text('إضافة مصروف')),
      for (final x in items)
        box([
          title("${x['category']} • ${x['amount']} ج.م"),
          Text(x['expenseDate']),
          if (x['notes'] != null) Text(x['notes']),
          Wrap(
            children: [
              TextButton(onPressed: () => edit(x), child: const Text('تعديل')),
              TextButton(
                onPressed: () => confirm(
                  'حذف المصروف؟',
                  () => m.mutate("expenses/${x['id']}", {
                    'version': x['version'],
                  }, method: 'DELETE'),
                ),
                child: const Text('حذف'),
              ),
            ],
          ),
        ]),
    ];
  }
}

class LivingForm extends StatefulWidget {
  final LivingController model;
  final String section;
  final Json? initial;
  const LivingForm(this.model, this.section, this.initial, {super.key});
  @override
  State<LivingForm> createState() => _LivingFormState();
}

class _LivingFormState extends State<LivingForm> {
  LivingController get m => widget.model;
  bool get home => widget.section == 'housing';
  bool get peer => widget.section == 'roommates';
  bool get expense => widget.section == 'expenses';
  late final x = widget.initial ?? {};
  late final b = <String, dynamic>{
    if (!expense) ...{
      'governorateId': x['governorateId'] ?? m.gov,
      'neighborhoodId': x['neighborhoodId'] ?? '',
    },
    if (x.isNotEmpty || peer) 'version': x['version'],
    if (home) ...{
      'propertyType': x['propertyType'] ?? 'apartment',
      'furnishing': x['furnishing'] ?? 'unfurnished',
      'availableFrom': x['availableFrom'] ?? today,
      'availableUntil': x['availableUntil'],
      for (final k in ['title', 'address', 'description', 'rent'])
        k: x[k] ?? '',
    },
    if (peer) ...{
      'visibility': x['visibility'] ?? 'private',
      'moveIn': x['moveIn'] ?? today,
      'minimum': x['minimum'] ?? '0.00',
      'maximum': x['maximum'] ?? '',
      'quiet': x['quiet'] ?? 3,
      'quietMin': x['quietMin'] ?? 1,
      'quietMax': x['quietMax'] ?? 5,
      for (final k in ['self', 'preferred']) k: List<String>.from(x[k] ?? []),
    },
    if (expense) ...{
      'categoryId':
          x['categoryId'] ??
          (m.categories.isEmpty ? '' : m.categories.first['id']),
      'amount': x['amount'] ?? '',
      'expenseDate':
          x['expenseDate'] ??
          (today.startsWith(m.month) ? today : '${m.month}-01'),
      'notes': x['notes'],
    },
  };
  int ticket = 0;
  bool busy = false, loading = false;
  String? error;
  List<Json> ns = [];
  String key = AccountRepository.newKey();
  String? previous;
  @override
  void initState() {
    super.initState();
    if (!expense) {
      loadDistricts(b['governorateId']);
    }
  }

  Future<void> loadDistricts(String gov) async {
    final generation = ++ticket;
    setState(() {
      loading = true;
      error = null;
      ns = [];
      b['governorateId'] = gov;
    });
    try {
      final list = await m.repo.districts(gov);
      if (!mounted || ticket != generation) return;
      setState(() {
        loading = false;
        ns = list;
        if (!ns.any((n) => n['id'] == b['neighborhoodId'])) {
          b['neighborhoodId'] = ns.length == 1 ? ns.first['id'] : '';
        }
      });
    } catch (e) {
      if (mounted && ticket == generation) {
        setState(() {
          error = ApiFailure.message(e);
          loading = false;
        });
      }
    }
  }

  bool day(String v) {
    final date = DateTime.tryParse(v);
    return date != null && isoDay(date) == v;
  }

  Future<void> submit() async {
    if (busy || loading) return;
    final price = RegExp(r'^\d{1,8}(\.\d{1,2})?$');
    bool amount(String s) => price.hasMatch(s) && double.parse(s) > 0;
    if ((!expense && b['neighborhoodId'] == '') ||
        (home &&
            (!amount(b['rent']) ||
                b['title'] == '' ||
                b['address'] == '' ||
                b['description'] == '' ||
                !day(b['availableFrom']) ||
                (b['availableUntil'] != null &&
                    (!day(b['availableUntil']) ||
                        b['availableUntil'].compareTo(b['availableFrom']) <
                            0)))) ||
        (peer &&
            (!price.hasMatch(b['minimum']) ||
                !amount(b['maximum']) ||
                double.parse(b['minimum']) > double.parse(b['maximum']) ||
                b['quietMin'] > b['quietMax'] ||
                !day(b['moveIn']))) ||
        (expense &&
            (!amount(b['amount']) ||
                !day(b['expenseDate']) ||
                b['categoryId'] == ''))) {
      setState(() => error = 'راجع الحقول المطلوبة والمبالغ والتواريخ');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final create = x.isEmpty && !peer;
    final payload = jsonEncode(b);
    if (payload != previous) {
      key = AccountRepository.newKey();
      previous = payload;
    }
    try {
      final path = peer
          ? 'roommates/me'
          : create
          ? widget.section
          : "${widget.section}/${x['id']}";
      await m.repo.write(
        path,
        b,
        method: create ? 'POST' : 'PUT',
        key: create ? key : null,
      );
      if (mounted) {
        Navigator.pop(
          context,
          expense ? b['expenseDate'].substring(0, 7) : 'saved',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = ApiFailure.message(e);
        });
      }
    }
  }

  Widget field(String k, String label, {bool optional = false}) => input(
    label,
    b[k] ?? '',
    (s) => b[k] = optional && s.trim().isEmpty ? null : s.trim(),
  );
  Widget choice(String k, String label, Map<String, String> values) =>
      select(label, b[k], options(values), (s) => b[k] = s, all: false);
  Widget traits(String k, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      title(label),
      Wrap(
        spacing: 5,
        children: [
          for (final t in m.tags)
            FilterChip(
              label: Text(t['name']),
              selected: b[k].contains(t['id']),
              onSelected: (yes) => setState(() {
                if (yes) {
                  b[k].add(t['id']);
                } else {
                  b[k].remove(t['id']);
                }
              }),
            ),
        ],
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: bar(livingNames[widget.section]!),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: AbsorbPointer(
          absorbing: busy,
          child: box([
            if (!expense) ...[
              select('المحافظة', b['governorateId'], m.centers, (v) {
                b['neighborhoodId'] = '';
                loadDistricts(v);
              }, all: false),
              if (loading)
                const LinearProgressIndicator()
              else if (ns.isEmpty)
                TextButton(
                  onPressed: () => loadDistricts(b['governorateId']),
                  child: const Text('لا توجد أحياء • إعادة المحاولة'),
                )
              else
                select(
                  'الحي',
                  b['neighborhoodId'],
                  ns,
                  (v) => b['neighborhoodId'] = v,
                  all: false,
                ),
            ],
            if (home) ...[
              const Text(
                'العنوان العام بلا أرقام أو بيانات شخصية. لا يظهر العنوان التفصيلي أو الملاحظات للآخرين.',
              ),
              field('title', 'عنوان الإعلان العام'),
              field('rent', 'الإيجار الشهري'),
              field('address', 'العنوان الخاص'),
              field('description', 'ملاحظات خاصة'),
              choice('propertyType', 'نوع السكن', types),
              choice('furnishing', 'الفرش', furnishings),
              field('availableFrom', 'من YYYY-MM-DD'),
              field('availableUntil', 'حتى (اختياري)', optional: true),
            ],
            if (peer) ...[
              choice('visibility', 'الخصوصية', privacy),
              field('minimum', 'أقل ميزانية'),
              field('maximum', 'أعلى ميزانية'),
              field('moveIn', 'الانتقال YYYY-MM-DD'),
              const Text('الهدوء من ١ إلى ٥ • ٥ الأكثر هدوءاً'),
              for (final e in {
                'quiet': 'هدوئي',
                'quietMin': 'أقل هدوء مطلوب',
                'quietMax': 'أعلى هدوء مقبول',
              }.entries)
                select(
                  e.value,
                  b[e.key].toString(),
                  [
                    for (int i = 1; i <= 5; i++) {'id': '$i', 'name': '$i'},
                  ],
                  (v) => b[e.key] = int.parse(v),
                  all: false,
                ),
              traits('self', 'صفاتي'),
              traits('preferred', 'صفات مطلوبة'),
            ],
            if (expense) ...[
              if (m.categories.isEmpty)
                const Text('لا توجد فئات مصروفات')
              else
                select(
                  'الفئة',
                  b['categoryId'],
                  m.categories,
                  (v) => b['categoryId'] = v,
                  all: false,
                ),
              field('amount', 'المبلغ بالجنيه'),
              field('expenseDate', 'التاريخ YYYY-MM-DD'),
              field('notes', 'ملاحظات', optional: true),
            ],
            if (error != null)
              Text(error!, style: const TextStyle(color: AppColors.danger)),
            if (busy)
              const LinearProgressIndicator()
            else
              FilledButton(
                onPressed: submit,
                child: Text(home && x.isEmpty ? 'حفظ مسودة' : 'حفظ'),
              ),
          ]),
        ),
      ),
    ),
  );
}
