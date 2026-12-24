import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/ads_service.dart';

class TournamentsPage extends StatefulWidget {
  const TournamentsPage({super.key});
  @override
  State<TournamentsPage> createState() => _TournamentsPageState();
}
class _TournamentsPageState extends State<TournamentsPage> {
  late Future<List<Map<String,dynamic>>> future;
  Future<List<Map<String,dynamic>>> load() async =>
    await Supabase.instance.client.from('tournaments').select().order('start_at');
  @override
  void initState() { super.initState(); future = load(); }
  Future<void> refresh() async { setState(() => future = load()); await future; }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: refresh,
    child: FutureBuilder<List<Map<String,dynamic>>>(
      future: future,
      builder: (context, s) {
        if (s.hasError) return ListView(children: const [
          SizedBox(height: 100),
          Center(child: Text('تعذر تحميل البطولات. تأكد من إعداد قاعدة البيانات.')),
        ]);
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        if (s.data!.isEmpty) return ListView(children: const [
          SizedBox(height: 100), Center(child: Text('لا توجد بطولات حالياً')),
        ]);
        return ListView(padding: const EdgeInsets.all(14),
          children: s.data!.map((r) => TournamentCard(row: r)).toList());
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
    await Supabase.instance.client.from('tournaments').select().order('start_at').limit(3);
}

class TournamentCard extends StatelessWidget {
  final Map<String,dynamic> row;
  final bool compact;
  const TournamentCard({super.key, required this.row, this.compact=false});
  @override
  Widget build(BuildContext context) {
    final mode = (row['mode'] ?? 'SOLO').toString();
    final date = DateTime.tryParse((row['start_at'] ?? '').toString());
    final banner = (row['banner_url'] ?? '').toString();
    final status = (row['status'] ?? 'open').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF171126),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFF392653)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.22), blurRadius: 14, offset: const Offset(0, 7))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (banner.isNotEmpty)
            Image.network(banner, width: double.infinity, height: compact ? 105 : 145, fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => Container(
                height: compact ? 70 : 90,
                color: const Color(0xFF281A40),
                child: const Center(child: Icon(Icons.emoji_events, color: Color(0xFFB88BFF), size: 34)),
              ))
          else
            Container(
              height: compact ? 72 : 96,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFF43206F), Color(0xFF171126)]),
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
                  decoration: BoxDecoration(color: const Color(0xFF39205F), borderRadius: BorderRadius.circular(20)),
                  child: Text(mode, style: const TextStyle(color: Color(0xFFD8C0FF), fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                const Icon(Icons.map_outlined, size: 16, color: Color(0xFFB88BFF)),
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
                decoration: BoxDecoration(color: const Color(0xFF211735), borderRadius: BorderRadius.circular(13)),
                child: Row(children: [
                  const Icon(Icons.emoji_events, color: Color(0xFFFFC928), size: 20),
                  const SizedBox(width: 7),
                  const Text('الجائزة', style: TextStyle(color: Colors.white60, fontSize: 12)),
                  const Spacer(),
                  Text((row['prize_pool'] ?? 0).toString(), style: const TextStyle(color: Color(0xFFFFD34D), fontWeight: FontWeight.w900, fontSize: 17)),
                  const SizedBox(width: 12),
                  const Icon(Icons.groups_2_outlined, color: Color(0xFFB88BFF), size: 18),
                  const SizedBox(width: 4),
                  Text((row['slots'] ?? '-').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                ]),
              ),
              if (!compact) Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(children: [
                  SizedBox(width: double.infinity, child: _RegistrationButton(tournament: row)),
                  if (mode == 'TDM_1V1') ...[
                    const SizedBox(height: 8),
                    SizedBox(width: double.infinity, child: OutlinedButton.icon(
                      onPressed: () => _showTdmMatch(context, row),
                      icon: const Icon(Icons.sports_esports),
                      label: const Text('عرض المواجهة والجولات'),
                    )),
                  ],
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _RegistrationButton extends StatefulWidget {
  final Map<String, dynamic> tournament;
  const _RegistrationButton({required this.tournament});

  @override
  State<_RegistrationButton> createState() => _RegistrationButtonState();
}

class _RegistrationButtonState extends State<_RegistrationButton> {
  bool _loading = true;
  bool _registered = false;

  @override
  void initState() {
    super.initState();
    _checkRegistration();
  }

  Future<void> _checkRegistration() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() { _loading = false; _registered = false; });
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('tournament_registrations')
          .select('id')
          .eq('tournament_id', widget.tournament['id'])
          .eq('user_id', user.id)
          .limit(1)
          .maybeSingle();
      if (mounted) {
        setState(() {
          _registered = row != null;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const ElevatedButton(
        onPressed: null,
        child: Text('جارٍ التحقق من التسجيل...'),
      );
    }
    if (_registered) {
      return ElevatedButton.icon(
        onPressed: null,
        icon: const Icon(Icons.check_circle),
        label: Text('مسجل بالبطولة'),
      );
    }
    return ElevatedButton.icon(
      onPressed: _loading
          ? null
          : () async {
              setState(() => _loading = true);
              await _register(context, widget.tournament);
              await _checkRegistration();
            },
      icon: const Icon(Icons.how_to_reg),
      label: const Text('التسجيل في البطولة'),
    );
  }
}

Future<void> _register(BuildContext context, Map<String,dynamic> tournament) async {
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
  if (!['SOLO', 'TDM_1V1'].contains((tournament['mode'] ?? 'SOLO').toString())) {
    try {
      final membership = await client.from('team_members')
        .select('team_id,role,teams(name,mode)').eq('user_id',user.id).maybeSingle();
      if (membership == null) throw Exception('NO_TEAM');
      final team = Map<String,dynamic>.from(membership['teams'] as Map);
      if (team['mode'] != tournament['mode'] || membership['role'] != 'leader') throw Exception('WRONG_TEAM');
      teamId = membership['team_id'].toString();
      teamName = (team['name'] ?? '').toString();
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('بطولة ${tournament['mode']}: لازم تكون قائد فريق مكتمل من نفس النمط.')));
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
    // Show an interstitial before the confirmed registration. If no ad is ready,
    // the player can still complete registration without being blocked.
    await S7Ads.showInterstitialIfReady();
    if (!context.mounted) return;
    await client.from('tournament_registrations').insert({
      'tournament_id': tournament['id'],
      'user_id': user.id,
      'player_name': name.text.trim(),
      'pubg_id': pubg.text.trim(),
      'team_id': teamId,
      'team_name': teamName,
    });
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تسجيلك بالبطولة بنجاح')));
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تعذر التسجيل. قد تكون مسجلاً مسبقاً أو البطولة مغلقة.')));
  } finally { name.dispose(); pubg.dispose(); }
}


Future<void> _showTdmMatch(BuildContext context, Map<String, dynamic> tournament) async {
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  if (user == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('سجّل دخولك أولاً لعرض المواجهة.')));
    return;
  }
  try {
    final registration = await client.from('tournament_registrations')
        .select('id').eq('tournament_id', tournament['id'])
        .eq('user_id', user.id).maybeSingle();
    if (registration == null) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('سجّل بالبطولة أولاً حتى تشوف تفاصيل المواجهة.')));
      return;
    }
    final match = await client.from('tdm_1v1_matches')
        .select('id,status,winner_registration_id,player1_registration_id,player2_registration_id')
        .eq('tournament_id', tournament['id'])
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (match == null) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('المواجهة لم تُنشأ من الإدارة بعد.')));
      return;
    }
    // Load player details separately to avoid relying on PostgREST FK relationship names.
    final p1Result = await client.from('tournament_registrations')
        .select('id,player_name,pubg_id')
        .eq('id', match['player1_registration_id'])
        .maybeSingle();
    final p2Result = await client.from('tournament_registrations')
        .select('id,player_name,pubg_id')
        .eq('id', match['player2_registration_id'])
        .maybeSingle();
    if (p1Result == null || p2Result == null) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر العثور على بيانات أحد اللاعبين. تحقق من صلاحيات قراءة التسجيلات.')));
      return;
    }
    final rounds = await client.from('tdm_1v1_rounds').select()
        .eq('match_id', match['id']).order('round_number');
    if (!context.mounted) return;
    final p1 = Map<String, dynamic>.from(p1Result);
    final p2 = Map<String, dynamic>.from(p2Result);
    final myId = registration['id'].toString();
    final isP1 = match['player1_registration_id'].toString() == myId;
    final myName = isP1 ? p1['player_name'] : p2['player_name'];
    final opponent = isP1 ? p2['player_name'] : p1['player_name'];
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text('$myName ضد $opponent'),
      content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('حالة المواجهة: ${match['status']}'),
          const SizedBox(height: 8),
          ...rounds.map((r) {
            final a = (r['player1_score'] as num? ?? 0).toInt();
            final b = (r['player2_score'] as num? ?? 0).toInt();
            return Card(child: ListTile(
              title: Text('الجولة ${r['round_number']}'),
              subtitle: Text('Room Code: ${r['room_code'] ?? 'لم يُحدد'}'
                  '\nRoom ID: ${r['room_id'] ?? 'لم يُحدد'}'
                  '\nالنتيجة: ${isP1 ? a : b} - ${isP1 ? b : a}'),
            ));
          }),
          if (match['winner_registration_id'] != null)
            Text('انتهت المواجهة: الفائز هو ${match['winner_registration_id'].toString() == myId ? 'أنت' : 'الخصم'}'),
        ]),
      )),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
    ));
  } catch (error) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تعذر تحميل تفاصيل المواجهة: $error')));
  }
}
