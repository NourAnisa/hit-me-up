import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _showForm = false;
  bool _isSignUp = true;
  bool _acceptedTerms = true;
  bool _loading = false;

  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pass = _password.text;
    final uname = _username.text.trim();

    if (_isSignUp && uname.length < 3) {
      _toast('Username minimal 3 karakter.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      _toast('Masukkan alamat email yang valid.');
      return;
    }
    if (pass.length < 6) {
      _toast('Password minimal 6 karakter.');
      return;
    }
    if (_isSignUp && !_acceptedTerms) {
      _toast('Setujui Terms of Use terlebih dahulu.');
      return;
    }
    setState(() => _loading = true);
    try {
      final auth = Supabase.instance.client.auth;
      if (_isSignUp) {
        await auth.signUp(
          email: email,
          password: pass,
          data: {
            'username': uname,
            'display_name': uname,
          },
        );
        _toast('Akun dibuat! Cek kotak masuk email kamu untuk verifikasi.');
      } else {
        await auth.signInWithPassword(
          email: email,
          password: pass,
        );
      }
    } catch (e) {
      final raw = e.toString();
      if (raw.contains('Invalid login credentials')) {
        _toast('Email atau password salah. Periksa kembali penulisan email kamu.');
      } else if (raw.contains('Email not confirmed')) {
        _toast('Email belum diverifikasi. Silakan cek kotak masuk / spam email kamu.');
      } else if (raw.contains('User already registered')) {
        _toast('Email sudah terdaftar. Silakan klik Sign In untuk masuk.');
      } else {
        _toast('Terjadi kendala: $raw');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    if (!_showForm) {
      // Exact Hit Me Up Start Page
      return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Hit Me Up',
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w800,
                        color: kHitMeUpOrange,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "Let's chat with new people\nin 5 seconds.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: kHitMeUpOrange,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 84),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kHitMeUpOrange,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => setState(() => _showForm = true),
                        child: const Text(
                          'START',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextButton(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Terms of Use'),
                            content: const Text(
                              'Bersikap sopan, dilarang mengirim spam, pelecehan, atau konten ilegal. Pengguna yang melanggar dapat diblokir/dilaporkan.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                      },
                      child: const Text(
                        'Terms of Use',
                        style: TextStyle(color: kHitMeUpOrange, fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(_isSignUp ? 'Sign Up' : 'Sign In'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => setState(() => _showForm = false),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isSignUp) ...[
                    TextField(
                      controller: _username,
                      decoration: const InputDecoration(
                        labelText: 'Your Name / Username',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_isSignUp) ...[
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      value: _acceptedTerms,
                      activeColor: kHitMeUpOrange,
                      onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'I agree to the Terms of Use (no spam or harassment).',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kHitMeUpOrange,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(_isSignUp ? 'START CHATTING' : 'SIGN IN'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => setState(() => _isSignUp = !_isSignUp),
                    child: Text(
                      _isSignUp ? 'Already have an account? Sign In' : 'New here? Create Account',
                      style: const TextStyle(color: kHitMeUpOrange),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
