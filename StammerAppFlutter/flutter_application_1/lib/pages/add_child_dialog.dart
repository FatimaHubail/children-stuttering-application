import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../../services/kid_service.dart';

class AddChildDialog extends StatefulWidget {
  const AddChildDialog({super.key});

  @override
  State<AddChildDialog> createState() => _AddChildDialogState();
}

class _AddChildDialogState extends State<AddChildDialog> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _ageController = TextEditingController();
  String? _selectedGender;

  bool _loading = false;
  String? _message;

  // Accept Arabic letters and Latin letters and spaces
  final RegExp _nameRegExp = RegExp(r"^[\u0600-\u06FFa-zA-Z\s]+$");

  Future<void> _submit() async {
    final t = AppLocalizations.of(context)!;

    if (!_formKey.currentState!.validate() || _selectedGender == null) {
      // If gender not selected, set localized message for that specific case
      if (_selectedGender == null) {
        setState(() {
          _message = t.pleaseSelectGender;
        });
      }
      return;
    }

    setState(() {
      _loading = true;
      _message = null;
    });

    try {
      final result = await KidService().addChild(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        age: int.parse(_ageController.text.trim()),
        gender: _selectedGender!,
      );

      // result['message'] expected from backend; fall back to localized default
      final resMsg = (result['message'] ?? t.childAddedSuccess).toString();

      setState(() {
        _message = resMsg;
      });

      // If server returned a success-like message (check for common words in EN/AR)
      final successKeywords = [
        'success',
        'successful',
        'added',
        'تم',
        'نجح',
        'تمت',
        'تم إضافة'
      ];
      final lowerMsg = resMsg.toLowerCase();
      final success = successKeywords.any((k) => lowerMsg.contains(k));

      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted && success) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        // Try to surface the thrown message, fallback to localized failure
        final err = e.toString();
        _message = err.isNotEmpty
            ? err
            : AppLocalizations.of(context)!.childAddedFailed;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Dialog(
      backgroundColor: Colors.transparent, // remove white border
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white, // 🤍 main container background
          borderRadius: const BorderRadius.all(Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.black87),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),

                // Title
                Text(
                  t.addChildTitle, // localized
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 30),

                // Fields
                _textField(t.firstName, _firstNameController,
                    validatorHint: t.pleaseEnterFirstName),
                const SizedBox(height: 16),
                _textField(t.lastName, _lastNameController,
                    validatorHint: t.pleaseEnterLastName),
                const SizedBox(height: 16),
                _textField(t.age, _ageController,
                    keyboardType: TextInputType.number,
                    validatorHint: t.pleaseEnterAge),
                const SizedBox(height: 16),

                // 🚻 Gender dropdown
                DropdownButtonFormField<String>(
                  value: _selectedGender,
                  decoration: _inputDecoration(t.gender),
                  items: [
                    DropdownMenuItem(value: "male", child: Text(t.male)),
                    DropdownMenuItem(value: "female", child: Text(t.female)),
                  ],
                  onChanged: (val) => setState(() => _selectedGender = val),
                  validator: (v) => v == null ? t.pleaseSelectGender : null,
                ),
                const SizedBox(height: 30),

                // 🌿 Submit button
                ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade100,
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 70),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30)),
                  ),
                  child: _loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          t.addChildButton,
                          style: const TextStyle(
                            color: Color.fromARGB(255, 4, 104, 7),
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),

                // ✅ Feedback message
                if (_message != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _message!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _isMessageSuccess(_message!)
                          ? Colors.green
                          : Colors.red,
                      fontSize: 16,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _isMessageSuccess(String msg) {
    final lower = msg.toLowerCase();
    const successKeywords = [
      'success',
      'successful',
      'added',
      'تم',
      'نجح',
      'تمت',
      'تم إضافة'
    ];
    return successKeywords.any((k) => lower.contains(k));
  }

  // 🔤 Input field builder
  Widget _textField(String hint, TextEditingController controller,
      {TextInputType? keyboardType, String? validatorHint}) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(color: Colors.black87, fontSize: 16),
      decoration: _inputDecoration(hint),
      validator: (value) {
        // Name validation (for First & Last name)
        if (hint == AppLocalizations.of(context)!.firstName ||
            hint == AppLocalizations.of(context)!.lastName) {
          if (value == null || value.trim().isEmpty) {
            return validatorHint ??
                AppLocalizations.of(context)!.pleaseEnterName;
          }
          if (!_nameRegExp.hasMatch(value.trim())) {
            return AppLocalizations.of(context)!.lettersOnly;
          }
        }

        // Age validation (must be between 7–12)
        if (hint == AppLocalizations.of(context)!.age) {
          if (value == null || value.trim().isEmpty) {
            return validatorHint ??
                AppLocalizations.of(context)!.pleaseEnterAge;
          }

          final age = int.tryParse(value.trim());
          if (age == null) {
            return AppLocalizations.of(context)!.pleaseEnterValidAge;
          }

          if (age < 7 || age > 12) {
            return AppLocalizations.of(context)!.ageRangeError;
          }
        }

        return null;
      },
    );
  }

  // ✏️ Input field style (same as your AddChildPage)
  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.orange.shade100,
        contentPadding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
      );
}
