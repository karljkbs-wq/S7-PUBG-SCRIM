import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TournamentsPage extends StatefulWidget {
  const TournamentsPage({super.key});
  @override
  State<TournamentsPage> createState() => _TournamentsPageState();
}
class _TournamentsPageState extends State<TournamentsPage> {
  late Future<List<Map<String,dynamic>>> future;
  String search = '';
  String filter = 'الكل';

  Future<List<Map<String,dynamic>>> load() async =>
    await Supabase.instance.client.from('tournaments').select().neq('status', 'cancelled').order('start_at');

  @override
  void initState() { super.initState(); future = load(); }

  Future<void> refresh() async {
    final next = load();
    setState(() => future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: refresh,
    child: FutureBuilder<List<Map<String,dynamic>>>(
      future: future,
      builder: (context, s) {
        if (s.hasError) return ListView(children: const [
          SizedBox(height: 100),
          Center(child: Icon(Icons.cloud_off, size: 42, color: Colors.white38)),
          SizedBox(height: 12),
          Center(child: Text('تعذر تحميل البطولات. اسحب للأسفل لإعادة المحاولة.')),
        ]);
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final rows = s.data!.where((r) {
          final status = (r['status'] ?? 'open').toString().toLowerCase();
          final text = "${r['name'] ?? ''} ${r['map_name'] ?? ''} ${r['mode'] ?? ''}".toLowerCase();
          final matchesSearch = text.contains(search.trim().toLowerCase());
          final matchesFilter = filter == 'الكل' ||
              (filter == 'مفتوحة' && status == 'open') ||
              (filter == 'مباشر' && status == 'live') ||
              (filter == 'منتهية' && status == 'completed');
          return matchesSearch && matchesFilter;
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            const TdmResultsPanel(),
            const SizedBox(height: 14),
            TextField(
              onChanged: (v) => setState(() => search = v),
              decoration: InputDecoration(
                hintText: 'ابحث عن بطولة أو خريطة أو نمط',
                prefixIcon: const Icon(Icons.search, color: Color(0xFFFFC928)),
                suffixIcon: search.isEmpty ? null : IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => search = ''),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 4, children: ['الكل','مفتوحة','مباشر','منتهية'].map((v) =>
              ChoiceChip(
                label: Text(v),
                selected: filter == v,
                selectedColor: const Color(0xFF72551B),
                backgroundColor: const Color(0xFF111A2A),
                labelStyle: TextStyle(
                  color: filter == v ? const Color(0xFFFFD76A) : Colors.white70,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (_) => setState(() => filter = v),
              )).toList()),
            const SizedBox(height: 10),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 70),
                child: Center(child: Text('ماكو بطولات تطابق البحث حالياً')),
              )
            else
              ...rows.map((r) => TournamentCard(row: r)),
          ],
        );
      },
    ),
  );
}

class TournamentsPreview extends StatelessWidget {
  const TournamentsPreview({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String,dynamic>>>(
    future: _loadPreview(),
    builder: (context, s) {
      if (s.hasError) return const Text('البطولات ستظهر بعد إعداد قاعدة البيانات.');
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      if (s.data!.isEmpty) return const Text('لا توجد بطولات منشورة حالياً.');
      return Column(children: s.data!.map((r) => TournamentCard(row:r, compact:true)).toList());
    },
  );
  Future<List<Map<String,dynamic>>> _loadPreview() async =>
    await Supabase.instance.client.from('tournaments').select().neq('status', 'cancelled').order('start_at').limit(3);
}

class TournamentCard extends StatefulWidget {
  final Map<String,dynamic> row;
  final bool compact;
  const TournamentCard({super.key, required this.row, this.compact=false});
  @override
  State<TournamentCard> createState() => _TournamentCardState();
}

class _TournamentCardState extends State<TournamentCard> {
  late Future<int> participantCountFuture;
  late Future<bool> registrationStatusFuture;
  late Future<Map<String, dynamic>?> roomFuture;
  bool _registeredLocally = false;

  @override
  void initState() {
    super.initState();
    participantCountFuture = _loadParticipantCount();
    registrationStatusFuture = _loadRegistrationStatus();
    roomFuture = _loadRoomInfo();
  }

  Future<Map<String, dynamic>?> _loadRoomInfo() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return null;
    final registered = await _loadRegistrationStatus();
    if (!registered) return null;
    return await Supabase.instance.client
        .from('tournament_rooms')
        .select('room_id, room_password, published')
        .eq('tournament_id', widget.row['id'])
        .eq('published', true)
        .maybeSingle();
  }

  Future<bool> _loadRegistrationStatus() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return false;
    final result = await Supabase.instance.client
        .from('tournament_registrations')
        .select('id')
        .eq('tournament_id', widget.row['id'])
        .eq('user_id', user.id)
        .maybeSingle();
    return result != null;
  }

