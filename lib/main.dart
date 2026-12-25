// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'core/constants/app_config.dart';
import 'models/user_profile.dart';
import 'screens/book_selection_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'services/data_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!AppConfig.requirePinLock) {
    final dataService = DataService();
    final existing = await dataService.getCurrentUserProfile();
    if (existing == null) {
      await dataService.setDemoUser(
        UserProfile(
          email: AppConfig.demoUserEmail,
          name: AppConfig.demoUserName,
          passwordHash: 'pin-local',
          createdAt: DateTime.now(),
        ),
      );
    }
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Reading Management',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: AppConfig.requirePinLock
          ? const PinLockScreen()
          : const _LocalCoordinatorInitializer(),
    );
  }
}

/// Loads or seeds the local coordinator profile when `ENABLE_PIN_LOCK=false`.
class _LocalCoordinatorInitializer extends StatefulWidget {
  const _LocalCoordinatorInitializer();

  @override
  State<_LocalCoordinatorInitializer> createState() =>
      _LocalCoordinatorInitializerState();
}

class _LocalCoordinatorInitializerState
    extends State<_LocalCoordinatorInitializer> {
  final DataService _dataService = DataService();
  UserProfile? _profile;

  @override
  void initState() {
    super.initState();
    _loadOrCreateProfile();
  }

  Future<void> _loadOrCreateProfile() async {
    var profile = await _dataService.getCurrentUserProfile();
    if (profile == null) {
      profile = UserProfile(
        email: AppConfig.demoUserEmail,
        name: AppConfig.demoUserName,
        passwordHash: 'pin-local',
        createdAt: DateTime.now(),
      );
      await _dataService.setDemoUser(profile);
    }
    if (!mounted) return;
    setState(() => _profile = profile);
  }

  @override
  Widget build(BuildContext context) {
    if (_profile == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return BookSelectionScreen(userProfile: _profile!);
  }
}
