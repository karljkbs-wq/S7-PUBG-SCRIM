import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin/admin_screen.dart';
import 'admin/admin_login_screen.dart';
import 'screens/tournaments_page.dart';
import 'screens/leaderboard_page.dart';
import 'screens/teams_page.dart';
import 'screens/community_page.dart';
import 'screens/player_profile_page.dart';

const supabaseUrl = 'https://bxbmjepfqwxvibwyieyw.supabase.co';
const supabaseKey = 'sb_publishable_mbZYLyYsM1JQBeXSmxpPxg_JGQUYuJf';
const purple = Color(0xFF9B5CFF);
const bg = Color(0xFF0B0714);
const panel = Color(0xFF1B1230);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  runApp(const S7App());
}

class S7App extends StatelessWidget {
  const S7App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'S7 SCRIM M7MD',
    theme: ThemeData.dark().copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(primary: purple),
      appBarTheme: const AppBarTheme(backgroundColor: panel),
    ),
    home: const S7Home(),
  );
}

class S7Home extends StatefulWidget {
  const S7Home({super.key});
  @override
  State<S7Home> createState() => _S7HomeState();
}
class _S7HomeState extends State<S7Home> {
  int tab = 0;
  bool isAdmin = false;
  bool arabic = true;
  String tr(String ar, String en) => arabic ? ar : en;

  Future<void> checkAdmin() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) { if (mounted) setState(() => isAdmin = false); return; }
    try {
      final row = await Supabase.instance.client.from('admins')
        .select('user_id').eq('user_id', user.id).maybeSingle();
      if (mounted) setState(() => isAdmin = row != null);
    } catch (_) { if (mounted) setState(() => isAdmin = false); }
  }
  @override
  void initState() { super.initState(); checkAdmin(); }

  Future<void> openAdminLogin() async {
    final ok = await Navigator.push<bool>(context,
      MaterialPageRoute(builder: (_) => const AdminLoginScreen()));
    if (ok == true) { await checkAdmin(); if (mounted) setState(() => tab = 6); }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(arabic: arabic),
      const TournamentsPage(),
      const LeaderboardPage(),
      const TeamsPage(),
      const CommunityPage(),
      ProfilePage(onAdminLogin: openAdminLogin, onAuthChanged: checkAdmin),
      if (isAdmin) const AdminScreen(),
    ];
    final destinations = <NavigationDestination>[
      NavigationDestination(icon: const Icon(Icons.home_outlined), label: tr('الرئيسية','Home')),
      NavigationDestination(icon: const Icon(Icons.emoji_events_outlined), label: tr('البطولات','Tournaments')),
      NavigationDestination(icon: const Icon(Icons.leaderboard_outlined), label: tr('التصنيف','Ranking')),
      NavigationDestination(icon: const Icon(Icons.groups_outlined), label: tr('الفرق','Teams')),
      NavigationDestination(icon: const Icon(Icons.campaign_outlined), label: tr('المجتمع','Community')),
      NavigationDestination(icon: const Icon(Icons.person_outline), label: tr('حسابي','Profile')),
      if (isAdmin) NavigationDestination(icon: const Icon(Icons.admin_panel_settings), label: tr('الإدارة','Admin')),
    ];
    if (tab >= pages.length) tab = 0;
    return Scaffold(
      appBar: AppBar(title: const Text('S7 SCRIM M7MD'),
        actions: [IconButton(icon: const Icon(Icons.language),
          onPressed: () => setState(() => arabic = !arabic))]),
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: destinations),
    );
  }
}

class HomePage extends StatelessWidget {
  final bool arabic;
  const HomePage({super.key, required this.arabic});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(18), children: [
    Container(padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF452078), Color(0xFF211339)]),
        borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('S7 SCRIM M7MD', style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(arabic ? 'منصتك لتنظيم بطولات ببجي موبايل' : 'Your PUBG Mobile tournament hub'),
        const SizedBox(height: 16),
        const Row(children: [
          Expanded(child: _HomeFeature(Icons.emoji_events, 'TOURNAMENTS')),
          Expanded(child: _HomeFeature(Icons.groups, 'TEAMS')),
          Expanded(child: _HomeFeature(Icons.leaderboard, 'TOP 100')),
        ]),
      ])),
    const SizedBox(height: 20),
    Text(arabic ? 'أحدث البطولات' : 'Latest tournaments',
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
    const SizedBox(height: 8),
    const TournamentsPreview(),
  ]);
}

class _HomeFeature extends StatelessWidget {
  final IconData icon; final String label;
  const _HomeFeature(this.icon, this.label);
  @override
  Widget build(BuildContext context) => Column(children: [
    Icon(icon, size: 28, color: Colors.white), const SizedBox(height: 5),
    Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold)),
  ]);
}

class ProfilePage extends StatefulWidget {
  final Future<void> Function() onAdminLogin;
  final Future<void> Function() onAuthChanged;
  const ProfilePage({super.key, required this.onAdminLogin, required this.onAuthChanged});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}