  Future<int> _loadParticipantCount() async {
    final result = await Supabase.instance.client.rpc('get_tournament_participant_counts');
    final rows = List<Map<String, dynamic>>.from(result as List);
    final match = rows.where((item) =>
      item['tournament_id'].toString() == widget.row['id'].toString());
    if (match.isEmpty) return 0;
    return int.tryParse(match.first['participant_count'].toString()) ?? 0;
  }

  void _refreshAfterRegistration() {
    if (!mounted) return;
    setState(() {
      // Update the button immediately after the insert succeeds; do not wait
      // for a second network read to reflect the new registration.
      _registeredLocally = true;
      participantCountFuture = _loadParticipantCount();
      registrationStatusFuture = _loadRegistrationStatus();
      roomFuture = _loadRoomInfo();
    });
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final compact = widget.compact;
    final mode = (row['mode'] ?? 'SOLO').toString();
    final date = DateTime.tryParse((row['start_at'] ?? '').toString());
    final banner = (row['banner_url'] ?? '').toString();
    final status = (row['status'] ?? 'open').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF111A2A),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFF34445C)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.22), blurRadius: 14, offset: const Offset(0, 7))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (banner.isNotEmpty)
            Image.network(banner, width: double.infinity, height: compact ? 105 : 145, fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => Container(
                height: compact ? 70 : 90,
                color: const Color(0xFF17263B),
                child: const Center(child: Icon(Icons.emoji_events, color: Color(0xFFFFD76A), size: 34)),
              ))
          else
            Container(
              height: compact ? 72 : 96,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFF1B3552), Color(0xFF101B2D)]),
              ),
              child: const Center(child: Icon(Icons.emoji_events, color: Color(0xFFFFC928), size: 36)),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text((row['name'] ?? 'بطولة S7').toString(),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: const Color(0xFF26364B), borderRadius: BorderRadius.circular(20)),
                  child: Text(mode, style: const TextStyle(color: Color(0xFFFFD76A), fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                const Icon(Icons.map_outlined, size: 16, color: Color(0xFFFFD76A)),
                const SizedBox(width: 5),
                Expanded(child: Text((row['map_name'] ?? 'غير محددة').toString(), style: const TextStyle(color: Colors.white70))),
                const Icon(Icons.circle, size: 7, color: Color(0xFF35D07F)),
                const SizedBox(width: 5),
                Text(status == 'open' ? 'مفتوحة' : status, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ]),
              if (date != null) Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Row(children: [
                  const Icon(Icons.calendar_month, size: 16, color: Color(0xFFFFC928)),
                  const SizedBox(width: 5),
                  Text(date.toLocal().toString().substring(0, 16), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: const Color(0xFF0B1422), borderRadius: BorderRadius.circular(13)),
                child: Row(children: [
                  const Icon(Icons.emoji_events, color: Color(0xFFFFC928), size: 20),
                  const SizedBox(width: 7),
                  const Text('الجائزة', style: TextStyle(color: Colors.white60, fontSize: 12)),
                  const Spacer(),
                  Text((row['prize_pool'] ?? 0).toString(), style: const TextStyle(color: Color(0xFFFFD34D), fontWeight: FontWeight.w900, fontSize: 17)),
                  const SizedBox(width: 12),
                  const Icon(Icons.groups_2_outlined, color: Color(0xFFFFD76A), size: 18),
                  const SizedBox(width: 4),
                  const Text('المشاركون', style: TextStyle(color: Colors.white60, fontSize: 11)),
                  const SizedBox(width: 5),
                  FutureBuilder<int>(
                    future: participantCountFuture,
                    builder: (context, snapshot) => Text(
                      snapshot.hasError ? '—' : (snapshot.data?.toString() ?? '...'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.event_seat, color: Color(0xFF35D07F), size: 18),
                  const SizedBox(width: 4),
                  const Text('المقاعد', style: TextStyle(color: Colors.white60, fontSize: 11)),
                  const SizedBox(width: 5),
                  Text((row['slots'] ?? '-').toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF35D07F))),
                ]),
              ),
              if (!compact) Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(width: double.infinity,
                  child: FutureBuilder<bool>(
                    future: registrationStatusFuture,
                    builder: (context, snapshot) {
                      final registered = _registeredLocally || snapshot.data == true;
                      return ElevatedButton.icon(
                        onPressed: registered || !snapshot.hasData
                            ? null
                            : () => _register(context, row,
                                onRegistered: _refreshAfterRegistration),
                        icon: Icon(registered ? Icons.check_circle : Icons.how_to_reg),
                        label: Text(registered
                            ? 'تم تسجيلك — البطولة باقية'
                            : 'التسجيل في البطولة'),
                      );
                    },
                  ),
                ),
              ),
              if (!compact)
                FutureBuilder<bool>(
                  future: registrationStatusFuture,
                  builder: (context, registration) {
                    if (!_registeredLocally && registration.data != true) {
                      return const SizedBox.shrink();
                    }
                    return FutureBuilder<Map<String, dynamic>?>(
                      future: roomFuture,
                      builder: (context, room) {
                        final data = room.data;
                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B1422),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: const Color(0xFF34445C)),
                          ),
                          child: room.hasError
                              ? const Text('تعذر تحميل معلومات الروم',
                                  style: TextStyle(color: Colors.white70))
                              : data == null
                                  ? const Row(children: [
                                      Icon(Icons.lock_clock, color: Color(0xFFFFD76A)),
                                      SizedBox(width: 8),
                                      Expanded(child: Text('لم يتم نشر الروم بعد',
                                          style: TextStyle(color: Colors.white70))),
                                    ])
                                  : Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Row(children: [
                                          Icon(Icons.videogame_asset, color: Color(0xFFFFD76A)),
                                          SizedBox(width: 7),
                                          Text('معلومات الروم',
                                              style: TextStyle(fontWeight: FontWeight.bold,
                                                  color: Color(0xFFFFD76A))),
                                        ]),
                                        const SizedBox(height: 10),
                                        _RoomValueRow(label: 'Room ID',
                                            value: (data['room_id'] ?? '').toString()),
                                        const SizedBox(height: 7),
                                        _RoomValueRow(label: 'Password',
                                            value: (data['room_password'] ?? '').toString()),
                                      ],
                                    ),
                        );
                      },
                    );
                  },
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _RoomValueRow extends StatelessWidget {
  final String label;
  final String value;
  const _RoomValueRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Row(children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
      SelectableText(value, style: const TextStyle(
          color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
    ])),
    IconButton(
      tooltip: 'نسخ',
      onPressed: value.isEmpty ? null : () {
        Clipboard.setData(ClipboardData(text: value));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم نسخ $label')));
      },
      icon: const Icon(Icons.copy, color: Color(0xFFFFD76A)),
    ),
  ]);
}

