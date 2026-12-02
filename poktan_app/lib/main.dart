import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'constants/theme.dart';
import 'screens/cek_petani_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/profil_screen.dart';
import 'screens/tanya_tani_screen.dart';
import 'services/activity_log_service.dart';
import 'services/auth_service.dart';
import 'services/bluetooth_printer_service.dart';
import 'services/data_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  final dataService = DataService();
  await dataService.init();

  final authService = AuthService();
  await authService.init();

  await BluetoothPrinterService().init();
  await ActivityLogService().init();

  // Tarik data live Google Sheets secara otomatis di latar belakang sejak aplikasi dibuka
  dataService.syncOnline();

  runApp(const PoktanSriMulyoApp());
}

class PoktanSriMulyoApp extends StatefulWidget {
  const PoktanSriMulyoApp({super.key});

  @override
  State<PoktanSriMulyoApp> createState() => _PoktanSriMulyoAppState();
}

class _PoktanSriMulyoAppState extends State<PoktanSriMulyoApp> {
  final AuthService _authService = AuthService();
  bool _splashDone = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _authService,
      builder: (context, _) {
        final showLogin = !_authService.isLoggedIn;

        return MaterialApp(
          title: 'Poktan Sri Mulyo',
          debugShowCheckedModeBanner: false,
          theme: GojekTheme.lightTheme,
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            child: !_splashDone
                ? SplashScreen(onFinished: () => setState(() => _splashDone = true))
                : showLogin
                    ? const LoginScreen()
                    : const MainNavigationShell(),
          ),
        );
      },
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;
  final AuthService _authService = AuthService();

  void _onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _authService,
      builder: (context, _) {
        final isPetani = _authService.isPetani;

        // Untuk Petani: Sembunyikan GoTani (pencarian semua petani). Hanya Jatah Saya, Tanya Tani, dan Profil
        final screens = isPetani
            ? [
                HomeScreen(onTabChange: _onTabTapped),
                const TanyaTaniScreen(),
                const ProfilScreen(),
              ]
            : [
                HomeScreen(onTabChange: _onTabTapped),
                const CekPetaniScreen(),
                const TanyaTaniScreen(),
                const ProfilScreen(),
              ];

        // Pastikan currentIndex valid saat ganti role
        final safeIndex = _currentIndex < screens.length ? _currentIndex : 0;

        return Scaffold(
          body: IndexedStack(
            index: safeIndex,
            children: screens,
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(
                top: BorderSide(color: GojekColors.border, width: 1),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: isPetani
                      ? [
                          _buildNavItem(0, safeIndex, Icons.badge_outlined, 'Jatah Saya'),
                          _buildNavItem(1, safeIndex, Icons.psychology, 'Tanya Tani'),
                          _buildNavItem(2, safeIndex, Icons.person, 'Profil'),
                        ]
                      : [
                          _buildNavItem(0, safeIndex, Icons.home_filled, 'Beranda'),
                          _buildNavItem(1, safeIndex, Icons.agriculture, 'GoTani'),
                          _buildNavItem(2, safeIndex, Icons.psychology, 'Tanya Tani'),
                          _buildNavItem(3, safeIndex, Icons.person, 'Profil'),
                        ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNavItem(int index, int activeIndex, IconData icon, String label) {
    final isSelected = activeIndex == index;
    return InkWell(
      onTap: () => _onTabTapped(index),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 24,
              color: isSelected ? GojekColors.primary : GojekColors.textSecondary,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: isSelected ? GojekColors.primary : GojekColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
