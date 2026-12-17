import 'package:flutter/material.dart';

class SettingsPage extends StatelessWidget {
  final bool arabic;
  final ValueChanged<bool> onLanguageChanged;
  const SettingsPage({super.key,required this.arabic,required this.onLanguageChanged});
  @override
  Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(16),children:[
    Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF43206F),Color(0xFF171126)]),borderRadius:BorderRadius.circular(22),border:Border.all(color:const Color(0xFF7653A8))),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(Icons.settings_suggest,color:Color(0xFFFFC928),size:34),SizedBox(height:9),Text('إعدادات التطبيق',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Text('خصص تجربة S7 SCRIM M7MD',style:TextStyle(color:Colors.white70))])),
    const SizedBox(height:16),
    Container(decoration:BoxDecoration(color:const Color(0xFF1B1230),borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFF392653))),child:SwitchListTile(value:arabic,onChanged:onLanguageChanged,activeColor:const Color(0xFFFFC928),secondary:const Icon(Icons.language,color:Color(0xFFB88BFF)),title:const Text('اللغة العربية'),subtitle:Text(arabic?'العربية مفعلة':'Arabic is off'))),
    const SizedBox(height:10),
    Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFF1B1230),borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFF392653))),child:const Row(children:[Icon(Icons.palette_outlined,color:Color(0xFFB88BFF)),SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('المظهر'),Text('الوضع الداكن البنفسجي والذهبي',style:TextStyle(color:Colors.white60,fontSize:12))])),Icon(Icons.check_circle,color:Color(0xFFFFC928))])),
    const SizedBox(height:10),
    Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFF1B1230),borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFF392653))),child:const Row(children:[Icon(Icons.info_outline,color:Color(0xFFB88BFF)),SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('حول التطبيق'),Text('S7 SCRIM M7MD • PUBG MOBILE',style:TextStyle(color:Colors.white60,fontSize:12))])),Text('S7',style:TextStyle(color:Color(0xFFFFC928),fontWeight:FontWeight.w900,fontSize:20))])),
  ]);
}
