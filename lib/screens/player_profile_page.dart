import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PlayerProfilePage extends StatefulWidget {
  const PlayerProfilePage({super.key});
  @override
  State<PlayerProfilePage> createState() => _PlayerProfilePageState();
}

class _PlayerProfilePageState extends State<PlayerProfilePage> {
  final client = Supabase.instance.client;
  final name = TextEditingController();
  final pubgId = TextEditingController();
  final bio = TextEditingController();
  bool loading = true;
  bool saving = false;
  String error = '';
  Map<String,dynamic>? stats;
  StreamSubscription<AuthState>? authSubscription;

  @override
  void initState() {
    super.initState();
    authSubscription = client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn || data.event == AuthChangeEvent.initialSession) {
        if (client.auth.currentUser != null) {
          if (mounted) setState(() { loading = true; error = ''; });
          load();
        }
      } else if (data.event == AuthChangeEvent.signedOut) {
        name.clear(); pubgId.clear(); bio.clear(); stats = null;
        if (mounted) setState(() { loading = false; error = 'سجّل الدخول أولاً'; });
      }
    });
    load();
  }
  @override
  void dispose() {
    authSubscription?.cancel();
    name.dispose(); pubgId.dispose(); bio.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final user = client.auth.currentUser;
    if (user == null) { if (mounted) setState(() { loading=false; error='سجّل الدخول أولاً'; }); return; }
    try {
      final row = await client.from('profiles').select().eq('user_id',user.id).maybeSingle();
      if (row != null) {
        name.text = (row['player_name'] ?? '').toString();
        pubgId.text = (row['pubg_id'] ?? '').toString();
        bio.text = (row['bio'] ?? '').toString();
      }
      if (pubgId.text.isNotEmpty) {
        stats = await client.from('leaderboard').select()
          .eq('pubg_id',pubgId.text).maybeSingle();
      }
    } catch (_) { error='تعذر تحميل الملف. تأكد من تحديث قاعدة البيانات.'; }
    if (mounted) setState(() => loading=false);
  }

  Future<void> save() async {
    final user = client.auth.currentUser;
    if (user == null || name.text.trim().isEmpty || pubgId.text.trim().isEmpty) return;
    setState(() { saving=true; error=''; });
    try {
      await client.from('profiles').upsert({
        'user_id':user.id,'player_name':name.text.trim(),
        'pubg_id':pubgId.text.trim(),'bio':bio.text.trim(),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content:Text('تم حفظ ملف اللاعب')));
      await load();
    } catch (_) { error='تعذر حفظ البيانات. حاول بعد التأكد من SQL.'; }
    if (mounted) setState(() => saving=false);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child:CircularProgressIndicator());
    if (client.auth.currentUser==null) return Center(child:Text(error));
    return ListView(padding:const EdgeInsets.all(18),children:[
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF43206F),Color(0xFF171126)]),borderRadius:BorderRadius.circular(22),border:Border.all(color:const Color(0xFF6B459A))),child:const Column(children:[Icon(Icons.account_circle,size:72,color:Color(0xFFFFC928)),Text('S7 PLAYER CARD',style:TextStyle(letterSpacing:2,fontWeight:FontWeight.w900,color:Colors.white70)),SizedBox(height:5),Text('ملف اللاعب الاحترافي',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900))])),
      const Center(child:Text('ملف اللاعب الاحترافي',style:TextStyle(fontSize:21,fontWeight:FontWeight.bold))),
      const SizedBox(height:18),
      TextField(controller:name,decoration:const InputDecoration(labelText:'اسم اللاعب')),
      const SizedBox(height:10),
      TextField(controller:pubgId,decoration:const InputDecoration(labelText:'PUBG ID')),
      const SizedBox(height:10),
      TextField(controller:bio,maxLines:3,decoration:const InputDecoration(labelText:'نبذة عن اللاعب')),
      const SizedBox(height:12),
      ElevatedButton.icon(onPressed:saving?null:save,icon:const Icon(Icons.save),
        label:Text(saving?'جارٍ الحفظ...':'حفظ الملف')),
      if(error.isNotEmpty) Text(error,style:const TextStyle(color:Colors.orange)),
      const Divider(height:30),
      const Text('إحصائيات اللاعب',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      if(stats==null) const Text('ستظهر الإحصائيات بعد اعتماد نتائج تحمل PUBG ID نفسه.')
      else Wrap(spacing:10,runSpacing:10,children:[
        _Stat(label:'القتلات',value:stats!['kills']),
        _Stat(label:'الفوز',value:stats!['wins']),
        _Stat(label:'الجوائز',value:stats!['prize_total']),
      ]),
    ]);
  }
}

class _Stat extends StatelessWidget {
  final String label; final Object? value;
  const _Stat({required this.label,required this.value});
  @override
  Widget build(BuildContext context)=>Chip(
    avatar:const Icon(Icons.emoji_events_outlined,size:18),
    label:Text('$label: ${value ?? 0}'));
}
