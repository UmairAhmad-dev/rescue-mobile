import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';

class EmergencyContactsProvider extends ChangeNotifier {
  List<Map<String, dynamic>> contacts = [];

  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;

  Future<bool> fetchContacts() async {
    if (isLoading) return false;

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiClient.instance.get('/emergency-contacts');

      if (response is! Map || response['data'] == null) {
        throw Exception('Invalid emergency contacts response.');
      }

      final data = response['data'];
      final dynamic items = data is List
          ? data
          : data is Map
          ? data['contacts']
          : null;

      if (items is! List) {
        throw Exception('Emergency contacts list was not returned.');
      }

      contacts = items
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (error) {
      errorMessage = error.toString();
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addContact({
    required String name,
    required String phone,
    required String relationship,
    required bool isPrimary,
  }) async {
    if (isSaving) return false;

    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      await ApiClient.instance.post(
        '/emergency-contacts',
        data: {
          'name': name.trim(),
          'phone': phone.trim(),
          'relationship': relationship.trim(),
          'isPrimary': isPrimary,
        },
      );

      await _refreshAfterMutation();
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (error) {
      errorMessage = error.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> updateContact({
    required String id,
    required String name,
    required String phone,
    required String relationship,
    required bool isPrimary,
  }) async {
    if (isSaving) return false;

    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      await ApiClient.instance.put(
        '/emergency-contacts/$id',
        data: {
          'name': name.trim(),
          'phone': phone.trim(),
          'relationship': relationship.trim(),
          'isPrimary': isPrimary,
        },
      );

      await _refreshAfterMutation();
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (error) {
      errorMessage = error.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteContact(String id) async {
    if (isSaving) return false;

    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      await ApiClient.instance.delete('/emergency-contacts/$id');

      contacts.removeWhere(
            (contact) => contact['id']?.toString() == id,
      );

      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (error) {
      errorMessage = error.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> _refreshAfterMutation() async {
    try {
      final response = await ApiClient.instance.get('/emergency-contacts');

      if (response is Map && response['data'] != null) {
        final data = response['data'];
        final dynamic items = data is List
            ? data
            : data is Map
            ? data['contacts']
            : null;

        if (items is List) {
          contacts = items
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
      }
    } catch (_) {
      // The save operation already succeeded.
      // Keep the current list if refreshing fails.
    }
  }
}