import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminContentPage extends StatefulWidget {
  const AdminContentPage({super.key});
  @override
  State<AdminContentPage> createState()=>_AdminContentPageState();
}
class _AdminContentPageState extends State<AdminContentPage>{
  final client=Supabase.instance.client;
  int section=0;
  @override
  Widget build(BuildContext context)=>Column(children:[
    Padding(padding:const EdgeInsets.all(10),child:SegmentedButton<int>(
      segments:const [
        ButtonSegment(value:0,label:Text('الأخبار والإعلانات')),
        ButtonSegment(value:1,label:Text('الدعم الفني')),
        ButtonSegment(value:2,label:Text('الإشعارات')),
      ],selected:{section},onSelectionChanged:(v)=>setState(()=>section=v.first))),
    Expanded(child:section==0?_AdminNews(client:client):section==1?_AdminTickets(client:client):_AdminNotifications(client:client)),
  ]);
}
class _AdminNews extends StatefulWidget{
  final SupabaseClient client;
  const _AdminNews({required this.client});
  @override
  State<_AdminNews> createState()=>_AdminNewsState();
}
class _AdminNewsState extends State<_AdminNews>{
  Future<void> add()async{
    final title=TextEditingController(),body=TextEditingController(),image=TextEditingController();
    bool publish=true;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('إضافة خبر أو إعلان'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:title,decoration:const InputDecoration(labelText:'العنوان')),
        TextField(controller:body,maxLines:4,decoration:const InputDecoration(labelText:'التفاصيل')),
        TextField(controller:image,decoration:const InputDecoration(labelText:'رابط صورة الإعلان (اختياري)')),
        SwitchListTile(value:publish,onChanged:(v)=>setDialog(()=>publish=v),title:const Text('نشر مباشرة')),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
        ElevatedButton(onPressed:()=>Navigator.pop(ctx,title.text.trim().isNotEmpty&&body.text.trim().isNotEmpty),child:const Text('حفظ'))],
    )));
    if(ok==true){
      try{
        await widget.client.from('news_posts').insert({
          'title':title.text.trim(),'body':body.text.trim(),
          'image_url':image.text.trim().isEmpty?null:image.text.trim(),
          'is_published':publish,'created_by':widget.client.auth.currentUser?.id});
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حفظ الإعلان')));
        if(mounted)setState((){});
      }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر حفظ الإعلان')));}
    }
    title.dispose();body.dispose();image.dispose();
  }
  @override
  Widget build(BuildContext context)=>Column(children:[
    Padding(padding:const EdgeInsets.all(12),child:ElevatedButton.icon(onPressed:add,icon:const Icon(Icons.add),label:const Text('إضافة إعلان أو خبر'))),
    Expanded(child:FutureBuilder<List<Map<String,dynamic>>>(
      future:widget.client.from('news_posts').select().order('created_at',ascending:false),
      builder:(context,s){
        if(s.hasError)return const Center(child:Text('تعذر تحميل الأخبار'));
        if(!s.hasData)return const Center(child:CircularProgressIndicator());
        return ListView(children:s.data!.map((r)=>SwitchListTile(
          title:Text((r['title']??'').toString()),
          subtitle:Text((r['body']??'').toString()),
          value:r['is_published']==true,
          onChanged:(v)async{await widget.client.from('news_posts').update({'is_published':v}).eq('id',r['id']);setState((){});},
        )).toList());
      })),
  ]);
}
class _AdminTickets extends StatelessWidget{
  final SupabaseClient client;
  const _AdminTickets({required this.client});
  @override
  Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(
    future:client.from('support_tickets').select().order('created_at',ascending:false).limit(100),
    builder:(context,s){
      if(s.hasError)return const Center(child:Text('تعذر تحميل طلبات الدعم'));
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      return ListView(children:s.data!.map((r)=>Card(child:ListTile(
        title:Text((r['subject']??'').toString()),
        subtitle:Text((r['message']??'').toString()),
        trailing:Text((r['status']??'').toString()),
        onTap:()async{
          final reply=TextEditingController(text:(r['admin_reply']??'').toString());
          String status=(r['status']??'open').toString();
          final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
            title:const Text('متابعة طلب الدعم'),
            content:Column(mainAxisSize:MainAxisSize.min,children:[
              TextField(controller:reply,maxLines:4,decoration:const InputDecoration(labelText:'رد الإدارة')),
              DropdownButtonFormField<String>(value:status,items:const [
                DropdownMenuItem(value:'open',child:Text('مفتوح')),
                DropdownMenuItem(value:'in_progress',child:Text('قيد المعالجة')),
                DropdownMenuItem(value:'closed',child:Text('مغلق')),
              ],onChanged:(v)=>setDialog(()=>status=v??'open')),
            ]),
            actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
              ElevatedButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ'))],
          )));
          if(ok==true){
            await client.from('support_tickets').update({'admin_reply':reply.text.trim(),'status':status}).eq('id',r['id']);
            if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم تحديث الطلب')));
          }
          reply.dispose();
        },
      ))).toList());
    });
}

class _AdminNotifications extends StatefulWidget{
  final SupabaseClient client;
  const _AdminNotifications({required this.client});
  @override
  State<_AdminNotifications> createState()=>_AdminNotificationsState();
}
class _AdminNotificationsState extends State<_AdminNotifications>{
  Future<void> add()async{
    final title=TextEditingController(),body=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('إرسال إشعار عام'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:title,decoration:const InputDecoration(labelText:'عنوان الإشعار')),
        TextField(controller:body,maxLines:3,decoration:const InputDecoration(labelText:'نص الإشعار')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
        ElevatedButton(onPressed:()=>Navigator.pop(ctx,title.text.trim().isNotEmpty&&body.text.trim().isNotEmpty),child:const Text('إرسال'))],
    ));
    if(ok==true){
      try{
        final inserted = await widget.client.from('notifications').insert({
          'user_id':null,'title':title.text.trim(),'body':body.text.trim()
        }).select('id').single();
        final push = await widget.client.functions.invoke(
          'send-push-notification',
          body: {'notification_id': inserted['id']},
        );
        final sent = (push.data is Map) ? (push.data['sent'] ?? 0) : 0;
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content:Text('تم حفظ الإشعار. وصل إلى $sent جهاز مسجل.')));
        if(mounted)setState((){});
      }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('فشل الإرسال: ${e.toString()}'),duration:const Duration(seconds:10)));}
    }
    title.dispose();body.dispose();
  }
  @override
  Widget build(BuildContext context)=>Column(children:[
    Padding(padding:const EdgeInsets.all(12),child:ElevatedButton.icon(onPressed:add,icon:const Icon(Icons.notifications_active),label:const Text('إرسال إشعار للجميع'))),
    const Expanded(child:Center(child:Text('الإشعارات العامة تظهر للاعبين في صفحة المجتمع.'))),
  ]);
}
