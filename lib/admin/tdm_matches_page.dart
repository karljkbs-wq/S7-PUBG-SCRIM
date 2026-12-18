import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TdmMatchesPage extends StatefulWidget {
  const TdmMatchesPage({super.key});

  @override
  State<TdmMatchesPage> createState() => _TdmMatchesPageState();
}

class _TdmMatchesPageState extends State<TdmMatchesPage> {
  final client = Supabase.instance.client;
  String? selectedTournament;
  late Future<List<Map<String, dynamic>>> tournamentsFuture;
  late Future<List<Map<String, dynamic>>> matchesFuture;

  @override
  void initState() {
    super.initState();
    tournamentsFuture = _loadTournaments();
    matchesFuture = _loadMatches();
  }

  Future<List<Map<String, dynamic>>> _loadTournaments() async {
    return await client.from('tournaments').select('id,name,slots')
        .eq('mode', 'TDM_1V1').order('created_at', ascending: false);
  }

  Future<List<Map<String, dynamic>>> _loadMatches() async {
    return await client.from('tdm_1v1_matches')
        .select('id,tournament_id,status,winner_registration_id,'
            'player1_registration_id,player2_registration_id,'
            'player1:tournament_registrations!tdm_1v1_matches_player1_registration_id_fkey(player_name),'
            'player2:tournament_registrations!tdm_1v1_matches_player2_registration_id_fkey(player_name),'
            'tournaments(name)')
        .order('created_at', ascending: false).limit(100);
  }

  Future<void> _refresh() async {
    setState(() {
      tournamentsFuture = _loadTournaments();
      matchesFuture = _loadMatches();
    });
    await Future.wait([tournamentsFuture, matchesFuture]);
  }

