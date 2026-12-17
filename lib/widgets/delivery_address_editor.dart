import 'address_form.dart';

import 'package:flutter/material.dart';

class DeliveryAddressEditor extends StatefulWidget {
  const DeliveryAddressEditor({
    super.key,
    required this.address,
    required this.details,
    required this.onChanged,
    this.allowRemove = false,
  });
  final String address;
  final Map<String, String> details;
  final void Function(String, Map<String, String>) onChanged;
  final bool allowRemove;
  @override
  State<DeliveryAddressEditor> createState() => _DeliveryAddressEditorState();
}

class _DeliveryAddressEditorState extends State<DeliveryAddressEditor> {
  Future<void> _edit() async {
    final values = {...widget.details};
    final legacy = values.isEmpty && widget.address.isNotEmpty;
    if (legacy) values['street'] = widget.address;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (_) => AddressForm(values: values, legacy: legacy),
    );
    if (!mounted || accepted != true) return;
    final address = [
      for (final key in [
        'unit',
        'street',
        'barangay',
        'city',
        'province',
        'zip',
      ])
        if (values[key]!.isNotEmpty) values[key]!,
      if (values['landmark']!.isNotEmpty) 'Landmark: ${values['landmark']}',
    ].join(', ');
    widget.onChanged(address, values);
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          onTap: _edit,
          leading: const Icon(Icons.location_on_outlined),
          title: Text(widget.address.isEmpty ? 'Add address' : widget.address),
          trailing: Icon(
            widget.address.isEmpty ? Icons.add : Icons.edit_outlined,
          ),
        ),
        if (widget.allowRemove && widget.address.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => widget.onChanged('', {}),
              child: const Text('Remove address'),
            ),
          ),
      ],
    ),
  );
}
