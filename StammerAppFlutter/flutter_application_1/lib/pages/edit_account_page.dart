// // lib/pages/edit_account_page.dart
// import 'package:flutter/material.dart';
// import '../services/user_service.dart';

// class EditAccountPage extends StatefulWidget {
//   final Map<String, dynamic> user;
//   const EditAccountPage({super.key, required this.user});

//   @override
//   State<EditAccountPage> createState() => _EditAccountPageState();
// }

// class _EditAccountPageState extends State<EditAccountPage> {
//   final _formKey = GlobalKey<FormState>();
//   late final TextEditingController _firstController;
//   late final TextEditingController _lastController;
//   late final TextEditingController _emailController;

//   bool _changePassword = false;
//   final _currentPwCtrl = TextEditingController();
//   final _newPwCtrl = TextEditingController();
//   final _confirmPwCtrl = TextEditingController();

//   bool _loading = false;

//   // Styling constants to match pill inputs used elsewhere
//   final double _inputRadius = 30.0;
//   final Color _pillFill = const Color(0xFFEFF7EF); // pale green
//   final Color _iconColor = Colors.grey;
//   final TextStyle _hintStyle = const TextStyle(color: Colors.black54);
//   final EdgeInsets _inputPadding =
//       const EdgeInsets.symmetric(vertical: 18, horizontal: 20);

//   @override
//   void initState() {
//     super.initState();
//     final u = widget.user;
//     _firstController =
//         TextEditingController(text: (u['first_name'] ?? '').toString());
//     _lastController =
//         TextEditingController(text: (u['last_name'] ?? '').toString());
//     _emailController =
//         TextEditingController(text: (u['email'] ?? '').toString());
//   }

//   @override
//   void dispose() {
//     _firstController.dispose();
//     _lastController.dispose();
//     _emailController.dispose();
//     _currentPwCtrl.dispose();
//     _newPwCtrl.dispose();
//     _confirmPwCtrl.dispose();
//     super.dispose();
//   }

//   InputDecoration _pillDecoration(
//       {required String hint, required IconData icon}) {
//     return InputDecoration(
//       hintText: hint,
//       hintStyle: _hintStyle,
//       prefixIcon: Icon(icon, color: _iconColor),
//       filled: true,
//       fillColor: _pillFill,
//       contentPadding: _inputPadding,
//       border: OutlineInputBorder(
//         borderRadius: BorderRadius.circular(_inputRadius),
//         borderSide: BorderSide.none,
//       ),
//       enabledBorder: OutlineInputBorder(
//         borderRadius: BorderRadius.circular(_inputRadius),
//         borderSide: BorderSide.none,
//       ),
//       focusedBorder: OutlineInputBorder(
//         borderRadius: BorderRadius.circular(_inputRadius),
//         borderSide: BorderSide.none,
//       ),
//     );
//   }

//   Widget _spacedField({required Widget child}) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 8.0),
//       child: child,
//     );
//   }

//   // validate form and show snackbar if invalid
//   bool _validateAndShow() {
//     final formState = _formKey.currentState;
//     if (formState == null) {
//       ScaffoldMessenger.of(context)
//           .showSnackBar(const SnackBar(content: Text('Form not ready')));
//       return false;
//     }
//     final valid = formState.validate();
//     if (!valid) {
//       ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(content: Text('Please fix the errors in the form')));
//     }
//     return valid;
//   }

//   String? _validatePasswordSection() {
//     if (!_changePassword) return null;
//     final c = _currentPwCtrl.text;
//     final n = _newPwCtrl.text;
//     final r = _confirmPwCtrl.text;

//     if (c.isEmpty) return "Enter current password";
//     if (n.length < 8) return "New password must be at least 8 characters";
//     if (n != r) return "New passwords do not match";
//     return null;
//   }

//   Future<void> _performSave() async {
//     setState(() => _loading = true);

//     final updates = {
//       'first_name': _firstController.text.trim(),
//       'last_name': _lastController.text.trim(),
//       'email': _emailController.text.trim(),
//     };

//     final userService = UserService();

//     try {
//       final res = await userService.updateCurrentUser(updates);

