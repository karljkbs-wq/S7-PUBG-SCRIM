
import 'package:flutter/material.dart';
import 'admin/admin_screen.dart';

void main() => runApp(const S7App());

const purple = Color(0xFF9B5CFF);
const bg = Color(0xFF090914);
const panel = Color(0xFF1B1730);

class S7App extends StatefulWidget {
  const S7App({super.key});

  @override
  State<S7App> createState() => _S7AppState();
}

class _S7AppState extends State<S7App> {
  bool english = false;
  int tab = 0;

  String t(String ar, String en) => english ? en : ar;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(t: t),
      TournamentsPage(t: t),
      ProfilePage(t: t),
    ];

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'S7 PUBG SCRIM',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: purple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: Directionality(
        textDirection:
            english ? TextDirection.ltr : TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: bg,
            title: const Text(
              'S7 PUBG SCRIM',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() => english = !english);
                },
                child: Text(english ? 'عربي' : 'EN'),
              ),
            ],
          ),

          // عرض صفحة الأدمن عند اختيار التبويب الرابع
          body: tab == 3
              ? const AdminScreen()
              : pages[tab],

          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (v) {
              setState(() => tab = v);
            },
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                label: t('الرئيسية', 'Home'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.emoji_events_outlined),
                label: t('البطولات', 'Tournaments'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                label: t('حسابي', 'Profile'),
              ),
              NavigationDestination(
                icon: const Icon(
                  Icons.admin_panel_settings,
                ),
                label: t('الأدمن', 'Admin'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  final String Function(String, String) t;

  const HomePage({super.key, required this.t});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF32165D),
                Color(0xFF130D22),
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: purple.withOpacity(.55),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'S7',
                style: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w900,
                  color: purple,
                ),
              ),
              const Text(
                'PUBG SCRIM',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  'نافس. ارتقِ. حقق الفوز.',
                  'Compete. Rise. Win.',
                ),
                style: const TextStyle(
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          t('البطولة القادمة', 'Upcoming tournament'),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        const TournamentCard(),
        const SizedBox(height: 18),
        Text(
          t('اختر نمط اللعب', 'Choose your mode'),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _mode(t('فردي', 'Solo')),
            _mode(t('ثنائي', 'Duo')),
            _mode('Squad'),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'S7 • GLOBAL SCRIMS',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white38,
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }

  Widget _mode(String label) {
    return Chip(
      avatar: const Icon(
        Icons.sports_esports,
        color: purple,
        size: 18,
      ),
      label: Text(label),
      backgroundColor: panel,
      side: BorderSide(
        color: purple.withOpacity(.35),
      ),
    );
  }
}

class TournamentCard extends StatelessWidget {
  const TournamentCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: purple.withOpacity(.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.circle,
                color: Colors.greenAccent,
                size: 10,
              ),
              SizedBox(width: 7),
              Text(
                'DEMO • REGISTRATION OPEN',
                style: TextStyle(
                  color: Colors.greenAccent,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'S7 DAILY SCRIM',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Solo / Duo / Squad',
            style: TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 14),
          const Text(
            'Demo tournament — details will be published by admin.',
            style: TextStyle(color: Colors.white54),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Demo only: online registration is not connected yet.',
                    ),
                  ),
                );
              },
              child: const Text('VIEW TOURNAMENT'),
            ),
          ),
        ],
      ),
    );
  }
}

class TournamentsPage extends StatelessWidget {
  final String Function(String, String) t;

  const TournamentsPage({super.key, required this.t});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          t('البطولات', 'Tournaments'),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 14),
        const TournamentCard(),
        const SizedBox(height: 12),
        Text(
          t(
            'ستظهر البطولات المنشورة هنا.',
            'Published tournaments will appear here.',
          ),
          style: const TextStyle(color: Colors.white54),
        ),
      ],
    );
  }
}

class ProfilePage extends StatelessWidget {
  final String Function(String, String) t;

  const ProfilePage({super.key, required this.t});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 42,
              backgroundColor: panel,
              child: Icon(
                Icons.person,
                size: 42,
                color: purple,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              t('ملف اللاعب', 'Player profile'),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t(
                'تسجيل الدخول وربط PUBG ID سيضاف في المرحلة التالية.',
                'Sign-in and PUBG ID linking will be added next.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60),
            ),
          ],
        ),
      ),
    );
  }
}
