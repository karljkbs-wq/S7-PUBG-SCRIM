import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
class TdmBracketWidget extends StatefulWidget {
 final String tournamentId;
 const TdmBracketWidget({super.key,required this.tournamentId});
 @override State<TdmBracketWidget> createState()=>_TdmBracketWidgetState();
}
class _TdmBracketWidgetState extends State<TdmBracketWidget>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=load();}
 Future<List<Map<String,dynamic>>> load() async {
  final c=Supabase.instance.client;
  final rows=List<Map<String,dynamic>>.from(await c.from('tdm_2v2_bracket_matches').select().eq('tournament_id',widget.tournamentId).order('round_number').order('match_number'));
  if(rows.isEmpty)return [];
  final ids=<String>{};
  for(final m in rows){for(final k in ['team_a_id','team_b_id','winner_team_id']){if(m[k]!=null)ids.add(m[k].toString());}}
  final teams=ids.isEmpty?<Map<String,dynamic>>[]:List<Map<String,dynamic>>.from(await c.from('teams').select('id,name').inFilter('id',ids.toList()));
  final names={for(final t in teams)t['id'].toString():(t['name']??'فريق').toString()};
  return rows.map((m){final x=Map<String,dynamic>.from(m);x['_a']=names[m['team_a_id']?.toString()]??'بانتظار الفريق';x['_b']=names[m['team_b_id']?.toString()]??'بانتظار الفريق';x['_winner']=names[m['winner_team_id']?.toString()]??'';return x;}).toList();
 }
 Future<void> refresh()async{final n=load();setState(()=>future=n);await n;}
 @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
  if(s.hasError)return const Padding(padding:EdgeInsets.all(12),child:Text('تعذر تحميل جدول 2V2'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  final rows=s.data!;if(rows.isEmpty)return const SizedBox.shrink();
  return Container(margin:const EdgeInsets.only(bottom:16),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:const Color(0xFF0B1422),borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFFFC928).withOpacity(.4))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[const Icon(Icons.account_tree,color:Color(0xFFFFD76A)),const SizedBox(width:8),const Expanded(child:Text('بطولة TDM 2V2 • 4 فرق / 8 لاعبين',style:TextStyle(fontWeight:FontWeight.w900,color:Color(0xFFFFD76A)))),IconButton(onPressed:refresh,icon:const Icon(Icons.refresh,color:Color(0xFFFFD76A)))]),
   for(final round in [1,2])...[
    Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Text(round==1?'نصف النهائي':'النهائي',style:const TextStyle(fontWeight:FontWeight.bold))),
    ...rows.where((m)=>m['round_number']==round).map((m){final done=m['status']=='completed';final w=(m['_winner']??'').toString();return Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:const Color(0xFF142238),borderRadius:BorderRadius.circular(11),border:Border.all(color:done?const Color(0xFFFFC928):const Color(0xFF34445C))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text('المواجهة \${m['match_number']}',style:const TextStyle(color:Colors.white54,fontSize:11)),const SizedBox(height:6),
     team((m['_a']??'').toString(),done&&w==m['_a']),const Divider(height:12,color:Color(0xFF34445C)),team((m['_b']??'').toString(),done&&w==m['_b']),
     if(done)Padding(padding:const EdgeInsets.only(top:6),child:Text('المتأهل: $w',style:const TextStyle(color:Color(0xFFFFD76A),fontWeight:FontWeight.bold))),
    ]));}),
   ],
   const Text('Best of 3 • أول فريق يفوز بجولتين يتأهل',style:TextStyle(color:Colors.white54,fontSize:11)),
  ]));
 });
 Widget team(String n,bool win)=>Row(children:[Icon(win?Icons.emoji_events:Icons.groups_2,size:17,color:win?const Color(0xFFFFD76A):Colors.white54),const SizedBox(width:8),Expanded(child:Text(n,style:TextStyle(fontWeight:win?FontWeight.w900:FontWeight.normal,color:win?const Color(0xFFFFD76A):Colors.white)))]);
}