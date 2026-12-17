import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});
  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}
class _LeaderboardPageState extends State<LeaderboardPage> {
  String metric = 'kills';
  bool teamMode = false;
  Future<List<Map<String,dynamic>>> load() async =>
    await Supabase.instance.client.from(teamMode ? 'team_leaderboard' : 'leaderboard').select()
      .order(metric, ascending: false).limit(100);

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.only(top:10,left:12,right:12), child: SegmentedButton<bool>(
      segments: const [ButtonSegment(value:false,label:Text('اللاعبون')),ButtonSegment(value:true,label:Text('الفرق'))],
      selected: {teamMode}, onSelectionChanged: (v) => setState(() => teamMode = v.first))),
    Padding(padding: const EdgeInsets.all(12), child: SegmentedButton<String>(
      segments: const [
        ButtonSegment(value:'kills', label:Text('القتلات'), icon:Icon(Icons.whatshot)),
        ButtonSegment(value:'wins', label:Text('الفوز'), icon:Icon(Icons.emoji_events)),
        ButtonSegment(value:'prize_total', label:Text('الجوائز'), icon:Icon(Icons.card_giftcard)),
      ],
      selected: {metric},
      onSelectionChanged: (v) => setState(() => metric = v.first),
    )),
    Expanded(child: FutureBuilder<List<Map<String,dynamic>>>(
      key: ValueKey('$teamMode-$metric'),
      future: load(),
      builder: (context, s) {
        if (s.hasError) return const Center(child: Text('تعذر تحميل التصنيف. نفّذ ملف قاعدة البيانات.'));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        if (s.data!.isEmpty) return const Center(child: Text('التصنيف سيظهر بعد اعتماد النتائج.'));
        return ListView.builder(
          itemCount: s.data!.length,
          itemBuilder: (context, i) {
            final p = s.data![i];
            return Container(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF211735), Color(0xFF151020)]), borderRadius: BorderRadius.circular(16), border: Border.all(color: i < 3 ? const Color(0xFF9B5CFF) : const Color(0xFF332447))), child: ListTile(
              leading: CircleAvatar(
                backgroundColor: i == 0 ? const Color(0xFFFFC928) : i == 1 ? const Color(0xFFB9C3D0) : i == 2 ? const Color(0xFFB8794B) : const Color(0xFF392653),
                child: Text((i + 1).toString())),
              title: Text((teamMode ? (p['team_name'] ?? 'فريق') : (p['player_name'] ?? 'لاعب')).toString()),
              subtitle: Text(teamMode ? (p['mode'] ?? '').toString() : 'PUBG ID: ' + (p['pubg_id'] ?? '-').toString()),
              trailing: Text((p[metric] ?? 0).toString(),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ));
          },
        );
      },
    )),
  ]);
}
