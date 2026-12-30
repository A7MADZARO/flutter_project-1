import 'package:flutter/material.dart';

import '../services/notebook_api.dart';
import '../widgets/shared.dart';

class LoginPage extends StatefulWidget {
  final NotebookApi api;
  const LoginPage(this.api, {super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool busy = false;
  String? error;

  final form = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String name = '';
  bool register = false, hidden = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (busy) return;
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.authenticate(
        _emailController.text.trim(),
        _passwordController.text,
        fullName: register ? name : null,
      );
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String? checkEmail(String? text) {
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text!.trim());
    return valid ? null : 'Enter a valid email';
  }

  String? checkPassword(String? text) {
    if (text!.isEmpty) return 'Enter your password';
    if (register && text.length < 8) return 'Use at least 8 characters';
    return null;
  }

  void switchForm() {
    form.currentState?.reset();
    _emailController.clear();
    _passwordController.clear();
    setState(() {
      register = !register;
      error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final button = register ? 'Create account' : 'Sign in';
    final visibility = hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined;
    final fields = [
      Align(alignment: Alignment.centerLeft, child: book(pine, size: 68)),
      const SizedBox(height: 28),
      const Text('MY COURSES NOTEBOOK', style: label),
      Text(register ? 'Create your account' : 'Welcome back', style: heading),
      const SizedBox(height: 20),
      if (register) field('Full name', '', (v) => name = v),
      TextFormField(
        key: const ValueKey('email'),
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(
          labelText: 'Email',
          prefixIcon: Icon(Icons.alternate_email),
        ),
        validator: checkEmail,
        controller: _emailController,
      ),
      const SizedBox(height: 14),
      TextFormField(
        key: const ValueKey('password'),
        obscureText: hidden,
        decoration: InputDecoration(
          labelText: 'Password',
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: actionIcon(
            hidden ? 'Show password' : 'Hide password',
            visibility,
            () => setState(() => hidden = !hidden),
          ),
        ),
        validator: checkPassword,
        controller: _passwordController,
        onFieldSubmitted: (_) => _login(),
      ),
      const SizedBox(height: 20),
      if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
      FilledButton(onPressed: busy ? null : _login, child: Text(busy ? 'Please wait.' : button)),
      TextButton(
        onPressed: busy ? null : switchForm,
        child: Text(register ? 'Already registered? Sign in' : 'Create an account'),
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SizedBox(
            width: 468,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: fields),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Profile extends StatelessWidget {
  final NotebookApi api;
  const Profile(this.api, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: pageList([
      Align(alignment: Alignment.centerLeft, child: book(pine)),
      const SizedBox(height: 20),
      Text(api.name, style: heading),
      Text(api.email),
      const SizedBox(height: 32),
      FilledButton.icon(
        onPressed: () async {
          try {
            await api.logout();
          } catch (error) {
            if (context.mounted) tell(context, message(error));
          }
        },
        icon: const Icon(Icons.logout),
        label: const Text('Sign out'),
      ),
    ]),
  );
}
