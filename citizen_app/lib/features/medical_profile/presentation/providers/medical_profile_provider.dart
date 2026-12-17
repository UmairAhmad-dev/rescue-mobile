import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';

class MedicalProfileProvider extends ChangeNotifier {
  Map<String, dynamic>? profile;

  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;

  Future<bool> fetchProfile() async {
    if (isLoading) return false;

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiClient.instance.get(
        '/citizens/medical-profile',
      );

      if (response is! Map || !response.containsKey('data')) {
        throw Exception('Invalid medical profile response.');
      }

      final data = response['data'];

      if (data == null) {
        profile = null;
      } else if (data is Map) {
        profile = Map<String, dynamic>.from(data);
      } else {
        throw Exception('Invalid medical profile data.');
      }

      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (error) {
      errorMessage = 'Unable to load medical profile. Please try again.';
      debugPrint('Medical profile fetch error: $error');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveProfile({
    required String? bloodGroup,
    required List<String> conditions,
    required List<String> allergies,
    required List<String> medications,
    required String medicalNotes,
  }) async {
    if (isSaving) return false;

    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiClient.instance.put(
        '/citizens/medical-profile',
        data: {
          'bloodGroup': bloodGroup,
          'conditions': conditions,
          'allergies': allergies,
          'medications': medications,
          'medicalNotes': medicalNotes.trim(),
        },
      );

      if (response is! Map || response['data'] is! Map) {
        throw Exception('Invalid response while saving medical profile.');
      }

      profile = Map<String, dynamic>.from(response['data'] as Map);

      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (error) {
      errorMessage = 'Unable to save medical profile. Please try again.';
      debugPrint('Medical profile save error: $error');
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteProfile() async {
    if (isSaving) return false;

    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      await ApiClient.instance.delete('/citizens/medical-profile');

      profile = null;

      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (error) {
      errorMessage = 'Unable to delete medical profile. Please try again.';
      debugPrint('Medical profile delete error: $error');
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  void clear() {
    profile = null;
    isLoading = false;
    isSaving = false;
    errorMessage = null;

    notifyListeners();
  }
}