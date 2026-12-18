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
      final row = await client.from('profiles').select()
          .eq('user_id', user.id).maybeSingle();
      if (row != null) {
        name.text = (row['player_name'] ?? '').toString();
        pubgId.text = (row['pubg_id'] ?? '').toString();
        bio.text = (row['bio'] ?? '').toString();
      }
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
      await client.from('profiles').upsert({
        'user_id': user.id,
        'player_name': name.text.trim(),
        'pubg_id': pubgId.text.trim(),
        'bio': bio.text.trim(),
      });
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
          _profileField(name, 'اسم اللاعب', Icons.person_outline),
          const SizedBox(height: 10),
          _profileField(pubgId, 'PUBG ID', Icons.gamepad_outlined),
          const SizedBox(height: 10),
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
