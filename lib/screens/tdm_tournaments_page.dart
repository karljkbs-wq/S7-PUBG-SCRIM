import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'tournaments_page.dart';
import 'tdm_bracket_widget.dart';
import 'tdm_1v1_bracket_widget.dart';

class TdmTournamentsPage extends StatefulWidget {
  const TdmTournamentsPage({super.key});
  @override
  State<TdmTournamentsPage> createState() => _TdmTournamentsPageState();
}

class _TdmTournamentsPageState extends State<TdmTournamentsPage> {
  late Future<List<Map<String, dynamic>>> future;

  Future<List<Map<String, dynamic>>> load() async =>
      await Supabase.instance.client
          .from('tournaments')
          .select()
          .eq('mode', 'TDM')
          .neq('status', 'cancelled')
          .order('start_at');

  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<void> refresh() async {
    final next = load();
    setState(() => future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: refresh,
    child: FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ListView(children: const [
            SizedBox(height: 100),
            Center(child: Icon(Icons.cloud_off, size: 42, color: Colors.white38)),
            SizedBox(height: 12),
            Center(child: Text('تعذر تحميل بطولات TDM. اسحب للأسفل للمحاولة مجدداً.')),
          ]);
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF243D5B), Color(0xFF101827)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFFFC928).withOpacity(0.45)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.sports_esports, color: Color(0xFFFFC928), size: 28),
                    SizedBox(width: 9),
                    Text('بطولات TDM', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  ]),
                  SizedBox(height: 8),
                  Text('اختر نظام البطولة: 1V1 أو 2V2',
                    style: TextStyle(color: Colors.white70)),
                  SizedBox(height: 4),
                  Text('نظام المواجهات Best of 3 — أول لاعب أو فريق يفوز بجولتين يتأهل',
                    style: TextStyle(color: Color(0xFFFFD76A), fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 55),
                child: Center(child: Text('لا توجد بطولات TDM منشورة حالياً')),
              )
            else
              ...rows.expand((row) => [
                TournamentCard(row: row),
                if ((row['slots'] as num?)?.toInt() == 4)
                  TdmBracketWidget(tournamentId: row['id'].toString())
                else if ((row['slots'] as num?)?.toInt() == 16)
                  Tdm1v1BracketWidget(tournamentId: row['id'].toString()),
              ]),
          ],
        );
      },
    ),
  );
}
