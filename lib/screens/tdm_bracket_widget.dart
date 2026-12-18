import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TdmBracketWidget extends StatefulWidget {
  final String tournamentId;
  const TdmBracketWidget({super.key, required this.tournamentId});
  @override
  State<TdmBracketWidget> createState() => _TdmBracketWidgetState();
}

class _TdmBracketWidgetState extends State<TdmBracketWidget> {
  late Future<List<Map<String, dynamic>>> _future;
  @override
  void initState() { super.initState(); _future = _load(); }

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final matches = List<Map<String, dynamic>>.from(
      await client.from('tdm_bracket_matches').select()
        .eq('tournament_id', widget.tournamentId)
        .order('round_number').order('match_number'));
    if (matches.isEmpty) return [];
    final ids = <String>{};
    for (final match in matches) {
      for (final key in ['player_a_registration_id','player_b_registration_id','winner_registration_id']) {
        final id = match[key]?.toString();
        if (id != null && id.isNotEmpty) ids.add(id);
      }
    }
    final registrations = ids.isEmpty ? <Map<String, dynamic>>[] :
      List<Map<String, dynamic>>.from(await client.from('tournament_registrations')
        .select('id,player_name,pubg_id').inFilter('id', ids.toList()));
    final players = {for (final p in registrations) p['id'].toString(): (p['player_name'] ?? 'لاعب').toString()};
    return matches.map((match) {
      final item = Map<String, dynamic>.from(match);
      item['_a_name'] = players[item['player_a_registration_id']?.toString()] ?? 'بانتظار المتأهل';
      item['_b_name'] = players[item['player_b_registration_id']?.toString()] ?? 'بانتظار المتأهل';
      item['_winner_name'] = players[item['winner_registration_id']?.toString()] ?? '';
      return item;
    }).toList();
  }

  String _roundName(int round) {
    switch (round) {
      case 1: return 'دور الـ16';
      case 2: return 'ربع النهائي';
      case 3: return 'نصف النهائي';
      default: return 'النهائي';
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Padding(padding: EdgeInsets.all(12), child: Text('تعذر تحميل جدول المواجهات'));
      if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator()));
      final matches = snapshot.data!;
      if (matches.isEmpty) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFF0B1422), borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFC928).withOpacity(.4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.account_tree, color: Color(0xFFFFD76A)),
            SizedBox(width: 8),
            Text('جدول خروج المغلوب • 16 لاعباً',
              style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFFFD76A))),
          ]),
          const SizedBox(height: 12),
          for (int round = 1; round <= 4; round++) ...[
            Padding(padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(_roundName(round), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
            ...matches.where((m) => m['round_number'] == round).map((match) {
              final winner = (match['_winner_name'] ?? '').toString();
              final completed = match['status'] == 'completed';
              return Container(
                margin: const EdgeInsets.only(bottom: 7), padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFF142238), borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: completed ? const Color(0xFFFFC928) : const Color(0xFF34445C))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('مواجهة \${match['match_number']}', style: const TextStyle(color: Colors.white54, fontSize: 10)),
                  const SizedBox(height: 5),
                  _playerLine((match['_a_name'] ?? '').toString(), completed && winner == match['_a_name']),
                  const Divider(height: 10, color: Color(0xFF34445C)),
                  _playerLine((match['_b_name'] ?? '').toString(), completed && winner == match['_b_name']),
                  if (completed) Padding(padding: const EdgeInsets.only(top: 5),
                    child: Text('المتأهل: $winner', style: const TextStyle(color: Color(0xFFFFD76A), fontWeight: FontWeight.bold, fontSize: 11))),
                ]),
              );
            }),
          ],
        ]),
      );
    },
  );

  Widget _playerLine(String name, bool winner) => Row(children: [
    Icon(winner ? Icons.emoji_events : Icons.person, size: 16,
      color: winner ? const Color(0xFFFFD76A) : Colors.white54),
    const SizedBox(width: 7),
    Expanded(child: Text(name, style: TextStyle(fontWeight: winner ? FontWeight.w900 : FontWeight.normal,
      color: winner ? const Color(0xFFFFD76A) : Colors.white))),
  ]);
}
