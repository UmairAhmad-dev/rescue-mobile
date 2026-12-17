
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/api_client.dart';

class OfflineEmergencyProvider extends ChangeNotifier {
  static const String _storageKey = 'pending_emergency_requests';

  final Connectivity _connectivity = Connectivity();

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  List<Map<String, dynamic>> _pendingRequests = [];

  bool _isInitialized = false;
  bool _isSyncing = false;

  String? lastSyncMessage;

  int get pendingCount => _pendingRequests.length;
  bool get isSyncing => _isSyncing;
  bool get hasPendingRequests => _pendingRequests.isNotEmpty;

  List<Map<String, dynamic>> get pendingRequests =>
      List.unmodifiable(_pendingRequests);

  Future<void> initialize() async {
    if (_isInitialized) return;

    _isInitialized = true;

    await _loadPendingRequests();

    _connectivitySubscription =
        _connectivity.onConnectivityChanged.listen((results) {
          if (_hasNetwork(results)) {
            syncPendingRequests();
          }
        });

    final currentConnectivity = await _connectivity.checkConnectivity();

    if (_hasNetwork(currentConnectivity)) {
      syncPendingRequests();
    }

    notifyListeners();
  }

  bool _hasNetwork(List<ConnectivityResult> results) {
    return results.any((result) => result != ConnectivityResult.none);
  }

  Future<void> _loadPendingRequests() async {
    final preferences = await SharedPreferences.getInstance();
    final savedData = preferences.getString(_storageKey);

    if (savedData == null || savedData.isEmpty) return;

    try {
      final decoded = jsonDecode(savedData);

      if (decoded is List) {
        _pendingRequests = decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }

      // If the app was closed before the user answered the call question,
      // retain the emergency and synchronize it as UNKNOWN.
      // UNKNOWN is not eligible for automatic dispatch.
      var changed = false;

      for (final request in _pendingRequests) {
        if (request['callOutcomePending'] == true) {
          final payload = Map<String, dynamic>.from(
            request['payload'] as Map,
          );

          payload['offlineCallStatus'] = 'UNKNOWN';
          request['payload'] = payload;
          request['callOutcomePending'] = false;
          changed = true;
        }
      }

      if (changed) {
        await _savePendingRequests();
      }
    } catch (error) {
      debugPrint('Could not read pending SOS queue: $error');
      _pendingRequests = [];
      await preferences.remove(_storageKey);
    }
  }

