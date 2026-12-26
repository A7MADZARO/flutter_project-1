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
  final form = GlobalKey<FormState>();
  String email = '', password = '', name = '';
  bool register = false, hidden = true, busy = false;
  String? error;
  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.authenticate(
        email,
        password,
        fullName: register ? name : null,
      );
    } catch (e) {
      if (mounted) setState(() => error = message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BookBadge(color: pine, size: 68),
                  ),
                  const SizedBox(height: 28),
                  const Text('MY COURSES NOTEBOOK', style: label),
                  const SizedBox(height: 8),
                  Text(
                    register ? 'Create your account' : 'Welcome back',
                    style: heading,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    register
                        ? 'Keep every course in one place.'
                        : 'Sign in to open your notebooks.',
                  ),
                  const SizedBox(height: 28),
                  if (register) field('Full name', '', (v) => name = v),
                  TextFormField(
                    key: const ValueKey('email'),
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.alternate_email),
                    ),
                    validator: (v) =>
                        RegExp(
                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                        ).hasMatch(v!.trim())
                        ? null
                        : 'Enter a valid email',
                    onSaved: (v) => email = v!.trim(),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('password'),
                    obscureText: hidden,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: hidden ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => hidden = !hidden),
                        icon: Icon(
                          hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (v) => v!.isEmpty
                        ? 'Enter your password'
                        : register && v.length < 8
                        ? 'Use at least 8 characters'
                        : null,
                    onSaved: (v) => password = v!,
                    onFieldSubmitted: (_) => submit(),
                  ),
                  const SizedBox(height: 20),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(
                      busy
                          ? 'Please wait…'
                          : register
                          ? 'Create account'
                          : 'Sign in',
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            register = !register;
                            error = null;
                            form.currentState?.reset();
                          }),
                    child: Text(
                      register
                          ? 'Already registered? Sign in'
                          : 'Create an account',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class Profile extends StatelessWidget {
  final NotebookApi api;
  const Profile(this.api, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: narrow(
      ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: BookBadge(color: pine),
          ),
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
        ],
      ),
    ),
  );
}
