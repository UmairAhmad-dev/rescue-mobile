import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/session_store.dart';

class AuthProvider extends ChangeNotifier {
  bool isLoading = true;
  bool isAuthenticated = false;
  String? errorMessage;
  Map<String, dynamic>? user;

  Future<void> bootstrap() async {
    isLoading = true;
    notifyListeners();

    try {
      final token = await SessionStore.getToken();

      if (token == null || token.isEmpty) {
        isAuthenticated = false;
      } else {
        final response = await ApiClient.instance.get('/citizens/profile');

        if (response is Map && response['success'] == true) {
          isAuthenticated = true;
          user = response['data'] is Map
              ? Map<String, dynamic>.from(response['data'])
              : null;
        } else {
          await SessionStore.clear();
          isAuthenticated = false;
        }
      }
    } catch (_) {
      await SessionStore.clear();
      isAuthenticated = false;
    }

    isLoading = false;
    notifyListeners();
  }

  Future<bool> login({
    required String identifier,
    required String password,
    required bool rememberMe,
  }) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();

    try {
      final response = await ApiClient.instance.post(
        '/auth/login',
        data: {'identifier': identifier.trim(), 'password': password},
      );

      if (response is! Map ||
          response['success'] != true ||
          response['data'] is! Map) {
        throw Exception('Unexpected login response.');
      }

      final data = Map<String, dynamic>.from(response['data']);
      final token = data['token']?.toString();

      if (token == null || token.isEmpty) {
        throw Exception('The server did not return an access token.');
      }

      await SessionStore.saveToken(token, rememberMe: rememberMe);

      user = data['user'] is Map
          ? Map<String, dynamic>.from(data['user'])
          : null;

      isAuthenticated = true;
      isLoading = false;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString();
      isAuthenticated = false;
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String fullName,
    required String address,
    required String email,
    required String phone,
    required String password,
  }) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();

    try {
      final response = await ApiClient.instance.post(
        '/auth/register',
        data: {
          'fullName': fullName.trim(),
          'address': address.trim(),
          'email': email.trim(),
          'phone': phone.trim(),
          'password': password,
        },
      );

      if (response is! Map ||
          response['success'] != true ||
          response['data'] is! Map) {
        throw Exception('Unexpected registration response.');
      }

      final data = Map<String, dynamic>.from(response['data']);
      final token = data['token']?.toString();

      if (token == null || token.isEmpty) {
        throw Exception('The server did not return an access token.');
      }

      await SessionStore.saveToken(token, rememberMe: true);

      user = data['user'] is Map
          ? Map<String, dynamic>.from(data['user'])
          : null;

      isAuthenticated = true;
      isLoading = false;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString();
      isAuthenticated = false;
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await SessionStore.clear();
    user = null;
    errorMessage = null;
    isAuthenticated = false;
    notifyListeners();
  }
}
