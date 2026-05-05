// lib/pages/my_account_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/login_page.dart';
import 'package:flutter_application_1/services/auth_service.dart';
import 'package:flutter_application_1/services/user_service.dart';
import 'package:flutter_application_1/services/kid_service.dart';
import 'package:flutter_application_1/pages/edit_account_page.dart';
import 'package:flutter_application_1/config/api_config.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_application_1/pages/edit_kid_page.dart';
import '../main.dart' show routeObserver;

class MyAccountPage extends StatefulWidget {
  const MyAccountPage({super.key});

  @override
  State<MyAccountPage> createState() => _MyAccountPageState();
}

class _MyAccountPageState extends State<MyAccountPage> with RouteAware {
  late Future<Map<String, dynamic>> _userFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  /// Called when this page is shown again after another page is popped
  @override
  void didPopNext() {
    _refreshUser(); // re-fetch user (and kids) when coming back
  }

  /// Optional: also refresh when this page is first pushed
  @override
  void didPush() {
    _refreshUser();
  }

  @override
  void initState() {
    super.initState();
    _userFuture = UserService().getCurrentUser();
  }

  void _refreshUser() {
    setState(() {
      _userFuture = UserService().getCurrentUser();
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!; // localization shortcut
    return Scaffold(
      appBar: AppBar(
        title: Text(loc.myAccountTitle),
        centerTitle: true,
        backgroundColor: Colors.orange.shade200,
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _userFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text("${loc.errorPrefix}: ${snapshot.error}"));
          }

          final user = snapshot.data ?? <String, dynamic>{};
          final firstName = user['first_name'] ?? '';
          final lastName = user['last_name'] ?? '';
          final fullName = "$firstName $lastName".trim();
          final email = user['email'] ?? '';
          final kids = (user['kids'] is List)
              ? user['kids'] as List<dynamic>
              : <dynamic>[];
          final hasChild = kids.isNotEmpty;

          final child =
              hasChild ? kids[0] as Map<String, dynamic> : <String, dynamic>{};
          final childFirst = child['first_name'] ?? '';
          final childLast = child['last_name'] ?? '';
          final childAvatar = child['preferred_avatar'];

          return Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 8),

                  // Child Avatar + name + edit/add buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 45,
                        backgroundColor: Colors.green.shade100,
                        backgroundImage: (hasChild &&
                                childAvatar != null &&
                                childAvatar.toString().isNotEmpty)
                            ? NetworkImage("${ApiConfig.baseUrl}$childAvatar")
                            : null,
                        child: (childAvatar == null ||
                                childAvatar.toString().isEmpty)
                            ? const Icon(Icons.child_care,
                                size: 60, color: Colors.green)
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasChild
                                ? "$childFirst $childLast"
                                : loc.noChildAdded,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              ElevatedButton.icon(
                                icon: const Icon(Icons.edit),
                                label: Text(loc.editChildButton,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold)),
                                onPressed: () async {
                                  final result = await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => EditKidPage(
                                            kid: hasChild ? child : null)),
                                  );

                                  if (result == true ||
                                      result is Map<String, dynamic>) {
                                    _refreshUser();
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green.shade100,
                                  foregroundColor: Colors.green.shade800,
                                ),
                              ),
                            ],
                          )
                        ],
                      )
                    ],
                  ),

                  const SizedBox(height: 25),

                  _infoCard(
                    icon: Icons.person,
                    title: loc.parentName,
                    subtitle: fullName.isEmpty ? "—" : fullName,
                  ),

                  const SizedBox(height: 12),

                  _infoCard(
                    icon: Icons.email,
                    title: loc.emailLabel,
                    subtitle: email.isEmpty ? "—" : email,
                  ),

                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () async {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => EditAccountPage(user: user)),
                      );

                      if (result == true) {
                        _refreshUser();
                      } else if (result is Map<String, dynamic>) {
                        setState(() {
                          _userFuture = Future.value(result);
                        });
                      }
                    },
                    icon: const Icon(Icons.edit),
                    label: Text(loc.editInformationButton,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade100,
                      foregroundColor: Colors.green.shade800,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),

                  const SizedBox(height: 30),

                  ElevatedButton.icon(
                    onPressed: () async {
                      await AuthService().logout();
                      if (context.mounted) {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginPage()),
                          (route) => false,
                        );
                      }
                    },
                    icon: const Icon(Icons.logout),
                    label: Text(loc.logoutButton,
                        style: const TextStyle(fontWeight: FontWeight.w900)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade200,
                      foregroundColor: const Color.fromARGB(255, 113, 24, 24),
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _infoCard(
      {required IconData icon,
      required String title,
      required String subtitle}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.shade100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color.fromARGB(255, 185, 111, 0)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
