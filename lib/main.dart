import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/push_notifications.dart';
import 'services/s7_ads.dart';
import 'admin/admin_screen.dart';
import 'admin/admin_login_screen.dart';
import 'screens/tournaments_page.dart';
import 'screens/leaderboard_page.dart';
import 'screens/teams_page.dart';
import 'screens/community_page.dart';
import 'screens/player_profile_page.dart';

const supabaseUrl = 'https://bxbmjepfqwxvibwyieyw.supabase.co';
const supabaseKey = 'sb_publishable_a8TFElTgNZkSG2mIHVS4eA_WT4Li4mN';
const purple = Color(0xFF9B5CFF);
const bg = Color(0xFF0B0714);
const panel = Color(0xFF1B1230);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  try {
    await S7Ads.initialize();
  } catch (error, stackTrace) {
    debugPrint('Google Mobile Ads initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  try {
    await S7PushNotifications.initialize();
  } catch (error, stackTrace) {
    debugPrint('Push notifications initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  runApp(const S7App());
}

class S7App extends StatelessWidget {
  const S7App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: s7MessengerKey,
    title: 'S7 SCRIM M7MD',
    theme: ThemeData.dark().copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: purple,
        secondary: Color(0xFFFFC928),
        surface: panel,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
        iconTheme: IconThemeData(color: Colors.white),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF100B1D),
        indicatorColor: purple.withOpacity(0.25),
        height: 68,
        labelTextStyle: MaterialStateProperty.resolveWith((states) =>
          TextStyle(fontSize: 11, fontWeight: states.contains(MaterialState.selected) ? FontWeight.bold : FontWeight.w500)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF171126),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF30234A))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: purple, width: 1.5)),
        labelStyle: const TextStyle(color: Colors.white70),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: purple,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF261A3B),
      ),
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
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    children: [
      Row(children: [
        Container(
          width: 46, height: 46,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF9B5CFF), Color(0xFF5425B5)]),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Icon(Icons.emoji_events, color: Color(0xFFFFD34D), size: 27),
        ),
        const SizedBox(width: 11),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('S7 SCRIM', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
          Text('PUBG MOBILE • ESPORTS', style: TextStyle(fontSize: 10, color: Colors.white60, letterSpacing: 1.2)),
        ])),
        Container(
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(13)),
          child: IconButton(
            tooltip: arabic ? 'الإشعارات' : 'Notifications',
            onPressed: () {},
            icon: const Icon(Icons.notifications_none, color: Color(0xFFFFC928)),
          ),
        ),
      ]),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF54269A), Color(0xFF211239), Color(0xFF120D20)],
          ),
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: purple.withOpacity(0.45)),
          boxShadow: [BoxShadow(color: purple.withOpacity(0.16), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(arabic ? 'منصة المنافسات الرسمية' : 'COMPETITIVE TOURNAMENT HUB',
              style: const TextStyle(fontSize: 10, color: Color(0xFFFFD34D), fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 14),
          Text(arabic ? 'استعد للمواجهة!' : 'READY FOR THE DROP?',
            style: const TextStyle(fontSize: 25, height: 1.2, fontWeight: FontWeight.w900)),
          const SizedBox(height: 7),
          Text(arabic ? 'شارك بالبطولات، كوّن فريقك، ونافس على الجوائز.' : 'Join tournaments, build your squad and compete for prizes.',
            style: const TextStyle(color: Colors.white70, height: 1.5)),
          const SizedBox(height: 18),
          const Row(children: [
            Expanded(child: _HomeFeature(Icons.emoji_events, 'البطولات')),
            Expanded(child: _HomeFeature(Icons.groups, 'الفرق')),
            Expanded(child: _HomeFeature(Icons.leaderboard, 'التصنيف')),
          ]),
        ]),
      ),
      const SizedBox(height: 22),
      Row(children: [
        const Expanded(child: Text('أحدث البطولات', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
        Text('S7 ARENA', style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 10, letterSpacing: 1.3)),
      ]),
      const SizedBox(height: 11),
      const TournamentsPreview(),
      const S7BannerAd(),
    ],
  );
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
        if (Supabase.instance.client.auth.currentUser != null) {
          S7PushNotifications.registerCurrentDevice();
        }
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
          await S7PushNotifications.removeCurrentDevice();
          await Supabase.instance.client.auth.signOut();
          await widget.onAuthChanged();
          if (mounted) setState(() {});
        }, icon: const Icon(Icons.logout), label: const Text('تسجيل الخروج')),
      if (user != null) const PlayerProfilePage(),
      if (message.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(message)),
      const Divider(height: 32),
      OutlinedButton.icon(onPressed: widget.onAdminLogin,
        icon: const Icon(Icons.admin_panel_settings), label: const Text('دخول الإدارة')),
    ]);
  }
}
