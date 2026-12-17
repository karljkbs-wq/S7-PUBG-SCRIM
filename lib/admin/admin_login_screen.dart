
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const adminPurple = Color(0xFF9B5CFF);

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool loading = false;
  String error = '';

  Future<void> login() async {
    setState(() {
      loading = true;
      error = '';
    });

    try {
      final response = await Supabase.instance.client.auth
          .signInWithPassword(
        email: emailController.text.trim(),
        password: passwordController.text,
      );

      final user = response.user;
      if (user == null) {
        throw Exception('فشل تسجيل الدخول');
      }

      final admin = await Supabase.instance.client
          .from('admins')
          .select('user_id')
          .eq('user_id', user.id)
          .maybeSingle();

      if (admin == null) {
        await Supabase.instance.client.auth.signOut();
        throw Exception('هذا الحساب ليس أدمن');
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = 'تعذر تسجيل الدخول. تحقق من البريد وكلمة المرور وصلاحية الأدمن.';
      });
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090914),
      appBar: AppBar(
        title: const Text('دخول الأدمن'),
        backgroundColor: const Color(0xFF1B1730),
      ),
      body: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.admin_panel_settings,
              size: 75,
              color: adminPurple,
            ),
            const SizedBox(height: 25),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'كلمة المرور',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            if (error.isNotEmpty)
              Text(error, style: const TextStyle(color: Colors.red)),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: loading ? null : login,
                child: Text(loading ? 'جاري الدخول...' : 'تسجيل الدخول'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
