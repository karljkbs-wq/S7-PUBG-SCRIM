
import 'package:flutter/material.dart';

const purple = Color(0xFF9B5CFF);
const adminBg = Color(0xFF090914);
const adminPanel = Color(0xFF1B1730);

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminBg,
      appBar: AppBar(
        title: const Text('S7 PUBG SCRIM ADMIN'),
        backgroundColor: adminPanel,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ListView(
          children: [
            const Text(
              'لوحة التحكم',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            dashboardCard(
              context,
              'البطولات',
              'إدارة البطولات',
              Icons.emoji_events,
              const TournamentsAdminPage(),
            ),
            dashboardCard(
              context,
              'اللاعبون',
              'إدارة اللاعبين',
              Icons.people,
              const SimpleAdminPage(title: 'إدارة اللاعبين'),
            ),
            dashboardCard(
              context,
              'النتائج',
              'إدارة النتائج',
              Icons.leaderboard,
              const SimpleAdminPage(title: 'إدارة النتائج'),
            ),
            dashboardCard(
              context,
              'الإعدادات',
              'إعدادات التطبيق',
              Icons.settings,
              const SimpleAdminPage(title: 'الإعدادات'),
            ),
          ],
        ),
      ),
    );
  }

  Widget dashboardCard(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
    Widget page,
  ) {
    return Card(
      color: adminPanel,
      margin: const EdgeInsets.only(bottom: 15),
      child: ListTile(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => page),
          );
        },
        leading: Icon(icon, color: purple, size: 32),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios),
      ),
    );
  }
}

class TournamentsAdminPage extends StatelessWidget {
  const TournamentsAdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminBg,
      appBar: AppBar(
        title: const Text('إدارة البطولات'),
        backgroundColor: adminPanel,
      ),
      body: const Center(
        child: Text(
          'صفحة إدارة البطولات',
          style: TextStyle(fontSize: 24),
        ),
      ),
    );
  }
}

class SimpleAdminPage extends StatelessWidget {
  final String title;

  const SimpleAdminPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminBg,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: adminPanel,
      ),
      body: Center(
        child: Text(
          title,
          style: const TextStyle(fontSize: 24),
        ),
      ),
    );
  }
}
