import '../components/app_top_bar.dart';

import 'package:flutter/material.dart';

import '../core/session.dart';
import '../data/account.dart';
import '../data/board.dart';
import '../data/directory.dart';
import '../styles/global.dart';
import 'app_layout.dart';
import 'directory_page.dart' show title, box, input, select;

const topics = {
  'housing': 'سكن وإيجارات',
  'transport': 'مواصلات',
  'services': 'خدمات',
  'study': 'دراسة',
  'general': 'عام',
};
const kinds = {
  'post': 'سؤال',
  'answer': 'إجابة',
  'place': 'مكان',
  'provider': 'مقدم خدمة',
  'housing': 'سكن',
  'review': 'تقييم',
  'booking': 'حجز',
};
const reasons = {
  'safety': 'سلامة',
  'misleading': 'معلومات مضللة',
  'abuse': 'إساءة',
  'spam': 'إزعاج',
  'other': 'أخرى',
  'fake_review': 'تقييم مزيف',
};
const statuses = {
  'open': 'جديد',
  'under_review': 'قيد المراجعة',
  'resolved': 'تم الحل',
  'dismissed': 'مرفوض',
};
const actions = {
  'hide': 'إخفاء',
  'restore': 'استعادة',
  'delete': 'حذف نهائي',
  'pin': 'تثبيت',
  'unpin': 'إلغاء التثبيت',
  'best': 'اختيار كأفضل إجابة',
  'unbest': 'إلغاء الاختيار',
};
List<Json> options(Map<String, String> data) => [
  for (final e in data.entries) {'id': e.key, 'name': e.value},
];

Future<bool> compose(
  BuildContext context,
  String heading,
  String path,
  Json data, {
  String method = 'POST',
  List<Json>? districts,
}) async {
  final repo = BoardRepository(SessionScope.of(context));
  final result = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      builder: (_) => BoardForm(repo, heading, path, method, data, districts),
    ),
  );
  if (result == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          path == 'reports'
              ? 'تم إرسال البلاغ. تابع حالته في بلاغاتي'
              : 'تم الحفظ',
        ),
      ),
    );
  }
  return result == true;
}

Widget reportButton(BuildContext context, String kind, String id) =>
    TextButton.icon(
      icon: const Icon(Icons.flag_outlined),
      label: const Text('إبلاغ'),
      onPressed: () => compose(context, 'إبلاغ عن ${kinds[kind]}', 'reports', {
        'kind': kind,
        'targetId': id,
        'category': kind == 'review' ? 'fake_review' : 'safety',
      }),
    );

class BoardForm extends StatefulWidget {
  final BoardRepository repo;
  final String heading, path, method;
  final Json data;
  final List<Json>? districts;
  const BoardForm(
    this.repo,
    this.heading,
    this.path,
    this.method,
    this.data,
    this.districts, {
    super.key,
  });
  @override
  State<BoardForm> createState() => _BoardFormState();
}

