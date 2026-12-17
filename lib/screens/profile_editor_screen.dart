import '../core/validation.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/customer_profile.dart';
import '../services/profile_photo.dart';
import '../services/cloudinary_service.dart';
import '../widgets/ronda_ui.dart';
import '../widgets/delivery_address_editor.dart';

class ProfileEditorScreen extends StatefulWidget {
  const ProfileEditorScreen({
    super.key,
    required this.initial,
    required this.email,
    required this.onSave,
  });
  final CustomerProfile initial;
  final String email;
  final Future<void> Function(CustomerProfile) onSave;

  @override
  State<ProfileEditorScreen> createState() => _ProfileEditorScreenState();
}

class _ProfileEditorScreenState extends State<ProfileEditorScreen> {
  final _form = GlobalKey<FormState>();
  late String _name = widget.initial.name;
  late String _nickname = widget.initial.preferredName;
  late String _phone = widget.initial.phone;
  late Uint8List? _photo = widget.initial.photo;
  late Map<String, String> _details = widget.initial.addressDetails;
  late String _address = widget.initial.address;
  late bool _primary = _address.isEmpty || widget.initial.isPrimaryAddress;
  bool _saving = false, _picking = false;
  String? _error;

  Future<void> _pick() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final image = await pickProfilePhoto();
      if (mounted && image != null) setState(() => _photo = image);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not open this photo. Try a different image.',
        );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _picking) return;
    FocusScope.of(context).unfocus();
    if (!InputCheck.validate(_form.currentState!)) {
      setState(() => _error = 'Check the highlighted fields above.');
      return;
    }
    _form.currentState!.save();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        CustomerProfile(
          name: _name,
          preferredName: _nickname,
          phone: _phone,
          photo: _photo,
          photoUrl: identical(_photo, widget.initial.photo)
              ? widget.initial.photoUrl
              : null,
          address: _address.trim(),
          addressDetails: _details,
          isPrimaryAddress: _primary && _address.trim().isNotEmpty,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted)
        setState(() {
          _saving = false;
          _error = error is PhotoUploadFailure
              ? 'Photo upload failed. Check your connection and try again.'
              : 'Could not save your profile. Please try again.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Edit profile')),
        body: AbsorbPointer(
          absorbing: _saving || _picking,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 45,
                      backgroundColor: rrMint,
                      backgroundImage: photo == null
                          ? null
                          : MemoryImage(photo),
                      child: _picking
                          ? const CircularProgressIndicator()
                          : photo == null
                          ? const Icon(
                              Icons.person_outline_rounded,
                              color: rrDeepGreen,
                              size: 46,
                            )
                          : null,
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: _pick,
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: Text(
                          photo == null ? 'Add photo' : 'Change photo',
                        ),
                      ),
                      if (photo != null)
                        TextButton(
                          onPressed: () => setState(() => _photo = null),
                          style: TextButton.styleFrom(
                            foregroundColor: rrAlertRed,
                          ),
                          child: const Text('Remove'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const RondaSectionTitle('Personal details'),
                  const SizedBox(height: 18),
                  TextFormField(
                    initialValue: _name,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: (s) => InputCheck.name(s),
                    onSaved: (s) => _name = s!.trim(),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    initialValue: _nickname,
                    validator: (s) => InputCheck.name(s, optional: true),
                    decoration: const InputDecoration(
                      labelText: 'Preferred name',
                      helperText: 'Optional · Used in your home greeting',
                      prefixIcon: Icon(Icons.waving_hand_outlined),
                    ),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    onSaved: (s) => _nickname = s!.trim(),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    initialValue: _phone,
                    decoration: const InputDecoration(
                      labelText: 'Mobile number',
                      hintText: '0917 123 4567',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                    keyboardType: TextInputType.phone,
                    validator: (s) =>
                        CustomerProfile.normalizePhone(s ?? '') == null
                        ? 'Use 09XX XXX XXXX or +63 9XX XXX XXXX'
                        : null,
                    onSaved: (s) =>
                        _phone = CustomerProfile.normalizePhone(s!)!,
                  ),
                  if (widget.email.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    TextFormField(
                      initialValue: widget.email,
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'Sign-in email',
                        prefixIcon: Icon(Icons.mail_outline),
                        suffixIcon: Icon(Icons.lock_outline, size: 18),
                      ),
                    ),
                  ],
                  const SizedBox(height: 26),
                  const RondaSectionTitle('Delivery address'),
                  const SizedBox(height: 16),
                  DeliveryAddressEditor(
                    address: _address,
                    details: _details,
                    allowRemove: true,
                    onChanged: (address, details) => setState(() {
                      _address = address;
                      _details = details;
                    }),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('Set as primary address'),
                    subtitle: const Text(
                      'Fill in this address when you choose delivery.',
                    ),
                    value: _address.trim().isNotEmpty && _primary,
                    onChanged: _address.trim().isEmpty
                        ? null
                        : (v) => setState(() => _primary = v ?? false),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: Material(
          color: Colors.white,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: rrAlertRed),
                      ),
                    ),
                  FilledButton(
                    onPressed: _saving || _picking ? null : _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    child: Text(_saving ? 'Saving…' : 'Save changes'),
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