  Future<void> _createMatch() async {
    try {
      final tournaments = await _loadTournaments();
      if (!mounted) return;
      if (tournaments.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أنشئ بطولة TDM 1V1 أولاً')));
        return;
      }

      final tournamentId = tournaments.any(
              (t) => t['id'].toString() == selectedTournament)
          ? selectedTournament!
          : tournaments.first['id'].toString();

      final players = await client.from('tournament_registrations')
          .select('id,player_name')
          .eq('tournament_id', tournamentId)
          .order('created_at');

      if (!mounted) return;
      if (players.length != 2) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            'عدد المسجلين حالياً: ${players.length}. لازم يكونون لاعبين اثنين بالضبط.')));
        return;
      }

      await client.from('tdm_1v1_matches').insert({
        'tournament_id': tournamentId,
        'player1_registration_id': players[0]['id'],
        'player2_registration_id': players[1]['id'],
      });

      if (!mounted) return;
      setState(() => selectedTournament = tournamentId);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تم إنشاء المواجهة والجولات الثلاث')));
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر إنشاء المواجهة: $error')));
    }
  }

  Future<void> _editRound(
      Map<String, dynamic> match, Map<String, dynamic> round) async {
    final code = TextEditingController(
        text: (round['room_code'] ?? '').toString());
    final roomId = TextEditingController(
        text: (round['room_id'] ?? '').toString());
    final score1 = TextEditingController(
        text: (round['player1_score'] ?? 0).toString());
    final score2 = TextEditingController(
        text: (round['player2_score'] ?? 0).toString());
    final p1 = Map<String, dynamic>.from(match['player1'] as Map);
    final p2 = Map<String, dynamic>.from(match['player2'] as Map);
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('الجولة ${round['round_number']}'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: code,
                  decoration: const InputDecoration(labelText: 'Room Code')),
              TextField(controller: roomId,
                  decoration: const InputDecoration(labelText: 'Room ID')),
              const SizedBox(height: 8),
              Text('نتيجة ${p1['player_name']}'),
              TextFormField(
                controller: score1,
                keyboardType: TextInputType.number,
                validator: _scoreValidator,
              ),
              Text('نتيجة ${p2['player_name']}'),
              TextFormField(
                controller: score2,
                keyboardType: TextInputType.number,
                validator: _scoreValidator,
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          ElevatedButton(
              onPressed: () =>
                  Navigator.pop(ctx, formKey.currentState!.validate()),
              child: const Text('حفظ الجولة')),
        ],
      ),
    );

    if (ok == true) {
      try {
        await client.from('tdm_1v1_rounds').update({
          'room_code': code.text.trim().isEmpty ? null : code.text.trim(),
          'room_id': roomId.text.trim().isEmpty ? null : roomId.text.trim(),
          'player1_score': int.parse(score1.text),
          'player2_score': int.parse(score2.text),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', round['id']);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حفظ بيانات الجولة')));
        await _refresh();
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذر حفظ الجولة')));
      }
    }

    code.dispose();
    roomId.dispose();
    score1.dispose();
    score2.dispose();
  }

  String? _scoreValidator(String? value) {
    final score = int.tryParse(value ?? '');
    return score == null || score < 0 ? 'أدخل نتيجة صحيحة' : null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: tournamentsFuture,
      builder: (context, ts) {
        if (ts.hasError) {
          return const Center(child: Text('تعذر تحميل بطولات TDM 1V1'));
        }
        if (!ts.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final tournaments = ts.data!;
        final currentId = tournaments.any(
                (t) => t['id'].toString() == selectedTournament)
            ? selectedTournament
            : (tournaments.isEmpty ? null : tournaments.first['id'].toString());

        return Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: currentId,
                  decoration:
                      const InputDecoration(labelText: 'بطولة TDM 1V1'),
                  items: tournaments.map((t) => DropdownMenuItem<String>(
                    value: t['id'].toString(),
                    child: Text(t['name'].toString(),
                        overflow: TextOverflow.ellipsis),
                  )).toList(),
                  onChanged: (v) =>
                      setState(() => selectedTournament = v),
                ),
              ),
              IconButton(onPressed: _refresh,
                  icon: const Icon(Icons.refresh)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: tournaments.isEmpty ? null : _createMatch,
                icon: const Icon(Icons.sports_esports),
                label: const Text('إنشاء مواجهة للاعبين الاثنين'),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(10),
            child: Text(
              'كل مواجهة تحتوي 3 جولات. أول لاعب يفوز بجولتين يحسم المواجهة.'),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: matchesFuture,
              builder: (context, ms) {
                if (ms.hasError) {
                  return const Center(child: Text('تعذر تحميل المواجهات'));
                }
                if (!ms.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (ms.data!.isEmpty) {
                  return const Center(child: Text('لا توجد مواجهات بعد'));
                }
                return ListView(
                  children: ms.data!.map((m) {
                    final p1 = Map<String, dynamic>.from(m['player1'] as Map);
                    final p2 = Map<String, dynamic>.from(m['player2'] as Map);
                    return Card(
                      child: ExpansionTile(
                        title: Text(
                            '${p1['player_name']} ضد ${p2['player_name']}'),
                        subtitle: Text(
                            '${(m['tournaments'] as Map?)?['name'] ?? ''} • ${m['status']}'),
                        children: [
                          FutureBuilder<List<Map<String, dynamic>>>(
                            future: client.from('tdm_1v1_rounds').select()
                                .eq('match_id', m['id'])
                                .order('round_number'),
                            builder: (context, rs) {
                              if (rs.hasError) {
                                return const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text('تعذر تحميل الجولات'),
                                );
                              }
                              if (!rs.hasData) {
                                return const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: CircularProgressIndicator(),
                                );
                              }
                              return Column(
                                children: rs.data!.map((r) => ListTile(
                                  title: Text('الجولة ${r['round_number']}'),
                                  subtitle: Text(
                                    'Code: ${r['room_code'] ?? '-'} • ID: ${r['room_id'] ?? '-'}'
                                    '\n${p1['player_name']}: ${r['player1_score']} - '
                                    '${p2['player_name']}: ${r['player2_score']}',
                                  ),
                                  isThreeLine: true,
                                  trailing: IconButton(
                                    icon: const Icon(Icons.edit),
                                    onPressed: () => _editRound(m, r),
                                  ),
                                )).toList(),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ]);
      },
    );
  }
}
