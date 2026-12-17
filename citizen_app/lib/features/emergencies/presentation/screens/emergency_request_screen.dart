
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/emergency_provider.dart';
import '../providers/offline_emergency_provider.dart';

class EmergencyRequestScreen extends StatefulWidget {
  const EmergencyRequestScreen({super.key});

  @override
  State<EmergencyRequestScreen> createState() =>
      _EmergencyRequestScreenState();
}

class _EmergencyRequestScreenState
    extends State<EmergencyRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final MapController _mapController = MapController();
  final ImagePicker _imagePicker = ImagePicker();
  final Uuid _uuid = const Uuid();

  final TextEditingController _addressController =
  TextEditingController();
  final TextEditingController _descriptionController =
  TextEditingController();
  final TextEditingController _patientNameController =
  TextEditingController();
  final TextEditingController _patientAgeController =
  TextEditingController();
  final TextEditingController _patientNotesController =
  TextEditingController();
  final TextEditingController _affectedCountController =
  TextEditingController(text: '1');

  String _reportingType = 'SELF';
  String _type = 'MEDICAL';

  LatLng? _selectedLocation;
  double? _accuracy;

  bool _isGettingLocation = false;
  bool _isPickingImages = false;
  bool _isSubmitting = false;
  bool _locationWasManuallySelected = false;

  List<XFile> _selectedImages = [];

  bool? _isConscious;
  bool? _isBreathing;
  bool? _isBleeding;
  bool? _isInjured;

  String? _locationError;

  final List<Map<String, dynamic>> _emergencyTypes = [
    {
      'value': 'MEDICAL',
      'label': 'Medical',
      'icon': Icons.medical_services,
    },
    {
      'value': 'ROAD_ACCIDENT',
      'label': 'Accident',
      'icon': Icons.car_crash,
    },
    {
      'value': 'FIRE',
      'label': 'Fire',
      'icon': Icons.local_fire_department,
    },
    {
      'value': 'RESCUE',
      'label': 'Rescue',
      'icon': Icons.health_and_safety,
    },
    {
      'value': 'OTHER',
      'label': 'Other',
      'icon': Icons.warning_amber,
    },
  ];

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _addressController.dispose();
    _descriptionController.dispose();
    _patientNameController.dispose();
    _patientAgeController.dispose();
    _patientNotesController.dispose();
    _affectedCountController.dispose();
    super.dispose();
  }

  // =====================================================
  // GPS LOCATION
  // =====================================================

  Future<void> _getCurrentLocation() async {
    if (!mounted || _isGettingLocation) return;

    setState(() {
      _isGettingLocation = true;
      _locationError = null;
    });

    try {
      final serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        throw Exception('Please enable your phone location/GPS.');
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is required.');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 0,
          timeLimit: Duration(seconds: 30),
        ),
      );

      if (!mounted) return;

      final location = LatLng(
        position.latitude,
        position.longitude,
      );

      setState(() {
        _selectedLocation = location;
        _accuracy = position.accuracy;
        _locationWasManuallySelected = false;
        _isGettingLocation = false;

        _locationError = position.accuracy > 25
            ? 'GPS accuracy is approximately '
            '${position.accuracy.toStringAsFixed(1)} metres. '
            'Try again outdoors for a better location.'
            : null;
      });

      _mapController.move(location, 17);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isGettingLocation = false;
        _locationError =
            error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // =====================================================
  // MANUAL MAP LOCATION
  // =====================================================

  void _selectMapLocation(
      TapPosition tapPosition,
      LatLng point,
      ) {
    setState(() {
      _selectedLocation = point;
      _accuracy = null;
      _locationError = null;
      _locationWasManuallySelected = true;
    });
  }

  // =====================================================
  // IMAGE PICKER
  // =====================================================

  Future<void> _pickImages() async {
    if (_isPickingImages) return;

    try {
      setState(() => _isPickingImages = true);

      final images = await _imagePicker.pickMultiImage(
        imageQuality: 75,
      );

      if (!mounted) return;

      if (images.isNotEmpty) {
        setState(() {
          _selectedImages = images.take(3).toList();
        });
      }
    } catch (error) {
      _showMessage('Unable to select images.');
    } finally {
      if (mounted) {
        setState(() => _isPickingImages = false);
      }
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  // =====================================================
  // ASSESSMENT
  // =====================================================

  Map<String, dynamic> _buildAssessment() {
    return {
      'patientConscious': _isConscious,
      'breathingNormally': _isBreathing,
      'severeBleeding': _isBleeding,
      'immediateDanger': _isInjured,
    };
  }

  // =====================================================
  // SUBMIT SOS
  // =====================================================

  Future<void> _submitEmergency() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedLocation == null) {
      _showMessage(
        'Please wait for GPS location or select a location on the map.',
      );
      return;
    }

    if (_isSubmitting) return;

    setState(() => _isSubmitting = true);

    final offlineQueue =
    context.read<OfflineEmergencyProvider>();

    final emergencyProvider = EmergencyProvider(
      offlineQueue: offlineQueue,
    );

    final idempotencyKey = _uuid.v4();

    // SELF automatically shares saved medical information.
    // SOMEONE_ELSE does not share the reporting user's profile.
    final bool screenConsent = _reportingType == 'SELF';

    debugPrint('========== SCREEN SOS DEBUG ==========');
    debugPrint('Reporting Type: $_reportingType');
    debugPrint('Medical Consent: $screenConsent');
    debugPrint('Consent Type: ${screenConsent.runtimeType}');
    debugPrint('Emergency Type: $_type');
    debugPrint('======================================');

    try {
      final success = await emergencyProvider.submitEmergency(
        reportingType: _reportingType,
        type: _type,
        latitude: _selectedLocation!.latitude,
        longitude: _selectedLocation!.longitude,
        accuracy: _accuracy,
        address: _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        affectedCount: int.tryParse(
          _affectedCountController.text.trim(),
        ) ??
            1,
        patientName: _reportingType == 'SOMEONE_ELSE'
            ? _patientNameController.text.trim()
            : null,
        patientAge: _reportingType == 'SOMEONE_ELSE'
            ? int.tryParse(_patientAgeController.text.trim())
            : null,
        patientNotes: _reportingType == 'SOMEONE_ELSE'
            ? _patientNotesController.text.trim()
            : null,
        assessment: _buildAssessment(),
        medicalInfoConsent: screenConsent,
        idempotencyKey: idempotencyKey,
        images: _selectedImages,
      );

      if (!mounted) return;

      if (emergencyProvider.wasQueuedOffline) {
        await _handleOfflineEmergency(
          idempotencyKey,
          offlineQueue,
        );
      } else if (success &&
          emergencyProvider.submittedEmergency != null) {
        await _showSubmittedDialog();
      } else {
        _showMessage(
          emergencyProvider.errorMessage ??
              'Unable to submit emergency.',
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Something went wrong: $error');
      }
    } finally {
      emergencyProvider.dispose();

      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  // =====================================================
  // OFFLINE EMERGENCY
  // =====================================================

  Future<void> _handleOfflineEmergency(
      String idempotencyKey,
      OfflineEmergencyProvider offlineQueue,
      ) async {
    if (!mounted) return;

    final callNow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Emergency Saved on Your Phone'),
          content: const Text(
            'Internet is unavailable, so your emergency has been '
                'saved on this device. It has not yet been received by '
                'Rescue 1122.\n\n'
                'Please call 1122 directly to report the emergency.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Not Now'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('Call 1122'),
            ),
          ],
        );
      },
    );

    if (!mounted) return;

    String callStatus = 'UNKNOWN';

    if (callNow == true) {
      await _call1122();

      if (!mounted) return;

      final result = await _askCallOutcome();

      if (!mounted) return;

      callStatus = result ?? 'UNKNOWN';
    }

    try {
      await offlineQueue.updateOfflineCallStatus(
        idempotencyKey: idempotencyKey,
        status: callStatus,
      );
    } catch (error) {
      _showMessage(
        'Emergency is saved, but call outcome could not be updated. '
            'It will remain pending.',
      );
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Emergency Saved'),
          content: const Text(
            'Your emergency is stored locally. It will be '
                'synchronized when internet connectivity returns.\n\n'
                'Until synchronization is confirmed, Rescue 1122 '
                'has not received this request through the app.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );

    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  Future<String?> _askCallOutcome() async {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Did You Report the Emergency?'),
          content: const Text(
            'Did you successfully report this emergency '
                'to the 1122 operator?',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, 'UNKNOWN'),
              child: const Text('Not Sure'),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, 'NOT_REPORTED'),
              child: const Text('No'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, 'REPORTED'),
              child: const Text('Yes, Reported'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _call1122() async {
    final phoneUri = Uri(scheme: 'tel', path: '1122');

    try {
      final launched = await launchUrl(phoneUri);

      if (!launched && mounted) {
        _showMessage('Unable to open the phone dialer.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Unable to open the phone dialer.');
      }
    }
  }

  // =====================================================
  // SUCCESS DIALOG
  // =====================================================

  Future<void> _showSubmittedDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.check_circle,
            color: AppTheme.green,
            size: 48,
          ),
          title: const Text('Emergency Submitted'),
          content: const Text(
            'Your emergency request has been successfully '
                'received by the server.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );

    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // =====================================================
  // REPORTING TYPE SELECTOR
  // =====================================================

  Widget _buildReportingOption({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _reportingType == value;

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          setState(() {
            _reportingType = value;
          });
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.blue.withValues(alpha: 0.08)
                : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppTheme.blue : AppTheme.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 30,
                color: selected
                    ? AppTheme.blue
                    : AppTheme.textMuted,
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // SECTION TITLE
  // =====================================================

  Widget _buildSectionTitle(
      String title, {
        IconData? icon,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 18),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: AppTheme.blue, size: 20),
            const SizedBox(width: 8),
          ],
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // EMERGENCY TYPE SELECTOR
  // =====================================================

  Widget _buildEmergencyTypeSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _emergencyTypes.map((item) {
        final selected = _type == item['value'];

        return ChoiceChip(
          avatar: Icon(
            item['icon'] as IconData,
            size: 18,
            color: selected ? Colors.white : AppTheme.blue,
          ),
          label: Text(item['label'] as String),
          selected: selected,
          selectedColor: AppTheme.blue,
          labelStyle: TextStyle(
            color: selected ? Colors.white : AppTheme.textDark,
            fontWeight: FontWeight.w600,
          ),
          onSelected: (_) {
            setState(() {
              _type = item['value'] as String;
            });
          },
        );
      }).toList(),
    );
  }

  // =====================================================
  // LOCATION SECTION
  // =====================================================

  Widget _buildLocationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Emergency Location',
          icon: Icons.location_on,
        ),
        Container(
          height: 230,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: _selectedLocation == null
              ? Center(
            child: _isGettingLocation
                ? const CircularProgressIndicator()
                : const Text('Location is not available'),
          )
              : FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedLocation!,
              initialZoom: 17,
              onTap: _selectMapLocation,
            ),
            children: [
              TileLayer(
                urlTemplate:
                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName:
                'com.rescueiq.citizen_app',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _selectedLocation!,
                    width: 45,
                    height: 45,
                    child: const Icon(
                      Icons.location_pin,
                      color: AppTheme.red,
                      size: 42,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_selectedLocation != null) ...[
          Text(
            'Latitude: '
                '${_selectedLocation!.latitude.toStringAsFixed(7)}\n'
                'Longitude: '
                '${_selectedLocation!.longitude.toStringAsFixed(7)}',
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          if (_accuracy != null)
            Row(
              children: [
                Icon(
                  Icons.gps_fixed,
                  size: 17,
                  color: _accuracy! <= 25
                      ? AppTheme.green
                      : AppTheme.red,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'GPS accuracy: '
                        '${_accuracy!.toStringAsFixed(1)} metres',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _accuracy! <= 25
                          ? AppTheme.green
                          : AppTheme.red,
                    ),
                  ),
                ),
              ],
            )
          else if (_locationWasManuallySelected)
            const Text(
              'Location selected manually on the map.',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.blue,
              ),
            ),
        ],
        if (_locationError != null) ...[
          const SizedBox(height: 8),
          Text(
            _locationError!,
            style: const TextStyle(
              color: AppTheme.red,
              fontSize: 12,
            ),
          ),
        ],
        Row(
          children: [
            TextButton.icon(
              onPressed:
              _isGettingLocation ? null : _getCurrentLocation,
              icon: _isGettingLocation
                  ? const SizedBox(
                height: 16,
                width: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              )
                  : const Icon(Icons.my_location),
              label: Text(
                _isGettingLocation
                    ? 'Getting GPS...'
                    : 'Get Accurate Location',
              ),
            ),
            const Spacer(),
            const Text(
              'Tap map to adjust',
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
        TextFormField(
          controller: _addressController,
          decoration: const InputDecoration(
            labelText: 'Address / Landmark (Optional)',
            hintText: 'Enter a nearby landmark if known',
            prefixIcon: Icon(Icons.place_outlined),
          ),
        ),
      ],
    );
  }

  // =====================================================
  // ASSESSMENT QUESTIONS
  // =====================================================

  Widget _buildAssessmentQuestion({
    required String question,
    required bool? value,
    required ValueChanged<bool?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: const TextStyle(
              fontWeight: FontWeight.w500,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              _buildAssessmentChoice(
                label: 'Yes',
                selected: value == true,
                onTap: () => onChanged(true),
              ),
              _buildAssessmentChoice(
                label: 'No',
                selected: value == false,
                onTap: () => onChanged(false),
              ),
              _buildAssessmentChoice(
                label: 'Unknown',
                selected: value == null,
                onTap: () => onChanged(null),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAssessmentChoice({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.blue.withValues(alpha: 0.15),
      labelStyle: TextStyle(
        color: selected ? AppTheme.blue : AppTheme.textDark,
      ),
    );
  }

  // =====================================================
  // IMAGE SECTION
  // =====================================================

  Widget _buildImageSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Emergency Photos (Optional)',
          icon: Icons.camera_alt_outlined,
        ),
        OutlinedButton.icon(
          onPressed: _isPickingImages ? null : _pickImages,
          icon: _isPickingImages
              ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
            ),
          )
              : const Icon(Icons.add_a_photo),
          label: const Text('Add Photos'),
        ),
        if (_selectedImages.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 90,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _selectedImages.length,
              separatorBuilder: (_, _) =>
              const SizedBox(width: 8),
              itemBuilder: (context, index) {
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(_selectedImages[index].path),
                        width: 90,
                        height: 90,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) {
                          return Container(
                            width: 90,
                            height: 90,
                            color: AppTheme.border,
                            child: const Icon(Icons.image),
                          );
                        },
                      ),
                    ),
                    Positioned(
                      right: 2,
                      top: 2,
                      child: InkWell(
                        onTap: () => _removeImage(index),
                        child: const CircleAvatar(
                          radius: 12,
                          backgroundColor: AppTheme.red,
                          child: Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  // =====================================================
  // OTHER PATIENT DETAILS
  // =====================================================

  Widget _buildPatientDetails() {
    if (_reportingType != 'SOMEONE_ELSE') {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Person Needing Help',
          icon: Icons.person_outline,
        ),
        TextFormField(
          controller: _patientNameController,
          decoration: const InputDecoration(
            labelText: 'Patient Name (Optional)',
            prefixIcon: Icon(Icons.person),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _patientAgeController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Patient Age (Optional)',
            prefixIcon: Icon(Icons.cake_outlined),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return null;
            }

            final age = int.tryParse(value.trim());

            if (age == null || age < 0 || age > 120) {
              return 'Enter a valid age';
            }

            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _patientNotesController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Additional Patient Information (Optional)',
            prefixIcon: Icon(Icons.notes),
          ),
        ),
      ],
    );
  }

  // =====================================================
  // MEDICAL INFORMATION NOTICE
  // =====================================================

  Widget _buildMedicalInformationNotice() {
    if (_reportingType != 'SELF') {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.blue.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.blue.withValues(alpha: 0.2),
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.health_and_safety,
            color: AppTheme.blue,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your saved medical information will automatically '
                  'be included with your own SOS request to help '
                  'rescue personnel respond appropriately.',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // SUBMIT BUTTON
  // =====================================================

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton.icon(
        onPressed: _isSubmitting ? null : _submitEmergency,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.red,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: _isSubmitting
            ? const SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.white,
          ),
        )
            : const Icon(Icons.sos),
        label: Text(
          _isSubmitting ? 'Submitting...' : 'SEND EMERGENCY SOS',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // =====================================================
  // MAIN SCREEN
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Emergency SOS'),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.red.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.warning_amber,
                      color: AppTheme.red,
                      size: 28,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Use this feature for genuine emergencies. '
                            'Your location will be included in the request.',
                        style: TextStyle(
                          color: AppTheme.textDark,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _buildSectionTitle('Who Needs Emergency Help?'),
              Row(
                children: [
                  _buildReportingOption(
                    value: 'SELF',
                    title: 'Myself',
                    subtitle: 'I need help',
                    icon: Icons.person,
                  ),
                  const SizedBox(width: 10),
                  _buildReportingOption(
                    value: 'SOMEONE_ELSE',
                    title: 'Someone Else',
                    subtitle: 'Helping another person',
                    icon: Icons.people,
                  ),
                ],
              ),
              _buildEmergencyTypeSelector(),
              _buildPatientDetails(),
              _buildSectionTitle(
                'Patient Condition',
                icon: Icons.health_and_safety,
              ),
              const Text(
                'Answer these questions if you know the patient’s condition.',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              _buildAssessmentQuestion(
                question: 'Is the patient conscious?',
                value: _isConscious,
                onChanged: (value) =>
                    setState(() => _isConscious = value),
              ),
              _buildAssessmentQuestion(
                question: 'Is the patient breathing normally?',
                value: _isBreathing,
                onChanged: (value) =>
                    setState(() => _isBreathing = value),
              ),
              _buildAssessmentQuestion(
                question: 'Is the patient bleeding severely?',
                value: _isBleeding,
                onChanged: (value) =>
                    setState(() => _isBleeding = value),
              ),
              _buildAssessmentQuestion(
                question: 'Is the patient in immediate danger?',
                value: _isInjured,
                onChanged: (value) =>
                    setState(() => _isInjured = value),
              ),
              TextFormField(
                controller: _affectedCountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Number of People Affected',
                  prefixIcon: Icon(Icons.groups),
                ),
                validator: (value) {
                  final count = int.tryParse(value ?? '');

                  if (count == null || count < 1 || count > 1000) {
                    return 'Enter a number between 1 and 1000';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Additional Details (Optional)',
                  hintText: 'Briefly describe the emergency',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.description_outlined),
                ),
              ),
              _buildImageSection(),
              _buildLocationSection(),
              _buildMedicalInformationNotice(),
              const SizedBox(height: 24),
              _buildSubmitButton(),
              const SizedBox(height: 12),
              Center(
                child: TextButton.icon(
                  onPressed: _call1122,
                  icon: const Icon(
                    Icons.call,
                    color: AppTheme.red,
                  ),
                  label: const Text(
                    'Call Rescue 1122 Directly',
                    style: TextStyle(
                      color: AppTheme.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
