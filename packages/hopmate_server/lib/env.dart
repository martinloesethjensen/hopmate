import 'dart:io';

String env(String key) {
  final value = Platform.environment[key];
  if (value == null || value.isEmpty) {
    throw Exception('Missing required environment variable: $key');
  }
  return value;
}
