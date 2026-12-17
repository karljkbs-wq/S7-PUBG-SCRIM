
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin/admin_screen.dart';
import 'admin/admin_login_screen.dart';

const supabaseUrl = 'https://bxbmjepfqwxvibwyieyw.supabase.co';

// احتفظ بمفتاح Publishable الأصلي الذي وضعته سابقاً.
const supabaseKey = 'sb_publishable_mbZYLyYsM1JQBeXSmxpPxg_JGQUYuJf';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseKey,
  );

  runApp(const S7App());
}

const purple = Color(0xFF9B5CFF);
const bg = Color(0xFF0B0714);
const panel = Color(0xFF1B1230);

class S7App extends StatefulWidget {
  const S7App({super.key});

  @override
  State<S7App> createState() => _S7AppState();
}

class _S7AppState extends State<S7App> {
  int tab = 0;
  bool isArabic = true;
  bool isAdmin = false;

  String t(String ar, String en) => isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    checkAdmin();
  }

  Future<void> checkAdmin() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;

      if (user == null) return;

      final result = await Supabase.instance.client
          .from('admins')
          .select('user_id')
          .eq('user_id', user.id)
          .maybeSingle();

      if (!mounted) return;

      setState(() {
        isAdmin = result != null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => isAdmin = false);
    }
  }

  Future<void> openAdminLogin() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const AdminLoginScreen(),
      ),
    );

    if (result == true) {
      await checkAdmin();

      if (mounted && isAdmin) {
        setState(() => tab = 3);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      Center(child: Text(t('الرئيسية', 'Home'))),
      Center(child: Text(t('البطولات', 'Tournaments'))),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(t('الملف الشخصي', 'Profile')),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: openAdminLogin,
            icon: const Icon(Icons.admin_panel_settings),
            label: Text(t('دخول الإدارة', 'Admin Login')),
          ),
        ],
      ),
    ];

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'S7 PUBG SCRIM',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(primary: purple),
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('S7 PUBG SCRIM'),
          backgroundColor: panel,
          actions: [
            IconButton(
              icon: const Icon(Icons.language),
              onPressed: () {
                setState(() => isArabic = !isArabic);
              },
            ),
          ],
        ),
        body: tab == 3 && isAdmin
            ? const AdminScreen()
            : pages[tab == 3 ? 2 : tab],
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (index) {
            setState(() => tab = index);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home),
              label: t('الرئيسية', 'Home'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.emoji_events),
              label: t('البطولات', 'Tournaments'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person),
              label: t('حسابي', 'Profile'),
            ),
            if (isAdmin)
              NavigationDestination(
                icon: const Icon(Icons.admin_panel_settings),
                label: t('الأدمن', 'Admin'),
              ),
          ],
        ),
      ),
    );
  }
}
