
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http_parser/http_parser.dart';

import '../../../../core/network/api_client.dart';

class CitizenProfileProvider extends ChangeNotifier {
  final ImagePicker _imagePicker = ImagePicker();

  Map<String, dynamic>? profile;

  bool isLoading = false;
  bool isSaving = false;
  bool isUploadingImage = false;
  bool isRemovingImage = false;

  String? errorMessage;

  Future<bool> fetchProfile() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response =
      await ApiClient.instance.get('/citizens/profile');

      final data = response['data'];

      if (data is Map) {
        profile = Map<String, dynamic>.from(data);
      } else {
        throw Exception('Invalid profile response from server.');
      }

      return true;
    } catch (error) {
      errorMessage = _readError(error);
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateProfile({
    required String fullName,
    required String address,
    required String emergencyContactNumber,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final data = <String, dynamic>{
        'fullName': fullName.trim(),
        'address': address.trim(),
      };

      if (emergencyContactNumber.trim().isNotEmpty) {
        data['emergencyContactNumber'] =
            emergencyContactNumber.trim();
      }

      final response = await ApiClient.instance.put(
        '/citizens/profile',
        data: data,
      );

      final result = response['data'];

      if (result is Map) {
        profile = Map<String, dynamic>.from(result);
      } else {
        await _reloadProfile();
      }

      return true;
    } catch (error) {
      errorMessage = _readError(error);
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> pickAndUploadProfileImage() async {
    errorMessage = null;

    if (isUploadingImage || isRemovingImage) return false;

    try {
      final XFile? selectedImage = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
        maxHeight: 1200,
      );

      if (selectedImage == null) return false;

      final extension =
      selectedImage.name.split('.').last.toLowerCase();

      final mimeSubtype = switch (extension) {
        'jpg' || 'jpeg' => 'jpeg',
        'png' => 'png',
        'webp' => 'webp',
        _ => null,
      };

      if (mimeSubtype == null) {
        errorMessage = 'Please select a JPEG, PNG or WebP image.';
        notifyListeners();
        return false;
      }

      isUploadingImage = true;
      notifyListeners();

      final multipartFile = await MultipartFile.fromFile(
        selectedImage.path,
        filename: selectedImage.name,
        contentType: MediaType('image', mimeSubtype),
      );

      final formData = FormData.fromMap({
        'avatar': multipartFile,
      });

      final response = await ApiClient.instance.post(
        '/citizens/profile/image',
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
        ),
      );

      final result = response['data'];

      if (result is Map) {
        profile = Map<String, dynamic>.from(result);
      } else {
        await _reloadProfile();
      }

      return true;
    } catch (error) {
      errorMessage = _readError(error);
      return false;
    } finally {
      isUploadingImage = false;
      notifyListeners();
    }
  }

  Future<bool> removeProfileImage() async {
    if (isUploadingImage || isRemovingImage) return false;

    isRemovingImage = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiClient.instance.delete(
        '/citizens/profile/image',
      );

      final result = response['data'];

      if (result is Map) {
        profile = Map<String, dynamic>.from(result);
      } else {
        await _reloadProfile();
      }

      return true;
    } catch (error) {
      errorMessage = _readError(error);
      return false;
    } finally {
      isRemovingImage = false;
      notifyListeners();
    }
  }

  Future<void> _reloadProfile() async {
    try {
      final response =
      await ApiClient.instance.get('/citizens/profile');

      final data = response['data'];

      if (data is Map) {
        profile = Map<String, dynamic>.from(data);
      }
    } catch (error) {
      errorMessage = _readError(error);
    }
  }

  String _readError(Object error) {
    if (error is DioException) {
      final responseData = error.response?.data;

      if (responseData is Map) {
        final errorObject = responseData['error'];

        if (errorObject is Map &&
            errorObject['message'] != null) {
          return errorObject['message'].toString();
        }

        if (responseData['message'] != null) {
          return responseData['message'].toString();
        }
      }

      return error.message ?? 'A network error occurred.';
    }

    return error.toString().replaceFirst('Exception: ', '');
  }
}
