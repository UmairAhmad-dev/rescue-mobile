import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/emergency_contacts_provider.dart';

class EmergencyContactsScreen extends StatelessWidget {
  const EmergencyContactsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EmergencyContactsProvider()..fetchContacts(),
      child: const _EmergencyContactsView(),
    );
  }
}

class _EmergencyContactsView extends StatefulWidget {
  const _EmergencyContactsView();

  @override
  State<_EmergencyContactsView> createState() =>
      _EmergencyContactsViewState();
}

class _EmergencyContactsViewState extends State<_EmergencyContactsView> {
  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? AppTheme.red : AppTheme.navy,
      ),
    );
  }

  Future<void> _showContactDialog({
    Map<String, dynamic>? contact,
  }) async {
    final formKey = GlobalKey<FormState>();

    final nameController = TextEditingController(
      text: contact?['name']?.toString() ?? '',
    );

    final phoneController = TextEditingController(
      text: contact?['phone']?.toString() ?? '',
    );

    final relationshipController = TextEditingController(
      text: contact?['relationship']?.toString() ?? '',
    );

    bool isPrimary = contact?['isPrimary'] == true;

    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text(
                  contact == null ? 'Add Emergency Contact' : 'Edit Contact',
                  style: const TextStyle(
                    color: AppTheme.navy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextFormField(
                          controller: nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) {
                            final name = value?.trim() ?? '';

                            if (name.length < 2) {
                              return 'Enter a valid name.';
                            }

                            if (name.length > 100) {
                              return 'Name cannot exceed 100 characters.';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone number',
                            hintText: '+92 300 1234567',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                          validator: (value) {
                            final phone = value?.trim() ?? '';

                            if (phone.isEmpty) {
                              return 'Enter a phone number.';
                            }

                            if (!RegExp(r'^[0-9+\-\s()]+$')
                                .hasMatch(phone)) {
                              return 'Enter a valid phone number.';
                            }

                            final digits = phone.replaceAll(
                              RegExp(r'\D'),
                              '',
                            );

                            if (digits.length < 7 ||
                                digits.length > 15) {
                              return 'Enter a valid phone number.';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: relationshipController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Relationship (optional)',
                            hintText: 'e.g. Father, Brother, Friend',
                            prefixIcon: Icon(Icons.people_outline),
                          ),
                        ),
                        const SizedBox(height: 10),
                        CheckboxListTile(
                          value: isPrimary,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: AppTheme.navy,
                          title: const Text(
                            'Set as primary contact',
                            style: TextStyle(
                              color: AppTheme.navy,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: const Text(
                            'Only one contact can be primary.',
                            style: TextStyle(fontSize: 11),
                          ),
                          onChanged: (value) {
                            setDialogState(() {
                              isPrimary = value ?? false;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(dialogContext, false);
                    },
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.navy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      if (formKey.currentState!.validate()) {
                        Navigator.pop(dialogContext, true);
                      }
                    },
                    child: Text(
                      contact == null ? 'Add Contact' : 'Save Changes',
                    ),
                  ),
                ],
              );
            },
          );
        },
      );

      if (result != true || !mounted) return;

      final provider = context.read<EmergencyContactsProvider>();

      bool success;

      if (contact == null) {
        success = await provider.addContact(
          name: nameController.text,
          phone: phoneController.text,
          relationship: relationshipController.text,
          isPrimary: isPrimary,
        );
      } else {
        success = await provider.updateContact(
          id: contact['id'].toString(),
          name: nameController.text,
          phone: phoneController.text,
          relationship: relationshipController.text,
          isPrimary: isPrimary,
        );
      }

      if (!mounted) return;

      if (success) {
        _showMessage(
          contact == null
              ? 'Emergency contact added successfully.'
              : 'Emergency contact updated successfully.',
        );
      } else {
        _showMessage(
          provider.errorMessage ?? 'The operation could not be completed.',
          isError: true,
        );
      }
    } finally {
      nameController.dispose();
      phoneController.dispose();
      relationshipController.dispose();
    }
  }

  Future<void> _deleteContact(
      Map<String, dynamic> contact,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.delete_outline_rounded,
            color: AppTheme.red,
            size: 35,
          ),
          title: const Text('Delete contact?'),
          content: Text(
            'Are you sure you want to delete '
                '${contact['name'] ?? 'this contact'}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<EmergencyContactsProvider>();
    final success = await provider.deleteContact(
      contact['id'].toString(),
    );

    if (!mounted) return;

    if (success) {
      _showMessage('Emergency contact deleted.');
    } else {
      _showMessage(
        provider.errorMessage ?? 'Could not delete contact.',
        isError: true,
      );
    }
  }

  Widget _headerCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppTheme.navy,
            AppTheme.navyDark,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.contact_phone_rounded,
            color: Colors.white,
            size: 34,
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your trusted people',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Keep important contact details ready for emergencies.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactCard(
      Map<String, dynamic> contact,
      bool isPrimary,
      bool isSaving,
      ) {
    final name = contact['name']?.toString() ?? 'Contact';
    final phone = contact['phone']?.toString() ?? '';
    final relationship = contact['relationship']?.toString() ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isPrimary ? AppTheme.blue : AppTheme.border,
          width: isPrimary ? 1.4 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              height: 49,
              width: 49,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2F8),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.person_rounded,
                color: AppTheme.navy,
                size: 27,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.navy,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(
                        Icons.phone_outlined,
                        size: 14,
                        color: AppTheme.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          phone,
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (relationship.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      relationship,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  if (isPrimary) ...[
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF2F8),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'PRIMARY CONTACT',
                        style: TextStyle(
                          color: AppTheme.blue,
                          fontWeight: FontWeight.w800,
                          fontSize: 9,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              enabled: !isSaving,
              tooltip: 'Contact options',
              onSelected: (value) {
                if (value == 'edit') {
                  _showContactDialog(contact: contact);
                } else if (value == 'delete') {
                  _deleteContact(contact);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 19),
                      SizedBox(width: 9),
                      Text('Edit'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline,
                        color: AppTheme.red,
                        size: 19,
                      ),
                      SizedBox(width: 9),
                      Text('Delete'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 90,
              width: 90,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2F8),
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Icon(
                Icons.contact_phone_outlined,
                color: AppTheme.navy,
                size: 43,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No emergency contacts yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.navy,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add a trusted family member or friend who can be contacted during an emergency.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                height: 1.5,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _showContactDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add First Contact'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorState(EmergencyContactsProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppTheme.red,
              size: 48,
            ),
            const SizedBox(height: 14),
            const Text(
              'Could not load emergency contacts',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.navy,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              provider.errorMessage ?? 'Please try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: provider.fetchContacts,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmergencyContactsProvider>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Emergency Contacts',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: provider.isSaving ? null : () => _showContactDialog(),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text(
          'Add Contact',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: provider.fetchContacts,
        child: Builder(
          builder: (context) {
            if (provider.isLoading && provider.contacts.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 280),
                  Center(child: CircularProgressIndicator()),
                ],
              );
            }

            if (provider.errorMessage != null &&
                provider.contacts.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.55,
                    child: _errorState(provider),
                  ),
                ],
              );
            }

            if (provider.contacts.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.72,
                    child: _emptyState(),
                  ),
                ],
              );
            }

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(17, 16, 17, 105),
              children: [
                _headerCard(),
                const SizedBox(height: 22),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Saved contacts',
                        style: TextStyle(
                          color: AppTheme.navy,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      '${provider.contacts.length} '
                          '${provider.contacts.length == 1 ? 'contact' : 'contacts'}',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                ...provider.contacts.map((contact) {
                  return _contactCard(
                    contact,
                    contact['isPrimary'] == true,
                    provider.isSaving,
                  );
                }),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2F8),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: AppTheme.navy,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Keep these phone numbers up to date. '
                              'Your primary contact is marked separately '
                              'for easy identification.',
                          style: TextStyle(
                            color: AppTheme.navy,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}