Future<void> _register(BuildContext context, Map<String,dynamic> tournament,
    {VoidCallback? onRegistered}) async {
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  if (user == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('سجّل دخولك من صفحة حسابي أولاً.')));
    return;
  }
  final name = TextEditingController();
  final pubg = TextEditingController();
  String? teamId;
  String? teamName;
  if ((tournament['mode'] ?? 'SOLO').toString() != 'SOLO') {
    try {
      final membership = await client.from('team_members')
        .select('team_id,role,teams(name,mode)').eq('user_id',user.id).maybeSingle();
      if (membership == null) throw Exception('NO_TEAM');
      final team = Map<String,dynamic>.from(membership['teams'] as Map);
      final requiredTeamMode = tournament['mode'] == 'TDM' ? 'DUO' : tournament['mode'];
      if (team['mode'] != requiredTeamMode || membership['role'] != 'leader') throw Exception('WRONG_TEAM');
      teamId = membership['team_id'].toString();
      teamName = (team['name'] ?? '').toString();
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('بطولة ${tournament['mode']}: لازم تكون قائد فريق DUO مكتمل من لاعبين اثنين.')));
      name.dispose(); pubg.dispose(); return;
    }
  }
  final formKey = GlobalKey<FormState>();
  final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
    title: const Text('التسجيل بالبطولة'),
    content: Form(key: formKey, child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: name, decoration: const InputDecoration(labelText: 'اسم اللاعب'),
          validator: (v) => v == null || v.trim().isEmpty ? 'مطلوب' : null),
        TextFormField(controller: pubg, decoration: const InputDecoration(labelText: 'PUBG ID'),
          validator: (v) => v == null || v.trim().isEmpty ? 'مطلوب' : null),
        if (teamName != null) Text('الفريق المسجل: $teamName'),
      ],
    ))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
      ElevatedButton(onPressed: () => Navigator.pop(ctx, formKey.currentState!.validate()),
        child: const Text('تأكيد')),
    ],
  ));
  if (ok != true) { name.dispose(); pubg.dispose(); return; }
  try {
    await client.from('tournament_registrations').insert({
      'tournament_id': tournament['id'],
      'user_id': user.id,
      'player_name': name.text.trim(),
      'pubg_id': pubg.text.trim(),
      'team_id': teamId,
      'team_name': teamName,
    });
    onRegistered?.call();
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تسجيلك بالبطولة بنجاح')));
  } on PostgrestException catch (error) {
    final raw = error.message.toLowerCase();
    String message;
    if (error.code == '23505' || raw.contains('duplicate key') || raw.contains('unique constraint')) {
      message = 'أنت مسجل مسبقاً في هذه البطولة.';
    } else if (raw.contains('registration is closed')) {
      message = 'التسجيل في هذه البطولة مغلق حالياً.';
    } else if (raw.contains('tournament is full')) {
      message = 'اكتملت مقاعد هذه البطولة.';
    } else if (raw.contains('team is not complete')) {
      message = 'الفريق غير مكتمل. أكمل أعضاء الفريق أولاً.';
    } else if (raw.contains('only the team leader')) {
      message = 'التسجيل متاح لقائد الفريق فقط.';
    } else if (raw.contains('team mode does not match')) {
      message = 'نمط الفريق لا يطابق نمط البطولة.';
    } else {
      message = 'خطأ من قاعدة البيانات: ${error.message}';
    }
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)));
  } catch (error) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تعذر إكمال التسجيل: $error')));
  } finally { name.dispose(); pubg.dispose(); }
}


