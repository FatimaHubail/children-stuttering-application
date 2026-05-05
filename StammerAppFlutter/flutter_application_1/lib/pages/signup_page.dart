import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'login_page.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController(); // <-- new
  bool _loading = false;

  final AuthService _authService = AuthService();

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    // Validate form first
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final email = _emailController.text.trim().toLowerCase(); // normalize
    final password = _passwordController.text;
    final passwordConfirm = _confirmController.text;

    try {
      await _authService.signup(
        firstName: firstName,
        lastName: lastName,
        email: email,
        password: password,
        passwordConfirm: passwordConfirm, // <-- important
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Signup successful! Please log in.")),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    } catch (e) {
      if (!mounted) return;
      // Try to surface meaningful backend message if available
      final message =
          e is SignupException ? e.message : "Signup failed. Please try again.";
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color.fromARGB(255, 255, 255, 255),
              Color.fromARGB(255, 255, 255, 255)
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(24),
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "Create Account",
                      style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87),
                    ),
                    const SizedBox(height: 30),

                    // First Name
                    TextFormField(
                      controller: _firstNameController,
                      decoration: _inputDecoration(
                        "First Name",
                        icon: const Icon(Icons.person, color: Colors.grey),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return "Please enter your first name";
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Last Name
                    TextFormField(
                      controller: _lastNameController,
                      decoration: _inputDecoration(
                        "Last Name",
                        icon: const Icon(Icons.person, color: Colors.grey),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return "Please enter your last name";
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Email
                    TextFormField(
                      controller: _emailController,
                      decoration: _inputDecoration(
                        "Email",
                        icon: const Icon(Icons.email, color: Colors.grey),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        if (v == null || v.isEmpty)
                          return "Please enter your email";
                        final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+$');
                        if (!emailRegex.hasMatch(v.trim()))
                          return "Enter a valid email (e.g. parent@example.com)";
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Password
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: _inputDecoration(
                        "Password (at least 8 characters)",
                        icon: const Icon(Icons.lock, color: Colors.grey),
                      ).copyWith(errorMaxLines: 2),
                      validator: (value) {
                        if (value == null || value.isEmpty)
                          return "Please enter your password";
                        if (value.length < 8)
                          return "Password must be at least 8 characters long";
                        if (!RegExp(r'[A-Z]').hasMatch(value))
                          return "Password must include at least one capital letter";
                        if (!RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(value))
                          return "Password must include at least one special character";
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Confirm Password (NEW)
                    TextFormField(
                      controller: _confirmController,
                      obscureText: true,
                      decoration: _inputDecoration(
                        "Confirm Password",
                        icon: const Icon(Icons.password, color: Colors.grey),
                      ).copyWith(errorMaxLines: 2),
                      validator: (value) {
                        if (value == null || value.isEmpty)
                          return "Please confirm your password";
                        if (value != _passwordController.text)
                          return "Passwords do not match";
                        return null;
                      },
                    ),

                    const SizedBox(height: 24),

                    ElevatedButton(
                      onPressed: _loading ? null : _signup,
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            const Color.fromARGB(255, 200, 230, 201),
                        padding: const EdgeInsets.symmetric(
                            vertical: 14, horizontal: 70),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30)),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : const Text("Sign Up",
                              style: TextStyle(
                                  color: Color.fromARGB(255, 0, 0, 0),
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 10),

                    TextButton(
                      onPressed: () {
                        Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                                builder: (context) => const LoginPage()));
                      },
                      child: Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(
                              text: "Already have an account? ",
                              style: TextStyle(
                                  color: Colors.black87, fontSize: 13),
                            ),
                            TextSpan(
                              text: "Log in",
                              style: const TextStyle(
                                  color: Colors.green, // 👈 change color here
                                  decoration:
                                      TextDecoration.underline, // 👈 underline
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13),
                            ),
                          ],
                        ),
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

  InputDecoration _inputDecoration(String hint, {Widget? icon}) =>
      InputDecoration(
        errorMaxLines: 2,
        hintText: hint,
        hintStyle: const TextStyle(
          color: Color.fromARGB(255, 103, 103, 103),
        ),
        prefixIcon: icon,
        filled: true,
        fillColor: const Color.fromARGB(255, 239, 242, 237),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: BorderSide.none),
      );
}

// Lightweight custom exception so we can pass backend message through
class SignupException implements Exception {
  final String message;
  SignupException(this.message);
  @override
  String toString() => message;
}
