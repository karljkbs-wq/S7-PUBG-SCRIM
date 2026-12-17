import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xFF1B1230),
      child: Padding(padding: const EdgeInsets.all(14), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (banner.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(10),
            child: Image.network(banner,width:double.infinity,height:130,fit:BoxFit.cover,
              errorBuilder:(context,error,stack)=>const SizedBox.shrink())),
          Row(children: [
            Expanded(child: Text((row['name'] ?? 'بطولة S7').toString(),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            Chip(label: Text(mode)),
          ]),
          Text('الخريطة: ' + (row['map_name'] ?? 'غير محددة').toString()),
          if (date != null) Text('الموعد: ' + date.toLocal().toString()),
          Text('الجائزة: ' + (row['prize_pool'] ?? 0).toString()),
          Text('المقاعد: ' + (row['slots'] ?? '-').toString()),
          Text('الحالة: ' + (row['status'] ?? 'مفتوحة').toString()),
          if (!compact) Align(alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              onPressed: () => _register(context, row),
              icon: const Icon(Icons.how_to_reg),
              label: const Text('سجّل بالبطولة'))),
        ],
      )),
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
  if ((tournament['mode'] ?? 'SOLO').toString() != 'SOLO') {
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
