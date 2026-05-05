// lib/pages/edit_kid_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../services/kid_service.dart';

class EditKidPage extends StatefulWidget {
  final Map<String, dynamic>? kid; // null = create, not null = edit
  const EditKidPage({super.key, this.kid});

  @override
  State<EditKidPage> createState() => _EditKidPageState();
}

class _EditKidPageState extends State<EditKidPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _firstController;
  late final TextEditingController _lastController;
  late final TextEditingController _ageController;

  String? _selectedGender; // male / female
  final List<String> _genderOptions = ['male', 'female'];

  bool _loading = false;

  @override
  void initState() {
    super.initState();

    final k = widget.kid ?? <String, dynamic>{};

    _firstController =
        TextEditingController(text: (k['first_name'] ?? '').toString());
    _lastController =
        TextEditingController(text: (k['last_name'] ?? '').toString());
    _ageController = TextEditingController(text: (k['age'] ?? '').toString());

    final gRaw = (k['gender'] ?? '').toString().trim().toLowerCase();
    _selectedGender = _genderOptions.contains(gRaw) ? gRaw : null;
  }

  @override
  void dispose() {
    _firstController.dispose();
    _lastController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + (s.length > 1 ? s.substring(1) : '');
  }

  Future<void> _save(AppLocalizations t) async {
    // This internal _save expects validation was already performed.
    setState(() => _loading = true);

    final payload = <String, dynamic>{
      'first_name': _firstController.text.trim(),
      'last_name': _lastController.text.trim(),
      'age': _ageController.text.trim().isEmpty
          ? null
          : int.tryParse(_ageController.text.trim()),
      'gender': _selectedGender,
    };

    final service = KidService();

    try {
      if (widget.kid == null) {
        // CREATE
        final res = await service.createChild(
          firstName: payload['first_name'] as String,
          lastName: payload['last_name'] as String,
          age: payload['age'] as int?,
          gender: payload['gender'] as String?,
        );

        setState(() => _loading = false);

        if (res.containsKey('id')) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(t.kidCreated)));
          Navigator.pop(context, res);
          return;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  '${t.errorPrefix} ${res['statusCode'] ?? ''}: ${res['body'] ?? ''}')));
        }
      } else {
        // UPDATE
        final kidId = widget.kid!['id'] as int;
        final res = await service.updateChild(kidId, payload);

        setState(() => _loading = false);

        if ((res.containsKey('id') || res['success'] == true)) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(t.kidUpdated)));
          Navigator.pop(context, res);
          return;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  '${t.errorPrefix} ${res['statusCode'] ?? ''}: ${res['body'] ?? ''}')));
        }
      }
    } catch (e, st) {
      debugPrint('Exception in _save: $e\n$st');
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${t.exceptionPrefix}: $e')));
    }
  }

  // --- Styling constants to match the pill inputs ---
  final double _inputRadius = 30.0;
  final Color _pillFill = const Color(0xFFEFF7EF); // pale green
  final Color _iconColor = Colors.grey;
  final TextStyle _hintStyle = const TextStyle(color: Colors.black54);
  final EdgeInsets _inputPadding =
      const EdgeInsets.symmetric(vertical: 18, horizontal: 20);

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

  // New helper: validate form and show snack if invalid
  bool _validateAndShow(AppLocalizations t) {
    final formState = _formKey.currentState;
    if (formState == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.formNotReady)));
      return false;
    }
    final valid = formState.validate();
    if (!valid) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.fixFormErrors)));
    }
    return valid;
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.kid == null;
    final t = AppLocalizations.of(context)!;

    // narrow centered layout like account form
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
                  // Title
                  Text(
                    isNew ? t.addChildTitle : t.editChildTitle,
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 22),

                  // First name
                  _spacedField(
                    child: TextFormField(
                      controller: _firstController,
                      decoration: _pillDecoration(
                          hint: t.firstName, icon: Icons.person),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? t.enterFirstName
                          : null,
                    ),
                  ),

                  // Last name
                  _spacedField(
                    child: TextFormField(
                      controller: _lastController,
                      decoration: _pillDecoration(
                          hint: t.lastName, icon: Icons.person_outline),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? t.enterLastName
                          : null,
                    ),
                  ),

                  // Age
                  _spacedField(
                    child: TextFormField(
                      controller: _ageController,
                      keyboardType: TextInputType.number,
                      decoration: _pillDecoration(
                          hint: t.age, icon: Icons.calendar_today),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return t.ageRequired;
                        }
                        final n = int.tryParse(v.trim());
                        if (n == null) return t.enterValidNumber;
                        if (n < 7 || n > 12) return t.ageRangeError;
                        return null;
                      },
                    ),
                  ),

                  // Gender dropdown (styled pill by wrapping inside decorated container)
                  _spacedField(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: _pillFill,
                        borderRadius: BorderRadius.circular(_inputRadius),
                      ),
                      child: DropdownButtonFormField<String>(
                        value: _selectedGender,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                        items: _genderOptions.map((g) {
                          final label = g == 'male' ? t.male : t.female;
                          return DropdownMenuItem<String>(
                            value: g,
                            child: Text(label),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedGender = val;
                          });
                        },
                        validator: (v) => v == null ? t.selectGender : null,
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Save button (rounded pill) — improved handler with feedback
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _loading
                          ? null
                          : () async {
                              // close keyboard
                              FocusScope.of(context).unfocus();

                              // validate and show errors if any
                              final ok = _validateAndShow(t);
                              if (!ok) return;

                              // call save (which will show saving snack)
                              await _save(t);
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
                          : Text(isNew ? t.createButton : t.saveButton,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Cancel link (mirrors for RTL)
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Text(t.cancelLabel,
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
