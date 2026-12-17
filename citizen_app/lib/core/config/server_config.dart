class ServerConfig {
  ServerConfig._();

  // Physical Android phone connected to the same Wi-Fi.
  static const String baseUrl = 'http://192.168.1.7:5000/api';

  static const Duration connectTimeout = Duration(seconds: 20);
  static const Duration receiveTimeout = Duration(seconds: 30);

  static const String healthEndpoint = '/health';
}