import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/validation.dart';
import '../core/app_colors.dart';

class AddressForm extends StatefulWidget {
  const AddressForm({super.key, required this.values, required this.legacy});
  final Map<String, String> values;
  final bool legacy;
  @override
  State<AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<AddressForm> {
  final form = GlobalKey<FormState>();
  static const fields = [
    ('province', 'Province / Metro Manila'),
    ('city', 'City or municipality'),
    ('barangay', 'Barangay'),
    ('zip', 'ZIP code'),
    ('street', 'House no. and street / purok'),
    ('unit', 'Unit, floor or building'),
    ('landmark', 'Nearby landmark'),
  ];
  late final inputs = {
    for (final f in fields)
      f.$1: TextEditingController(text: widget.values[f.$1]),
  };
  Map<String, dynamic>? locations;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final map = await rootBundle.loadStructuredData<Map<String, dynamic>>(
        'assets/ph_locations.json',
        (s) async => jsonDecode(s) as Map<String, dynamic>,
      );
      if (mounted) setState(() => locations = map);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> options(String key) {
    final provinces = locations ?? {};
    final cities = provinces[inputs['province']!.text.trim()] as Map?;
    final areas = cities?[inputs['city']!.text.trim()] as List?;
    final Iterable items = switch (key) {
      'province' => provinces.keys,
      'city' => cities?.keys ?? [],
      _ => areas ?? [],
    };
    return items.whereType<String>().toSet().toList()..sort();
  }

  Future<void> choose(String key, String label) async {
    FocusScope.of(context).unfocus();
    final all = options(key);
    var query = '';
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: FractionallySizedBox(
          heightFactor: .9,
          child: StatefulBuilder(
            builder: (ctx, update) {
              final filtered = all
                  .where((e) => e.toLowerCase().contains(query))
                  .toList();
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search ${label.toLowerCase()}',
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onChanged: (s) =>
                          update(() => query = s.trim().toLowerCase()),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text('No matches. Enter the name manually.'),
                          )
                        : ListView.builder(
                            key: ValueKey(query),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) => ListTile(
                              title: Text(filtered[i]),
                              selected: inputs[key]!.text == filtered[i],
                              onTap: () => Navigator.pop(ctx, filtered[i]),
                            ),
                          ),
                  ),
                  SafeArea(
                    top: false,
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Enter manually'),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    if (!mounted || choice == null || inputs[key]!.text == choice) return;
    inputs[key]!.text = choice;
    changed(key);
  }

  void changed(String key) {
    if (key == 'province') inputs['city']!.clear();
    if (key == 'province' || key == 'city') {
      inputs['barangay']!.clear();
      inputs['zip']!.clear();
      setState(() {});
    }
  }

  Widget field(String key, String label) {
    final select = ['province', 'city', 'barangay'].contains(key);
    final optional = key == 'unit' || key == 'landmark';
    final enabled = select && options(key).isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: TextFormField(
        key: ValueKey(key),
        controller: inputs[key],
        decoration: InputDecoration(
          labelText: optional ? label : '$label *',
          hintText: optional
              ? 'Optional'
              : enabled
              ? 'Select or type'
              : null,
          errorMaxLines: 3,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          suffixIcon: select
              ? IconButton(
                  tooltip: 'Select ${label.toLowerCase()}',
                  onPressed: enabled ? () => choose(key, label) : null,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                )
              : null,
        ),
        keyboardType: key == 'zip'
            ? TextInputType.number
            : TextInputType.streetAddress,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        textCapitalization: TextCapitalization.words,
        textInputAction: key == 'landmark'
            ? TextInputAction.done
            : TextInputAction.next,
        validator: (s) => InputCheck.address(key, s),
        onChanged: (_) => changed(key),
        onSaved: (s) => widget.values[key] = s!.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    clipBehavior: Clip.antiAlias,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560, maxHeight: 820),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Delivery address',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Cancel',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      failed
                          ? 'Location list unavailable. Type your address below.'
                          : 'Use the arrows to search or type your location manually.',
                      style: const TextStyle(color: rrMuted),
                    ),
                    if (widget.legacy)
                      const Text(
                        'Your old address is in the street field. Move each part to its matching field.',
                      ),
                    const SizedBox(height: 22),
                    for (final f in fields) field(f.$1, f.$2),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: () {
                  if (!InputCheck.validate(form.currentState!)) return;
                  form.currentState!.save();
                  Navigator.pop(context, true);
                },
                child: const Text('Use address'),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
