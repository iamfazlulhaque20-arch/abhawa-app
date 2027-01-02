import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/app_config.dart';
import 'models/location_model.dart';
import 'screens/agro_tab.dart';
import 'screens/alerts_tab.dart';
import 'screens/map_tab.dart';
import 'screens/prayer_tab.dart';
import 'screens/weather_tab.dart';
import 'services/background_alert_service.dart';
import 'services/location_service.dart';
import 'services/notification_service.dart';
import 'services/update_service.dart';
import 'widgets/location_switcher_sheet.dart';
import 'widgets/notification_settings_sheet.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  }

  await NotificationService.init();
  await BackgroundAlertService.initAndSchedule();

  runApp(const AbhawaApp());
}

class AbhawaApp extends StatelessWidget {
  const AbhawaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData(
      useMaterial3: true,
      colorSchemeSeed: const Color(0xFF0D47A1),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        textTheme: GoogleFonts.notoSansBengaliTextTheme(baseTheme.textTheme),
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final LocationService _locationService = LocationService();
  UserLocation? _activeLocation;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _initLocation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        UpdateService.checkForUpdate(context, silent: true);
      }
    });
  }

  Future<void> _initLocation() async {
    final loc = await _locationService.initLocationOnLaunch();
    if (mounted) {
      setState(() => _activeLocation = loc);
    }
  }

  void _openLocationSwitcher() {
    if (_activeLocation == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => LocationSwitcherSheet(
        locationService: _locationService,
        currentLocation: _activeLocation!,
        onLocationSelected: (newLoc) {
          setState(() => _activeLocation = newLoc);
        },
      ),
    );
  }

  void _openNotificationSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const NotificationSettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_activeLocation == null) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('আবহাওয়া লোড হচ্ছে...'),
            ],
          ),
        ),
      );
    }

    final loc = _activeLocation!;
    final tabs = [
      WeatherTab(location: loc, onSwitchLocation: _openLocationSwitcher),
      MapTab(
        locationService: _locationService,
        onSelectLocation: (newLoc) {
          setState(() {
            _activeLocation = newLoc;
            _tabIndex = 0;
          });
        },
      ),
      AgroTab(location: loc),
      PrayerTab(location: loc),
      AlertsTab(location: loc, onSwitchLocation: _openLocationSwitcher),
    ];

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: _openLocationSwitcher,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_on, size: 18),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  '${loc.upazila}, ${loc.district}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'নোটিফিকেশন সেটিংস',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: _openNotificationSettings,
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny),
            label: 'ওয়েদার',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'ম্যাপ',
          ),
          NavigationDestination(
            icon: Icon(Icons.agriculture_outlined),
            selectedIcon: Icon(Icons.agriculture),
            label: 'কৃষি',
          ),
          NavigationDestination(
            icon: Icon(Icons.mosque_outlined),
            selectedIcon: Icon(Icons.mosque),
            label: 'নামাজ',
          ),
          NavigationDestination(
            icon: Icon(Icons.sms_outlined),
            selectedIcon: Icon(Icons.sms),
            label: 'এলার্ট',
          ),
        ],
      ),
    );
  }
}
