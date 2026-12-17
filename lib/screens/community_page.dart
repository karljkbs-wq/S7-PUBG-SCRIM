import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CommunityPage extends StatefulWidget {
  const CommunityPage({super.key});
  @override
  State<CommunityPage> createState()=>_CommunityPageState();
}
class _CommunityPageState extends State<CommunityPage> {
  final client=Supabase.instance.client;
  int section=0;
  @override
  Widget build(BuildContext context)=>Column(children:[
    Padding(padding:const EdgeInsets.all(10),child:SegmentedButton<int>(
      segments:const [
        ButtonSegment(value:0,label:Text('الأخبار'),icon:Icon(Icons.campaign)),
        ButtonSegment(value:1,label:Text('الإشعارات'),icon:Icon(Icons.notifications)),
        ButtonSegment(value:2,label:Text('الدعم'),icon:Icon(Icons.support_agent)),
      ],
      selected:{section},onSelectionChanged:(v)=>setState(()=>section=v.first))),
    Expanded(child:IndexedStack(index:section,children:[
      _NewsList(client:client),_NotificationsList(client:client),_SupportList(client:client),
    ])),
  ]);
}

class _NewsList extends StatelessWidget {
  final SupabaseClient client;
  const _NewsList({required this.client});
  @override
  Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(
    future:client.from('news_posts').select().eq('is_published',true).order('created_at',ascending:false).limit(50),
    builder:(context,s){
      if(s.hasError)return const Center(child:Text('الأخبار غير متاحة حالياً.'));
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      if(s.data!.isEmpty)return const Center(child:Text('لا توجد أخبار منشورة.'));
      return ListView(padding:const EdgeInsets.all(12),children:s.data!.map((r)=>Card(
        color:const Color(0xFF1B1230),child:ListTile(
          leading:(r['image_url']??'').toString().isEmpty
            ? const Icon(Icons.campaign,color:Color(0xFF9B5CFF))
            : Image.network((r['image_url']).toString(),width:54,height:54,fit:BoxFit.cover,
                errorBuilder:(context,error,stack)=>const Icon(Icons.campaign,color:Color(0xFF9B5CFF))),
          title:Text((r['title']??'').toString()),
          subtitle:Text((r['body']??'').toString()),
        ))).toList());
    });
}

class _NotificationsList extends StatelessWidget {
  final SupabaseClient client;
  const _NotificationsList({required this.client});
  @override
  Widget build(BuildContext context){
    final user=client.auth.currentUser;
    if(user==null)return const Center(child:Text('سجّل الدخول لعرض إشعاراتك.'));
    return FutureBuilder<List<Map<String,dynamic>>>(
      future:client.from('notifications').select().or('user_id.eq.${user.id},user_id.is.null').order('created_at',ascending:false).limit(50),
      builder:(context,s){
        if(s.hasError)return const Center(child:Text('تعذر تحميل الإشعارات.'));
        if(!s.hasData)return const Center(child:CircularProgressIndicator());
        if(s.data!.isEmpty)return const Center(child:Text('ما عندك إشعارات حالياً.'));
        return ListView(padding:const EdgeInsets.all(12),children:s.data!.map((r)=>Container(margin:const EdgeInsets.only(bottom:8),decoration:BoxDecoration(color:const Color(0xFF1B1230),borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFF392653))),child:ListTile(
          leading:Icon(r['is_read']==true?Icons.notifications_none:Icons.notifications_active),
          title:Text((r['title']??'').toString()),
          subtitle:Text((r['body']??'').toString()),
          onTap: r['user_id']==null ? null : ()=>client.from('notifications').update({'is_read':true}).eq('id',r['id']),
        )).toList());
      });
  }
}

class _SupportList extends StatefulWidget {
  final SupabaseClient client;
  const _SupportList({required this.client});
  @override
  State<_SupportList> createState()=>_SupportListState();
}
class _SupportListState extends State<_SupportList>{
  final subject=TextEditingController(),message=TextEditingController();
  bool sending=false;
  @override
  void dispose(){subject.dispose();message.dispose();super.dispose();}
  Future<void> send()async{
    final user=widget.client.auth.currentUser;
    if(user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('سجّل الدخول أولاً')));return;}
    if(subject.text.trim().isEmpty||message.text.trim().isEmpty)return;
    setState(()=>sending=true);
    try{
      await widget.client.from('support_tickets').insert({
        'user_id':user.id,'subject':subject.text.trim(),'message':message.text.trim()});
      subject.clear();message.clear();
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم إرسال طلب الدعم')));
      if(mounted)setState((){});
    }catch(_){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر الإرسال. تحقق من قاعدة البيانات.')));
    }
    if(mounted)setState(()=>sending=false);
  }
  @override
  Widget build(BuildContext context){
    final user=widget.client.auth.currentUser;
    if(user==null)return const Center(child:Text('سجّل الدخول حتى تتواصل مع الدعم.'));
    return ListView(padding:const EdgeInsets.all(14),children:[
      const Text('إرسال طلب دعم فني',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      TextField(controller:subject,decoration:const InputDecoration(labelText:'عنوان الطلب')),
      TextField(controller:message,maxLines:4,decoration:const InputDecoration(labelText:'اشرح المشكلة')),
      const SizedBox(height:10),
      ElevatedButton(onPressed:sending?null:send,child:Text(sending?'جارٍ الإرسال...':'إرسال')),
      const Divider(height:28),
      const Text('طلباتك السابقة',style:TextStyle(fontWeight:FontWeight.bold)),
      FutureBuilder<List<Map<String,dynamic>>>(
        future:widget.client.from('support_tickets').select().eq('user_id',user.id).order('created_at',ascending:false).limit(30),
        builder:(context,s){
          if(s.hasError)return const Text('تعذر تحميل الطلبات.');
          if(!s.hasData)return const Center(child:CircularProgressIndicator());
          return Column(children:s.data!.map((r)=>Card(child:ListTile(
            title:Text((r['subject']??'').toString()),
            subtitle:Text('الحالة: ${r['status']}\nرد الإدارة: ${r['admin_reply']??'بانتظار الرد'}'),
          ))).toList());
        }),
    ]);
  }
}
