import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TeamsPage extends StatefulWidget {
  const TeamsPage({super.key});
  @override
  State<TeamsPage> createState() => _TeamsPageState();
}

class _TeamsPageState extends State<TeamsPage> {
  final client = Supabase.instance.client;
  late Future<List<Map<String,dynamic>>> teams;
  @override
  void initState() { super.initState(); teams = _load(); }

  Future<List<Map<String,dynamic>>> _load() async {
    final user = client.auth.currentUser;
    if (user == null) return [];
    final rows = await client.from('team_members')
      .select('team_id,player_name,pubg_id,role,teams(id,name,mode,invite_code,owner_id)')
      .eq('user_id', user.id).order('created_at', ascending: false);
    return rows.map((e) => Map<String,dynamic>.from(e)).toList();
  }
  void _refresh() => setState(() => teams = _load());

  Future<void> _createTeam() async {
    final user = client.auth.currentUser;
    if (user == null) { _message('سجّل دخولك أولاً'); return; }
    final name = TextEditingController();
    final player = TextEditingController();
    final pubg = TextEditingController();
    String mode = 'SQUAD';
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('إنشاء فريق'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الفريق')),
          TextField(controller: player, decoration: const InputDecoration(labelText: 'اسمك داخل اللعبة')),
          TextField(controller: pubg, decoration: const InputDecoration(labelText: 'PUBG ID')),
          DropdownButtonFormField<String>(value: mode,
            items: ['DUO','SQUAD'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(),
            onChanged: (v) => setDialog(() => mode = v ?? 'SQUAD'),
            decoration: const InputDecoration(labelText: 'نوع الفريق')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx,name.text.trim().isNotEmpty &&
            player.text.trim().isNotEmpty && pubg.text.trim().isNotEmpty), child: const Text('إنشاء')),
        ],
      )));
    if (ok == true) {
      try {
        await client.rpc('create_team_with_leader', params: {
          'p_name': name.text.trim(),
          'p_mode': mode,
          'p_player_name': player.text.trim(),
          'p_pubg_id': pubg.text.trim(),
        });
        _message('تم إنشاء الفريق بنجاح');
        _refresh();
      } catch (_) { _message('تعذر إنشاء الفريق. تأكد من إعداد قاعدة البيانات وأنك لست عضواً بفريق آخر.'); }
    }
    name.dispose(); player.dispose(); pubg.dispose();
  }

  Future<void> _joinTeam() async {
    final user = client.auth.currentUser;
    if (user == null) { _message('سجّل دخولك أولاً'); return; }
    final code = TextEditingController();
    final player = TextEditingController();
    final pubg = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('الانضمام لفريق'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: code, textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'رمز الدعوة')),
        TextField(controller: player, decoration: const InputDecoration(labelText: 'اسمك داخل اللعبة')),
        TextField(controller: pubg, decoration: const InputDecoration(labelText: 'PUBG ID')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx,code.text.trim().isNotEmpty &&
          player.text.trim().isNotEmpty && pubg.text.trim().isNotEmpty), child: const Text('انضمام')),
      ],
    ));
    if (ok == true) {
      try {
        await client.rpc('join_team_by_code', params: {
          'p_invite_code': code.text.trim().toUpperCase(),
          'p_player_name': player.text.trim(),
          'p_pubg_id': pubg.text.trim(),
        });
        _message('تم الانضمام للفريق');
        _refresh();
      } catch (_) { _message('رمز الدعوة غير صحيح أو أنت مسجل بفريق مسبقاً.'); }
    }
    code.dispose(); player.dispose(); pubg.dispose();
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = client.auth.currentUser != null;
    return Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: Row(children: [
        Expanded(child: ElevatedButton.icon(onPressed: _createTeam,
          icon: const Icon(Icons.add), label: const Text('إنشاء فريق'))),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton.icon(onPressed: _joinTeam,
          icon: const Icon(Icons.group_add), label: const Text('رمز دعوة'))),
      ])),
      Expanded(child: !loggedIn
        ? const Center(child: Text('سجّل دخولك حتى تنشئ فريق أو تنضم لفريق'))
        : FutureBuilder<List<Map<String,dynamic>>>(future: teams, builder: (context,s) {
          if (s.hasError) return const Center(child: Text('تعذر تحميل الفرق. نفّذ تحديث قاعدة البيانات.'));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          if (s.data!.isEmpty) return const Center(child: Text('ما عندك فريق حالياً'));
          return ListView(padding: const EdgeInsets.all(12), children: s.data!.map((m) {
            final t = Map<String,dynamic>.from(m['teams'] as Map);
            final code = (t['invite_code'] ?? '').toString();
            return Container(margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF24183A), Color(0xFF151020)]), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF493264))), child: Padding(
              padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [const Icon(Icons.shield, color: Color(0xFFFFC928), size: 25), const SizedBox(width: 9), Expanded(child: Text((t['name'] ?? 'فريق').toString(), style: const TextStyle(fontSize:18,fontWeight:FontWeight.w900))) ]),
                Text('النمط: ' + (t['mode'] ?? '').toString()),
                Text('دورك: ' + (m['role'] ?? 'member').toString()),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text('رمز الدعوة: $code', style: const TextStyle(fontWeight:FontWeight.bold))),
                  IconButton(onPressed: () async {
                    await Clipboard.setData(ClipboardData(text:code));
                    _message('تم نسخ رمز الدعوة');
                  }, icon: const Icon(Icons.copy)),
                ]),
              ]),
            ));
          }).toList());
        })),
    ]);
  }
}
