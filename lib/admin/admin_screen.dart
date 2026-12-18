import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin_content_page.dart';

const purple = Color(0xFFFFC928);
const adminBg = Color(0xFF070B14);
const adminPanel = Color(0xFF111A2A);

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}
class _AdminScreenState extends State<AdminScreen> {
  int section = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [const AdminTournaments(), const AdminRegistrations(), const AdminResults(), const AdminContentPage()];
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
          NavigationDestination(icon: Icon(Icons.campaign), label: 'المحتوى والدعم'),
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
            items: ['SOLO','DUO','SQUAD'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(),
            onChanged: (v) => setDialog(() => mode = v ?? 'SOLO')),
          TextField(controller: map, decoration: const InputDecoration(labelText: 'الخريطة')),
          TextField(controller: banner, decoration: const InputDecoration(labelText: 'رابط صورة البطولة (اختياري)')),
          TextField(controller: prize, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'مجموع الجوائز')),
          TextField(controller: slots, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'عدد المقاعد')),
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

  Future<void> manageRoom(Map<String, dynamic> tournament) async {
    final client = Supabase.instance.client;
    Map<String, dynamic>? current;
    try {
      current = await client.from('tournament_rooms')
          .select('room_id,room_password,published')
          .eq('tournament_id', tournament['id']).maybeSingle();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('طبّق كود SQL الخاص بمعلومات الروم أولاً.')));
      return;
    }
    final roomId = TextEditingController(text: (current?['room_id'] ?? '').toString());
    final password = TextEditingController(text: (current?['room_password'] ?? '').toString());
    bool published = current?['published'] == true;
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: Text('معلومات روم • ${tournament['name']}'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: roomId, decoration: const InputDecoration(
            labelText: 'Room ID', prefixIcon: Icon(Icons.videogame_asset))),
          const SizedBox(height: 10),
          TextField(controller: password, decoration: const InputDecoration(
            labelText: 'Room Password', prefixIcon: Icon(Icons.lock_outline))),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('نشر معلومات الروم للاعبين المسجلين'),
            value: published,
            onChanged: (v) => setDialog(() => published = v)),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx,
                roomId.text.trim().isNotEmpty && password.text.trim().isNotEmpty),
            child: const Text('حفظ ونشر')),
        ],
      )));
    if (ok == true) {
      try {
        await client.from('tournament_rooms').upsert({
          'tournament_id': tournament['id'],
          'room_id': roomId.text.trim(),
          'room_password': password.text.trim(),
          'published': published,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, onConflict: 'tournament_id');
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(published ? 'تم نشر معلومات الروم للمسجلين' : 'تم حفظ الروم بدون نشر')));
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ الروم: $e')));
      }
    }
    roomId.dispose();
    password.dispose();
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
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: 'إضافة أو نشر كود الروم',
              icon: const Icon(Icons.videogame_asset, color: Color(0xFFFFC928)),
              onPressed: () => manageRoom(r)),
            PopupMenuButton<String>(
              tooltip: 'إدارة حالة البطولة',
              onSelected: (value) async {
                try {
                  await Supabase.instance.client.from('tournaments')
                    .update({'status': value}).eq('id', r['id']);
                  if (mounted) {
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم تحديث حالة البطولة')));
                  }
                } catch (_) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تعذر تحديث حالة البطولة')));
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'open', child: Text('فتح التسجيل')),
                PopupMenuItem(value: 'live', child: Text('بدأت البطولة')),
                PopupMenuItem(value: 'completed', child: Text('إنهاء البطولة')),
                PopupMenuItem(value: 'cancelled', child: Text('إلغاء البطولة')),
              ],
              child: const Icon(Icons.more_vert, color: Color(0xFFFFC928)),
            ),
          ]),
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
