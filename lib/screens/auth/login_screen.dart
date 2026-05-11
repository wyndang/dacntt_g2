import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/firestore_service.dart';
import '../../widgets/neon_button.dart';
import '../../widgets/neon_toast.dart';
import '../dashboard/dashboard_screen.dart';
import '../placement_test/placement_test_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      showNeonToast(context, 'Please enter your email and password!', isSuccess: false);
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator(color: Color(0xFFFF007F))),
    );

    try {
      UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      bool needsPlacementTest = true;

      final doc = await FirestoreService().getUserProfile(userCredential.user!.uid);
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        if (data['has_done_placement_test'] == true || (data['hobbies'] as List<dynamic>? ?? []).isNotEmpty) {
          needsPlacementTest = false;
        }
      }

      if (mounted) Navigator.pop(context);

      if (mounted) {
        await showNeonToast(context, 'Welcome back!', isSuccess: true);
      }

      if (mounted) {
        if (needsPlacementTest) {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PlacementTestScreen()));
        } else {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const DashboardScreen()));
        }
      }

    } on FirebaseAuthException catch (e) {
      if (mounted) Navigator.pop(context);

      String errorMessage = 'An error occurred';
      if (e.code == 'user-not-found' || e.code == 'invalid-credential' || e.code == 'wrong-password') {
        errorMessage = 'No user found or wrong password.';
      } else if (e.code == 'invalid-email') {
        errorMessage = 'The email address is badly formatted.';
      }

      if (mounted) showNeonToast(context, errorMessage, isSuccess: false);
    } catch (e) {
      if (mounted) Navigator.pop(context);
      if (mounted) showNeonToast(context, 'Error: ${e.toString()}', isSuccess: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        height: 150, // Tùy chỉnh kích thước logo
                        width: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFD500F9).withOpacity(0.5),
                              blurRadius: 30,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/images/logo.png', // Trỏ đúng tên file logo của bạn
                            fit: BoxFit.fitHeight,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'ADAPTIVE\nENGLISH',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 3,
                        shadows: [Shadow(color: Color(0xFFD500F9), blurRadius: 20)],
                      ),
                    ),
                    const SizedBox(height: 50),

                    _buildTextField(
                      controller: _emailController,
                      label: 'Email',
                      icon: Icons.email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next, // Ấn Enter nhảy xuống Password
                    ),
                    const SizedBox(height: 16),

                    _buildTextField(
                      controller: _passwordController,
                      label: 'Password',
                      icon: Icons.lock,
                      obscureText: true,
                      textInputAction: TextInputAction.done, // Nút Done
                      onSubmitted: (_) => _login(), // ẤN ENTER Ở ĐÂY SẼ ĐĂNG NHẬP LUÔN
                    ),
                    const SizedBox(height: 8),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          showNeonToast(context, 'Reset password feature coming soon!', isSuccess: true);
                        },
                        child: const Text('Forgot Password?', style: TextStyle(color: Colors.white54)),
                      ),
                    ),
                    const SizedBox(height: 16),

                    NeonButton(
                      text: 'SIGN IN',
                      onPressed: _login,
                    ),
                    const SizedBox(height: 20),

                    TextButton(
                      onPressed: () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen()));
                      },
                      child: const Text(
                        'Don\'t have an account? Sign Up',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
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

  // THÊM THAM SỐ textInputAction và onSubmitted
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    Function(String)? onSubmitted,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54),
        prefixIcon: Icon(icon, color: Colors.white54),
      ),
    );
  }
}