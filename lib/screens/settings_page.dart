import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _gold = Color(0xFFFFC928);
const _panel = Color(0xFF111A2A);
const _border = Color(0xFF34445C);

class SettingsPage extends StatelessWidget {
  final bool arabic;
  final ValueChanged<bool> onLanguageChanged;
  const SettingsPage({super.key, required this.arabic, required this.onLanguageChanged});

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF1B3552), Color(0xFF101B2D), Color(0xFF0A111D)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _gold.withOpacity(.45)),
          ),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.settings_suggest_rounded, color: _gold, size: 34),
            SizedBox(height: 12),
            Text('إعدادات التطبيق', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
            SizedBox(height: 4),
            Text('تحكم بتجربة S7 SCRIM M7MD', style: TextStyle(color: Colors.white70)),
          ]),
        ),
        const SizedBox(height: 18),
        _sectionTitle('الحساب'),
        _tile(
          icon: Icons.account_circle_outlined,
          title: 'الحساب الحالي',
          subtitle: user?.email ?? 'لم يتم تسجيل الدخول',
          trailing: Icon(user == null ? Icons.person_off_outlined : Icons.verified_user_outlined,
              color: user == null ? Colors.white38 : _gold),
        ),
        if (user != null) ...[
          const SizedBox(height: 9),
          _tile(
            icon: Icons.logout_rounded,
            title: 'تسجيل الخروج',
            subtitle: 'الخروج من حساب اللاعب على هذا الجهاز',
            trailing: const Icon(Icons.chevron_right, color: Colors.white54),
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('تسجيل الخروج؟'),
                  content: const Text('يمكنك تسجيل الدخول مرة ثانية في أي وقت.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                    ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تسجيل الخروج')),
                  ],
                ),
              );
              if (confirm == true) {
                await Supabase.instance.client.auth.signOut();
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم تسجيل الخروج')));
              }
            },
          ),
        ],
        const SizedBox(height: 18),
        _sectionTitle('التفضيلات'),
        Container(
          decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(17),
            border: Border.all(color: _border)),
          child: SwitchListTile(
            value: arabic,
            onChanged: onLanguageChanged,
            activeColor: _gold,
            secondary: const Icon(Icons.language, color: _gold),
            title: const Text('اللغة العربية', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(arabic ? 'العربية مفعلة' : 'Arabic is off',
              style: const TextStyle(color: Colors.white60)),
          ),
        ),
        const SizedBox(height: 9),
        _tile(
          icon: Icons.palette_outlined,
          title: 'المظهر',
          subtitle: 'هوية S7: كحلي داكن وذهبي',
          trailing: const Icon(Icons.check_circle, color: _gold),
        ),
        const SizedBox(height: 18),
        _sectionTitle('حول التطبيق'),
        _tile(
          icon: Icons.sports_esports_outlined,
          title: 'S7 SCRIM M7MD',
          subtitle: 'منصة بطولات PUBG MOBILE',
          trailing: const Text('S7', style: TextStyle(color: _gold, fontSize: 22, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(height: 10),
        const Center(child: Text('نسخة اللاعب • S7 ESPORTS',
          style: TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 1.1))),
      ],
    );
  }

  Widget _sectionTitle(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 9, right: 3),
    child: Text(value, style: const TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 14)),
  );

  Widget _tile({required IconData icon, required String title, required String subtitle,
      required Widget trailing, VoidCallback? onTap}) => Container(
    margin: const EdgeInsets.only(bottom: 1),
    decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(17),
      border: Border.all(color: _border)),
    child: ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      leading: Container(width: 42, height: 42,
        decoration: BoxDecoration(color: _gold.withOpacity(.12), borderRadius: BorderRadius.circular(13)),
        child: Icon(icon, color: _gold)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      trailing: trailing,
    ),
  );
}
