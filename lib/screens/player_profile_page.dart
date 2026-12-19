import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _purple = Color(0xFF9B5CFF);
const _gold = Color(0xFFFFC928);
const _surface = Color(0xFF171126);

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
  bool editing = false;
  bool plusActive = false;
  String error = '';
  Map<String, dynamic>? stats;
  StreamSubscription<AuthState>? authSubscription;

  @override
  void initState() {
    super.initState();
    authSubscription = client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn ||
          data.event == AuthChangeEvent.initialSession) {
        if (client.auth.currentUser != null) {
          if (mounted) setState(() { loading = true; error = ''; });
          load();
        }
      } else if (data.event == AuthChangeEvent.signedOut) {
        name.clear();
        pubgId.clear();
        bio.clear();
        stats = null;
        if (mounted) setState(() { loading = false; error = 'سجّل الدخول أولاً'; });
      }
    });
    load();
  }

  @override
  void dispose() {
    authSubscription?.cancel();
    name.dispose();
    pubgId.dispose();
    bio.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final user = client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() { loading = false; error = 'سجّل الدخول أولاً'; });
      return;
    }
    try {
      var row = await client.from('profiles').select()
          .eq('user_id', user.id).maybeSingle();
      // New accounts may not have a profile row yet. Create only the empty
      // default row; never overwrite an existing player name or PUBG ID.
      if (row == null) {
        await client.from('profiles').insert({'user_id': user.id});
        row = await client.from('profiles').select()
            .eq('user_id', user.id).single();
      }
      name.text = (row['player_name'] ?? '').toString();
      pubgId.text = (row['pubg_id'] ?? '').toString();
      bio.text = (row['bio'] ?? '').toString();
      plusActive = row['plus_until'] != null &&
          DateTime.tryParse(row['plus_until'].toString())
              ?.isAfter(DateTime.now()) == true;
      if (pubgId.text.isNotEmpty) {
        stats = await client.from('leaderboard').select()
            .eq('pubg_id', pubgId.text).maybeSingle();
      } else {
        stats = null;
      }
    } catch (_) {
      error = 'تعذر تحميل الملف. تأكد من تحديث قاعدة البيانات.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> save() async {
    final user = client.auth.currentUser;
    if (user == null || name.text.trim().isEmpty || pubgId.text.trim().isEmpty) {
      setState(() => error = 'أدخل اسم اللاعب و PUBG ID.');
      return;
    }
    setState(() { saving = true; error = ''; });
    try {
      await client.from('profiles').update({'bio': bio.text.trim()}).eq('user_id', user.id);
      await load();
      if (mounted) {
        setState(() { editing = false; saving = false; });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ ملف اللاعب')));
      }
    } catch (_) {
      if (mounted) setState(() { error = 'تعذر حفظ البيانات. حاول مرة أخرى.'; saving = false; });
    }
  }

  Future<void> requestOrder(String product, int amount, {String? requestedName, String? requestedId}) async {
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      await client.from('billing_orders').insert({
        'user_id': user.id,
        'product_key': product,
        'amount_iqd': amount,
        if (requestedName != null) 'requested_player_name': requestedName,
        if (requestedId != null) 'requested_pubg_id': requestedId,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إرسال الطلب للمراجعة. لم يتم تفعيل الخدمة أو تأكيد الدفع بعد.')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إرسال الطلب. تأكد من تطبيق تحديث قاعدة البيانات.')));
    }
  }

  Future<void> showChangeDialog({required bool changeName, required bool changeId}) async {
    final nameController = TextEditingController(text: name.text);
    final idController = TextEditingController(text: pubgId.text);
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('طلب تغيير بيانات اللاعب'),
      content: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (changeName) TextFormField(controller: nameController, decoration: const InputDecoration(labelText: 'الاسم الجديد'), validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل الاسم' : null),
        if (changeId) TextFormField(controller: idController, decoration: const InputDecoration(labelText: 'PUBG ID الجديد'), validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل PUBG ID' : null),
        const SizedBox(height: 8),
        Text('السعر: ${changeName && changeId ? 6000 : 3000} د.ع'),
        const Text('هذا طلب تجريبي للمراجعة، وليس دفعاً إلكترونياً.', style: TextStyle(color: Colors.orangeAccent, fontSize: 12)),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () {
          if (!(formKey.currentState?.validate() ?? false)) return;
          Navigator.pop(dialogContext);
          requestOrder(changeName && changeId ? 'profile_change' : changeName ? 'player_name_change' : 'pubg_id_change',
            changeName && changeId ? 6000 : 3000,
            requestedName: changeName ? nameController.text.trim() : null,
            requestedId: changeId ? idController.text.trim() : null);
        }, child: const Text('إرسال الطلب')),
      ],
    ));
    nameController.dispose();
    idController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Padding(
      padding: EdgeInsets.all(30),
      child: Center(child: CircularProgressIndicator()),
    );
    if (client.auth.currentUser == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text(error, style: const TextStyle(color: Colors.white70))),
      );
    }

    final playerName = name.text.trim().isEmpty ? 'لاعب S7' : name.text.trim();
    final playerId = pubgId.text.trim().isEmpty ? 'اربط حساب PUBG' : pubgId.text.trim();

    return ListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF39205F), Color(0xFF1B1230), Color(0xFF100B1D)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _purple.withOpacity(.45)),
          ),
          child: Column(children: [
            Row(children: [
              Container(
                width: 68, height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(colors: [_gold, _purple]),
                  boxShadow: [BoxShadow(color: _purple.withOpacity(.35), blurRadius: 18)],
                ),
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: CircleAvatar(
                    backgroundColor: Color(0xFF171126),
                    child: Icon(Icons.person, size: 38, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('PLAYER PROFILE', style: TextStyle(
                    color: _gold, fontSize: 10, letterSpacing: 1.5,
                    fontWeight: FontWeight.w900)),
                  const SizedBox(height: 5),
                  Text(playerName, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text('PUBG ID: $playerId',
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              )),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: _gold.withOpacity(.13),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _gold.withOpacity(.35)),
                ),
                child: const Text('S7', style: TextStyle(
                  color: _gold, fontWeight: FontWeight.w900)),
              ),
            ]),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(.18),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Text(
                bio.text.trim().isEmpty ? 'لا توجد نبذة شخصية بعد.' : bio.text.trim(),
                style: const TextStyle(color: Colors.white70, height: 1.5),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        Row(children: [
          const Expanded(child: Text('إحصائيات اللاعب',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          Text('S7 ARENA', style: TextStyle(
            color: Colors.white.withOpacity(.45), fontSize: 10, letterSpacing: 1.2)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _StatCard(icon: Icons.flash_on, label: 'القتلات', value: stats?['kills'])),
          const SizedBox(width: 9),
          Expanded(child: _StatCard(icon: Icons.emoji_events, label: 'الفوز', value: stats?['wins'])),
          const SizedBox(width: 9),
          Expanded(child: _StatCard(icon: Icons.workspace_premium, label: 'الجوائز', value: stats?['prize_total'])),
        ]),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: _gold.withOpacity(.25))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Icon(Icons.workspace_premium, color: _gold), const SizedBox(width: 8), const Expanded(child: Text('S7 SCRIM PLUS', style: TextStyle(fontWeight: FontWeight.w900))), Text(plusActive ? 'مفعّل' : 'غير مشترك', style: TextStyle(color: plusActive ? Colors.greenAccent : Colors.white60))]),
            const SizedBox(height: 8),
            const Text('شهري 5,000 د.ع أو سنوي 50,000 د.ع — يزيل جميع الإعلانات.', style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              OutlinedButton(onPressed: () => requestOrder('plus_monthly', 5000), child: const Text('PLUS شهري')),
              OutlinedButton(onPressed: () => requestOrder('plus_yearly', 50000), child: const Text('PLUS سنوي')),
            ]),
            const Divider(),
            const Text('تغيير بيانات اللاعب', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              OutlinedButton(onPressed: () => showChangeDialog(changeName: true, changeId: false), child: const Text('تغيير الاسم • 3,000')),
              OutlinedButton(onPressed: () => showChangeDialog(changeName: false, changeId: true), child: const Text('تغيير ID • 3,000')),
              OutlinedButton(onPressed: () => showChangeDialog(changeName: true, changeId: true), child: const Text('تغيير الاثنين • 6,000')),
            ]),
          ]),
        ),
        const SizedBox(height: 20),
        Row(children: [
          const Expanded(child: Text('بيانات الحساب',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          TextButton.icon(
            onPressed: () => setState(() => editing = !editing),
            icon: Icon(editing ? Icons.close : Icons.edit_outlined, size: 17),
            label: Text(editing ? 'إلغاء' : 'تعديل'),
          ),
        ]),
        if (editing) ...[
          _profileField(bio, 'نبذة عن اللاعب', Icons.notes, maxLines: 3),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: saving ? null : save,
              icon: const Icon(Icons.save_outlined),
              label: Text(saving ? 'جارٍ الحفظ...' : 'حفظ التعديلات'),
            ),
          ),
        ] else ...[
          _InfoTile(icon: Icons.person_outline, title: 'اسم اللاعب', value: playerName),
          _InfoTile(icon: Icons.sports_esports, title: 'PUBG ID', value: playerId),
          _InfoTile(icon: Icons.info_outline, title: 'النبذة', value: bio.text.trim().isEmpty ? '—' : bio.text.trim()),
        ],
        if (error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(error, style: const TextStyle(color: Colors.orangeAccent)),
          ),
      ],
    );
  }

  Widget _profileField(TextEditingController controller, String label, IconData icon,
      {int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: _purple),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Object? value;
  const _StatCard({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 7),
    decoration: BoxDecoration(
      color: _surface,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: _purple.withOpacity(.2)),
    ),
    child: Column(children: [
      Icon(icon, color: _gold, size: 22),
      const SizedBox(height: 8),
      Text('${value ?? 0}', maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
    ]),
  );
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  const _InfoTile({required this.icon, required this.title, required this.value});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
    decoration: BoxDecoration(
      color: _surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white.withOpacity(.06)),
    ),
    child: Row(children: [
      Icon(icon, color: _purple, size: 20),
      const SizedBox(width: 11),
      Text(title, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      const Spacer(),
      Flexible(child: Text(value, textAlign: TextAlign.end,
        maxLines: 2, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700))),
    ]),
  );
}
