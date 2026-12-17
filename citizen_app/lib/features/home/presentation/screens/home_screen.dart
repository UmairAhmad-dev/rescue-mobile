
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../notifications/presentation/providers/notification_provider.dart';
import '../../../notifications/presentation/screens/notification_screen.dart';
import '../../../citizen/presentation/screens/citizen_profile_screen.dart';
import '../../../emergencies/presentation/providers/emergency_provider.dart';
import '../../../emergencies/presentation/providers/offline_emergency_provider.dart';
import '../../../medical_profile/presentation/screens/medical_profile_screen.dart';
import '../../../emergency_contacts/presentation/screens/emergency_contacts_screen.dart';
import '../../../emergency_history/presentation/screens/emergency_history_screen.dart';
import '../../../awareness/presentation/screens/awareness_screen.dart';
import '../../../hospitals/presentation/screens/hospital_finder_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _isCalling = false;
  bool _isLoggingOut = false;
  bool _isSubmittingSelf = false;
  bool _isSubmittingSomeoneElse = false;

  final Uuid _uuid = const Uuid();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AuthProvider>().isAuthenticated) {
        context.read<NotificationProvider>().fetchUnreadCount();
      }
    });
  }

  Future<void> _call1122() async {
    if (_isCalling) return;

    setState(() => _isCalling = true);

    try {
      final launched = await launchUrl(
        Uri(scheme: 'tel', path: '1122'),
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        _showMessage('Unable to open the phone dialer.');
      }
    } catch (_) {
      if (mounted) {
        _showMessage('Could not open the phone dialer.');
      }
    } finally {
      if (mounted) {
        setState(() => _isCalling = false);
      }
    }
  }

  Future<void> _logout() async {
    if (_isLoggingOut) return;

    setState(() => _isLoggingOut = true);

    try {
      final notifications = context.read<NotificationProvider>();

      await context.read<AuthProvider>().logout();

      if (!mounted) return;

      notifications.clear();
      context.go('/login');
    } catch (_) {
      if (mounted) {
        _showMessage('Unable to log out. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  void _openScreen(Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Gets the phone's current GPS location automatically.
  Future<Position> _getSosLocation() async {
    final serviceEnabled =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception('Please enable your phone GPS.');
    }

    LocationPermission permission =
    await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission is required for SOS.');
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }

  // Direct SOS submission for Myself or Someone Else.
  Future<void> _submitQuickSos(String reportingType) async {
    if (_isSubmittingSelf || _isSubmittingSomeoneElse) return;

    setState(() {
      if (reportingType == 'SELF') {
        _isSubmittingSelf = true;
      } else {
        _isSubmittingSomeoneElse = true;
      }
    });

    EmergencyProvider? emergencyProvider;

    // This exact key is also used when updating the offline call outcome.
    final idempotencyKey = _uuid.v4();

    try {
      _showMessage('Getting your current location...');

      final position = await _getSosLocation();

      if (!mounted) return;

      final offlineQueue =
      context.read<OfflineEmergencyProvider>();

      emergencyProvider = EmergencyProvider(
        offlineQueue: offlineQueue,
      );

      final success = await emergencyProvider.submitEmergency(
        reportingType: reportingType,
        type: 'MEDICAL',
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        affectedCount: 1,
        // The current one-tap SOS flow intentionally has no assessment form.
        // The backend accepts an empty assessment and records GPS + SOS details.
        assessment: const <String, dynamic>{},
        medicalInfoConsent: false,
        idempotencyKey: idempotencyKey,
      );

      if (!mounted) return;

      if (emergencyProvider.wasQueuedOffline) {
        await _handleQuickOfflineSos(
          idempotencyKey,
          offlineQueue,
        );
      } else if (success &&
          emergencyProvider.submittedEmergency != null) {
        await _showQuickSosResult(
          'Emergency Request Received',
          'Your emergency request has been successfully received by the server.',
        );
      } else {
        _showMessage(
          emergencyProvider.errorMessage ??
              'Unable to submit your emergency request.',
        );
      }
    } catch (error) {
      if (!mounted) return;

      await _showQuickSosResult(
        'Unable to Send SOS',
        '${error.toString().replaceFirst('Exception: ', '')}\n\n'
            'Please call Rescue 1122 directly if you need immediate help.',
        showCallButton: true,
      );
    } finally {
      emergencyProvider?.dispose();

      if (mounted) {
        setState(() {
          _isSubmittingSelf = false;
          _isSubmittingSomeoneElse = false;
        });
      }
    }
  }

  // Handles an SOS saved locally because internet is unavailable.
  Future<void> _handleQuickOfflineSos(
      String idempotencyKey,
      OfflineEmergencyProvider offlineQueue,
      ) async {
    if (!mounted) return;

    final callNow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Emergency Saved on This Phone'),
          content: const Text(
            'Internet is unavailable. Your emergency has been saved '
                'on this device, but Rescue 1122 has NOT received it.\n\n'
                'Please call 1122 directly to report the emergency.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Not Now'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.red,
                foregroundColor: Colors.white,
              ),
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

      final result = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Did You Report the Emergency?'),
            content: const Text(
              'Did you successfully report this emergency to the 1122 operator?',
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
                child: const Text('Yes'),
              ),
            ],
          );
        },
      );

      callStatus = result ?? 'UNKNOWN';
    }

    try {
      await offlineQueue.updateOfflineCallStatus(
        idempotencyKey: idempotencyKey,
        status: callStatus,
      );
    } catch (_) {
      if (mounted) {
        _showMessage(
          'Emergency is saved, but its call outcome could not be updated.',
        );
      }
    }

    if (!mounted) return;

    await _showQuickSosResult(
      'Emergency Saved',
      'Your request is saved on this device. Synchronization will be '
          'attempted when internet returns. It has not yet been received '
          'through the app by Rescue 1122.',
    );
  }

  Future<void> _showQuickSosResult(
      String title,
      String message, {
        bool showCallButton = false,
      }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            if (showCallButton)
              TextButton(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await _call1122();
                },
                child: const Text('Call 1122'),
              ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final notifications = context.watch<NotificationProvider>();
    final offline = context.watch<OfflineEmergencyProvider>();

    final name = auth.user?['fullName']?.toString() ??
        auth.user?['citizen']?['fullName']?.toString() ??
        'Citizen';

    final pages = <Widget>[
      _dashboard(name, offline),
      const EmergencyHistoryScreen(),
      const NotificationScreen(),
      const CitizenProfileScreen(),
    ];

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: pages,
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);

          if (index == 2) {
            context.read<NotificationProvider>().fetchNotifications();
          }
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'History',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: notifications.unreadCount > 0,
              label: Text(
                notifications.unreadCount > 99
                    ? '99+'
                    : '${notifications.unreadCount}',
              ),
              child: const Icon(Icons.notifications_none_rounded),
            ),
            selectedIcon: Badge(
              isLabelVisible: notifications.unreadCount > 0,
              label: Text(
                notifications.unreadCount > 99
                    ? '99+'
                    : '${notifications.unreadCount}',
              ),
              child: const Icon(Icons.notifications_rounded),
            ),
            label: 'Alerts',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _dashboard(
      String name,
      OfflineEmergencyProvider offline,
      ) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _topBar(),
              const SizedBox(height: 27),
              _greeting(name),
              const SizedBox(height: 22),
              if (offline.hasPendingRequests) ...[
                _pendingSyncCard(offline),
                const SizedBox(height: 18),
              ],
              _emergencyCard(),
              const SizedBox(height: 26),
              _sectionHeading(
                'Quick services',
                'Useful tools for your safety',
              ),
              const SizedBox(height: 14),
              _servicesGrid(),
              const SizedBox(height: 16),
              _callCard(),
              const SizedBox(height: 16),
              _safetyNote(),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        Container(
          height: 49,
          width: 49,
          decoration: BoxDecoration(
            color: AppTheme.navy,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            Icons.health_and_safety_rounded,
            color: Colors.white,
            size: 30,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'RESCUE-IQ',
                style: TextStyle(
                  color: AppTheme.navy,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                'Smart Emergency Response',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Logout',
          onPressed: _isLoggingOut ? null : _logout,
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: AppTheme.navy,
          ),
          icon: _isLoggingOut
              ? const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : const Icon(Icons.logout_rounded),
        ),
      ],
    );
  }

  Widget _greeting(String name) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hello, $name',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppTheme.navy,
            fontSize: 25,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Your safety matters. Help is just one tap away.',
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  // Two direct SOS buttons on the first home screen.
  Widget _emergencyCard() {
    final isBusy = _isSubmittingSelf || _isSubmittingSomeoneElse;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF173B5E), AppTheme.navyDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'EMERGENCY ASSISTANCE',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Need help right now?',
            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Choose who needs help. Your current GPS location will be included automatically.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 62,
            child: ElevatedButton(
              onPressed: isBusy
                  ? null
                  : () => _submitQuickSos('SELF'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.red,
                disabledBackgroundColor:
                AppTheme.red.withValues(alpha: 0.55),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isSubmittingSelf
                  ? const CircularProgressIndicator(
                color: Colors.white,
              )
                  : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.person, size: 25),
                  SizedBox(width: 10),
                  Text(
                    'SOS FOR MYSELF',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 62,
            child: OutlinedButton(
              onPressed: isBusy
                  ? null
                  : () => _submitQuickSos('SOMEONE_ELSE'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(
                  color: Colors.white,
                  width: 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isSubmittingSomeoneElse
                  ? const CircularProgressIndicator(
                color: Colors.white,
              )
                  : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.people_alt_rounded, size: 25),
                  SizedBox(width: 10),
                  Text(
                    'SOS FOR SOMEONE ELSE',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Center(
            child: Text(
              'For immediate danger, call Rescue 1122 directly.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.navy,
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppTheme.textMuted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _servicesGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.28,
      children: [
        _serviceCard(
          icon: Icons.medical_information_rounded,
          title: 'Medical Profile',
          subtitle: 'Your health information',
          color: AppTheme.blue,
          onTap: () => _openScreen(const MedicalProfileScreen()),
        ),
        _serviceCard(
          icon: Icons.contact_phone_rounded,
          title: 'Emergency Contacts',
          subtitle: 'Your trusted people',
          color: AppTheme.green,
          onTap: () => _openScreen(const EmergencyContactsScreen()),
        ),
        _serviceCard(
          icon: Icons.menu_book_rounded,
          title: 'First Aid Guide',
          subtitle: 'Learn emergency care',
          color: const Color(0xFF8B63B6),
          onTap: () => _openScreen(const AwarenessScreen()),
        ),
        _serviceCard(
          icon: Icons.local_hospital_rounded,
          title: 'Find Hospitals',
          subtitle: 'Nearby medical facilities',
          color: const Color(0xFFE18A35),
          onTap: () => _openScreen(const HospitalFinderScreen()),
        ),
      ],
    );
  }

  Widget _serviceCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              Container(
                height: 43,
                width: 43,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 23),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _callCard() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: _isCalling ? null : _call1122,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEEEE),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.call_rounded,
                  color: AppTheme.red,
                  size: 23,
                ),
              ),
              const SizedBox(width: 13),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Call Rescue 1122',
                      style: TextStyle(
                        color: AppTheme.navy,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Speak directly to emergency services',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isCalling)
                const SizedBox(
                  height: 19,
                  width: 19,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppTheme.textMuted,
                  size: 16,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pendingSyncCard(OfflineEmergencyProvider offline) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF2D8AD)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_upload_outlined,
            color: Color(0xFFAD6A16),
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${offline.pendingCount} emergency request(s) awaiting sync',
                  style: const TextStyle(
                    color: Color(0xFF75480F),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Saved on this device. Synchronization will be attempted when internet is available.',
                  style: TextStyle(
                    color: Color(0xFF8B642D),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          if (offline.isSyncing)
            const SizedBox(
              height: 19,
              width: 19,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            IconButton(
              tooltip: 'Retry synchronization',
              onPressed: offline.retrySync,
              icon: const Icon(
                Icons.sync_rounded,
                color: Color(0xFFAD6A16),
              ),
            ),
        ],
      ),
    );
  }

  Widget _safetyNote() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2F8),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: AppTheme.navy,
            size: 22,
          ),
          SizedBox(width: 11),
          Expanded(
            child: Text(
              'In an immediate life-threatening situation, call 1122 directly. Do not wait for an app response.',
              style: TextStyle(
                color: AppTheme.navy,
                height: 1.5,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
