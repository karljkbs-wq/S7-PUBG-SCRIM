import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin_content_page.dart';
import 'tdm_matches_page.dart';

const purple = Color(0xFF9B5CFF);
const adminBg = Color(0xFF090914);
const adminPanel = Color(0xFF1B1730);

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}
class _AdminScreenState extends State<AdminScreen> {
  int section = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [const AdminTournaments(), const AdminRegistrations(), const AdminResults(), const TdmMatchesPage(), const AdminContentPage(), const AdminBillingOrders(), const AdminPlusManagement()];
    return Scaffold(
      backgroundColor: adminBg,
      appBar: AppBar(title: const Text('S7 SCRIM M7MD ADMIN'), backgroundColor: adminPanel),
      body: pages[section],
      bottomNavigationBar: NavigationBar(
        selectedIndex: section,
        onDestinationSelected: (v) => setState(() => section = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.emoji_events), label: 'البطولات'),
          NavigationDestination(icon: Icon(Icons.people), label: 'التسجيلات'),
          NavigationDestination(icon: Icon(Icons.leaderboard), label: 'النتائج'),
          NavigationDestination(icon: Icon(Icons.sports_esports), label: 'مواجهات TDM'),
          NavigationDestination(icon: Icon(Icons.campaign), label: 'المحتوى والدعم'),
          NavigationDestination(icon: Icon(Icons.receipt_long), label: 'طلبات الدفع'),
          NavigationDestination(icon: Icon(Icons.workspace_premium), label: 'إدارة PLUS'),
        ]),
    );
  }
}

class AdminTournaments extends StatefulWidget {
  const AdminTournaments({super.key});
  @override
  State<AdminTournaments> createState() => _AdminTournamentsState();
}
class _AdminTournamentsState extends State<AdminTournaments> {
  Future<List<Map<String,dynamic>>> load() async =>
    await Supabase.instance.client.from('tournaments').select().order('created_at', ascending: false);

  Future<void> deleteTournament(Map<String, dynamic> tournament) async {
    final id = tournament['id']?.toString();
    if (id == null || id.isEmpty) return;
    final name = (tournament['name'] ?? 'هذه البطولة').toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد حذف البطولة'),
        content: Text(
          'هل أنت متأكد من حذف "$name" نهائياً؟\\n'
          'سيتم حذف تسجيلات اللاعبين والنتائج ومواجهات TDM والجولات المرتبطة بها. '
          'لا يمكن التراجع عن هذا الإجراء.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await Supabase.instance.client.from('tournaments').delete().eq('id', id);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف البطولة وكل البيانات المرتبطة بها')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل حذف البطولة: $error')),
      );
    }
  }

  Future<void> addTournament() async {
    final name = TextEditingController();
    final map = TextEditingController(text: 'Erangel');
    final banner = TextEditingController();
    final prize = TextEditingController(text: '0');
    final slots = TextEditingController(text: '100');
    String mode = 'SOLO';
    DateTime start = DateTime.now().add(const Duration(days: 1));
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('إنشاء بطولة'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم البطولة')),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: mode,
            decoration: const InputDecoration(labelText: 'النمط'),
            items: ['SOLO','DUO','SQUAD','TDM_1V1'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(),
            onChanged: (v) => setDialog(() { mode = v ?? 'SOLO'; if (mode == 'TDM_1V1') slots.text = '2'; })),
          TextField(controller: map, decoration: const InputDecoration(labelText: 'الخريطة')),
          TextField(controller: banner, decoration: const InputDecoration(labelText: 'رابط صورة البطولة (اختياري)')),
          TextField(controller: prize, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'مجموع الجوائز')),
          TextField(controller: slots, keyboardType: TextInputType.number, readOnly: mode == 'TDM_1V1',
            decoration: InputDecoration(labelText: 'عدد المقاعد', helperText: mode == 'TDM_1V1' ? 'TDM 1V1: لاعبان فقط' : null)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final d = await showDatePicker(context: ctx, firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)), initialDate: start);
              if (d != null) setDialog(() => start = DateTime(d.year, d.month, d.day, start.hour));
            },
            icon: const Icon(Icons.calendar_month),
            label: Text('موعد البطولة: ' + start.toLocal().toString())),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, name.text.trim().isNotEmpty),
            child: const Text('إنشاء')),
        ],
      )));
    if (ok == true) {
      try {
        await Supabase.instance.client.from('tournaments').insert({
          'name': name.text.trim(), 'mode': mode, 'map_name': map.text.trim(),
          'banner_url': banner.text.trim().isEmpty ? null : banner.text.trim(),
          'prize_pool': num.tryParse(prize.text) ?? 0,
          'slots': int.tryParse(slots.text) ?? 100,
          'start_at': start.toUtc().toIso8601String(), 'status': 'open',
          'created_by': Supabase.instance.client.auth.currentUser?.id,
        });
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إنشاء البطولة')));
        setState(() {});
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('فشل إنشاء البطولة. تحقق من إعداد SQL وصلاحية الأدمن.')));
      }
    }
    name.dispose(); map.dispose(); banner.dispose(); prize.dispose(); slots.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String,dynamic>>>(
    future: load(),
    builder: (context, s) {
      if (s.hasError) return const Center(child: Text('تعذر تحميل البطولات'));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      return ListView(padding: const EdgeInsets.all(14), children: [
        SizedBox(width: double.infinity, child: ElevatedButton.icon(
          onPressed: addTournament, icon: const Icon(Icons.add), label: const Text('إنشاء بطولة جديدة'))),
        const SizedBox(height: 10),
        if (s.data!.isEmpty) const Center(child: Text('لا توجد بطولات بعد')),
        ...s.data!.map((r) => Card(color: adminPanel, child: ListTile(
          title: Text((r['name'] ?? '').toString()),
          subtitle: Text((r['mode'] ?? '') .toString() + ' • ' + (r['status'] ?? '').toString() + ' • ' + (r['map_name'] ?? '').toString()),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text((r['prize_pool'] ?? 0).toString()),
              IconButton(
                tooltip: 'حذف البطولة',
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                onPressed: () => deleteTournament(r),
              ),
            ],
          ),
        ))),
      ]);
    });
}

