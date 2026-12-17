
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../data/models/hospital_model.dart';

class HospitalProvider extends ChangeNotifier {
  static const String endpoint = '/hospital-finder';

  List<HospitalModel> _hospitals = [];

  bool isLoading = false;
  String? errorMessage;

  double? currentLatitude;
  double? currentLongitude;

  String searchQuery = '';
  bool emergencyOnly = false;

  List<HospitalModel> get hospitals => _hospitals;

  List<HospitalModel> get filteredHospitals {
    if (!emergencyOnly) return _hospitals;

    return _hospitals
        .where((hospital) => hospital.hasEmergency)
        .toList();
  }

  void setLocation(double latitude, double longitude) {
    currentLatitude = latitude;
    currentLongitude = longitude;
    notifyListeners();
  }

  Future<void> fetchHospitals({String? search}) async {
    if (search != null) {
      searchQuery = search.trim();
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final queryParameters = <String, dynamic>{
        'radius': 20000,
        'limit': 30,
      };

      if (currentLatitude != null && currentLongitude != null) {
        queryParameters['lat'] = currentLatitude;
        queryParameters['lon'] = currentLongitude;

        if (searchQuery.isNotEmpty) {
          queryParameters['q'] = searchQuery;
        }
      } else {
        if (searchQuery.isEmpty) {
          throw Exception(
            'Enable GPS or enter a city name to find hospitals.',
          );
        }

        // Without GPS, the search text is treated as a city.
        queryParameters['city'] = searchQuery;
      }

      final response = await ApiClient.instance.get(
        endpoint,
        queryParameters: queryParameters,
      );

      dynamic data = response;

      if (data is Map && data['data'] != null) {
        data = data['data'];
      }

      if (data is Map && data['hospitals'] is List) {
        final hospitalList = data['hospitals'] as List;

        _hospitals = hospitalList
            .whereType<Map>()
            .map(
              (item) => HospitalModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
            .where(
              (hospital) =>
          hospital.latitude != 0 &&
              hospital.longitude != 0,
        )
            .toList();
      } else {
        _hospitals = [];
      }
    } on ApiException catch (error) {
      errorMessage = error.message;
    } catch (error) {
      errorMessage = error.toString().startsWith('Exception:')
          ? error.toString().replaceFirst('Exception: ', '')
          : 'Unable to load hospitals. Please try again.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void updateFilters({bool? emergency}) {
    if (emergency != null) {
      emergencyOnly = emergency;
    }

    notifyListeners();
  }

  void clearFilters() {
    emergencyOnly = false;
    notifyListeners();
  }

  void clearError() {
    errorMessage = null;
    notifyListeners();
  }
}
