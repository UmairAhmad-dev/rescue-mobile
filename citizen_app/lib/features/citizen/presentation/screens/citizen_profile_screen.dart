
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/config/server_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../medical_profile/presentation/screens/medical_profile_screen.dart';
import '../../../emergency_contacts/presentation/screens/emergency_contacts_screen.dart';
import '../providers/citizen_profile_provider.dart';

class CitizenProfileScreen extends StatefulWidget {
  const CitizenProfileScreen({super.key});

  @override
  State<CitizenProfileScreen> createState() =>
      _CitizenProfileScreenState();
}

class _CitizenProfileScreenState extends State<CitizenProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();

  bool _fieldsLoaded = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      final provider = context.read<CitizenProfileProvider>();
      final success = await provider.fetchProfile();

      if (!mounted) return;

      if (success) {
        _fieldsLoaded = false;
        _populateFields(provider.profile);
      }
    });
  }

  void _populateFields(Map<String, dynamic>? profile) {
    if (profile == null || _fieldsLoaded) return;

    _nameController.text = profile['fullName']?.toString() ?? '';
    _addressController.text = profile['address']?.toString() ?? '';
    _emergencyPhoneController.text =
        profile['emergencyContactNumber']?.toString() ?? '';

    _fieldsLoaded = true;
  }

  String _imageUrl(String? path) {
    if (path == null || path.trim().isEmpty) {
      return '';
    }

    final value = path.trim();

    if (value.startsWith('http://') ||
        value.startsWith('https://')) {
      return value;
    }

    final baseUri = Uri.parse(ServerConfig.baseUrl);
    final origin = '${baseUri.scheme}://${baseUri.authority}';

    return value.startsWith('/')
        ? '$origin$value'
        : '$origin/$value';
  }

  Future<void> _showImageOptions() async {
    final provider = context.read<CitizenProfileProvider>();

    if (provider.isUploadingImage || provider.isRemovingImage) {
      return;
    }

    final hasImage =
        (provider.profile?['profileImageUrl']?.toString() ?? '')
            .trim()
            .isNotEmpty;

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Profile Picture',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy,
                  ),
                ),
                const SizedBox(height: 18),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppTheme.blue,
                  ),
                  title: const Text('Choose from gallery'),
                  onTap: () => Navigator.pop(
                    sheetContext,
                    'upload',
                  ),
                ),
                if (hasImage)
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline,
                      color: AppTheme.red,
                    ),
                    title: const Text(
                      'Remove profile picture',
                      style: TextStyle(color: AppTheme.red),
                    ),
                    onTap: () => Navigator.pop(
                      sheetContext,
                      'remove',
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;

    if (action == 'upload') {
      await _uploadImage();
    } else if (action == 'remove') {
      await _confirmRemoveImage();
    }
  }

  Future<void> _uploadImage() async {
    final provider = context.read<CitizenProfileProvider>();

    final success = await provider.pickAndUploadProfileImage();

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile picture updated successfully.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (provider.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage!),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmRemoveImage() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Remove profile picture?'),
          content: const Text(
            'Your current profile picture will be removed.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.red,
              ),
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<CitizenProfileProvider>();
    final success = await provider.removeProfileImage();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Profile picture removed successfully.'
              : provider.errorMessage ??
              'Could not remove profile picture.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<CitizenProfileProvider>();

    final success = await provider.updateProfile(
      fullName: _nameController.text,
      address: _addressController.text,
      emergencyContactNumber: _emergencyPhoneController.text,
    );

    if (!mounted) return;

    if (success) {
      _fieldsLoaded = false;
      _populateFields(provider.profile);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Profile updated successfully.'
              : provider.errorMessage ?? 'Could not update profile.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _refreshProfile() async {
    final provider = context.read<CitizenProfileProvider>();
    final success = await provider.fetchProfile();

    if (!mounted) return;

    if (success) {
      _fieldsLoaded = false;
      _populateFields(provider.profile);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            provider.errorMessage ?? 'Unable to refresh profile.',
          ),
        ),
      );
    }
  }

  void _openMedicalProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MedicalProfileScreen(),
      ),
    );
  }

  void _openEmergencyContacts() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const EmergencyContactsScreen(),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _emergencyPhoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CitizenProfileProvider>();
    final profile = provider.profile;

    if (profile != null) {
      _populateFields(profile);
    }

    if (provider.isLoading && profile == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (profile == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF6F8FB),
        appBar: AppBar(
          title: const Text('My Profile'),
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.navy,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.person_off_outlined,
                  size: 55,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(height: 12),
                Text(
                  provider.errorMessage ??
                      'Unable to load your profile.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: provider.isLoading
                      ? null
                      : _refreshProfile,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final user = profile['user'] is Map
        ? Map<String, dynamic>.from(profile['user'] as Map)
        : <String, dynamic>{};

    final imageUrl = _imageUrl(
      profile['profileImageUrl']?.toString(),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FB),
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.navy,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshProfile,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            _buildProfileHeader(
              profile: profile,
              user: user,
              imageUrl: imageUrl,
              provider: provider,
            ),
            const SizedBox(height: 30),
            _sectionTitle('Personal Information'),
            const SizedBox(height: 14),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  _textField(
                    controller: _nameController,
                    label: 'Full name',
                    icon: Icons.person_outline,
                    validator: (value) {
                      if (value == null ||
                          value.trim().length < 2) {
                        return 'Enter your full name.';
                      }

                      if (value.trim().length > 100) {
                        return 'Name cannot exceed 100 characters.';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  _textField(
                    controller: _addressController,
                    label: 'Address',
                    icon: Icons.location_on_outlined,
                    maxLines: 2,
                    validator: (value) {
                      if (value == null ||
                          value.trim().length < 5) {
                        return 'Enter an address of at least 5 characters.';
                      }

                      if (value.trim().length > 255) {
                        return 'Address cannot exceed 255 characters.';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  _textField(
                    controller: _emergencyPhoneController,
                    label: 'Emergency contact number',
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    helperText:
                    'Use 10–15 digits, optionally starting with +.',
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return null;
                      }

                      final phoneRegex =
                      RegExp(r'^\+?[0-9]{10,15}$');

                      if (!phoneRegex.hasMatch(value.trim())) {
                        return 'Enter a valid phone number.';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  _readOnlyField(
                    label: 'Registered phone',
                    value: user['phone']?.toString() ?? '',
                    icon: Icons.phone_android_outlined,
                  ),
                  const SizedBox(height: 14),
                  _readOnlyField(
                    label: 'Email address',
                    value: user['email']?.toString() ?? '',
                    icon: Icons.email_outlined,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 53,
                    child: FilledButton.icon(
                      onPressed:
                      provider.isSaving ? null : _saveProfile,
                      icon: provider.isSaving
                          ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                          : const Icon(Icons.save_outlined),
                      label: Text(
                        provider.isSaving
                            ? 'Saving...'
                            : 'Save Changes',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.navy,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            _sectionTitle('Emergency Information'),
            const SizedBox(height: 14),
            _navigationCard(
              title: 'Medical Profile',
              subtitle:
              'Manage blood group, allergies, conditions and medications.',
              icon: Icons.medical_information_outlined,
              iconColor: AppTheme.blue,
              iconBackground: const Color(0xFFEAF1FF),
              onTap: _openMedicalProfile,
            ),
            const SizedBox(height: 12),
            _navigationCard(
              title: 'Emergency Contacts',
              subtitle:
              'Manage trusted people to contact during emergencies.',
              icon: Icons.contact_phone_outlined,
              iconColor: AppTheme.red,
              iconBackground: const Color(0xFFFFEEEE),
              onTap: _openEmergencyContacts,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader({
    required Map<String, dynamic> profile,
    required Map<String, dynamic> user,
    required String imageUrl,
    required CitizenProfileProvider provider,
  }) {
    final isBusy =
        provider.isUploadingImage || provider.isRemovingImage;

    return Center(
      child: Column(
        children: [
          GestureDetector(
            onTap: isBusy ? null : _showImageOptions,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 116,
                  height: 116,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFE4EDF5),
                    border: Border.all(
                      color: Colors.white,
                      width: 4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: imageUrl.isNotEmpty
                        ? Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      width: 116,
                      height: 116,
                      errorBuilder: (_, __, ___) {
                        return const Icon(
                          Icons.person_rounded,
                          size: 60,
                          color: AppTheme.navy,
                        );
                      },
                    )
                        : const Icon(
                      Icons.person_rounded,
                      size: 60,
                      color: AppTheme.navy,
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 2,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTheme.blue,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: 3,
                      ),
                    ),
                    child: isBusy
                        ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : const Icon(
                      Icons.camera_alt_outlined,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Text(
            isBusy
                ? (provider.isUploadingImage
                ? 'Uploading picture...'
                : 'Removing picture...')
                : 'Tap the picture to change it',
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 13),
          Text(
            profile['fullName']?.toString() ?? 'Citizen',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.navy,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            user['email']?.toString() ?? '',
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: AppTheme.navy,
        fontWeight: FontWeight.w800,
        fontSize: 18,
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    String? helperText,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: AppTheme.border,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: AppTheme.blue,
            width: 1.5,
          ),
        ),
      ),
    );
  }

  Widget _readOnlyField({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return TextFormField(
      key: ValueKey('$label-$value'),
      initialValue: value,
      readOnly: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: const Color(0xFFEDF1F5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _navigationCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required Color iconBackground,
    required VoidCallback onTap,
  }) {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(
          color: AppTheme.border,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: iconBackground,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            icon,
            color: iconColor,
            size: 25,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTheme.navy,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios_rounded,
          size: 17,
          color: AppTheme.textMuted,
        ),
        onTap: onTap,
      ),
    );
  }
}
