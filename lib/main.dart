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
import 'screens/notifications_page.dart';
import 'screens/settings_page.dart';

const supabaseUrl = 'https://bxbmjepfqwxvibwyieyw.supabase.co';
const supabaseKey = 'sb_publishable_mbZYLyYsM1JQBeXSmxpPxg_JGQUYuJf';
const purple = Color(0xFFFFC928);
const bg = Color(0xFF070B14);
const panel = Color(0xFF111A2A);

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
        backgroundColor: const Color(0xFF0B1220),
        indicatorColor: const Color(0xFFFFC928).withOpacity(0.20),
        height: 72,
        labelTextStyle: MaterialStateProperty.resolveWith((states) =>
          TextStyle(fontSize: 11, fontWeight: states.contains(MaterialState.selected) ? FontWeight.bold : FontWeight.w500)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF101827),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF25344A))),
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
        backgroundColor: Color(0xFF172235),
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
    if (ok == true) { await checkAdmin(); if (mounted) setState(() => tab = 8); }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(arabic: arabic, onNotifications: () => setState(() => tab = 6)),
      const TournamentsPage(),
      const LeaderboardPage(),
      const TeamsPage(),
      const CommunityPage(),
      ProfilePage(onAdminLogin: openAdminLogin, onAuthChanged: checkAdmin),
      const NotificationsPage(),
      SettingsPage(arabic: arabic, onLanguageChanged: (value) => setState(() => arabic = value)),
      if (isAdmin) const AdminScreen(),
    ];
    final destinations = <NavigationDestination>[
      NavigationDestination(icon: const Icon(Icons.home_outlined), label: tr('الرئيسية','Home')),
      NavigationDestination(icon: const Icon(Icons.emoji_events_outlined), label: tr('البطولات','Tournaments')),
      NavigationDestination(icon: const Icon(Icons.leaderboard_outlined), label: tr('التصنيف','Ranking')),
      NavigationDestination(icon: const Icon(Icons.groups_outlined), label: tr('الفرق','Teams')),
      NavigationDestination(icon: const Icon(Icons.campaign_outlined), label: tr('المجتمع','Community')),
      NavigationDestination(icon: const Icon(Icons.person_outline), label: tr('حسابي','Profile')),
      NavigationDestination(icon: const Icon(Icons.notifications_none), label: tr('الإشعارات','Alerts')),
      NavigationDestination(icon: const Icon(Icons.settings_outlined), label: tr('الإعدادات','Settings')),
      if (isAdmin) NavigationDestination(icon: const Icon(Icons.admin_panel_settings), label: tr('الإدارة','Admin')),
    ];
    if (tab >= pages.length) tab = 0;
    return Scaffold(
      appBar: AppBar(title: const Text('S7 SCRIM M7MD', style: TextStyle(letterSpacing: 1.1)),
        actions: [IconButton(icon: const Icon(Icons.language),
          onPressed: () => setState(() => arabic = !arabic))]),
      body: SafeArea(top: false, child: IndexedStack(index: tab, children: pages)),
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
  final VoidCallback onNotifications;
  const HomePage({super.key, required this.arabic, required this.onNotifications});
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    children: [
      Row(children: [
        Container(
          width: 46, height: 46,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFD95A), Color(0xFFB77A12)]),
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
            onPressed: onNotifications,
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
            colors: [Color(0xFF1B3552), Color(0xFF101B2D), Color(0xFF0A111D)],
          ),
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: const Color(0xFFFFC928).withOpacity(0.42)),
          boxShadow: [BoxShadow(color: const Color(0xFF000000).withOpacity(0.30), blurRadius: 24, offset: const Offset(0, 10))],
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
  bool signup = false, busy = false, obscurePassword = true;
  String message = '';

  String friendlyAuthError(String raw) {
    final value = raw.toLowerCase();
    if (value.contains('invalid login credentials')) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
    if (value.contains('user already registered')) return 'هذا البريد مسجل مسبقاً. جرّب تسجيل الدخول.';
    if (value.contains('email not confirmed')) return 'أكد بريدك الإلكتروني من الرسالة التي وصلتك أولاً.';
    if (value.contains('network') || value.contains('socket')) return 'تحقق من اتصال الإنترنت وحاول مرة ثانية.';
    if (value.contains('password should be') || value.contains('weak password')) return 'اختر كلمة مرور أقوى من 6 أحرف.';
    return 'ما تمت العملية. تأكد من البيانات وحاول مرة ثانية.';
  }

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
      message = friendlyAuthError(error.message);
    } catch (error) {
      message = 'تعذر فتح تسجيل Google. تحقق من الإنترنت وحاول مرة ثانية.';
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
      message = 'تعذر إرسال رابط الاستعادة. تحقق من البريد والإنترنت.';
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
      message = 'حدث خطأ أثناء الاتصال بالخدمة. حاول مرة ثانية.';
    } catch (error) {
      message = 'ما تمت العملية. تحقق من اتصال الإنترنت وحاول مرة ثانية.';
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
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: purple.withOpacity(0.35)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('أهلاً بك في S7 SCRIM',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(signup ? 'أنشئ حسابك وابدأ المنافسة' : 'سجّل دخولك وارجع للمنافسة',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60)),
            const SizedBox(height: 18),
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF101827),
                ),
                onPressed: busy ? null : signInWithGoogle,
                icon: const Icon(Icons.g_mobiledata, size: 30),
                label: Text(busy ? 'يرجى الانتظار...' : 'المتابعة باستخدام Google',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(height: 17),
            const Row(children: [
              Expanded(child: Divider(color: Colors.white24)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Text('أو باستخدام البريد الإلكتروني',
                  style: TextStyle(color: Colors.white54, fontSize: 11)),
              ),
              Expanded(child: Divider(color: Colors.white24)),
            ]),
            const SizedBox(height: 16),
            TextField(controller: email, keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                prefixIcon: Icon(Icons.email_outlined),
              )),
            const SizedBox(height: 12),
            TextField(controller: password, obscureText: obscurePassword,
              decoration: InputDecoration(
                labelText: 'كلمة المرور',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: obscurePassword ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
                  onPressed: () => setState(() => obscurePassword = !obscurePassword),
                  icon: Icon(obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                ),
              )),
            if (signup) ...[
              const SizedBox(height: 12),
              TextField(controller: confirmPassword, obscureText: obscurePassword,
                decoration: const InputDecoration(
                  labelText: 'تأكيد كلمة المرور',
                  prefixIcon: Icon(Icons.lock_reset),
                )),
            ],
            const SizedBox(height: 14),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: busy ? null : authenticate,
                child: Text(busy ? 'يرجى الانتظار...' : signup ? 'إنشاء حساب بالإيميل' : 'تسجيل الدخول بالإيميل'),
              ),
            ),
            if (!signup)
              Center(child: TextButton(
                onPressed: busy ? null : resetPassword,
                child: const Text('نسيت كلمة المرور؟'),
              )),
            Center(child: TextButton(
              onPressed: busy ? null : () => setState(() {
                signup = !signup;
                message = '';
                password.clear();
                confirmPassword.clear();
              }),
              child: Text(signup ? 'لديك حساب؟ تسجيل الدخول' : 'مستخدم جديد؟ إنشاء حساب'),
            )),
          ]),
        ),
      ] else
        ElevatedButton.icon(onPressed: () async {
          await Supabase.instance.client.auth.signOut();
          await widget.onAuthChanged();
          if (mounted) setState(() {});
        }, icon: const Icon(Icons.logout), label: const Text('تسجيل الخروج')),
      if (user != null) SizedBox(height: 420, child: PlayerProfilePage()),
      if (message.isNotEmpty) Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFF2A1D3A),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFF34445C)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline, color: Color(0xFFFFC928), size: 19),
          const SizedBox(width: 9),
          Expanded(child: Text(message, style: const TextStyle(height: 1.45))),
        ]),
      ),
      const Divider(height: 32),
      OutlinedButton.icon(onPressed: widget.onAdminLogin,
        icon: const Icon(Icons.admin_panel_settings), label: const Text('دخول الإدارة')),
    ]);
  }
}