class AdminRegistrations extends StatelessWidget {
  const AdminRegistrations({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String,dynamic>>>(
    future: _load(),
    builder: (context, s) {
      if (s.hasError) return const Center(child: Text('تعذر تحميل التسجيلات'));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      if (s.data!.isEmpty) return const Center(child: Text('لا توجد تسجيلات حالياً'));
      return ListView(children: s.data!.map((r) {
        final t = r['tournaments'] as Map<String,dynamic>?;
        return Card(color: adminPanel, child: ListTile(
          title: Text((r['player_name'] ?? '').toString()),
          subtitle: Text('PUBG ID: ' + (r['pubg_id'] ?? '').toString() +
            ' • ' + (t?['name'] ?? '-').toString() + ' (' + (t?['mode'] ?? '-').toString() + ')' +
            '\nالفريق: ' + (r['team_name'] ?? '-').toString()),
        ));
      }).toList());
    });
  Future<List<Map<String,dynamic>>> _load() async =>
    await Supabase.instance.client.from('tournament_registrations')
      .select('id,player_name,pubg_id,team_name,created_at,tournaments(name,mode)')
      .order('created_at', ascending: false).limit(200);
}

class AdminResults extends StatefulWidget {
  const AdminResults({super.key});
  @override
  State<AdminResults> createState() => _AdminResultsState();
}
class _AdminResultsState extends State<AdminResults> {
  Future<List<Map<String,dynamic>>> loadTournaments() async =>
    await Supabase.instance.client.from('tournaments').select('id,name').order('created_at', ascending: false);
  Future<List<Map<String,dynamic>>> loadTeams() async =>
    await Supabase.instance.client.from('teams').select('id,name,mode').order('created_at', ascending: false);
  Future<List<Map<String,dynamic>>> loadResults() async =>
    await Supabase.instance.client.from('match_results')
      .select('id,player_name,pubg_id,kills,wins,prize_amount,tournaments(name)')
      .order('created_at', ascending: false).limit(100);

  Future<void> addResult() async {
    final tournaments = await loadTournaments();
    if (tournaments.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أنشئ بطولة أولاً')));
      return;
    }
    final teams = await loadTeams();
    final player = TextEditingController();
    final pubg = TextEditingController();
    final kills = TextEditingController(text: '0');
    final wins = TextEditingController(text: '0');
    final prize = TextEditingController(text: '0');
    String selected = tournaments.first['id'].toString();
    String selectedTeam = 'none';
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('إضافة نتيجة لاعب'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: selected,
            items: tournaments.map((t) => DropdownMenuItem(
              value: t['id'].toString(), child: Text(t['name'].toString()))).toList(),
            onChanged: (v) => setDialog(() => selected = v ?? selected)),
          DropdownButtonFormField<String>(
            value: selectedTeam,
            decoration: const InputDecoration(labelText: 'الفريق (اختياري)'),
            items: [const DropdownMenuItem(value:'none',child:Text('بدون فريق')),
              ...teams.map((t) => DropdownMenuItem(value:t['id'].toString(),child:Text(t['name'].toString() + ' • ' + t['mode'].toString())))],
            onChanged: (v) => setDialog(() => selectedTeam = v ?? 'none')),
          TextField(controller: player, decoration: const InputDecoration(labelText: 'اسم اللاعب')),
          TextField(controller: pubg, decoration: const InputDecoration(labelText: 'PUBG ID')),
          TextField(controller: kills, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'القتلات')),
          TextField(controller: wins, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'مرات الفوز')),
          TextField(controller: prize, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'قيمة الجوائز')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, player.text.trim().isNotEmpty && pubg.text.trim().isNotEmpty),
            child: const Text('حفظ النتيجة')),
        ],
      )));
    if (ok == true) {
      try {
        await Supabase.instance.client.from('match_results').insert({
          'tournament_id': selected, 'team_id': selectedTeam == 'none' ? null : selectedTeam,
          'player_name': player.text.trim(),
          'pubg_id': pubg.text.trim(), 'kills': int.tryParse(kills.text) ?? 0,
          'wins': int.tryParse(wins.text) ?? 0, 'prize_amount': num.tryParse(prize.text) ?? 0,
        });
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ النتيجة وتحديث التصنيف')));
        setState(() {});
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر حفظ النتيجة')));
      }
    }
    player.dispose(); pubg.dispose(); kills.dispose(); wins.dispose(); prize.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: double.infinity,
      child: ElevatedButton.icon(onPressed: addResult, icon: const Icon(Icons.add), label: const Text('إضافة نتيجة')))),
    Expanded(child: FutureBuilder<List<Map<String,dynamic>>>(
      future: loadResults(),
      builder: (context, s) {
        if (s.hasError) return const Center(child: Text('تعذر تحميل النتائج'));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        return ListView(children: s.data!.map((r) {
          final t = r['tournaments'] as Map<String,dynamic>?;
          return Card(color: adminPanel, child: ListTile(
            title: Text((r['player_name'] ?? '').toString()),
            subtitle: Text('PUBG ID: ' + (r['pubg_id'] ?? '').toString() + ' • ' + (t?['name'] ?? '-').toString()),
            trailing: Text('K ' + (r['kills'] ?? 0).toString() + ' / W ' + (r['wins'] ?? 0).toString()),
          ));
        }).toList());
      })),
  ]);
}


