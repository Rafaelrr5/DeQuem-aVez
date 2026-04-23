import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/calendar_screen.dart';
import 'theme.dart';

class DeQuemAVezApp extends StatelessWidget {
  const DeQuemAVezApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'De Quem a Vez?',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      darkTheme: buildTheme(brightness: Brightness.dark),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('pt', 'BR')],
      locale: const Locale('pt', 'BR'),
      home: const CalendarScreen(),
    );
  }
}
