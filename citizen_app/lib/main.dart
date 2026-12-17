import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/notifications/presentation/providers/notification_provider.dart';
import 'features/citizen/presentation/providers/citizen_profile_provider.dart';
import 'features/emergencies/presentation/providers/offline_emergency_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider()..bootstrap(),
        ),
        ChangeNotifierProvider(
          create: (_) => NotificationProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => CitizenProfileProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => OfflineEmergencyProvider()..initialize(),
        ),
      ],
      child: const RescueCitizenApp(),
    ),
  );
}