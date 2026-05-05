import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'signup_page.dart';
import '../main_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _loginError; // <-- error to show under password field
  final AuthService _authService = AuthService();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _login() async {
    setState(() {
      _loading = true;
      _loginError = null; // clear previous error
    });

    try {
      final data = await _authService.login(
        email: _emailController.text.trim().toLowerCase(),
        password: _passwordController.text,
      );

      // show a small welcome snackbar and navigate
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Welcome, ${data['user']['first_name']}!")),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => MainPage(
            onLanguageChanged: (code) {},
            currentLocale: const Locale('en'),
          ),
        ),
      );
    } catch (e) {
      // Parse the error and display under password field
      String message = "Login failed. Please try again.";

      final err = e.toString();

      // Common backend messages to map to user-friendly text
      if (err.contains("Invalid email or password") ||
          err.toLowerCase().contains("invalid") ||
          err.toLowerCase().contains("password")) {
        message = "Invalid email or password";
      } else {
        // Try to extract a clearer message if AuthService sends JSON-like text
        message = err.replaceAll('Exception: ', '');
      }

      if (mounted) {
        setState(() {
          _loginError = message;
        });
      }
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    "Welcome Back",
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Email field
                  TextField(
                    controller: _emailController,
                    decoration: _inputDecoration("Email"),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 16),

                  // Password + inline error
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        decoration: _inputDecoration("Password"),
                      ),

                      // show error under password field
                      if (_loginError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 6),
                          child: Text(
                            _loginError!,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  ElevatedButton(
                    onPressed: _loading ? null : _login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade100,
                      padding: const EdgeInsets.symmetric(
                          vertical: 14, horizontal: 70),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30)),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child:
                                CircularProgressIndicator(color: Colors.white))
                        : const Text(
                            "Login",
                            style: TextStyle(
                                color: Color.fromARGB(255, 4, 104, 7),
                                fontWeight: FontWeight.bold,
                                fontSize: 18),
                          ),
                  ),
                  const SizedBox(height: 20),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => const SignupPage()),
                      );
                    },
                    child: Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(
                            text: "Don’t have an account? ",
                            style:
                                TextStyle(color: Colors.black87, fontSize: 13),
                          ),
                          TextSpan(
                            text: "Sign up",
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
                  )
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color.fromARGB(255, 239, 242, 237),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
      );
}
