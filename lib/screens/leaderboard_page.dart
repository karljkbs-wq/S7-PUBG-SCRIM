import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _gold = Color(0xFFFFC928);
const _panel = Color(0xFF111A2A);
const _border = Color(0xFF34445C);

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});
  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}
class _LeaderboardPageState extends State<LeaderboardPage> {
  String metric = 'kills';
  bool teamMode = false;

  Future<List<Map<String,dynamic>>> load() async =>
    await Supabase.instance.client.from(teamMode ? 'team_leaderboard' : 'leaderboard')
      .select().order(metric, ascending: false).limit(100);

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 8), child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1B3552), Color(0xFF101B2D)]),
        borderRadius: BorderRadius.circular(18), border: Border.all(color: _gold.withOpacity(.35))),
      child: const Row(children: [
        Icon(Icons.leaderboard_rounded, color: _gold, size: 30),
        SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('ساحة الأبطال', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          Text('ترتيب اللاعبين والفرق حسب النتائج المعتمدة',
            style: TextStyle(color: Colors.white70, fontSize: 11)),
        ])),
      ]),
    )),
    Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 4), child: SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value:false,label:Text('اللاعبون'),icon:Icon(Icons.person)),
        ButtonSegment(value:true,label:Text('الفرق'),icon:Icon(Icons.groups)),
      ],
      selected: {teamMode}, onSelectionChanged: (v) => setState(() => teamMode = v.first))),
    Padding(padding: const EdgeInsets.all(12), child: SegmentedButton<String>(
      segments: const [
        ButtonSegment(value:'kills',label:Text('القتلات'),icon:Icon(Icons.gps_fixed)),
        ButtonSegment(value:'wins',label:Text('الفوز'),icon:Icon(Icons.emoji_events)),
        ButtonSegment(value:'prize_total',label:Text('الجوائز'),icon:Icon(Icons.stars)),
      ],
      selected: {metric}, onSelectionChanged: (v) => setState(() => metric = v.first))),
    Expanded(child: FutureBuilder<List<Map<String,dynamic>>>(
      key: ValueKey('$teamMode-$metric'),
      future: load(),
      builder: (context, s) {
        if (s.hasError) return const Center(child: Text('تعذر تحميل التصنيف. تحقق من إعداد الجداول.'));
        if (!s.hasData) return const Center(child: CircularProgressIndicator(color: _gold));
        if (s.data!.isEmpty) return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.military_tech_outlined, size: 56, color: _gold),
          SizedBox(height: 9), Text('التصنيف سيظهر بعد اعتماد النتائج.'),
        ]));
        final rows = s.data!;
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 18),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final p = rows[i];
            final rankColor = i == 0 ? _gold : i == 1 ? const Color(0xFFBFC8D4)
                : i == 2 ? const Color(0xFFB8794B) : const Color(0xFF26364B);
            final title = (teamMode ? (p['team_name'] ?? 'فريق') : (p['player_name'] ?? 'لاعب')).toString();
            final subtitle = teamMode ? (p['mode'] ?? '').toString()
                : 'PUBG ID: ${(p['pubg_id'] ?? '-').toString()}';
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(16),
                border: Border.all(color: i < 3 ? rankColor.withOpacity(.65) : _border)),
              child: ListTile(
                leading: CircleAvatar(backgroundColor: rankColor,
                  child: Text('${i+1}', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900))),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text((p[metric] ?? 0).toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _gold)),
                    Text(metric == 'kills' ? 'KILLS' : metric == 'wins' ? 'WINS' : 'PRIZE',
                      style: const TextStyle(fontSize: 9, color: Colors.white54, letterSpacing: 1)),
                  ]),
              ),
            );
          },
        );
      },
    )),
  ]);
}
