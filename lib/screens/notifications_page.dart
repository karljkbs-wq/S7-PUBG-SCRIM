import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String,dynamic>>>(
    future: Supabase.instance.client.from('notifications').select('id,title,body,type,created_at').eq('is_active', true).order('created_at', ascending:false).limit(60),
    builder: (context, s) {
      if (s.hasError) return const Center(child: Text('تعذر تحميل الإشعارات حالياً.'));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      if (s.data!.isEmpty) return const Center(child: Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.notifications_off_outlined,size:55,color:Color(0xFFFFC928)),SizedBox(height:10),Text('ماكو إشعارات حالياً')]));
      return ListView(padding:const EdgeInsets.all(14),children:[
        Container(padding:const EdgeInsets.all(18),margin:const EdgeInsets.only(bottom:14),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF1B3552),Color(0xFF101B2D)]),borderRadius:BorderRadius.circular(20),border:Border.all(color:const Color(0xFF34445C))),child:const Row(children:[Icon(Icons.notifications_active,color:Color(0xFFFFC928),size:30),SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('مركز الإشعارات',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),Text('آخر أخبار وتنبيهات S7 SCRIM',style:TextStyle(color:Colors.white70))]))])),
        ...s.data!.map((r)=>Container(margin:const EdgeInsets.only(bottom:10),decoration:BoxDecoration(color:const Color(0xFF111A2A),borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFF34445C))),child:ListTile(leading:const CircleAvatar(backgroundColor:Color(0xFF26364B),child:Icon(Icons.notifications,color:Color(0xFFFFC928))),title:Text((r['title']??'إشعار').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Padding(padding:const EdgeInsets.only(top:5),child:Text((r['body']??'').toString(),style:const TextStyle(color:Colors.white70,height:1.4))),))),
      ]);
    },
  );
}
