import 'dart:io';

import 'package:dotenv/dotenv.dart';

final _dotenv = DotEnv(includePlatformEnvironment: true)
  ..load(File('.env').existsSync() ? ['.env'] : []);

String env(String key) {
  final value = _dotenv[key];
  if (value == null || value.isEmpty) {
    throw Exception('Missing required environment variable: $key');
  }
  return value;
}