  Future<void> _savePendingRequests() async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setString(
      _storageKey,
      jsonEncode(_pendingRequests),
    );
  }

  Future<List<String>> _copyImagesForOffline(
      List<XFile> images,
      ) async {
    if (images.isEmpty) return [];

    final directory = await getApplicationSupportDirectory();
    final imageDirectory = Directory(
      '${directory.path}/pending_emergency_images',
    );

    await imageDirectory.create(recursive: true);

    final savedPaths = <String>[];

    try {
      for (var i = 0; i < images.length; i++) {
        final source = File(images[i].path);

        if (!await source.exists()) {
          throw Exception(
            'A selected emergency photo is no longer available.',
          );
        }

        var extension = '';
        final dotIndex = images[i].path.lastIndexOf('.');

        if (dotIndex != -1) {
          extension = images[i].path.substring(dotIndex);
        }

        if (extension.isEmpty) extension = '.jpg';

        final filename =
            'emergency_${DateTime.now().microsecondsSinceEpoch}_$i$extension';

        final destination = '${imageDirectory.path}/$filename';

        await source.copy(destination);
        savedPaths.add(destination);
      }

      return savedPaths;
    } catch (_) {
      for (final path in savedPaths) {
        try {
          final file = File(path);
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }

      rethrow;
    }
  }

  Future<FormData> _createMultipartData(
      Map<String, dynamic> payload,
      List<String> imagePaths,
      ) async {
    final formData = FormData();

    payload.forEach((key, value) {
      if (key == 'assessment') {
        formData.fields.add(
          MapEntry(key, jsonEncode(value)),
        );
      } else if (value != null) {
        formData.fields.add(
          MapEntry(key, value.toString()),
        );
      }
    });

    for (final imagePath in imagePaths) {
      final file = File(imagePath);

      if (await file.exists()) {
        formData.files.add(
          MapEntry(
            'images',
            await MultipartFile.fromFile(
              imagePath,
              filename: imagePath.split(Platform.pathSeparator).last,
            ),
          ),
        );
      }
    }

    return formData;
  }

  Future<void> enqueueEmergency(
      Map<String, dynamic> payload, {
        List<XFile> images = const [],
      }) async {
    final idempotencyKey = payload['idempotencyKey'];

    if (idempotencyKey == null ||
        idempotencyKey.toString().trim().isEmpty) {
      throw Exception('An emergency idempotency key is required.');
    }

    final alreadyExists = _pendingRequests.any(
          (request) =>
      request['payload']?['idempotencyKey'] == idempotencyKey,
    );

    if (alreadyExists) return;

    final savedImagePaths = await _copyImagesForOffline(images);

    _pendingRequests.add({
      'payload': Map<String, dynamic>.from(payload),
      'imagePaths': savedImagePaths,
      'queuedAt': DateTime.now().toUtc().toIso8601String(),
      'attempts': 0,

      // Wait for the citizen to answer the 1122 call question.
      'callOutcomePending': true,
    });

    try {
      await _savePendingRequests();
    } catch (_) {
      _pendingRequests.removeWhere(
            (request) =>
        request['payload']?['idempotencyKey'] == idempotencyKey,
      );

      for (final path in savedImagePaths) {
        try {
          final file = File(path);
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }

      rethrow;
    }

    lastSyncMessage =
    'Emergency saved on this device. It has not yet reached the server.';

    notifyListeners();
  }

  /// Save the citizen's answer after the 1122 call.
  /// Allowed values: REPORTED, NOT_REPORTED, UNKNOWN.
  Future<void> updateOfflineCallStatus({
    required String idempotencyKey,
    required String status,
  }) async {
    const allowedStatuses = {
      'REPORTED',
      'NOT_REPORTED',
      'UNKNOWN',
    };

    if (!allowedStatuses.contains(status)) {
      throw ArgumentError('Invalid offline call status.');
    }

    final index = _pendingRequests.indexWhere(
          (request) =>
      request['payload']?['idempotencyKey'] == idempotencyKey,
    );

    if (index == -1) return;

    final request = _pendingRequests[index];
    final payload = Map<String, dynamic>.from(
      request['payload'] as Map,
    );

    payload['offlineCallStatus'] = status;
    request['payload'] = payload;
    request['callOutcomePending'] = false;

    await _savePendingRequests();

    lastSyncMessage = switch (status) {
      'REPORTED' => 'You reported the emergency by calling 1122.',
      'NOT_REPORTED' => 'The emergency is marked for follow-up.',
      _ => 'Your 1122 call outcome is marked as unknown.',
    };

    notifyListeners();

    // Sync only after the call outcome has been recorded.
    await syncPendingRequests();
  }

  Future<void> syncPendingRequests() async {
    if (_isSyncing || _pendingRequests.isEmpty) return;

    _isSyncing = true;
    lastSyncMessage = null;
    notifyListeners();

    try {
      final connectivity = await _connectivity.checkConnectivity();

      if (!_hasNetwork(connectivity)) {
        lastSyncMessage = 'Waiting for an internet connection.';
        return;
      }

      while (_pendingRequests.isNotEmpty) {
        final request = _pendingRequests.first;

        // Do not synchronize until the current call outcome is recorded.
        if (request['callOutcomePending'] == true) {
          lastSyncMessage =
          'Waiting for confirmation of the 1122 call outcome.';
          break;
        }

        final payload = Map<String, dynamic>.from(
          request['payload'] as Map,
        );

        final imagePaths = (request['imagePaths'] as List?)
            ?.map((path) => path.toString())
            .toList() ??
            [];

        payload.putIfAbsent(
          'occurredAt',
              () =>
          request['queuedAt'] ??
              DateTime.now().toUtc().toIso8601String(),
        );

        payload.putIfAbsent(
          'offlineCallStatus',
              () => 'UNKNOWN',
        );

        try {
          final requestData = imagePaths.isEmpty
              ? payload
              : await _createMultipartData(payload, imagePaths);

          final response = await ApiClient.instance.post(
            '/emergencies/sync',
            data: requestData,
          );

          if (response is! Map || response['success'] != true) {
            throw Exception(
              'Server did not confirm offline SOS synchronization.',
            );
          }

          // Remove only after the server confirms successful synchronization.
          _pendingRequests.removeAt(0);
          await _savePendingRequests();

          for (final imagePath in imagePaths) {
            try {
              final file = File(imagePath);
              if (await file.exists()) await file.delete();
            } catch (_) {
              // Cleanup failure must not undo successful synchronization.
            }
          }

          lastSyncMessage =
          'An offline emergency was received by the server.';
          notifyListeners();
        } catch (error) {
          request['attempts'] =
              (request['attempts'] as int? ?? 0) + 1;
          request['lastError'] = error.toString();

          await _savePendingRequests();

          lastSyncMessage =
          'A pending emergency could not be synchronized. '
              'It remains saved on this device.';

          debugPrint('Offline SOS sync failed: $error');
          break;
        }
      }
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> retrySync() async {
    await syncPendingRequests();
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}
