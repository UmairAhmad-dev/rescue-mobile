class ApiException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;
  final dynamic details;

  const ApiException({
    required this.message,
    this.code,
    this.statusCode,
    this.details,
  });

  factory ApiException.fromResponse(int? statusCode, dynamic response) {
    if (response is Map<String, dynamic>) {
      final error = response['error'];

      if (error is Map<String, dynamic>) {
        return ApiException(
          message: error['message']?.toString() ?? 'Something went wrong.',
          code: error['code']?.toString(),
          statusCode: statusCode,
          details: error['details'],
        );
      }

      return ApiException(
        message: response['message']?.toString() ?? 'Request failed.',
        statusCode: statusCode,
      );
    }

    return ApiException(
      message: 'Unable to communicate with the server.',
      statusCode: statusCode,
    );
  }

  @override
  String toString() => message;
}
