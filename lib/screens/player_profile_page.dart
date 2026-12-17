import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _gold = Color(0xFFFFC928);
const _goldDark = Color(0xFF9A6900);
const _black = Color(0xFF090909);
const _panel = Color(0xFF191919);

class PlayerProfilePage extends StatefulWidget {
  const PlayerProfilePage({super.key});
  @override
  State<PlayerProfilePage> createState() => _PlayerProfilePageState();
}

class _PlayerProfilePageState extends State<PlayerProfilePage> {
  final client = Supabase.instance.client;
  final picker = ImagePicker();
  final name = TextEditingController();
  final pubgId = TextEditingController();
  final bio = TextEditingController();
  bool loading = true;
  bool saving = false;
  bool uploadingAvatar = false;
  String error = '';
  String? avatarUrl;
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
        avatarUrl = null;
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
      final row = await client.from('profiles').select().eq('user_id', user.id).maybeSingle();
      if (row != null) {
        name.text = (row['player_name'] ?? '').toString();
        pubgId.text = (row['pubg_id'] ?? '').toString();
        bio.text = (row['bio'] ?? '').toString();
        avatarUrl = row['avatar_url']?.toString();
      }
      if (pubgId.text.isNotEmpty) {
        stats = await client.from('leaderboard').select()
            .eq('pubg_id', pubgId.text).maybeSingle();
      } else {
        stats = null;
      }
    } catch (_) {
      error = 'تعذر تحميل الملف. حاول مرة ثانية.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> chooseAvatar() async {
    if (uploadingAvatar) return;
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      final image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (image == null) return;
      setState(() { uploadingAvatar = true; error = ''; });
      final bytes = await image.readAsBytes();
      final extension = image.name.contains('.')
          ? image.name.split('.').last.toLowerCase()
          : 'jpg';
      final safeExtension = ['jpg', 'jpeg', 'png', 'webp'].contains(extension)
          ? extension : 'jpg';
      final path = '${user.id}/avatar.$safeExtension';
      await client.storage.from('avatars').uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          upsert: true,
          contentType: image.mimeType ?? 'image/jpeg',
        ),
      );
      final url = client.storage.from('avatars').getPublicUrl(path);
      await client.from('profiles').upsert({
        'user_id': user.id,
        'player_name': name.text.trim(),
        'pubg_id': pubgId.text.trim(),
        'bio': bio.text.trim(),
        'avatar_url': '$url?v=${DateTime.now().millisecondsSinceEpoch}',
      });
      if (mounted) {
        setState(() => avatarUrl = '$url?v=${DateTime.now().millisecondsSinceEpoch}');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث صورة الحساب')),
        );
      }
    } on StorageException catch (e) {
      if (mounted) setState(() => error = 'تعذر رفع الصورة: ${e.message}');
    } catch (_) {
      if (mounted) setState(() => error = 'تعذر تحديث الصورة. تأكد من إعداد مساحة الصور.');
    } finally {
      if (mounted) setState(() => uploadingAvatar = false);
    }
  }

  Future<void> save() async {
    final user = client.auth.currentUser;
    if (user == null || name.text.trim().isEmpty || pubgId.text.trim().isEmpty) {
      setState(() => error = 'اكتب اسم اللاعب و PUBG ID أولاً.');
      return;
    }
    setState(() { saving = true; error = ''; });
    try {
      await client.from('profiles').upsert({
        'user_id': user.id,
        'player_name': name.text.trim(),
        'pubg_id': pubgId.text.trim(),
        'bio': bio.text.trim(),
        'avatar_url': avatarUrl,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ ملف اللاعب')),
        );
      }
      await load();
    } catch (_) {
      if (mounted) setState(() => error = 'تعذر حفظ البيانات. حاول بعد التأكد من SQL.');
    }
    if (mounted) setState(() => saving = false);
  }

  Widget _goldField({required TextEditingController controller, required String label,
    IconData? icon, int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : Icon(icon, color: _gold),
        filled: true,
        fillColor: _panel,
        labelStyle: const TextStyle(color: Colors.white60),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: _gold.withOpacity(.22)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: _gold, width: 1.4),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator(color: _gold));
    if (client.auth.currentUser == null) {
      return Center(child: Text(error, style: const TextStyle(color: Colors.white70)));
    }
    return Container(
      color: _black,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF332300), Color(0xFF17130A), Color(0xFF090909)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _gold.withOpacity(.7)),
              boxShadow: [BoxShadow(color: _gold.withOpacity(.12), blurRadius: 22)],
            ),
            child: Column(children: [
              const Text('S7 SCRIM • PLAYER CARD',
                style: TextStyle(color: _gold, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
              const SizedBox(height: 16),
              Stack(alignment: Alignment.bottomRight, children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _gold, width: 3),
                    boxShadow: [BoxShadow(color: _gold.withOpacity(.35), blurRadius: 18)],
                  ),
                  child: CircleAvatar(
                    radius: 57,
                    backgroundColor: const Color(0xFF292114),
                    backgroundImage: avatarUrl == null || avatarUrl!.isEmpty
                        ? null : NetworkImage(avatarUrl!),
                    child: avatarUrl == null || avatarUrl!.isEmpty
                        ? const Icon(Icons.person, size: 62, color: _gold)
                        : null,
                  ),
                ),
                Material(
                  color: _gold,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: uploadingAvatar ? null : chooseAvatar,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: uploadingAvatar
                          ? const SizedBox(width: 19, height: 19,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                          : const Icon(Icons.camera_alt, color: Colors.black, size: 20),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Text(name.text.isEmpty ? 'لاعب S7' : name.text,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
              const Text('S7 PLAYER', style: TextStyle(color: _gold, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('اضغط على الكاميرا لتغيير صورة الحساب',
                style: TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _statCard('القتلات', stats?['kills'], Icons.gps_fixed)),
            const SizedBox(width: 8),
            Expanded(child: _statCard('الفوز', stats?['wins'], Icons.emoji_events)),
            const SizedBox(width: 8),
            Expanded(child: _statCard('الجوائز', stats?['prize_total'], Icons.stars)),
          ]),
          const SizedBox(height: 20),
          const Text('معلومات اللاعب',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _gold)),
          const SizedBox(height: 12),
          _goldField(controller: name, label: 'اسم اللاعب', icon: Icons.person_outline),
          const SizedBox(height: 11),
          _goldField(controller: pubgId, label: 'PUBG ID', icon: Icons.tag),
          const SizedBox(height: 11),
          _goldField(controller: bio, label: 'نبذة عن اللاعب', icon: Icons.info_outline, maxLines: 3),
          const SizedBox(height: 14),
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              onPressed: saving ? null : save,
              icon: const Icon(Icons.save_outlined),
              label: Text(saving ? 'جارٍ الحفظ...' : 'حفظ التغييرات',
                style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
          if (error.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(error, style: const TextStyle(color: Colors.orangeAccent)),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, Object? value, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: _gold.withOpacity(.38)),
    ),
    child: Column(children: [
      Icon(icon, color: _gold, size: 22),
      const SizedBox(height: 5),
      Text('${value ?? 0}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
      Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
    ]),
  );
}
