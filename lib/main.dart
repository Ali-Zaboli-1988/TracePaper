import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/trace_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);
  runApp(const TracePaperApp());
}

class TracePaperApp extends StatelessWidget {
  const TracePaperApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TracePaper',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4F8CFF),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: Colors.black,
      ),
      // کل رابط کاربری راست‌به‌چپ است.
      builder: (BuildContext context, Widget? child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const TraceScreen(),
    );
  }
}