class AdminBillingOrders extends StatefulWidget {
  const AdminBillingOrders({super.key});
  @override
  State<AdminBillingOrders> createState() => _AdminBillingOrdersState();
}

class _AdminBillingOrdersState extends State<AdminBillingOrders> {
  late Future<List<Map<String, dynamic>>> orders = load();
  Future<List<Map<String, dynamic>>> load() async =>
      await Supabase.instance.client.from('billing_orders').select()
          .order('created_at', ascending: false).limit(200);

  String productLabel(Map<String, dynamic> row) {
    switch ((row['product_key'] ?? '').toString()) {
      case 'plus_monthly': return 'PLUS شهري';
      case 'plus_yearly': return 'PLUS سنوي';
      case 'player_name_change': return 'تغيير اسم اللاعب';
      case 'pubg_id_change': return 'تغيير PUBG ID';
      case 'profile_change': return 'تغيير الاسم والـ ID';
      default: return 'طلب غير معروف';
    }
  }

  Future<void> review(Map<String, dynamic> row, bool approve) async {
    try {
      await Supabase.instance.client.rpc('admin_review_billing_order', params: {
        'p_order_id': row['id'],
        'p_approve': approve,
      });
      if (!mounted) return;
      setState(() { orders = load(); });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(approve ? 'تمت الموافقة على الطلب' : 'تم رفض الطلب')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تعذرت مراجعة الطلب. تأكد من تطبيق SQL وصلاحية الأدمن.')));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: orders,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Center(
        child: Text('تعذر تحميل الطلبات. طبّق تحديث قاعدة البيانات أولاً.'));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final rows = snapshot.data!;
      if (rows.isEmpty) return const Center(child: Text('لا توجد طلبات حالياً'));
      return ListView(padding: const EdgeInsets.all(12), children: [
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(
          onPressed: () => setState(() { orders = load(); }),
          icon: const Icon(Icons.refresh), label: const Text('تحديث الطلبات'))),
        ...rows.map((row) {
          final status = (row['status'] ?? 'pending').toString();
          final requestedName = (row['requested_player_name'] ?? '').toString();
          final requestedId = (row['requested_pubg_id'] ?? '').toString();
          final details = <String>[
            if (requestedName.isNotEmpty) 'الاسم الجديد: $requestedName',
            if (requestedId.isNotEmpty) 'PUBG ID الجديد: $requestedId',
            'المبلغ: ${row['amount_iqd']} د.ع',
            'الحالة: $status',
          ].join('\\n');
          return Card(color: adminPanel, child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(productLabel(row), style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(details),
              ),
              if (status == 'pending') Row(children: [
                Expanded(child: OutlinedButton.icon(
                  onPressed: () => review(row, false),
                  icon: const Icon(Icons.close, color: Colors.redAccent),
                  label: const Text('رفض'))),
                const SizedBox(width: 8),
                Expanded(child: ElevatedButton.icon(
                  onPressed: () => review(row, true),
                  icon: const Icon(Icons.check),
                  label: const Text('موافقة'))),
              ]),
            ]),
          ));
        }),
      ]);
    });
}