class _ProfilePageState extends State<ProfilePage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  StreamSubscription<AuthState>? authSubscription;
  bool signup = false, busy = false;
  String message = '';

  @override
  void initState() {
    super.initState();
    authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      if (mounted) {
        setState(() {});
        widget.onAuthChanged();
      }
    });
  }

  @override
  void dispose() {
    authSubscription?.cancel();
    email.dispose();
    password.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> signInWithGoogle() async {
    setState(() { busy = true; message = ''; });
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'com.s7scrim.m7md://login-callback/',
      );
    } on AuthException catch (error) {
      message = error.message;
    } catch (error) {
      message = 'تعذر بدء تسجيل Google: $error';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resetPassword() async {
    final emailValue = email.text.trim();
    if (emailValue.isEmpty || !emailValue.contains('@')) {
      setState(() => message = 'أدخل بريدك الإلكتروني أولاً.');
      return;
    }
    setState(() { busy = true; message = ''; });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(emailValue);
      message = 'أرسلنا رابط استعادة كلمة المرور إلى بريدك الإلكتروني.';
    } on AuthException catch (error) {
      message = error.message;
    } catch (error) {
      message = 'تعذر إرسال رابط الاستعادة: $error';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> authenticate() async {
    final emailValue = email.text.trim();
    final passwordValue = password.text;
    if (emailValue.isEmpty || !emailValue.contains('@')) {
      setState(() => message = 'أدخل بريداً إلكترونياً صحيحاً.');
      return;
    }
    if (passwordValue.length < 6) {
      setState(() => message = 'كلمة المرور يجب أن تكون 6 أحرف على الأقل.');
      return;
    }
    if (signup && passwordValue != confirmPassword.text) {
      setState(() => message = 'تأكيد كلمة المرور غير مطابق.');
      return;
    }

    setState(() { busy = true; message = ''; });
    try {
      final auth = Supabase.instance.client.auth;
      if (signup) {
        final response = await auth.signUp(
          email: emailValue,
          password: passwordValue,
          emailRedirectTo: 'com.s7scrim.m7md://login-callback/',
        );
        if (response.user == null) {
          message = 'لم يكتمل إنشاء الحساب. حاول مرة أخرى.';
        } else if (response.session == null) {
          message = 'تم إنشاء الحساب. افتح بريدك الإلكتروني واضغط رابط التأكيد، ثم سجّل الدخول.';
        } else {
          message = 'تم إنشاء الحساب وتسجيل الدخول بنجاح.';
        }
        password.clear();
        confirmPassword.clear();
      } else {
        await auth.signInWithPassword(
          email: emailValue,
          password: passwordValue,
        );
        message = 'تم تسجيل الدخول بنجاح.';
        password.clear();
      }
      await widget.onAuthChanged();
    } on AuthException catch (error) {
      message = error.message;
    } on PostgrestException catch (error) {
      message = 'خطأ بقاعدة البيانات: ${error.message}';
    } catch (error) {
      message = 'تعذر إكمال العملية: $error';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return ListView(padding: const EdgeInsets.all(20), children: [
      const Icon(Icons.account_circle, size: 78, color: purple),
      Center(child: Text(user?.email ?? 'حساب اللاعب',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
      const SizedBox(height: 20),
      if (user == null) ...[
        TextField(controller: email, keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
        const SizedBox(height: 12),
        TextField(controller: password, obscureText: true,
          decoration: const InputDecoration(labelText: 'كلمة المرور')),
        if (signup) ...[
          const SizedBox(height: 12),
          TextField(controller: confirmPassword, obscureText: true,
            decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور')),
        ],
        const SizedBox(height: 12),
        ElevatedButton(onPressed: busy ? null : authenticate,
          child: Text(busy ? 'يرجى الانتظار...' : signup ? 'إنشاء حساب لاعب' : 'تسجيل الدخول')),
        if (!signup)
          TextButton(onPressed: busy ? null : resetPassword,
            child: const Text('نسيت كلمة المرور؟')),
        OutlinedButton.icon(
          onPressed: busy ? null : signInWithGoogle,
          icon: const Icon(Icons.g_mobiledata, size: 28),
          label: const Text('المتابعة باستخدام Google'),
        ),
        TextButton(onPressed: busy ? null : () => setState(() {
          signup = !signup;
          message = '';
          password.clear();
          confirmPassword.clear();
        }),
          child: Text(signup ? 'لديك حساب؟ تسجيل الدخول' : 'إنشاء حساب جديد')),
      ] else
        ElevatedButton.icon(onPressed: () async {
          await Supabase.instance.client.auth.signOut();
          await widget.onAuthChanged();
          if (mounted) setState(() {});
        }, icon: const Icon(Icons.logout), label: const Text('تسجيل الخروج')),
      if (user != null) SizedBox(height: 420, child: PlayerProfilePage()),
      if (message.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(message)),
      const Divider(height: 32),
      OutlinedButton.icon(onPressed: widget.onAdminLogin,
        icon: const Icon(Icons.admin_panel_settings), label: const Text('دخول الإدارة')),
    ]);
  }
}