//       if (res['success'] == true || (res is Map && res.containsKey('id'))) {
//         if (_changePassword) {
//           final pwRes = await userService.changePassword(
//             currentPassword: _currentPwCtrl.text,
//             newPassword: _newPwCtrl.text,
//             newPasswordConfirm: _confirmPwCtrl.text,
//           );

//           if (pwRes['success'] != true) {
//             ScaffoldMessenger.of(context).showSnackBar(
//               SnackBar(
//                   content: Text(
//                       'Password change failed: ${pwRes['body'] ?? pwRes.toString()}')),
//             );
//             setState(() => _loading = false);
//             return;
//           }
//         }

//         ScaffoldMessenger.of(context)
//             .showSnackBar(const SnackBar(content: Text('Account updated')));
//         Navigator.pop(context, true);
//       } else {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//               content: Text('Update failed: ${res['body'] ?? res.toString()}')),
//         );
//       }
//     } catch (e, st) {
//       debugPrint('Exception in edit account save: $e\n$st');
//       ScaffoldMessenger.of(context)
//           .showSnackBar(SnackBar(content: Text('Exception: $e')));
//     } finally {
//       setState(() => _loading = false);
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     // narrow centered layout like signup screenshot
//     final width = MediaQuery.of(context).size.width;
//     final formWidth = width > 420 ? 420.0 : width * 0.92;

//     return Scaffold(
//       backgroundColor: Colors.white,
//       appBar: AppBar(
//         title: const Text(''),
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         toolbarHeight: 8,
//       ),
//       body: Center(
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.symmetric(vertical: 18),
//           child: SizedBox(
//             width: formWidth,
//             child: Form(
//               key: _formKey,
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 children: [
//                   const Text(
//                     'Edit Account',
//                     style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
//                   ),
//                   const SizedBox(height: 22),

//                   // First name
//                   _spacedField(
//                     child: TextFormField(
//                       controller: _firstController,
//                       decoration: _pillDecoration(
//                           hint: 'First Name', icon: Icons.person),
//                       validator: (v) => (v == null || v.trim().isEmpty)
//                           ? 'Enter first name'
//                           : null,
//                     ),
//                   ),

//                   // Last name
//                   _spacedField(
//                     child: TextFormField(
//                       controller: _lastController,
//                       decoration: _pillDecoration(
//                           hint: 'Last Name', icon: Icons.person_outline),
//                       validator: (v) => (v == null || v.trim().isEmpty)
//                           ? 'Enter last name'
//                           : null,
//                     ),
//                   ),

//                   // Email
//                   _spacedField(
//                     child: TextFormField(
//                       controller: _emailController,
//                       keyboardType: TextInputType.emailAddress,
//                       decoration:
//                           _pillDecoration(hint: 'Email', icon: Icons.email),
//                       validator: (v) {
//                         if (v == null || v.trim().isEmpty) return 'Enter email';
//                         final re = RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$");
//                         if (!re.hasMatch(v.trim()))
//                           return 'Enter a valid email';
//                         return null;
//                       },
//                     ),
//                   ),

//                   const SizedBox(height: 10),

//                   // Password toggle row
//                   Row(
//                     mainAxisAlignment: MainAxisAlignment.center,
//                     children: [
//                       const Text('Change password',
//                           style: TextStyle(color: Colors.black87)),
//                       const SizedBox(width: 12),
//                       Switch(
//                         value: _changePassword,
//                         activeColor: Colors.green.shade300,
//                         onChanged: (v) => setState(() => _changePassword = v),
//                       ),
//                     ],
//                   ),

//                   if (_changePassword) ...[
//                     _spacedField(
//                       child: TextFormField(
//                         controller: _currentPwCtrl,
//                         obscureText: true,
//                         decoration: _pillDecoration(
//                             hint: 'Current Password', icon: Icons.lock),
//                       ),
//                     ),
//                     _spacedField(
//                       child: TextFormField(
//                         controller: _newPwCtrl,
//                         obscureText: true,
//                         decoration: _pillDecoration(
//                             hint: 'New Password', icon: Icons.lock_outline),
//                       ),
//                     ),
//                     _spacedField(
//                       child: TextFormField(
//                         controller: _confirmPwCtrl,
//                         obscureText: true,
//                         decoration: _pillDecoration(
//                             hint: 'Confirm Password', icon: Icons.lock_outline),
//                       ),
//                     ),
//                   ],

//                   const SizedBox(height: 18),

//                   SizedBox(
//                     width: double.infinity,
//                     child: ElevatedButton(
//                       onPressed: _loading
//                           ? null
//                           : () async {
//                               // close keyboard
//                               FocusScope.of(context).unfocus();

//                               // local password checks
//                               final pwErr = _validatePasswordSection();
//                               if (pwErr != null) {
//                                 ScaffoldMessenger.of(context).showSnackBar(
//                                     SnackBar(content: Text(pwErr)));
//                                 return;
//                               }

//                               // validate form and show snackbar if invalid
//                               final ok = _validateAndShow();
//                               if (!ok) return;

//                               // perform save
//                               await _performSave();
//                             },
//                       style: ElevatedButton.styleFrom(
//                         backgroundColor: Colors.green.shade300,
//                         foregroundColor: Colors.white,
//                         padding: const EdgeInsets.symmetric(vertical: 16),
//                         shape: const StadiumBorder(),
//                         elevation: 2,
//                       ),
//                       child: _loading
//                           ? const SizedBox(
//                               height: 20,
//                               width: 20,
//                               child: CircularProgressIndicator(
//                                   color: Colors.white, strokeWidth: 2))
//                           : const Text('Save',
//                               style: TextStyle(
//                                   fontSize: 16, fontWeight: FontWeight.w600)),
//                     ),
//                   ),

//                   const SizedBox(height: 14),
//                   GestureDetector(
//                     onTap: () => Navigator.pop(context),
//                     child: Text('Cancel',
//                         style: TextStyle(color: Colors.green.shade400)),
//                   ),
//                   const SizedBox(height: 28),
//                 ],
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }

