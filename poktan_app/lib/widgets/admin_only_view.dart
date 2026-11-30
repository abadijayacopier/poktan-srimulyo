import 'package:flutter/material.dart';

/// Tampilan pembatas akses untuk modul khusus Administrator.
class AdminOnlyView extends StatelessWidget {
  final String fitur;
  const AdminOnlyView({super.key, required this.fitur});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(fitur)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 72, color: Colors.redAccent),
              const SizedBox(height: 16),
              const Text('Akses Khusus Administrator',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Fitur $fitur hanya dapat digunakan oleh Administrator Poktan.',
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
