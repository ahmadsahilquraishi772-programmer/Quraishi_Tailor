import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'session.dart';

class AccountGate extends ConsumerWidget {
  const AccountGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(sessionProvider)
      .when(
        skipLoadingOnRefresh: false,
        data: (account) => account?.verified == true
            ? KeyedSubtree(key: ValueKey(account!.uid), child: child)
            : AccountScreen(key: ValueKey(account?.uid), account: account),
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Account service unavailable. Check your connection and Firebase setup.',
                ),
                TextButton(
                  onPressed: () {
                    ref.invalidate(backendProvider);
                    ref.invalidate(sessionProvider);
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
}

enum _Action { login, register, reset }

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key, required this.account});
  final Account? account;
  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  var action = _Action.login;
  bool busy = false;
  String message = '';

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> run(Future<String> Function(FirebaseAuth) task) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final auth = await ref.read(backendProvider.future);
      if (!mounted) return;
      message = await task(auth);
    } on FirebaseAuthException catch (error) {
      message = switch (error.code) {
        'weak-password' => 'Choose a stronger password.',
        'invalid-email' => 'Enter a valid email address.',
        'network-request-failed' => 'Check your connection and try again.',
        'too-many-requests' => 'Too many attempts. Try again later.',
        _ => 'Request failed. Check your details and try again.',
      };
    } on Exception {
      message = 'Account service unavailable. Please try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String> submit(FirebaseAuth auth) async {
    final address = email.text.trim();
    if (address.isEmpty || !address.contains('@')) {
      return 'Enter a valid email address.';
    }
    if (action == _Action.reset) {
      try {
        await auth.sendPasswordResetEmail(email: address);
      } on FirebaseAuthException catch (error) {
        if (error.code != 'user-not-found') rethrow;
      }
      return 'If an account exists, check your email for a reset link.';
    }
    if (password.text.isEmpty) return 'Enter your password.';
    if (action == _Action.login) {
      await auth.signInWithEmailAndPassword(
        email: address,
        password: password.text,
      );
    } else {
      final result = await auth.createUserWithEmailAndPassword(
        email: address,
        password: password.text,
      );
      await result.user!.sendEmailVerification();
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    const labels = {
      _Action.login: 'Sign in',
      _Action.register: 'Create account',
      _Action.reset: 'Reset password',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Quraishi Tailor')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                if (account == null) ...[
                  TextField(
                    controller: email,
                    enabled: !busy,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  if (action != _Action.reset)
                    TextField(
                      controller: password,
                      enabled: !busy,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                  FilledButton(
                    onPressed: busy ? null : () => run(submit),
                    child: Text(labels[action]!),
                  ),
                  for (final other in _Action.values.where(
                    (item) => item != action,
                  ))
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              action = other;
                              password.clear();
                              message = '';
                            }),
                      child: Text(labels[other]!),
                    ),
                ] else ...[
                  Text('Verify your email: ${account.email ?? ''}'),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => run((auth) async {
                            await auth.currentUser!.reload();
                            return 'If you have verified your email, your workspace will open.';
                          }),
                    child: const Text('Check verification'),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => run((auth) async {
                            await auth.currentUser!.sendEmailVerification();
                            return 'Verification email sent.';
                          }),
                    child: const Text('Resend verification email'),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => run((auth) async {
                            await auth.signOut();
                            return '';
                          }),
                    child: const Text('Sign out'),
                  ),
                ],
                if (busy) const LinearProgressIndicator(),
                if (message.isNotEmpty)
                  Semantics(liveRegion: true, child: Text(message)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
