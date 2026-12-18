import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Tdm1v1BracketWidget extends StatefulWidget {
  final String tournamentId;
  const Tdm1v1BracketWidget({super.key, required this.tournamentId});

  @override
  State<Tdm1v1BracketWidget> createState() => _Tdm1v1BracketWidgetState();
}

class _Tdm1v1BracketWidgetState extends State<Tdm1v1BracketWidget> {
  late Future<List<Map<String, dynamic>>> future;

  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<Map<String, dynamic>>> load() async {
    final client = Supabase.instance.client;
    final matches = List<Map<String, dynamic>>.from(
      await client.from('tdm_bracket_matches').select()
          .eq('tournament_id', widget.tournamentId)
          .order('round_number').order('match_number'),
    );
    if (matches.isEmpty) return [];
    final ids = <String>{};
    for (final match in matches) {
      for (final key in ['player_a_registration_id', 'player_b_registration_id', 'winner_registration_id']) {
        if (match[key] != null) ids.add(match[key].toString());
      }
    }
    final registrations = ids.isEmpty
        ? <Map<String, dynamic>>[]
        : List<Map<String, dynamic>>.from(
            await client.from('tournament_registrations')
                .select('id,player_name,pubg_id').inFilter('id', ids.toList()),
          );
    final players = {
      for (final player in registrations)
        player['id'].toString(): (player['player_name'] ?? player['pubg_id'] ?? 'لاعب').toString()
    };
    return matches.map((match) {
      final item = Map<String, dynamic>.from(match);
      item['_a'] = players[match['player_a_registration_id']?.toString()] ?? 'بانتظار اللاعب';
      item['_b'] = players[match['player_b_registration_id']?.toString()] ?? 'بانتظار اللاعب';
      item['_winner'] = players[match['winner_registration_id']?.toString()] ?? '';
      return item;
    }).toList();
  }

  Future<void> refresh() async {
    final next = load();
    setState(() => future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Padding(
          padding: EdgeInsets.all(12),
          child: Text('تعذر تحميل جدول TDM 1V1'),
        );
      }
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final matches = snapshot.data!;
      if (matches.isEmpty) return const SizedBox.shrink();
      const roundNames = {1: 'الدور الأول', 2: 'ربع النهائي', 3: 'نصف النهائي', 4: 'النهائي'};
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFF0B1422),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFC928).withOpacity(.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.account_tree, color: Color(0xFFFFD76A)),
              const SizedBox(width: 8),
              const Expanded(child: Text('TDM 1V1 • 16 لاعباً', style: TextStyle(
                fontWeight: FontWeight.w900, color: Color(0xFFFFD76A)))),
              IconButton(onPressed: refresh, icon: const Icon(Icons.refresh, color: Color(0xFFFFD76A))),
            ]),
            for (var round = 1; round <= 4; round++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(roundNames[round]!, style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              ...matches.where((m) => m['round_number'] == round).map((m) {
                final done = m['status'] == 'completed';
                final winner = (m['_winner'] ?? '').toString();
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF142238),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: done ? const Color(0xFFFFC928) : const Color(0xFF34445C)),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('المواجهة ${m['match_number']}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                    const SizedBox(height: 6),
                    _player((m['_a'] ?? '').toString(), done && winner == m['_a']),
                    const Divider(height: 12, color: Color(0xFF34445C)),
                    _player((m['_b'] ?? '').toString(), done && winner == m['_b']),
                    if (done) Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('الفائز: $winner', style: const TextStyle(
                        color: Color(0xFFFFD76A), fontWeight: FontWeight.bold)),
                    ),
                  ]),
                );
              }),
            ],
            const Text('Best of 3 • أول لاعب يفوز بجولتين يتأهل',
              style: TextStyle(color: Colors.white54, fontSize: 11)),
          ],
        ),
      );
    },
  );

  Widget _player(String name, bool winner) => Row(children: [
    Icon(winner ? Icons.emoji_events : Icons.person, size: 17,
      color: winner ? const Color(0xFFFFD76A) : Colors.white54),
    const SizedBox(width: 8),
    Expanded(child: Text(name, style: TextStyle(
      fontWeight: winner ? FontWeight.w900 : FontWeight.normal,
      color: winner ? const Color(0xFFFFD76A) : Colors.white))),
  ]);
}
