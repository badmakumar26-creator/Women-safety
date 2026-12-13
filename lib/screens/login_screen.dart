import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../utils/app_state.dart';
import '../utils/app_theme.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _idCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _useMobile = true;
  bool _loading = false;

  @override
  void dispose() {
    _idCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final state = context.read<AppState>();
    final error = await state.login(_idCtrl.text.trim(), _passCtrl.text);
    if (!mounted) return;
    if (error != null) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    final isAdmin = state.currentUser?.isAdmin ?? false;
    final guide = !isAdmin && await state.needsGuide();
    if (!mounted) return;
    Navigator.pushReplacementNamed(
        context, isAdmin ? '/admin' : (guide ? '/guide' : '/home'));
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Welcome back',
      subtitle: 'Login to stay protected',
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                      value: true,
                      label: Text('Mobile'),
                      icon: Icon(Icons.phone_iphone)),
                  ButtonSegment(
                      value: false,
                      label: Text('Email'),
                      icon: Icon(Icons.email_outlined)),
                ],
                selected: {_useMobile},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() {
                  _useMobile = s.first;
                  _idCtrl.clear();
                  _formKey.currentState?.reset();
                }),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              key: ValueKey(_useMobile),
              controller: _idCtrl,
              keyboardType: _useMobile
                  ? TextInputType.phone
                  : TextInputType.emailAddress,
              inputFormatters: _useMobile
                  ? [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ]
                  : null,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: _useMobile ? 'Mobile number' : 'Email',
                prefixText: _useMobile ? '+91 ' : null,
                prefixIcon:
                    Icon(_useMobile ? Icons.phone_iphone : Icons.email_outlined),
              ),
              validator: (v) {
                if (_useMobile) {
                  return (v?.length == 10)
                      ? null
                      : 'Enter a 10 digit mobile number';
                }
                return (v != null && v.contains('@'))
                    ? null
                    : 'Enter a valid email';
              },
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _passCtrl,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (v) =>
                  (v == null || v.length < 4) ? 'Enter your password' : null,
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.4),
                      )
                    : const Text('Login'),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('New here?',
                    style: TextStyle(color: AppColors.muted)),
                TextButton(
                  onPressed: () => Navigator.pushNamed(context, '/register'),
                  child: const Text('Create account'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
