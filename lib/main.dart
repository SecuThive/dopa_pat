import 'package:flutter/material.dart';
import 'screens/home_screen.dart'; // 우리가 만든 파일 import

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '도파민 디톡스',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const HomeScreen(), // 여기서 HomeScreen을 불러옵니다.
    );
  }
}