// lib/pages/edit_account_page.dart
import 'package:flutter/material.dart';
import '../services/user_service.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';

class EditAccountPage extends StatefulWidget {
  final Map<String, dynamic> user;
  const EditAccountPage({super.key, required this.user});

  @override
  State<EditAccountPage> createState() => _EditAccountPageState();
}

class _EditAccountPageState extends State<EditAccountPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstController;
  late final TextEditingController _lastController;
  late final TextEditingController _emailController;

  bool _changePassword = false;
  final _currentPwCtrl = TextEditingController();
  final _newPwCtrl = TextEditingController();
  final _confirmPwCtrl = TextEditingController();

  bool _loading = false;

  // Styling constants to match pill inputs used elsewhere
  final double _inputRadius = 30.0;
  final Color _pillFill = const Color(0xFFEFF7EF); // pale green
  final Color _iconColor = Colors.grey;
  final TextStyle _hintStyle = const TextStyle(color: Colors.black54);
  final EdgeInsets _inputPadding =
      const EdgeInsets.symmetric(vertical: 18, horizontal: 20);

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    _firstController =
        TextEditingController(text: (u['first_name'] ?? '').toString());
    _lastController =
        TextEditingController(text: (u['last_name'] ?? '').toString());
    _emailController =
        TextEditingController(text: (u['email'] ?? '').toString());
  }

  @override
  void dispose() {
    _firstController.dispose();
    _lastController.dispose();
    _emailController.dispose();
    _currentPwCtrl.dispose();
    _newPwCtrl.dispose();
    _confirmPwCtrl.dispose();
    super.dispose();
  }

  InputDecoration _pillDecoration(
      {required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: _hintStyle,
      prefixIcon: Icon(icon, color: _iconColor),
      filled: true,
      fillColor: _pillFill,
      contentPadding: _inputPadding,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(_inputRadius),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(_inputRadius),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(_inputRadius),
        borderSide: BorderSide.none,
      ),
    );
  }

  Widget _spacedField({required Widget child}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: child,
    );
  }

  // validate form and show snackbar if invalid
  bool _validateAndShow(AppLocalizations loc) {
    final formState = _formKey.currentState;
    if (formState == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(loc.formNotReady)));
      return false;
    }
    final valid = formState.validate();
    if (!valid) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(loc.fixFormErrors)));
    }
    return valid;
  }

  String? _validatePasswordSection(AppLocalizations loc) {
    if (!_changePassword) return null;
    final c = _currentPwCtrl.text;
    final n = _newPwCtrl.text;
    final r = _confirmPwCtrl.text;

    if (c.isEmpty) return loc.enterCurrentPassword;
    if (n.length < 8) return loc.newPasswordTooShort;
    if (n != r) return loc.newPasswordsMismatch;
    return null;
  }

  Future<void> _performSave(AppLocalizations loc) async {
    setState(() => _loading = true);

    final updates = {
      'first_name': _firstController.text.trim(),
      'last_name': _lastController.text.trim(),
      'email': _emailController.text.trim(),
    };

    final userService = UserService();

    try {
      final res = await userService.updateCurrentUser(updates);

      if (res['success'] == true || (res.containsKey('id'))) {
        if (_changePassword) {
          final pwRes = await userService.changePassword(
            currentPassword: _currentPwCtrl.text,
            newPassword: _newPwCtrl.text,
            newPasswordConfirm: _confirmPwCtrl.text,
          );

          if (pwRes['success'] != true) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content: Text(
                      '${loc.passwordChangeFailedPrefix}: ${pwRes['body'] ?? pwRes.toString()}')),
            );
            setState(() => _loading = false);
            return;
          }
        }

        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(loc.accountUpdated)));
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  '${loc.updateFailedPrefix}: ${res['body'] ?? res.toString()}')),
        );
      }
    } catch (e, st) {
      debugPrint('Exception in edit account save: $e\n$st');
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${loc.exceptionPrefix}: $e')));
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    // narrow centered layout like signup screenshot
    final width = MediaQuery.of(context).size.width;
    final formWidth = width > 420 ? 420.0 : width * 0.92;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(''),
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 8,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: SizedBox(
            width: formWidth,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    loc.editAccountTitle,
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 22),

                  // First name
                  _spacedField(
                    child: TextFormField(
                      controller: _firstController,
                      decoration: _pillDecoration(
                          hint: loc.firstNameHint, icon: Icons.person),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? loc.enterFirstName
                          : null,
                    ),
                  ),

                  // Last name
                  _spacedField(
                    child: TextFormField(
                      controller: _lastController,
                      decoration: _pillDecoration(
                          hint: loc.lastNameHint, icon: Icons.person_outline),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? loc.enterLastName
                          : null,
                    ),
                  ),

                  // Email
                  _spacedField(
                    child: TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _pillDecoration(
                          hint: loc.emailHint, icon: Icons.email),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty)
                          return loc.enterEmail;
                        final re = RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$");
                        if (!re.hasMatch(v.trim())) return loc.enterValidEmail;
                        return null;
                      },
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Password toggle row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(loc.changePasswordLabel,
                          style: const TextStyle(color: Colors.black87)),
                      const SizedBox(width: 12),
                      Switch(
                        value: _changePassword,
                        activeColor: Colors.green.shade300,
                        onChanged: (v) => setState(() => _changePassword = v),
                      ),
                    ],
                  ),

                  if (_changePassword) ...[
                    _spacedField(
                      child: TextFormField(
                        controller: _currentPwCtrl,
                        obscureText: true,
                        decoration: _pillDecoration(
                            hint: loc.currentPasswordHint, icon: Icons.lock),
                      ),
                    ),
                    _spacedField(
                      child: TextFormField(
                        controller: _newPwCtrl,
                        obscureText: true,
                        decoration: _pillDecoration(
                            hint: loc.newPasswordHint,
                            icon: Icons.lock_outline),
                      ),
                    ),
                    _spacedField(
                      child: TextFormField(
                        controller: _confirmPwCtrl,
                        obscureText: true,
                        decoration: _pillDecoration(
                            hint: loc.confirmPasswordHint,
                            icon: Icons.lock_outline),
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _loading
                          ? null
                          : () async {
                              // close keyboard
                              FocusScope.of(context).unfocus();

                              // local password checks
                              final pwErr = _validatePasswordSection(loc);
                              if (pwErr != null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(pwErr)));
                                return;
                              }

                              // validate form and show snackbar if invalid
                              final ok = _validateAndShow(loc);
                              if (!ok) return;

                              // perform save
                              await _performSave(loc);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade300,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: const StadiumBorder(),
                        elevation: 2,
                      ),
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : Text(loc.saveButton,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ),

                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Text(loc.cancelLabel,
                        style: TextStyle(color: Colors.green.shade400)),
                  ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
