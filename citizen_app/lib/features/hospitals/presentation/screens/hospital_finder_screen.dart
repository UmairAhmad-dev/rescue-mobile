
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/hospital_provider.dart';
import '../widgets/hospital_card.dart';
import '../widgets/hospital_map.dart';

class HospitalFinderScreen extends StatelessWidget {
  const HospitalFinderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => HospitalProvider(),
      child: const _HospitalFinderView(),
    );
  }
}

class _HospitalFinderView extends StatefulWidget {
  const _HospitalFinderView();

  @override
  State<_HospitalFinderView> createState() =>
      _HospitalFinderViewState();
}

class _HospitalFinderViewState extends State<_HospitalFinderView> {
  final TextEditingController _searchController =
  TextEditingController();

  String? _locationMessage;
  bool _gettingLocation = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadNearbyHospitals();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadNearbyHospitals() async {
    if (_gettingLocation) return;

    setState(() {
      _gettingLocation = true;
      _locationMessage = null;
    });

    final provider = context.read<HospitalProvider>();

    try {
      final serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        if (!mounted) return;

        setState(() {
          _locationMessage =
          'GPS is disabled. Enter a city name to search.';
        });

        if (_searchController.text.trim().isNotEmpty) {
          await provider.fetchHospitals(
            search: _searchController.text,
          );
        } else {
          provider.clearError();
        }
        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;

        setState(() {
          _locationMessage =
          'Location permission unavailable. Enter a city name to search.';
        });

        if (_searchController.text.trim().isNotEmpty) {
          await provider.fetchHospitals(
            search: _searchController.text,
          );
        } else {
          provider.clearError();
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      provider.setLocation(
        position.latitude,
        position.longitude,
      );

      setState(() {
        _locationMessage =
        'Showing hospitals near your current location.';
      });

      await provider.fetchHospitals(
        search: _searchController.text,
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _locationMessage =
        'Could not get GPS location. Enter a city name to search.';
      });

      if (_searchController.text.trim().isNotEmpty) {
        await provider.fetchHospitals(
          search: _searchController.text,
        );
      } else {
        provider.clearError();
      }
    } finally {
      if (mounted) {
        setState(() {
          _gettingLocation = false;
        });
      }
    }
  }

  Future<void> _searchHospitals() async {
    FocusScope.of(context).unfocus();

    await context.read<HospitalProvider>().fetchHospitals(
      search: _searchController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Hospital Finder',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: _loadNearbyHospitals,
            tooltip: 'Refresh nearby hospitals',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Consumer<HospitalProvider>(
        builder: (context, provider, child) {
          final hospitals = provider.filteredHospitals;

          return RefreshIndicator(
            onRefresh: _loadNearbyHospitals,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 25),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const Text(
                  'Find medical help nearby',
                  style: TextStyle(
                    color: AppTheme.navy,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Find nearby hospitals, view their locations and get directions.',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),

                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _searchHospitals(),
                        decoration: InputDecoration(
                          hintText:
                          'Hospital name or city (without GPS)',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppTheme.blue,
                          ),
                          contentPadding:
                          const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    SizedBox(
                      height: 54,
                      width: 54,
                      child: ElevatedButton(
                        onPressed: _searchHospitals,
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: AppTheme.navy,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Icon(
                          Icons.search_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 13),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2F8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.my_location_rounded,
                        color: AppTheme.blue,
                        size: 19,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _locationMessage ??
                              'Getting your current location...',
                          style: const TextStyle(
                            color: AppTheme.navy,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_gettingLocation)
                        const SizedBox(
                          height: 17,
                          width: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      else
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: _loadNearbyHospitals,
                          icon: const Icon(
                            Icons.my_location,
                            color: AppTheme.blue,
                            size: 19,
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Hospital Services',
                        style: TextStyle(
                          color: AppTheme.navy,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    FilterChip(
                      label: const Text('Emergency listed'),
                      selected: provider.emergencyOnly,
                      onSelected: (value) {
                        provider.updateFilters(emergency: value);
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Hospital Map',
                        style: TextStyle(
                          color: AppTheme.navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${hospitals.length} found',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                SizedBox(
                  height: 225,
                  child: HospitalMap(
                    hospitals: hospitals,
                    currentLatitude: provider.currentLatitude,
                    currentLongitude: provider.currentLongitude,
                  ),
                ),

                const SizedBox(height: 22),

                const Text(
                  'Nearby Hospitals',
                  style: TextStyle(
                    color: AppTheme.navy,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),

                if (provider.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 35),
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (provider.errorMessage != null)
                  _errorState(provider)
                else if (hospitals.isEmpty)
                    _emptyState()
                  else
                    ...hospitals.map(
                          (hospital) => HospitalCard(
                        hospital: hospital,
                        currentLatitude: provider.currentLatitude,
                        currentLongitude: provider.currentLongitude,
                      ),
                    ),

                const SizedBox(height: 10),

                const Text(
                  'In an immediate emergency, call Rescue 1122 directly. Hospital details and listed services come from OpenStreetMap and should be confirmed with the hospital.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _errorState(HospitalProvider provider) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 40,
            color: AppTheme.red,
          ),
          const SizedBox(height: 10),
          const Text(
            'Unable to load hospitals',
            style: TextStyle(
              color: AppTheme.navy,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            provider.errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _searchHospitals,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.local_hospital_outlined,
            size: 43,
            color: AppTheme.textMuted,
          ),
          SizedBox(height: 10),
          Text(
            'No hospitals found',
            style: TextStyle(
              color: AppTheme.navy,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Try another hospital name or city, or turn off the emergency filter.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