class _BoardFormState extends State<BoardForm> {
  bool sending = false;
  String? error;
  final nonce = AccountRepository.newKey();
  Json get data => widget.data;
  bool get report => widget.path == 'reports';
  bool get decision => widget.method == 'PUT';
  Future<void> submit() async {
    if (sending) return;
    if (data.values.any((v) => v is String && v.trim().isEmpty)) {
      setState(() => error = 'أكمل الحقول المطلوبة');
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    try {
      await widget.repo.send(
        widget.path,
        data,
        method: widget.method,
        key: widget.method == 'POST' ? nonce : null,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          sending = false;
          error = e is ApiFailure && e.code == 'private_contact'
              ? 'احذف رقم الهاتف أو البريد الإلكتروني'
              : ApiFailure.message(e);
        });
      }
    }
  }

  Widget field(String key, String name) =>
      input(name, data[key] ?? '', (s) => data[key] = s.trim());
  @override
  void initState() {
    super.initState();
    if (report) {
      data['description'] = '';
    } else if (decision) {
      data['reason'] = '';
    } else {
      data['body'] ??= '';
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.heading)),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: AbsorbPointer(
          absorbing: sending,
          child: box([
            if (report) ...[
              const Text(
                'لا تضع معلومات اتصال أو عناوين شخصية. يراجع المشرف البلاغ بسرية.',
              ),
              select(
                'فئة البلاغ',
                data['category'],
                options(
                  {...reasons}..removeWhere(
                    (k, _) => k == 'fake_review' && data['kind'] != 'review',
                  ),
                ),
                (v) => data['category'] = v,
                all: false,
              ),
              field('description', 'وصف المشكلة'),
            ] else if (decision) ...[
              if (data['action'] == 'delete')
                const Text('لا يمكن التراجع عن هذا القرار'),
              field('reason', 'سبب القرار'),
            ] else ...[
              const Text(
                'شارك خبرتك من دون أرقام هاتف أو عناوين أو بريد إلكتروني.',
              ),
              if (widget.districts != null) ...[
                select(
                  'الحي',
                  data['neighborhoodId'],
                  widget.districts!,
                  (v) => data['neighborhoodId'] = v,
                  all: false,
                ),
                select(
                  'الموضوع',
                  data['topic'],
                  options(topics),
                  (v) => data['topic'] = v,
                  all: false,
                ),
              ],
              if (data.containsKey('title')) field('title', 'عنوان السؤال'),
              field('body', data.containsKey('title') ? 'التفاصيل' : 'إجابتك'),
            ],
            if (error != null)
              Text(error!, style: const TextStyle(color: AppColors.danger)),
            if (sending)
              const LinearProgressIndicator()
            else
              FilledButton(
                onPressed: submit,
                child: Text(
                  report
                      ? 'إرسال البلاغ'
                      : decision
                      ? 'تأكيد'
                      : 'حفظ',
                ),
              ),
          ]),
        ),
      ),
    ),
  );
}

