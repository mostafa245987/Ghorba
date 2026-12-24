import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/session.dart';
import '../data/account.dart';
import '../styles/global.dart';
import 'app_layout.dart';
import 'booking_page.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  AccountController? _model;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _model ??= AccountController(AccountRepository(SessionScope.of(context)))
      ..load();
  }

  @override
  void dispose() {
    _model?.dispose();
    super.dispose();
  }

  Future<void> edit({Json? address, bool profile = false}) async {
    final m = _model!;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AccountForm(
          repo: m.repo,
          initial: profile ? m.profile : address,
          profile: profile,
        ),
      ),
    );
    if (mounted && saved == true) await m.load();
  }

  Future<void> remove(Json address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف العنوان؟'),
        content: Text(address['label']),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          TextButton(
            key: const Key('confirmDelete'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await _model!.load(() => _model!.repo.remove(address['id']));
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _model!;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('حسابي'),
        actions: [
          IconButton(
            key: const Key('logout'),
            tooltip: 'تسجيل الخروج',
            onPressed: m.repo.session.logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: m,
          builder: (context, _) {
            final user = m.profile;
            if (m.busy) return const Center(child: CircularProgressIndicator());
            return RefreshIndicator(
              onRefresh: () => m.load(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (m.error != null) ...[
                    Text(ApiFailure.message(m.error)),
                    TextButton(
                      onPressed: () => m.load(),
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                  if (user != null) ...[
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.navy,
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                      ),
                      child: DefaultTextStyle(
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const CircleAvatar(
                              backgroundColor: AppColors.gold,
                              child: Icon(Icons.person, color: AppColors.navy),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              user['fullName'],
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                              ),
                            ),
                            Text(
                              user['phone'],
                              textDirection: TextDirection.ltr,
                            ),
                            if (user['email'] != null) Text(user['email']),
                            Text(
                              [
                                user['governorate'],
                                user['neighborhood'],
                              ].whereType<String>().join(' — '),
                            ),
                          ],
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('editProfile'),
                      onPressed: () => edit(profile: true),
                      child: const Text('تعديل الملف الشخصي'),
                    ),
                    const Divider(),
                    Card(
                      child: ListTile(
                        key: const Key('bookings'),
                        leading: const Icon(Icons.handyman_outlined),
                        title: Text(
                          user['role'] == 'provider'
                              ? 'أعمالي ومواعيدي'
                              : user['role'] == 'admin'
                              ? 'الفواتير والنزاعات'
                              : 'حجوزاتي وطلبات الصيانة',
                        ),
                        subtitle: const Text('الحجوزات، التتبع، الفواتير والضمان'),
                        trailing: const Icon(Icons.chevron_left),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const BookingPage(),
                          ),
                        ),
                      ),
                    ),
                    const Text(
                      'عناويني',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (m.addresses.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('لا توجد عناوين محفوظة'),
                      ),
                    FilledButton(
                      key: const Key('addAddress'),
                      onPressed: () => edit(),
                      child: const Text('إضافة عنوان'),
                    ),
                    for (final a in m.addresses)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a['label'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(a['streetDetails']),
                              if (a['isDefault'] == true)
                                const Text('العنوان الافتراضي'),
                              Wrap(
                                children: [
                                  TextButton(
                                    key: ValueKey("edit-${a['id']}"),
                                    onPressed: () => edit(address: a),
                                    child: const Text('تعديل'),
                                  ),
                                  if (a['isDefault'] != true)
                                    TextButton(
                                      key: ValueKey("default-${a['id']}"),
                                      onPressed: () => m.load(
                                        () => m.repo.makeDefault(a['id']),
                                      ),
                                      child: const Text('تعيين كافتراضي'),
                                    ),
                                  TextButton(
                                    key: ValueKey("delete-${a['id']}"),
                                    onPressed: () => remove(a),
                                    child: const Text('حذف'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class AccountForm extends StatefulWidget {
  final AccountRepository repo;
  final Json? initial;
  final bool profile;
  const AccountForm({
    super.key,
    required this.repo,
    this.initial,
    required this.profile,
  });
  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  final form = GlobalKey<FormState>();
  final values = <String, String?>{};
  late final locations = Locations(widget.repo.session.api);
  late String? gov = widget.initial?['governorateId'];
  late String? district = widget.initial?['neighborhoodId'];
  List<Json> governors = [], districts = [];
  bool loading = true, saving = false, makeDefault = false;
  int sequence = 0;
  String? error, loadError, previous;
  String requestKey = AccountRepository.newKey();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final ticket = ++sequence;
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final list = await locations.load();
      if (!mounted || ticket != sequence) return;
      if (!list.any((x) => x['id'] == gov)) {
        gov = null;
        district = null;
      }
      final areas = gov == null ? <Json>[] : await locations.load(gov);
      if (!mounted || ticket != sequence) return;
      if (!areas.any((x) => x['id'] == district)) district = null;
      governors = list;
      districts = areas;
    } catch (e) {
      if (mounted && ticket == sequence) loadError = ApiFailure.message(e);
    } finally {
      if (mounted && ticket == sequence) setState(() => loading = false);
    }
  }

  Future<void> save() async {
    if (saving ||
        loading ||
        loadError != null ||
        !form.currentState!.validate()) {
      return;
    }
    form.currentState!.save();
    final data = <String, dynamic>{
      ...values,
      'governorateId': gov,
      'neighborhoodId': district,
    };
    if (widget.initial == null) data['isDefault'] = makeDefault;
    final encoded = jsonEncode(data);
    if (previous != encoded) {
      requestKey = AccountRepository.newKey();
      previous = encoded;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (widget.profile) {
        await widget.repo.update(data);
      } else {
        await widget.repo.saveAddress(data, widget.initial?['id'], requestKey);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = ApiFailure.message(e);
          saving = false;
        });
      }
    }
  }

  Widget field(String name, String label, int max, {bool optional = false}) =>
      TextFormField(
        key: ValueKey(name),
        initialValue: widget.initial?[name],
        maxLength: max,
        decoration: InputDecoration(labelText: label, counterText: ''),
        validator: (raw) {
          final v = raw?.trim() ?? '';
          if (!optional && v.isEmpty) return 'هذا الحقل مطلوب';
          if (name == 'email' &&
              v.isNotEmpty &&
              !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v)) {
            return 'البريد غير صحيح';
          }
          return null;
        },
        onSaved: (raw) {
          final v = raw?.trim() ?? '';
          values[name] = v.isEmpty ? null : v;
        },
      );
  Widget picker({required bool area}) {
    final list = area ? districts : governors;
    final selected = area ? district : gov;
    return DropdownButtonFormField<String>(
      key: ValueKey(area ? 'district' : 'governorate'),
      isExpanded: true,
      decoration: InputDecoration(labelText: area ? 'المنطقة' : 'المحافظة'),
      initialValue: selected,
      items: [
        if (area && widget.profile)
          const DropdownMenuItem(value: null, child: Text('بدون منطقة')),
        for (final row in list)
          DropdownMenuItem(
            value: row['id'],
            child: Text(
              row['name'],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      validator: (v) =>
          v == null && (!area || !widget.profile) ? 'اختر من القائمة' : null,
      onChanged: (v) {
        if (area) {
          setState(() => district = v);
          return;
        }
        gov = v;
        district = null;
        load();
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.profile ? 'تعديل الحساب' : 'بيانات العنوان'),
    ),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.profile) ...[
              field('fullName', 'الاسم بالكامل', 160),
              field('email', 'البريد الإلكتروني', 254, optional: true),
            ] else ...[
              field('label', 'اسم العنوان', 100),
              field('streetDetails', 'الشارع والتفاصيل', 300),
            ],
            if (loading)
              const LinearProgressIndicator()
            else if (loadError != null || governors.isEmpty) ...[
              Text(loadError ?? 'لا توجد محافظات متاحة'),
              TextButton(onPressed: load, child: const Text('إعادة المحاولة')),
            ] else ...[
              picker(area: false),
              if (gov != null) picker(area: true),
              if (gov != null && districts.isEmpty)
                const Text('لا توجد مناطق متاحة لهذه المحافظة'),
            ],
            if (!widget.profile) ...[
              if (widget.initial == null)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تعيين كافتراضي'),
                  value: makeDefault,
                  onChanged: (v) => setState(() => makeDefault = v ?? false),
                ),
              ExpansionTile(
                title: const Text('تفاصيل إضافية'),
                maintainState: true,
                children: [
                  field('building', 'المبنى', 30, optional: true),
                  field('floor', 'الدور', 30, optional: true),
                  field('apartment', 'الشقة', 30, optional: true),
                  field('landmarkNotes', 'علامة مميزة', 255, optional: true),
                ],
              ),
            ],
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('save'),
              onPressed:
                  saving || loading || loadError != null || governors.isEmpty
                  ? null
                  : save,
              child: Text(saving ? 'جارٍ الحفظ' : 'حفظ'),
            ),
          ],
        ),
      ),
    ),
  );
}
