import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin/admin_screen.dart';

const url = 'https://bxbmjepfqwxvibwyieyw.supabase.co';
const key = 'sb_publishable_mbZYLyYsM1JQBeXSmxpPxg_JGQUYuJf';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: url, anonKey: key);
  runApp(const AdminStandaloneApp());
}

class AdminStandaloneApp extends StatelessWidget {
  const AdminStandaloneApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'S7 SCRIM M7MD ADMIN',
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: const Color(0xFF090914),
          colorScheme: const ColorScheme.dark(primary: Color(0xFF9B5CFF)),
        ),
        home: const AdminGate(),
      );
}

class AdminGate extends StatefulWidget {
  const AdminGate({super.key});

  @override
  State<AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<AdminGate> {
  final username = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool allowed = false;
  bool checkingSession = true;
  String error = '';
  late final StreamSubscription<AuthState> authSubscription;

  @override
  void initState() {
    super.initState();
    authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      _checkSignedInAdmin();
    });
    _restoreAdminSession();
  }

  Future<void> _checkSignedInAdmin() async {
    try {
      final valid = await _isCurrentUserAdmin();
      if (!mounted) return;
      if (valid) {
        setState(() { allowed = true; error = ''; });
      } else if (Supabase.instance.client.auth.currentUser != null) {
        await Supabase.instance.client.auth.signOut();
        if (mounted) setState(() {
          allowed = false;
          error = 'حساب Google هذا غير مخوّل كأدمن.';
        });
      }
    } catch (e) {
      debugPrint('Admin check failed: $e');
      if (mounted) setState(() => error = 'خطأ التحقق من صلاحية الأدمن: $e');
    }
  }

  Future<void> loginWithGoogle() async {
    setState(() { busy = true; error = ''; });
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'com.s7scrim.m7md://login-callback/',
      );
    } on AuthException catch (_) {
      if (mounted) setState(() => error = 'تعذر بدء تسجيل الدخول عبر Google.');
    } catch (_) {
      if (mounted) setState(() => error = 'حدث خطأ أثناء فتح Google.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> _isCurrentUserAdmin() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return false;
    final row = await Supabase.instance.client
        .from('admins')
        .select('user_id')
        .eq('user_id', user.id)
        .maybeSingle();
    return row != null;
  }

  Future<void> _restoreAdminSession() async {
    try {
      final valid = await _isCurrentUserAdmin();
      if (mounted) setState(() => allowed = valid);
    } catch (e) {
      debugPrint('Admin session restore failed: $e');
      if (mounted) setState(() => error = 'خطأ استعادة جلسة الأدمن: $e');
    } finally {
      if (mounted) setState(() => checkingSession = false);
    }
  }

  Future<void> login() async {
    if (username.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = 'أدخل اسم المستخدم وكلمة المرور.');
      return;
    }
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'smooth-worker',
        body: {
          'username': username.text.trim(),
          'password': password.text,
        },
      );

      final data = response.data;
      if (response.status < 200 ||
          response.status >= 300 ||
          data is! Map ||
          data['refresh_token'] is! String) {
        final message = data is Map && data['error'] is String
            ? data['error'] as String
            : 'تعذر تسجيل الدخول.';
        throw Exception(message);
      }

      await Supabase.instance.client.auth.setSession(
        data['refresh_token'] as String,
      );

      final valid = await _isCurrentUserAdmin();
      if (!valid) {
        await Supabase.instance.client.auth.signOut();
        throw Exception('هذا الحساب غير مضاف إلى قائمة الأدمن.');
      }
      if (mounted) setState(() => allowed = true);
    } on FunctionException catch (e) {
      final details = e.details;
      final message = details is Map && details['error'] is String
          ? details['error'] as String
          : 'تعذر الاتصال بخدمة تسجيل الدخول.';
      if (mounted) setState(() => error = message);
    } on AuthException catch (_) {
      if (mounted) setState(() => error = 'انتهت الجلسة أو تعذر اعتمادها. حاول مجدداً.');
    } on PostgrestException catch (_) {
      if (mounted) setState(() => error = 'تعذر التحقق من صلاحية الأدمن.');
    } catch (e) {
      if (mounted) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    authSubscription.cancel();
    username.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (allowed) return const AdminScreen();
    if (checkingSession) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('S7 SCRIM M7MD ADMIN')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(22),
              children: [
                const Icon(
                  Icons.admin_panel_settings,
                  size: 80,
                  color: Color(0xFF9B5CFF),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: username,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'اسم المستخدم',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: password,
                  obscureText: true,
                  onSubmitted: (_) => busy ? null : login(),
                  decoration: const InputDecoration(
                    labelText: 'كلمة المرور',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(error, style: const TextStyle(color: Colors.redAccent)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : loginWithGoogle,
                    icon: const Icon(Icons.login),
                    label: const Text('تسجيل الدخول بواسطة Google'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: busy ? null : login,
                    child: Text(busy ? 'جارٍ الدخول...' : 'دخول الأدمن'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
