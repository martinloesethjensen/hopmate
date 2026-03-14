import 'package:flutter/material.dart';

void main() {
  runApp(const HopMateApp());
}

class HopMateApp extends StatelessWidget {
  const HopMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HopMate',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFF4A020)),
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: Center(child: Text('HopMate')),
      ),
    );
  }
}
