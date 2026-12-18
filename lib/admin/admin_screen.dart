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
            items: ['SOLO','DUO','SQUAD','TDM'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(),
            onChanged: (v) => setDialog(() {
              mode = v ?? 'SOLO';
              slots.text = mode == 'TDM' ? '16' : '100';
            })),
          TextField(controller: map, decoration: const InputDecoration(labelText: 'الخريطة')),
          TextField(controller: banner, decoration: const InputDecoration(labelText: 'رابط صورة البطولة (اختياري)')),
          TextField(controller: prize, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'مجموع الجوائز')),
          TextField(controller: slots, keyboardType: TextInputType.number,
            readOnly: mode == 'TDM',
            decoration: InputDecoration(labelText: 'عدد المقاعد',
              helperText: mode == 'TDM' ? 'بطولة TDM 1V1: 16 لاعباً' : null)),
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

  Future<void> deleteTournament(Map<String, dynamic> tournament) async {
    final name = (tournament['name'] ?? 'هذه البطولة').toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف البطولة نهائياً؟'),
        content: Text('سيتم حذف "$name" وتسجيلاتها ونتائجها المرتبطة. لا يمكن التراجع عن الحذف.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف نهائياً'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await Supabase.instance.client.from('tournaments').delete().eq('id', tournament['id']);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف البطولة نهائياً')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حذف البطولة: $e')),
      );
    }
  }

  Future<void> generateTdmBracket(Map<String, dynamic> tournament) async {
    try {
      final result = await Supabase.instance.client.rpc(
        'generate_tdm_1v1_bracket',
        params: {'p_tournament_id': tournament['id']},
      );
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('تم إنشاء جدول البطولة: $result مواجهة'),
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر إنشاء الجدول: $e'),
      ));
    }
  }

  Future<void> recordTdmBracketWinner(Map<String, dynamic> tournament) async {
    final client = Supabase.instance.client;
    try {
      final matches = List<Map<String, dynamic>>.from(
        await client.from('tdm_bracket_matches').select()
          .eq('tournament_id', tournament['id'])
          .eq('status', 'ready')
          .order('round_number').order('match_number'));
      if (matches.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا توجد مواجهة جاهزة لتسجيل نتيجتها حالياً.')));
        return;
      }
      final ids = <String>{};
      for (final m in matches) {
        if (m['player_a_registration_id'] != null) ids.add(m['player_a_registration_id'].toString());
        if (m['player_b_registration_id'] != null) ids.add(m['player_b_registration_id'].toString());
      }
      final players = List<Map<String, dynamic>>.from(
        await client.from('tournament_registrations').select('id,player_name').inFilter('id', ids.toList()));
      final names = {for (final p in players) p['id'].toString(): (p['player_name'] ?? 'لاعب').toString()};
      String matchId = matches.first['id'].toString();
      String winnerId = matches.first['player_a_registration_id'].toString();
      final ok = await showDialog<bool>(context: context, builder: (ctx) =>
        StatefulBuilder(builder: (ctx, setDialog) {
          final selected = matches.firstWhere((m) => m['id'].toString() == matchId);
          final a = selected['player_a_registration_id'].toString();
          final b = selected['player_b_registration_id'].toString();
          if (winnerId != a && winnerId != b) winnerId = a;
          return AlertDialog(
            title: const Text('تسجيل الفائز وتأهيله'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: matchId,
                decoration: const InputDecoration(labelText: 'المواجهة الجاهزة'),
                items: matches.map((m) {
                  final left = names[m['player_a_registration_id'].toString()] ?? 'لاعب';
                  final right = names[m['player_b_registration_id'].toString()] ?? 'لاعب';
                  return DropdownMenuItem(value: m['id'].toString(),
                    child: Text('$left × $right', overflow: TextOverflow.ellipsis));
                }).toList(),
                onChanged: (v) => setDialog(() {
                  matchId = v ?? matchId;
                  final next = matches.firstWhere((m) => m['id'].toString() == matchId);
                  winnerId = next['player_a_registration_id'].toString();
                })),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: winnerId,
                decoration: const InputDecoration(labelText: 'الفائز بالمواجهة'),
                items: [
                  DropdownMenuItem(value: a, child: Text(names[a] ?? 'اللاعب الأول')),
                  DropdownMenuItem(value: b, child: Text(names[b] ?? 'اللاعب الثاني')),
                ],
                onChanged: (v) => setDialog(() => winnerId = v ?? winnerId)),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ وتأهيل')),
            ],
          );
        }));
      if (ok == true) {
        await client.rpc('set_tdm_bracket_match_winner', params: {
          'p_match_id': matchId,
          'p_winner_registration_id': winnerId,
        });
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم تسجيل الفائز وتأهيله تلقائياً للدور التالي.')));
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تسجيل الفائز: $e')));
    }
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
            if (r['mode'] == 'TDM') ...[
              IconButton(
                tooltip: 'إنشاء جدول 16 لاعباً',
                icon: const Icon(Icons.account_tree, color: Color(0xFFFFD76A)),
                onPressed: () => generateTdmBracket(r)),
              IconButton(
                tooltip: 'تسجيل فائز وتأهيله',
                icon: const Icon(Icons.emoji_events, color: Color(0xFFFFD76A)),
                onPressed: () => recordTdmBracketWinner(r)),
            ],
            IconButton(
              tooltip: 'إضافة أو نشر كود الروم',
              icon: const Icon(Icons.videogame_asset, color: Color(0xFFFFC928)),
              onPressed: () => manageRoom(r)),
            PopupMenuButton<String>(
              tooltip: 'إدارة حالة البطولة',
              onSelected: (value) async {
                if (value == 'delete') {
                  await deleteTournament(r);
                  return;
                }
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
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'open', child: Text('فتح التسجيل')),
                const PopupMenuItem(value: 'live', child: Text('بدأت البطولة')),
                const PopupMenuItem(value: 'completed', child: Text('إنهاء البطولة')),
                const PopupMenuItem(value: 'cancelled', child: Text('إلغاء البطولة')),
                PopupMenuItem(
                  value: 'delete',
                  child: const Text('حذف البطولة نهائياً', style: TextStyle(color: Colors.red)),
                ),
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

  Future<List<Map<String,dynamic>>> loadTdmMatches() async =>
    await Supabase.instance.client.from('tdm_matches')
      .select('id,tournament_id,team_a_id,team_b_id,round1_winner_id,round2_winner_id,round3_winner_id,winner_team_id,status,created_at')
      .order('created_at', ascending: false).limit(100);

  Future<void> addTdmMatch() async {
    final tournaments = await loadTournaments();
    final teams = (await loadTeams()).where((t) => t['mode'] == 'SQUAD').toList();
    if (tournaments.isEmpty || teams.length < 2) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تحتاج بطولة وفريقين SQUAD على الأقل قبل إنشاء مواجهة TDM.')));
      return;
    }
    String tournamentId = tournaments.first['id'].toString();
    String teamA = teams[0]['id'].toString();
    String teamB = teams[1]['id'].toString();
    String r1 = 'none', r2 = 'none', r3 = 'none';
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) {
        final a = teams.firstWhere((t) => t['id'].toString() == teamA);
        final b = teams.firstWhere((t) => t['id'].toString() == teamB);
        List<DropdownMenuItem<String>> winnerItems() => [
          const DropdownMenuItem(value: 'none', child: Text('لم تُلعب')),
          DropdownMenuItem(value: teamA, child: Text(a['name'].toString())),
          DropdownMenuItem(value: teamB, child: Text(b['name'].toString())),
        ];
        return AlertDialog(
          title: const Text('مواجهة TDM • Best of 3'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: tournamentId, decoration: const InputDecoration(labelText: 'البطولة'),
              items: tournaments.map((t) => DropdownMenuItem(value: t['id'].toString(), child: Text(t['name'].toString()))).toList(),
              onChanged: (v) => setDialog(() => tournamentId = v ?? tournamentId)),
            DropdownButtonFormField<String>(
              value: teamA, decoration: const InputDecoration(labelText: 'الفريق الأول (SQUAD)'),
              items: teams.map((t) => DropdownMenuItem(value: t['id'].toString(), child: Text(t['name'].toString()))).toList(),
              onChanged: (v) => setDialog(() { teamA = v ?? teamA; if (teamA == teamB) teamB = teams.firstWhere((t) => t['id'].toString() != teamA)['id'].toString(); })),
            DropdownButtonFormField<String>(
              value: teamB, decoration: const InputDecoration(labelText: 'الفريق الثاني (SQUAD)'),
              items: teams.where((t) => t['id'].toString() != teamA).map((t) => DropdownMenuItem(value: t['id'].toString(), child: Text(t['name'].toString()))).toList(),
              onChanged: (v) => setDialog(() => teamB = v ?? teamB)),
            const Divider(),
            const Text('حدد الفائز بكل جولة؛ النظام يعلن الفائز بعد انتصارين.'),
            DropdownButtonFormField<String>(
              value: r1, decoration: const InputDecoration(labelText: 'الفائز بالجولة الأولى'),
              items: winnerItems(), onChanged: (v) => setDialog(() => r1 = v ?? 'none')),
            DropdownButtonFormField<String>(
              value: r2, decoration: const InputDecoration(labelText: 'الفائز بالجولة الثانية'),
              items: winnerItems(), onChanged: (v) => setDialog(() => r2 = v ?? 'none')),
            DropdownButtonFormField<String>(
              value: r3, decoration: const InputDecoration(labelText: 'الفائز بالجولة الثالثة (عند الحاجة)'),
              items: winnerItems(), onChanged: (v) => setDialog(() => r3 = v ?? 'none')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, r1 != 'none' && r2 != 'none' && teamA != teamB),
              child: const Text('حفظ المواجهة')),
          ],
        );
      }));
    if (ok == true) {
      try {
        await Supabase.instance.client.from('tdm_matches').insert({
          'tournament_id': tournamentId, 'team_a_id': teamA, 'team_b_id': teamB,
          'round1_winner_id': r1 == 'none' ? null : r1,
          'round2_winner_id': r2 == 'none' ? null : r2,
          'round3_winner_id': r3 == 'none' ? null : r3,
        });
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ المواجهة وحساب الفائز تلقائياً')));
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ المواجهة: ' + e.toString())));
      }
    }
  }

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
    Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      SizedBox(width: double.infinity, child: ElevatedButton.icon(
        onPressed: addResult, icon: const Icon(Icons.add), label: const Text('إضافة نتيجة Classic'))),
      const SizedBox(height: 8),
      SizedBox(width: double.infinity, child: OutlinedButton.icon(
        onPressed: addTdmMatch, icon: const Icon(Icons.sports_mma), label: const Text('إضافة مواجهة TDM • Best of 3'))),
    ])),
    Expanded(child: ListView(children: [
      const Padding(padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Text('مواجهات TDM', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
      FutureBuilder<List<Map<String,dynamic>>>(
        future: loadTdmMatches(),
        builder: (context, s) {
          if (s.hasError) return const Padding(padding: EdgeInsets.all(12), child: Text('تعذر تحميل مواجهات TDM. تأكد من تطبيق ملف SQL.'));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          if (s.data!.isEmpty) return const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد مواجهات TDM بعد'));
          return Column(children: s.data!.map((m) {
            final a = (m['team_a_id'] ?? '').toString();
            final b = (m['team_b_id'] ?? '').toString();
            final winner = (m['winner_team_id'] ?? '').toString();
            final status = (m['status'] ?? 'scheduled').toString();
            final aWins = [m['round1_winner_id'],m['round2_winner_id'],m['round3_winner_id']].where((v) => v == a).length;
            final bWins = [m['round1_winner_id'],m['round2_winner_id'],m['round3_winner_id']].where((v) => v == b).length;
            final aShort = a.substring(0, a.length > 8 ? 8 : a.length);
            final bShort = b.substring(0, b.length > 8 ? 8 : b.length);
            return Card(color: adminPanel, child: ListTile(
              leading: Icon(status == 'completed' ? Icons.emoji_events : Icons.sports_mma,
                color: status == 'completed' ? const Color(0xFFFFC928) : Colors.white70),
              title: Text('فريق ' + aShort + '  ' + aWins.toString() + ' - ' + bWins.toString() + '  فريق ' + bShort),
              subtitle: Text(status == 'completed' ? 'الفائز: ' + (winner == a ? 'الفريق الأول' : 'الفريق الثاني') : 'المواجهة جارية أو بانتظار الجولات'),
              trailing: Text(status == 'completed' ? 'فائز' : 'TDM'),
            ));
          }).toList());
        }),
      const Divider(),
      const Padding(padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Text('نتائج Classic', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
      FutureBuilder<List<Map<String,dynamic>>>(
        future: loadResults(),
        builder: (context, s) {
          if (s.hasError) return const Center(child: Text('تعذر تحميل النتائج'));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          return Column(children: s.data!.map((r) {
            final t = r['tournaments'] as Map<String,dynamic>?;
            return Card(color: adminPanel, child: ListTile(
              title: Text((r['player_name'] ?? '').toString()),
              subtitle: Text('PUBG ID: ' + (r['pubg_id'] ?? '').toString() + ' • ' + (t?['name'] ?? '-').toString()),
              trailing: Text('K ' + (r['kills'] ?? 0).toString() + ' / W ' + (r['wins'] ?? 0).toString()),
            ));
          }).toList());
        }),
    ])),
  ]);
}
