
import 'package:flutter/material.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090914),
      appBar: AppBar(
        title: const Text('S7 PUBG SCRIM ADMIN'),
        backgroundColor: const Color(0xFF171326),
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
              'البطولات',
              'إدارة البطولات',
              Icons.emoji_events,
            ),
            dashboardCard(
              'اللاعبون',
              'إدارة اللاعبين',
              Icons.people,
            ),
            dashboardCard(
              'النتائج',
              'إدارة النتائج',
              Icons.leaderboard,
            ),
            dashboardCard(
              'الإعدادات',
              'إعدادات التطبيق',
              Icons.settings,
            ),
          ],
        ),
      ),
    );
  }

  Widget dashboardCard(
    String title,
    String subtitle,
    IconData icon,
  ) {
    return Card(
      color: const Color(0xFF1B1730),
      margin: const EdgeInsets.only(bottom: 15),
      child: ListTile(
        leading: Icon(
          icon,
          color: const Color(0xFFB77CFF),
          size: 32,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios),
      ),
    );
  }
}
