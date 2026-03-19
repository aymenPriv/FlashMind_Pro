import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const FlashMindApp());
}

class FlashMindApp extends StatelessWidget {
  const FlashMindApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FlashMind AI',
      theme: ThemeData(
        fontFamily: 'Emilio',
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F4FB),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6D4AFF),
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          backgroundColor: Color(0xFFF7F4FB),
          foregroundColor: Colors.black87,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}