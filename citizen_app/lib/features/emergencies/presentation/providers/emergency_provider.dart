
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import 'offline_emergency_provider.dart';

class EmergencyProvider extends ChangeNotifier {
  EmergencyProvider({required this.offlineQueue});

  final OfflineEmergencyProvider offlineQueue;

  bool isSubmitting = false;
  bool wasQueuedOffline = false;

  String? errorMessage;
  Map<String, dynamic>? submittedEmergency;

  // Create multipart request when images are attached.
  Future<FormData> _createMultipartData(
      Map<String, dynamic> payload,
      List<XFile> images,
      ) async {
    final formData = FormData();

    payload.forEach((key, value) {
      if (value == null) return;

      if (key == 'assessment') {
        formData.fields.add(
          MapEntry(key, jsonEncode(value)),
        );
      } else if (value is bool) {
        formData.fields.add(
          MapEntry(key, value ? 'true' : 'false'),
        );
      } else {
        formData.fields.add(
          MapEntry(key, value.toString()),
        );
      }
    });

    for (final image in images) {
      formData.files.add(
        MapEntry(
          'images',
          await MultipartFile.fromFile(
            image.path,
            filename: image.name,
          ),
        ),
      );
    }

    return formData;
  }

  Future<bool> submitEmergency({
    required String type,
    required String reportingType,
    required double latitude,
    required double longitude,
    double? accuracy,
    String? address,
    String? description,
    int affectedCount = 1,
    String? patientName,
    int? patientAge,
    String? patientNotes,
    required Map<String, dynamic> assessment,
    required bool medicalInfoConsent,
    required String idempotencyKey,
    List<XFile> images = const [],
  }) async {
    if (isSubmitting) return false;

    // Normalize reporting type.
    final normalizedReportingType =
    reportingType.trim().toUpperCase();

    if (!['SELF', 'SOMEONE_ELSE'].contains(normalizedReportingType)) {
      errorMessage = 'Invalid emergency reporting type.';
      notifyListeners();
      return false;
    }

    isSubmitting = true;
    errorMessage = null;
    submittedEmergency = null;
    wasQueuedOffline = false;
    notifyListeners();

    final occurredAt = DateTime.now().toUtc().toIso8601String();

    final isSelf = normalizedReportingType == 'SELF';

    // SELF: Include the citizen's saved medical profile.
    // SOMEONE_ELSE: Do not share the logged-in citizen's profile.
    final bool finalConsent = isSelf;

    // Provider debugging.
    debugPrint('========== PROVIDER SOS DEBUG ==========');
    debugPrint('Reporting Type: $normalizedReportingType');
    debugPrint('Received Consent Parameter: $medicalInfoConsent');
    debugPrint('Is Self: $isSelf');
    debugPrint('Final Consent: $finalConsent');
    debugPrint('Images Count: ${images.length}');
    debugPrint('=========================================');

    // Prepare SOS payload.
    final payload = <String, dynamic>{
      'type': type,
      'reportingType': normalizedReportingType,
      'latitude': latitude,
      'longitude': longitude,
      'affectedCount': affectedCount,
      'assessment': assessment,
      'medicalInfoConsent': finalConsent,
      'idempotencyKey': idempotencyKey,
    };

    if (accuracy != null) {
      payload['accuracy'] = accuracy;
    }

    if (address != null && address.trim().isNotEmpty) {
      payload['address'] = address.trim();
    }

    if (description != null && description.trim().isNotEmpty) {
      payload['description'] = description.trim();
    }

    // Patient details are only required for someone else's emergency.
    if (!isSelf) {
      if (patientName != null && patientName.trim().isNotEmpty) {
        payload['patientName'] = patientName.trim();
      }

      if (patientAge != null) {
        payload['patientAge'] = patientAge;
      }

      if (patientNotes != null && patientNotes.trim().isNotEmpty) {
        payload['patientNotes'] = patientNotes.trim();
      }
    }

    // Payload for offline emergency storage.
    final offlinePayload = <String, dynamic>{
      ...payload,
      'occurredAt': occurredAt,
      'offlineCallStatus': 'UNKNOWN',
    };

    // Save emergency locally if the server is unavailable.
    Future<bool> saveOffline() async {
      try {
        await offlineQueue.enqueueEmergency(
          offlinePayload,
          images: images,
        );

        wasQueuedOffline = true;

        debugPrint('SOS saved successfully for offline submission.');

        return true;
      } catch (error) {
        errorMessage =
        'Could not save the emergency on this device. '
            'Please call 1122 directly and try again.';

        debugPrint('Offline SOS save failed: $error');

        return false;
      }
    }

    try {
      // JSON request without images.
      // Multipart request when images are attached.
      final requestData = images.isEmpty
          ? payload
          : await _createMultipartData(payload, images);

      // Final request debugging.
      debugPrint('========== SOS REQUEST DEBUG ==========');
      debugPrint('Reporting Type: $normalizedReportingType');
      debugPrint('Medical Consent: ${payload['medicalInfoConsent']}');
      debugPrint(
        'Consent Type: ${payload['medicalInfoConsent'].runtimeType}',
      );
      debugPrint('Multipart Request: ${images.isNotEmpty}');
      debugPrint('Complete Payload: ${jsonEncode(payload)}');
      debugPrint('========================================');

      // Send request to backend.
      final response = await ApiClient.instance.post(
        '/emergencies',
        data: requestData,
      );

      if (response is! Map || response['success'] != true) {
        throw const ApiException(
          message: 'The server did not confirm your emergency request.',
        );
      }

      final data = response['data'];

      if (data is! Map) {
        throw const ApiException(
          message: 'The server returned an invalid emergency response.',
        );
      }

      submittedEmergency = Map<String, dynamic>.from(data);

      debugPrint('========== SOS SUCCESS DEBUG ==========');
      debugPrint('SOS submitted successfully.');
      debugPrint('Medical Consent Sent: $finalConsent');
      debugPrint('Server Response: ${jsonEncode(data)}');
      debugPrint('========================================');

      return true;
    } on ApiException catch (error) {
      final statusCode = error.statusCode;

      final isTemporaryFailure = statusCode == null ||
          statusCode == 0 ||
          statusCode == 408 ||
          statusCode == 429 ||
          statusCode >= 500;

      if (isTemporaryFailure) {
        return await saveOffline();
      }

      errorMessage = error.message;

      debugPrint('SOS API error: ${error.message}');

      return false;
    } catch (error) {
      debugPrint('Online SOS submission failed: $error');

      return await saveOffline();
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }

  void clear() {
    errorMessage = null;
    submittedEmergency = null;
    wasQueuedOffline = false;
    isSubmitting = false;
    notifyListeners();
  }
}
