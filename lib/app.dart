import 'package:flutter/material.dart';

import 'screens/dashboard_screen.dart';
import 'services/greenhouse_service.dart';

class GreenhouseApp extends StatelessWidget {
  GreenhouseApp({super.key, GreenhouseService? service})
      : service = service ?? GreenhouseService();

  final GreenhouseService service;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Розумна теплиця',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      home: DashboardScreen(service: service),
    );
  }
}