class TdmResultsPanel extends StatefulWidget {
  const TdmResultsPanel({super.key});
  @override
  State<TdmResultsPanel> createState() => _TdmResultsPanelState();
}
class _TdmResultsPanelState extends State<TdmResultsPanel> {
  late Future<List<Map<String, dynamic>>> _future;
  @override
  void initState() { super.initState(); _future = _load(); }

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final matches = List<Map<String, dynamic>>.from(
      await client.from('tdm_matches').select().order('created_at', ascending: false).limit(50));
    if (matches.isEmpty) return [];
    final teamIds = <String>{};
    final tournamentIds = <String>{};
    for (final m in matches) {
      for (final key in ['team_a_id', 'team_b_id', 'winner_team_id']) {
        final id = m[key]?.toString();
        if (id != null && id.isNotEmpty) teamIds.add(id);
      }
      final id = m['tournament_id']?.toString();
      if (id != null && id.isNotEmpty) tournamentIds.add(id);
    }
    final teams = teamIds.isEmpty ? <Map<String, dynamic>>[] :
      List<Map<String, dynamic>>.from(await client.from('teams').select('id,name').inFilter('id', teamIds.toList()));
    final tournaments = tournamentIds.isEmpty ? <Map<String, dynamic>>[] :
      List<Map<String, dynamic>>.from(await client.from('tournaments').select('id,name').inFilter('id', tournamentIds.toList()));
    final teamNames = {for (final t in teams) t['id'].toString(): (t['name'] ?? 'فريق').toString()};
    final tournamentNames = {for (final t in tournaments) t['id'].toString(): (t['name'] ?? 'بطولة').toString()};
    return matches.map((m) {
      final item = Map<String, dynamic>.from(m);
      item['_team_a_name'] = teamNames[item['team_a_id']?.toString()] ?? 'الفريق الأول';
      item['_team_b_name'] = teamNames[item['team_b_id']?.toString()] ?? 'الفريق الثاني';
      item['_winner_name'] = teamNames[item['winner_team_id']?.toString()] ?? '';
      item['_tournament_name'] = tournamentNames[item['tournament_id']?.toString()] ?? 'بطولة TDM';
      return item;
    }).toList();
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFF0D1726), borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFFFC928).withOpacity(.42))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.sports_esports, color: Color(0xFFFFC928), size: 22),
        const SizedBox(width: 8),
        const Expanded(child: Text('نتائج مواجهات TDM', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
        IconButton(tooltip: 'تحديث النتائج', onPressed: _refresh,
          icon: const Icon(Icons.refresh, color: Color(0xFFFFD76A))),
      ]),
      const Text('نظام Best of 3 • أول فريق يحقق جولتين يفوز', style: TextStyle(color: Colors.white54, fontSize: 11)),
      const SizedBox(height: 10),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('تعذر تحميل نتائج TDM. تحقق من صلاحيات قاعدة البيانات.',
            style: TextStyle(color: Colors.white70, fontSize: 12));
          if (!snapshot.hasData) return const Center(child: Padding(
            padding: EdgeInsets.all(14), child: CircularProgressIndicator(color: Color(0xFFFFC928))));
          final rows = snapshot.data!;
          if (rows.isEmpty) return const Padding(padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: Text('لا توجد مواجهات TDM حالياً.', style: TextStyle(color: Colors.white60))));
          return Column(children: rows.map((m) {
            final a = m['team_a_id']?.toString();
            final b = m['team_b_id']?.toString();
            final roundWinners = [m['round1_winner_id']?.toString(), m['round2_winner_id']?.toString(), m['round3_winner_id']?.toString()];
            final aScore = roundWinners.where((id) => id != null && id == a).length;
            final bScore = roundWinners.where((id) => id != null && id == b).length;
            final completed = m['status'] == 'completed';
            final winner = (m['_winner_name'] ?? '').toString();
            return Container(
              width: double.infinity, margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFF111A2A), borderRadius: BorderRadius.circular(14),
                border: Border.all(color: completed ? const Color(0xFFFFC928).withOpacity(.45) : const Color(0xFF34445C))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((m['_tournament_name'] ?? 'بطولة TDM').toString(),
                  style: const TextStyle(color: Color(0xFFFFD76A), fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 9),
                Row(children: [
                  Expanded(child: Text((m['_team_a_name'] ?? 'الفريق الأول').toString(), maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800))),
                  Text('$aScore - $bScore', style: const TextStyle(color: Color(0xFFFFD34D), fontSize: 20, fontWeight: FontWeight.w900)),
                  Expanded(child: Text((m['_team_b_name'] ?? 'الفريق الثاني').toString(), textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800))),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 7, runSpacing: 5, children: List.generate(3, (i) {
                  final id = roundWinners[i];
                  final label = id == null ? 'لم تلعب' : id == a ? 'فاز الفريق الأول' : 'فاز الفريق الثاني';
                  return Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(color: const Color(0xFF26364B), borderRadius: BorderRadius.circular(8)),
                    child: Text('ج${i + 1}: $label', style: const TextStyle(fontSize: 10, color: Colors.white70)));
                })),
                const SizedBox(height: 7),
                Row(children: [
                  Icon(completed ? Icons.emoji_events : Icons.hourglass_top, size: 16, color: const Color(0xFFFFC928)),
                  const SizedBox(width: 5),
                  Expanded(child: Text(completed ? 'الفائز: $winner' : 'المواجهة ${m['status'] == 'live' ? 'مستمرة' : 'مجدولة'}',
                    style: TextStyle(color: completed ? const Color(0xFFFFD76A) : Colors.white60,
                      fontWeight: FontWeight.bold, fontSize: 12))),
                ]),
              ]),
            );
          }).toList());
        },
      ),
    ]),
  );
}
