import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import '../bloc/auth_notifier.dart';
import '../../core/globals.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLogin = true;

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    
    debugPrint('AUTH_TRACE: _submit called. Email: $email, IsLogin: $_isLogin');
    
    if (email.isEmpty || password.isEmpty) {
      debugPrint('AUTH_TRACE: Email or password empty. Aborting.');
      scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text('이메일과 비밀번호를 모두 입력해주세요.'), backgroundColor: Colors.orange),
      );
      return;
    }

    try {
      if (_isLogin) {
        debugPrint('AUTH_TRACE: Calling login...');
        await ref.read(authNotifierProvider.notifier).login(email, password);
        debugPrint('AUTH_TRACE: Login call finished.');
      } else {
        debugPrint('AUTH_TRACE: Calling register...');
        await ref.read(authNotifierProvider.notifier).register(email, password);
        debugPrint('AUTH_TRACE: Register call finished.');
      }
    } catch (e) {
      debugPrint('AUTH_TRACE: Exception caught in _submit: $e');
      String message = '인증 실패: $e';
      final errorStr = e.toString().toLowerCase();
      
      if (errorStr.contains('user-not-found') || errorStr.contains('400')) {
        message = '계정을 찾을 수 없습니다. 처음이시라면 하단의 [Need an account? Sign Up]을 눌러 회원가입을 먼저 해주세요.';
      } else if (errorStr.contains('wrong-password')) {
        message = '비밀번호가 틀렸습니다. 다시 확인해주세요.';
      } else if (errorStr.contains('invalid-email')) {
        message = '유효하지 않은 이메일 형식입니다.';
      } else if (errorStr.contains('email-already-in-use')) {
        message = '이미 아이디가 존재합니다. 로그인(Login)을 시도해주세요.';
      } else if (errorStr.contains('weak-password')) {
        message = '비밀번호가 너무 취약합니다. 더 길고 복잡하게 입력해주세요.';
      }

      scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(message), 
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 15),
          action: SnackBarAction(label: '확인', textColor: Colors.white, onPressed: () {}),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Card(
            margin: const EdgeInsets.all(24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 8,
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _isLogin ? 'Welcome Back' : 'Create Account',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.blueAccent,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _emailController,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passwordController,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      prefixIcon: Icon(Icons.lock_outline),
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                  ),
                  const SizedBox(height: 24),
                  if (authState.isLoading)
                    const Center(child: CircularProgressIndicator())
                  else
                    ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                      ),
                      child: Text(_isLogin ? 'Login' : 'Sign Up'),
                    ),
                  const SizedBox(height: 12),
                  if (!authState.isLoading)
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          await ref.read(authNotifierProvider.notifier).loginWithGoogle();
                        } catch (e) {
                          scaffoldMessengerKey.currentState?.showSnackBar(
                            SnackBar(content: Text('Google Login Error: $e'), backgroundColor: Colors.red),
                          );
                        }
                      },
                      icon: const Icon(Icons.login, size: 18),
                      label: const Text('Google로 로그인'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                    ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => setState(() => _isLogin = !_isLogin),
                    child: Text(_isLogin ? 'Need an account? Sign Up' : 'Already have an account? Login'),
                  ),
                  if (_isLogin)
                    TextButton(
                      onPressed: () async {
                        final email = _emailController.text.trim();
                        if (email.isEmpty) {
                          scaffoldMessengerKey.currentState?.showSnackBar(
                            const SnackBar(
                              content: Text('비밀번호를 재설정할 이메일을 먼저 위 입력창에 적어주세요.'), 
                              backgroundColor: Colors.orange
                            ),
                          );
                          return;
                        }
                        try {
                          await ref.read(authNotifierProvider.notifier).resetPassword(email);
                          scaffoldMessengerKey.currentState?.showSnackBar(
                            const SnackBar(
                              content: Text('비밀번호 재설정 이메일이 발송되었습니다. 메일함을 확인해주세요.'), 
                              backgroundColor: Colors.green
                            ),
                          );
                        } catch (e) {
                          scaffoldMessengerKey.currentState?.showSnackBar(
                            SnackBar(
                              content: Text('이메일 발송 실패: $e'), 
                              backgroundColor: Colors.red
                            ),
                          );
                        }
                      },
                      child: const Text('비밀번호를 잊으셨나요? (Reset Password)'),
                    ),
                  const Divider(height: 32),
                  if (!Firebase.apps.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: Colors.amber),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Firebase가 초기화되지 않았습니다. 크롬 브라우저 설정을 확인해주세요.',
                              style: TextStyle(fontSize: 12, color: Colors.amber),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pushReplacementNamed('/canvas');
                    },
                    icon: const Icon(Icons.cloud_off),
                    label: const Text('Continue Offline (No Cloud Sync)'),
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
