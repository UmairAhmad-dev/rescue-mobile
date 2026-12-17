
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/models/hospital_model.dart';
import 'hospital_card.dart';

class HospitalMap extends StatelessWidget {
  final List<HospitalModel> hospitals;
  final double? currentLatitude;
  final double? currentLongitude;

  const HospitalMap({
    super.key,
    required this.hospitals,
    this.currentLatitude,
    this.currentLongitude,
  });

  void _showHospitalDetails(
      BuildContext context,
      HospitalModel hospital,
      ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 5,
                    width: 42,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Hospital Details',
                          style: TextStyle(
                            color: AppTheme.navy,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  HospitalCard(
                    hospital: hospital,
                    currentLatitude: currentLatitude,
                    currentLongitude: currentLongitude,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasCurrentLocation =
        currentLatitude != null && currentLongitude != null;

    if (!hasCurrentLocation && hospitals.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.border),
        ),
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Search for a city or allow GPS to display the map.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
              ),
            ),
          ),
        ),
      );
    }

    final center = hasCurrentLocation
        ? LatLng(currentLatitude!, currentLongitude!)
        : LatLng(
      hospitals.first.latitude,
      hospitals.first.longitude,
    );

    final markers = <Marker>[
      if (hasCurrentLocation)
        Marker(
          point: center,
          width: 45,
          height: 45,
          child: const Tooltip(
            message: 'Your current location',
            child: Icon(
              Icons.my_location,
              color: AppTheme.blue,
              size: 32,
            ),
          ),
        ),
      ...hospitals.map(
            (hospital) => Marker(
          point: LatLng(
            hospital.latitude,
            hospital.longitude,
          ),
          width: 48,
          height: 48,
          child: GestureDetector(
            onTap: () => _showHospitalDetails(context, hospital),
            child: const Tooltip(
              message: 'Tap to view hospital details',
              child: Icon(
                Icons.location_on,
                color: AppTheme.red,
                size: 42,
              ),
            ),
          ),
        ),
      ),
    ];

    final mapKey = ValueKey(
      '${center.latitude}_${center.longitude}_${hospitals.length}',
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: FlutterMap(
        key: mapKey,
        options: MapOptions(
          initialCenter: center,
          initialZoom: 12,
          minZoom: 5,
          maxZoom: 18,
        ),
        children: [
          TileLayer(
            urlTemplate:
            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.rescue1122.citizen_app',
          ),
          MarkerLayer(markers: markers),
          RichAttributionWidget(
            attributions: [
              TextSourceAttribution(
                'OpenStreetMap contributors',
                onTap: () {},
              ),
            ],
          ),
        ],
      ),
    );
  }
}
