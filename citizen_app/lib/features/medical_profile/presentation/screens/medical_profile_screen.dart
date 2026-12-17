
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/medical_profile_provider.dart';

class MedicalProfileScreen extends StatelessWidget {
  const MedicalProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => MedicalProfileProvider(),
      child: const _MedicalProfileView(),
    );
  }
}

class _MedicalProfileView extends StatefulWidget {
  const _MedicalProfileView();

  @override
  State<_MedicalProfileView> createState() =>
      _MedicalProfileViewState();
}

class _MedicalProfileViewState extends State<_MedicalProfileView> {
  final _formKey = GlobalKey<FormState>();

  final _conditionsController = TextEditingController();
  final _allergiesController = TextEditingController();
  final _medicationsController = TextEditingController();
  final _notesController = TextEditingController();

  static const List<String> _bloodGroups = [
    'A+', 'A-', 'B+', 'B-',
    'AB+', 'AB-', 'O+', 'O-',
  ];

  String? _bloodGroup;
  bool _fieldsLoaded = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadProfile();
      }
    });
  }

  @override
  void dispose() {
    _conditionsController.dispose();
    _allergiesController.dispose();
    _medicationsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final provider = context.read<MedicalProfileProvider>();
    final success = await provider.fetchProfile();

    if (!mounted) return;

    setState(() {
      if (success) {
        _populateFields(provider.profile);
      } else {
        _fieldsLoaded = true;
      }
    });
  }

  List<String> _parseList(String value) {
    return value
        .split(RegExp(r'[,;\n]'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList();
  }

  String _formatList(dynamic value) {
    if (value is List) {
      return value.map((item) => item.toString()).join(', ');
    }
    return '';
  }

  void _populateFields(Map<String, dynamic>? profile) {
    _bloodGroup = profile?['bloodGroup']?.toString();

    if (_bloodGroup != null &&
        !_bloodGroups.contains(_bloodGroup)) {
      _bloodGroup = null;
    }

    _conditionsController.text =
        _formatList(profile?['conditions']);

    _allergiesController.text =
        _formatList(profile?['allergies']);

    _medicationsController.text =
        _formatList(profile?['medications']);

    _notesController.text =
        profile?['medicalNotes']?.toString() ?? '';

    _fieldsLoaded = true;
  }

  Future<void> _refreshProfile() async {
    final provider = context.read<MedicalProfileProvider>();
    final success = await provider.fetchProfile();

    if (!mounted) return;

    if (success) {
      setState(() {
        _populateFields(provider.profile);
      });
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<MedicalProfileProvider>();

    final success = await provider.saveProfile(
      bloodGroup: _bloodGroup,
      conditions: _parseList(_conditionsController.text),
      allergies: _parseList(_allergiesController.text),
      medications: _parseList(_medicationsController.text),
      medicalNotes: _notesController.text,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Medical profile saved successfully.'
              : provider.errorMessage ??
              'Unable to save medical profile.',
        ),
      ),
    );
  }

  Future<void> _deleteProfile() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete medical profile?'),
          content: const Text(
            'This will permanently delete your saved medical information.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Keep'),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text(
                'Delete',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<MedicalProfileProvider>();
    final success = await provider.deleteProfile();

    if (!mounted) return;

    if (success) {
      setState(() {
        _bloodGroup = null;
        _conditionsController.clear();
        _allergiesController.clear();
        _medicationsController.clear();
        _notesController.clear();
        _fieldsLoaded = true;
      });
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Medical profile deleted.'
              : provider.errorMessage ??
              'Unable to delete medical profile.',
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        maxLength: maxLines > 1 ? 2000 : null,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          alignLabelWithHint: maxLines > 1,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorMessage(String message) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.red.withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: Colors.red,
          fontSize: 13,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MedicalProfileProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading && !_fieldsLoaded) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Medical Profile'),
            ),
            body: const Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Medical Profile'),
          ),
          body: RefreshIndicator(
            onRefresh: _refreshProfile,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                const Icon(
                  Icons.medical_information_outlined,
                  size: 48,
                  color: Colors.blue,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Your Medical Information',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Keep your medical details updated. This information '
                      'may help emergency responders understand your needs.',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 20),

                if (provider.errorMessage != null)
                  _buildErrorMessage(provider.errorMessage!),

                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _bloodGroup,
                        decoration: InputDecoration(
                          labelText: 'Blood Group',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: _bloodGroups.map((group) {
                          return DropdownMenuItem<String>(
                            value: group,
                            child: Text(group),
                          );
                        }).toList(),
                        onChanged: provider.isSaving
                            ? null
                            : (value) {
                          setState(() {
                            _bloodGroup = value;
                          });
                        },
                      ),
                      const SizedBox(height: 20),

                      _buildTextField(
                        label: 'Medical Conditions',
                        hint: 'Example: Diabetes, Asthma',
                        controller: _conditionsController,
                        maxLines: 2,
                      ),
                      _buildTextField(
                        label: 'Allergies',
                        hint: 'Example: Penicillin, Peanuts',
                        controller: _allergiesController,
                        maxLines: 2,
                      ),
                      _buildTextField(
                        label: 'Current Medications',
                        hint: 'Example: Insulin, Paracetamol',
                        controller: _medicationsController,
                        maxLines: 2,
                      ),
                      _buildTextField(
                        label: 'Additional Medical Notes',
                        hint: 'Enter any other important medical information',
                        controller: _notesController,
                        maxLines: 4,
                      ),

                      const SizedBox(height: 8),

                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: provider.isSaving
                              ? null
                              : _saveProfile,
                          icon: provider.isSaving
                              ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                              : const Icon(Icons.save_outlined),
                          label: Text(
                            provider.isSaving
                                ? 'Saving...'
                                : 'Save Medical Profile',
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: provider.isSaving
                              ? null
                              : _deleteProfile,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Delete Medical Profile'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      const Text(
                        'Privacy reminder: Only provide accurate information. '
                            'Sharing this information with emergency services '
                            'requires the appropriate consent and backend support.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
