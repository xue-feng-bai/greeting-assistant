import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'pages/main_scaffold.dart';
import 'providers/history_provider.dart';
import 'providers/resume_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/template_provider.dart';

void main() {
  runApp(const GreetingAssistantApp());
}

class GreetingAssistantApp extends StatelessWidget {
  const GreetingAssistantApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF2E6FF2);
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(create: (_) => ResumeProvider()..load()),
        ChangeNotifierProvider(create: (_) => TemplateProvider()..load()),
        ChangeNotifierProvider(create: (_) => HistoryProvider()..load()),
      ],
      child: MaterialApp(
        title: '打招呼助手',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.system, // 深色模式跟随系统
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: seed),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: seed,
            brightness: Brightness.dark,
          ),
        ),
        home: const MainScaffold(),
      ),
    );
  }
}
