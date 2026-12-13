import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl_phone_field/intl_phone_field.dart'; // 👇 PUDHU IMPORT FLAG KAGA

import '../models/models.dart';
import '../utils/app_state.dart';
import '../utils/app_theme.dart';

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  void _showContactForm(BuildContext context, {EmergencyContact? existing}) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name);
    final relationCtrl = TextEditingController(text: existing?.relation);

    // 👇 Existing number iruntha edukka, +91 ah remove panni text box la kaata
    String completePhoneNumber = existing?.phone ?? "";
    String initialPhone = existing?.phone ?? "";
    if (initialPhone.startsWith('+91')) {
      initialPhone = initialPhone.substring(3);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(existing == null ? 'Add Contact' : 'Edit Contact',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),

              // 👇 INTL PHONE FIELD ADD PANNIYACHU
              IntlPhoneField(
                initialValue: initialPhone,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  counterText: "", // Alignment fix kaga
                ),
                initialCountryCode: 'IN', // Default country India
                flagsButtonPadding: const EdgeInsets.only(left: 12, right: 8),
                validator: (phone) {
                  if (phone == null || phone.number.isEmpty) {
                    return 'Enter valid phone number';
                  }
                  return null;
                },
                onChanged: (phone) {
                  completePhoneNumber = phone.completeNumber; // Automatically saves with +91...
                },
              ),
              // 👆 Ithu varaikum

              const SizedBox(height: 12),
              TextFormField(
                controller: relationCtrl,
                decoration: const InputDecoration(
                    labelText: 'Relation (e.g. Mother, Friend)'),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;

                    // Phone number empty ah iruntha alert kaata
                    if (completePhoneNumber.isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Please enter a valid phone number')),
                      );
                      return;
                    }

                    final appState = ctx.read<AppState>();
                    if (existing == null) {
                      await appState.addContact(EmergencyContact(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        name: nameCtrl.text.trim(),
                        phone: completePhoneNumber, // Updated variable name
                        relation: relationCtrl.text.trim(),
                      ));
                    } else {
                      await appState.updateContact(EmergencyContact(
                        id: existing.id,
                        name: nameCtrl.text.trim(),
                        phone: completePhoneNumber, // Updated variable name
                        relation: relationCtrl.text.trim(),
                      ));
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(existing == null ? 'Add' : 'Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contacts = context.watch<AppState>().contacts;

    return Scaffold(
      appBar: AppBar(title: const Text('Emergency Contacts')),
      body: contacts.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.contacts_outlined,
                  size: 72, color: AppColors.primary),
              const SizedBox(height: 12),
              const Text(
                'No emergency contacts yet.\nAdd trusted family or friends '
                    'who should be alerted during an SOS.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      )
          : ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: contacts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (ctx, i) {
          final c = contacts[i];
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: const Color(0xFFD81B60),
                child: Text(c.name.isNotEmpty
                    ? c.name[0].toUpperCase()
                    : '?'),
              ),
              title: Row(
                children: [
                  Flexible(
                    child: Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  if (i == 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text('Auto-call',
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark)),
                    ),
                  ],
                ],
              ),
              subtitle: Text('${c.relation} • ${c.phone}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.grey),
                    onPressed: () =>
                        _showContactForm(context, existing: c),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () =>
                        context.read<AppState>().deleteContact(c.id),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _showContactForm(context),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Contact'),
      ),
    );
  }
}