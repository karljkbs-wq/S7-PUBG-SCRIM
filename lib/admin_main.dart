import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin/admin_screen.dart';

const url='https://bxbmjepfqwxvibwyieyw.supabase.co';
const key='sb_publishable_mbZYLyYsM1JQBeXSmxpPxg_Jf';

Future<void> main()async{
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url:url,anonKey:key);
  runApp(const AdminStandaloneApp());
}
class AdminStandaloneApp extends StatelessWidget{
  const AdminStandaloneApp({super.key});
  @override
  Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false,title:'S7 SCRIM M7MD ADMIN',
    theme:ThemeData.dark().copyWith(scaffoldBackgroundColor:const Color(0xFF090914),
      colorScheme:const ColorScheme.dark(primary:Color(0xFF9B5CFF))),
    home:const AdminGate());
}
class AdminGate extends StatefulWidget{
  const AdminGate({super.key});
  @override
  State<AdminGate> createState()=>_AdminGateState();
}
class _AdminGateState extends State<AdminGate>{
  final email=TextEditingController(),password=TextEditingController();
  bool busy=false,allowed=false;
  String error='';
  Future<void> login()async{
    setState(()=>busy=true);error='';
    try{
      final response=await Supabase.instance.client.auth.signInWithPassword(
        email:email.text.trim(),password:password.text);
      final user=response.user;
      if(user==null)throw Exception();
      final row=await Supabase.instance.client.from('admins').select('user_id')
        .eq('user_id',user.id).maybeSingle();
      if(row==null){await Supabase.instance.client.auth.signOut();throw Exception();}
      if(mounted)setState(()=>allowed=true);
    }catch(_){if(mounted)setState(()=>error='بيانات الدخول غير صحيحة أو الحساب ليس أدمن.');}
    if(mounted)setState(()=>busy=false);
  }
  @override
  void dispose(){email.dispose();password.dispose();super.dispose();}
  @override
  Widget build(BuildContext context){
    if(allowed)return const AdminScreen();
    return Scaffold(appBar:AppBar(title:const Text('S7 SCRIM M7MD ADMIN')),
      body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:420),
        child:ListView(shrinkWrap:true,padding:const EdgeInsets.all(22),children:[
          const Icon(Icons.admin_panel_settings,size:80,color:Color(0xFF9B5CFF)),
          TextField(controller:email,keyboardType:TextInputType.emailAddress,
            decoration:const InputDecoration(labelText:'البريد الإلكتروني')),
          TextField(controller:password,obscureText:true,
            decoration:const InputDecoration(labelText:'كلمة المرور')),
          if(error.isNotEmpty)Text(error,style:const TextStyle(color:Colors.red)),
          const SizedBox(height:12),
          ElevatedButton(onPressed:busy?null:login,child:Text(busy?'جارٍ الدخول...':'دخول الأدمن')),
        ]))));
  }
}
