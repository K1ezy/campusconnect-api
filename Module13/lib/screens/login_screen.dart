import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Module 13 placeholder LoginScreen: accepts a Bearer token from Module 12
/// POST /api/v1/auth/login so all live endpoints can be tested before Module 14.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _tokenController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _saveTokenAndContinue() async {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _error = 'Paste a Bearer token first.');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('CampusConnect — Sign In')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.school, size: 64, color: Color(0xFF1565C0)),
                const SizedBox(height: 12),
                const Text(
                  'Module 13 Placeholder Login',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Paste a Bearer token from POST /api/v1/auth/login to load live API data. Full email/password login is added in Module 14.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _tokenController,
                  decoration: InputDecoration(
                    labelText: 'Bearer token',
                    border: const OutlineInputBorder(),
                    errorText: _error,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _saveTokenAndContinue,
                    child: const Text('Save Token & Continue'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