class BoardPage extends StatefulWidget {
  final VoidCallback? onProfileTap;
  const BoardPage({super.key, this.onProfileTap});
  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  BoardController? model;
  BoardController get m => model!;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    model ??= BoardController(BoardRepository(SessionScope.of(context)))
      ..load();
  }

  @override
  void dispose() {
    m.dispose();
    super.dispose();
  }

  void go(String page) => m.open(page);
  Future<void> form(
    String label,
    String path,
    Json body, {
    String method = 'POST',
    List<Json>? districts,
  }) async {
    final ok = await compose(
      context,
      label,
      path,
      body,
      method: method,
      districts: districts,
    );
    if (mounted && ok) await m.open(m.view);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: m,
    builder: (context, _) {
      final thread = m.view.startsWith('posts/');
      final sub = m.view != 'posts';
      return PopScope(
        canPop: !sub,
        onPopInvokedWithResult: (did, _) {
          if (!did) go('posts');
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: !sub
              ? AppTopBar(
                  title: 'Almujtama',
                  showShare: false,
                  onProfileTap: widget.onProfileTap,
                  onBackTap: () => m.load(),
                )
              : AppBar(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  leading: sub
                      ? IconButton(
                          onPressed: () => go('posts'),
                          icon: const Icon(Icons.arrow_back),
                        )
                      : null,
                  title: Text(
                    thread
                        ? 'المناقشة'
                        : m.view == 'queue'
                        ? 'مراجعة البلاغات'
                        : m.view == 'reports'
                        ? 'السلامة وبلاغاتي'
                        : 'المجتمع',
                    style: const TextStyle(fontSize: 17),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'تحديث',
                      onPressed: m.busy ? null : () => m.load(),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
          body: SafeArea(
            child: SingleChildScrollView(
              key: ValueKey((m.view, m.offset)),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (m.busy)
                    const LinearProgressIndicator()
                  else if (m.error != null) ...[
                    Text(m.error!),
                    FilledButton(
                      onPressed: () => m.load(),
                      child: const Text('إعادة المحاولة'),
                    ),
                    TextButton(
                      onPressed: () {
                        m.query = m.topic = m.district = '';
                        go('posts');
                      },
                      child: const Text('العودة للمجتمع'),
                    ),
                  ] else
                    ...content(thread),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  List<Widget> content(bool thread) {
    final items = records(m.result);
    final queue = m.view == 'queue';
    return [
      if (m.view == 'posts') ...[
        _communityHeader(
          [
            for (final x in [
              ...m.districts.where((e) => e['id'] == m.district),
              ...m.centers.where((e) => e['id'] == m.gov),
            ])
              x['name'],
          ].join(' — '),
          items.length,
          [
            TextFormField(
              initialValue: m.query,
              onChanged: (v) => m.query = v.trim(),
              onFieldSubmitted: (_) => go('posts'),
              decoration: InputDecoration(
                hintText: 'بحث في الأسئلة',
                prefixIcon: IconButton(
                  tooltip: 'بحث',
                  onPressed: () => go('posts'),
                  icon: const Icon(Icons.search),
                ),
                suffixIcon: IconButton(
                  tooltip: 'مسح المرشحات',
                  onPressed: () {
                    m.topic = m.query = m.district = '';
                    go('posts');
                  },
                  icon: const Icon(Icons.clear),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add_circle_outline),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.terracotta,
                    ),
                    onPressed: m.districts.isEmpty
                        ? null
                        : () => form('سؤال جديد', 'posts', {
                            'governorateId': m.gov,
                            'neighborhoodId': m.district != ''
                                ? m.district
                                : m.districts.length == 1
                                ? m.districts.first['id']
                                : '',
                            'topic': m.topic == '' ? 'general' : m.topic,
                            'title': '',
                          }, districts: m.districts),
                    label: const Text('اطرح سؤالاً'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'السلامة وبلاغاتي',
                  onPressed: () => go('reports'),
                  icon: const Icon(Icons.shield_outlined),
                ),
              ],
            ),
            if (m.admin)
              OutlinedButton(
                onPressed: () => go('queue'),
                child: const Text('مراجعة البلاغات'),
              ),
            if (m.districts.isEmpty)
              const Text('لا توجد أحياء نشطة. اختر محافظة أخرى.'),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(12) > 15 ? 56 : 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: topics.length + 1,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final key = index == 0 ? '' : topics.keys.elementAt(index - 1);
              final label = topics[key] ?? 'الكل';
              final icon = switch (key) {
                'housing' => Icons.house_outlined,
                'transport' => Icons.directions_bus_outlined,
                'services' => Icons.build_outlined,
                'study' => Icons.school_outlined,
                _ => Icons.forum_outlined,
              };
              final active = m.topic == key;
              return ChoiceChip(
                avatar: Icon(
                  icon,
                  size: 15,
                  color: active ? Colors.white : AppColors.navy,
                ),
                label: Text(label),
                selected: active,
                showCheckmark: false,
                onSelected: (_) {
                  m.topic = key;
                  go('posts');
                },
                selectedColor: AppColors.navyDark,
                backgroundColor: AppColors.surface,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : AppColors.textPrimary,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  side: BorderSide(
                    color: active ? AppColors.navyDark : AppColors.border,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        ExpansionTile(
          title: const Text('المنطقة والموضوع'),
          children: [
            select('المحافظة', m.gov, m.centers, (v) {
              m.gov = v;
              m.district = '';
              go('posts');
            }, all: false),
            select('الحي', m.district, m.districts, (v) {
              m.district = v;
              go('posts');
            }),
            select('الموضوع', m.topic, options(topics), (v) {
              m.topic = v;
              go('posts');
            }),
          ],
        ),
        for (final x in items) card(x, true, false),
      ] else if (thread) ...[
        card(m.result['post'], true, true),
        FilledButton(
          onPressed: () => form('إجابة جديدة', '${m.view}/answers', {}),
          child: const Text('أضف إجابة'),
        ),
        for (final x in items) card(x, false, true),
      ] else ...[
        if (!queue)
          box([
            title('سلامتك أولاً'),
            const Text(
              'في خطر فوري انتقل لمكان آمن واتصل بالطوارئ عبر جهة رسمية. البلاغ هنا للمراجعة فقط. لا توجد أرقام رسمية مؤكدة في هذه النسخة.',
            ),
            const Text(
              'للإبلاغ استخدم زر إبلاغ على السؤال أو الإجابة أو السكن أو تفاصيل المكان أو مقدم الخدمة.',
            ),
            TextButton(
              onPressed: () => go('posts'),
              child: const Text('اختيار سؤال للإبلاغ'),
            ),
          ])
        else
          select('حالة البلاغ', m.status, options(statuses), (v) {
            m.status = v;
            go('queue');
          }),
        for (final r in items) reportCard(r, queue),
      ],
      if (items.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(thread ? 'لا توجد إجابات بعد' : 'لا توجد نتائج'),
        ),
      Wrap(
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
      ),
    ];
  }

  Widget card(Json x, bool post, bool detail) {
    final kind = post ? 'post' : 'answer', id = x['id'] as String;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.surfaceMuted,
                child: Icon(Icons.person_outline, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "${x['mine'] ? 'مشاركتي • ' : ''}${x['created'].substring(0, 10)}",
                  style: AppTextStyles.caption,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (post) ...[
            Text("${topics[x['topic']] ?? x['topic']} • ${x['neighborhood']}"),
            title(x['title']),
          ],
          if (x['marked'])
            Text(
              post ? 'مثبت' : 'اختيار المشرف',
              style: const TextStyle(color: AppColors.terracotta),
            ),
          Text(x['body']),
          const Divider(),
          Wrap(
            children: [
              if (post && !detail)
                TextButton(
                  onPressed: () => go('posts/$id'),
                  child: Text("الإجابات (${x['answers']})"),
                ),
              TextButton.icon(
                onPressed: x['mine']
                    ? null
                    : () => m.load(
                        path: 'items/$kind/$id/vote',
                        body: {'voted': !x['voted']},
                      ),
                icon: Icon(
                  x['voted'] ? Icons.thumb_up : Icons.thumb_up_outlined,
                ),
                label: Text("${x['voted'] ? 'تراجع' : 'مفيد'} ${x['votes']}"),
              ),
              if (x['mine'] && !x['marked'])
                TextButton(
                  onPressed: () => form('تعديل', 'items/$kind/$id', {
                    'version': x['version'],
                    'body': x['body'],
                    if (post) 'title': x['title'],
                  }, method: 'PATCH'),
                  child: const Text('تعديل'),
                ),
              if (!x['mine']) reportButton(context, kind, id),
            ],
          ),
          if (m.admin) moderation(kind, id, {...x, 'status': 'active'}),
        ],
      ),
    );
  }

  Widget moderation(String kind, String id, Json x) {
    final marked = flag(x['marked']);
    return Wrap(
      children: [
        for (final a in [
          if (x['status'] == 'hidden') 'restore',
          if (x['status'] == 'active' || x['status'] == 'published') 'hide',
          if (x['status'] == 'active') ...[
            'delete',
            if (kind == 'post')
              marked ? 'unpin' : 'pin'
            else
              marked ? 'unbest' : 'best',
          ],
        ])
          TextButton(
            onPressed: () => form(actions[a]!, 'moderate/$kind/$id', {
              'revision': x['revision'],
              'version': x['version'],
              'action': a,
            }, method: 'PUT'),
            child: Text(actions[a]!),
          ),
      ],
    );
  }

  Widget reportCard(Json r, bool queue) {
    final path = "queue/${r['id']}";
    final Json? target = r['target'];
    return box([
      title("${kinds[r['kind']]} • ${reasons[r['category']] ?? r['category']}"),
      Text(
        statuses[r['status']]!,
        style: const TextStyle(color: AppColors.terracotta),
      ),
      Text(r['description']),
      if (queue) ...[
        if (target != null) ...[
          const Divider(),
          Text(target['content'] ?? ''),
          if (r['kind'] != 'review')
            moderation(r['kind'], r['targetId'], target),
        ],
        if (r['status'] == 'open')
          FilledButton(
            onPressed: () => m.load(
              path: path,
              body: {'revision': r['revision'], 'status': 'under_review'},
            ),
            child: const Text('بدء المراجعة'),
          ),
        if (r['status'] == 'under_review')
          Wrap(
            children: [
              for (final s in ['resolved', 'dismissed'])
                TextButton(
                  onPressed: () => form(statuses[s]!, path, {
                    'revision': r['revision'],
                    'status': s,
                  }, method: 'PUT'),
                  child: Text(s == 'resolved' ? 'حل البلاغ' : 'رفض البلاغ'),
                ),
            ],
          ),
      ],
    ]);
  }
}

Widget _communityHeader(String location, int count, List<Widget> controls) =>
    Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.orangeSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.terracotta,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'المجتمع المحلي النشط',
                      style: AppTextStyles.caption,
                    ),
                    Text('مغتربو $location', style: AppTextStyles.h3),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.goldSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: AppColors.gold),
                    SizedBox(width: 4),
                    Text(
                      '$count سؤال',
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
          const SizedBox(height: 12),
          ...controls,
        ],
      ),
    );
