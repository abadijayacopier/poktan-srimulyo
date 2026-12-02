import '../widgets/developer_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../services/update_service.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback? onLoginSuccess;

  const LoginScreen({super.key, this.onLoginSuccess});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Controller Petani (NIK)
  final TextEditingController _nikController = TextEditingController();

  // Controller User Web (Username & Password)
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  final AuthService _authService = AuthService();
  final DataService _dataService = DataService();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) {
        setState(() {
          _errorMessage = null;
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Tarik data live Google Sheets di latar belakang sejak layar login
      if (!_dataService.hasOnlineSynced && !_dataService.isLoading) {
        _dataService.syncOnline();
      }
      // Cek pembaruan aplikasi otomatis saat aplikasi dibuka
      if (mounted) {
        UpdateService.checkAndPromptUpdate(context);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nikController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loginAsPetani() async {
    setState(() => _errorMessage = null);
    final nik = _nikController.text.trim();
    if (nik.isEmpty) {
      setState(() => _errorMessage = 'Silakan masukkan 16 digit NIK Anda sesuai KTP.');
      return;
    }

    if (nik.length < 16) {
      setState(() => _errorMessage = 'NIK harus berjumlah 16 digit angka (saat ini ${nik.length} digit).');
      return;
    }

    // Pastikan data live Google Sheets sudah tertarik agar nominal, status, dan catatan 100% real-time!
    if (!_dataService.hasOnlineSynced) {
      setState(() => _isLoading = true);
      await _dataService.syncOnline();
      if (!mounted) return;
      setState(() => _isLoading = false);
    }

    final farmer = _authService.loginByNik(nik);
    if (farmer != null) {
      if (widget.onLoginSuccess != null) {
        widget.onLoginSuccess!();
      }
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    } else {
      setState(() {
        _errorMessage = 'NIK $nik tidak ditemukan dalam alokasi e-RDKK MT3 2026 Poktan Sri Mulyo.\nPastikan NIK benar sesuai KTP.';
      });
    }
  }

  void _loginAsWebUser() async {
    setState(() {
      _errorMessage = null;
      _isLoading = true;
    });

    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    final result = await _authService.loginWithUserPass(username, password);

    if (mounted) {
      setState(() => _isLoading = false);
      if (result['sukses'] == true) {
        // Segarkan data live dari Apps Script / Google Sheets dengan sesi admin baru
        _dataService.syncOnline();
        if (widget.onLoginSuccess != null) {
          widget.onLoginSuccess!();
        }
        if (mounted && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      } else {
        setState(() {
          _errorMessage = result['pesan'] ?? 'Username atau password salah.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        automaticallyImplyLeading: false, // Tidak ada tombol back atau lewati
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Logo & Icon SRI MULYO
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: GojekColors.primary.withValues(alpha: 0.22),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/icon/app_icon.png',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: GojekColors.primary,
                            child: const Center(
                              child: Text(
                                'SRI\nMULYO',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'POKTAN SRI MULYO',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: GojekColors.textPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Desa Kediren, Kec. Lembeyan, Kab. Magetan',
                      style: TextStyle(fontSize: 12, color: GojekColors.textSecondary),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Tab Selector: Petani (NIK) vs Pengurus (Web User)
              Container(
                decoration: BoxDecoration(
                  color: GojekColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: GojekColors.border),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: GojekColors.primary,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: GojekColors.primary.withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  labelColor: Colors.white,
                  unselectedLabelColor: GojekColors.textSecondary,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  tabs: const [
                    Tab(
                      icon: Icon(Icons.badge_outlined, size: 20),
                      text: 'Petani (NIK)',
                    ),
                    Tab(
                      icon: Icon(Icons.admin_panel_settings_outlined, size: 20),
                      text: 'Pengurus / Petugas',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Error Message Banner jika ada
              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(color: Colors.red.shade900, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),

              // Tab View Content
              AnimatedBuilder(
                animation: _tabController,
                builder: (context, _) {
                  if (_tabController.index == 0) {
                    return _buildPetaniNikForm();
                  } else {
                    return _buildWebUserForm();
                  }
                },
              ),

              const SizedBox(height: 36),

              // Bersih: Footer Pengembang / Developer (Bukan Gojek)
              Center(
                child: Column(
                  children: [
                    Container(height: 1, width: 140, color: GojekColors.divider),
                    const SizedBox(height: 12),
                    const Text(
                      'Dikembangkan oleh Developer: Supriyanto Abadi Jaya',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: GojekColors.textSecondary),
                    ),
                    const DeveloperLink(),
                    const SizedBox(height: 2),
                    const Text(
                      'Sistem Informasi Pertanian · Poktan Sri Mulyo Kediren',
                      style: TextStyle(fontSize: 10, color: GojekColors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // FORM 1: PETANI ANGGOTA (BERDASARKAN NIK 16 DIGIT)
  Widget _buildPetaniNikForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Masuk dengan NIK Petani',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
        ),
        const SizedBox(height: 6),
        const Text(
          'Masukkan 16 digit Nomor Induk Kependudukan (NIK) Anda untuk melihat jatah alokasi pupuk subsidi MT3 2026.',
          style: TextStyle(fontSize: 12, color: GojekColors.textSecondary, height: 1.35),
        ),
        const SizedBox(height: 16),

        // NIK Input
        TextField(
          controller: _nikController,
          keyboardType: TextInputType.number,
          maxLength: 16,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            hintText: 'Masukkan 16 digit NIK KTP',
            prefixIcon: const Icon(Icons.badge_outlined, color: GojekColors.primary),
            suffixIcon: _nikController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () {
                      _nikController.clear();
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: GojekColors.background,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: GojekColors.border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: GojekColors.border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: GojekColors.primary, width: 2)),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _loginAsPetani(),
        ),

        const SizedBox(height: 8),

        // Info Box Petani
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: GojekColors.primarySoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: GojekColors.primary.withValues(alpha: 0.2)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, color: GojekColors.primaryDark, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Alokasi pupuk ditetapkan oleh Kementerian Pertanian (Kementan) secara nasional. PPL, Kios, dan Poktan tidak memiliki wewenang untuk mengubah aturan Kementan.',
                  style: TextStyle(fontSize: 11, color: GojekColors.primaryDark, height: 1.3, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Tombol Periksa Alokasi
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _loginAsPetani,
            style: ElevatedButton.styleFrom(
              backgroundColor: GojekColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
            child: _isLoading
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                      SizedBox(width: 10),
                      Text('Sinkronisasi Google Sheets...', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                    ],
                  )
                : const Text(
                    'Periksa Alokasi Pupuk Saya',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                  ),
          ),
        ),
      ],
    );
  }

  // FORM 2: LOGIN USER WEB (ADMIN / GIARNO) - BERSIH TANPA KREDENSIAL & TANPA FLOATING LABEL
  Widget _buildWebUserForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Login Pengurus & Petugas Lapangan',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
        ),
        const SizedBox(height: 6),
        const Text(
          'Masukkan username dan password pengurus/petugas untuk masuk ke sistem.',
          style: TextStyle(fontSize: 12, color: GojekColors.textSecondary),
        ),
        const SizedBox(height: 18),

        // Username
        TextField(
          controller: _usernameController,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: 'Username',
            prefixIcon: const Icon(Icons.person_outline, color: GojekColors.primary),
            filled: true,
            fillColor: GojekColors.background,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: GojekColors.border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: GojekColors.border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: GojekColors.primary, width: 2)),
          ),
        ),

        const SizedBox(height: 14),

        // Password
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline, color: GojekColors.primary),
            suffixIcon: IconButton(
              icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: GojekColors.textSecondary),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
            filled: true,
            fillColor: GojekColors.background,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: GojekColors.border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: GojekColors.border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: GojekColors.primary, width: 2)),
          ),
          onSubmitted: (_) => _loginAsWebUser(),
        ),

        const SizedBox(height: 24),

        // Submit Button
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _loginAsWebUser,
            style: ElevatedButton.styleFrom(
              backgroundColor: GojekColors.primaryDark,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
            child: _isLoading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text(
                    'Masuk ke Sistem',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                  ),
          ),
        ),
      ],
    );
  }
}