class AdminPlusManagement extends StatefulWidget {
  const AdminPlusManagement({super.key});
  @override
  State<AdminPlusManagement> createState() => _AdminPlusManagementState();
}

class _AdminPlusManagementState extends State<AdminPlusManagement> {
  late Future<List<Map<String, dynamic>>> activePlus = load();
  Future<List<Map<String, dynamic>>> load() async {
    return await Supabase.instance.client.from('profiles')
      .select('user_id,player_name,pubg_id,plus_until')
      .gt('plus_until', DateTime.now().toUtc().toIso8601String())
      .order('plus_until', ascending: true).limit(300);
  }
  Future<void> cancel(Map<String, dynamic> row) async {
    final userId = row['user_id']?.toString();
    if (userId == null || userId.isEmpty) return;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('إلغاء اشتراك PLUS'),
      content: Text('تريد تلغي PLUS عن ' + (row['player_name'] ?? 'هذا اللاعب').toString() + '؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(ctx, true), child: const Text('إلغاء الاشتراك')),
      ],
    ));
    if (confirmed != true) return;
    try {
      await Supabase.instance.client.rpc('admin_cancel_plus', params: {'p_user_id': userId});
      if (!mounted) return;
      setState(() { activePlus = load(); });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إلغاء PLUS عن الحساب')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر الإلغاء. تأكد من تطبيق تحديث SQL وصلاحية الأدمن.')));
    }
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: activePlus,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Center(child: Text('تعذر تحميل اشتراكات PLUS'));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final rows = snapshot.data!;
      return ListView(padding: const EdgeInsets.all(12), children: [
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(
          onPressed: () => setState(() { activePlus = load(); }),
          icon: const Icon(Icons.refresh), label: const Text('تحديث'))),
        if (rows.isEmpty) const Padding(padding: EdgeInsets.all(20),
          child: Center(child: Text('ماكو اشتراكات PLUS فعّالة حالياً'))),
        ...rows.map((row) => Card(color: adminPanel, child: ListTile(
          title: Text((row['player_name'] ?? 'لاعب').toString()),
          subtitle: Text('PUBG ID: ' + (row['pubg_id'] ?? '-').toString() + '\nينتهي: ' + row['plus_until'].toString()),
          trailing: IconButton(tooltip: 'إلغاء PLUS',
            icon: const Icon(Icons.cancel_outlined, color: Colors.redAccent),
            onPressed: () => cancel(row)),
        ))),
      ]);
    },
  );
}
