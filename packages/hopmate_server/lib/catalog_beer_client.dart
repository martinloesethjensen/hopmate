import 'dart:convert';
import 'dart:io';

import 'package:hopmate_server/env.dart';
import 'package:http/http.dart' as http;

const _baseUrl = 'https://api.catalog.beer';

http.Client _httpClient = http.Client();

String? _cachedAuthHeader;

/// Returns Basic Auth header value for catalog.beer
/// (API key as username, no password).
String _authHeader() => _cachedAuthHeader ??=
    'Basic ${base64Encode(utf8.encode('${env('CATALOG_BEER_API_KEY')}:'))}';

/// Normalises a catalog.beer beer object to the HopMate shape.
Map<String, dynamic> normaliseBeer(Map<String, dynamic> raw) {
  final brewer = raw['brewer'] as Map<String, dynamic>?;
  return {
    'beerId': raw['id'],
    'name': raw['name'],
    'style': raw['style'],
    'abv': (raw['abv'] as num?)?.toDouble(),
    'ibu': (raw['ibu'] as num?)?.toInt(),
    'description': raw['description'],
    'brewerName': brewer?['name'],
    'brewerId': brewer?['id'],
  };
}

Future<List<Map<String, dynamic>>> searchBeers(
  String query, {
  int count = 25,
}) async {
  final uri = Uri.parse(
    '$_baseUrl/beer/search',
  ).replace(queryParameters: {'q': query, 'count': '$count'});
  final response = await _httpClient.get(
    uri,
    headers: {HttpHeaders.authorizationHeader: _authHeader()},
  );
  if (response.statusCode != 200) {
    throw CatalogBeerException(response.statusCode, response.body);
  }
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  final items = (data['data'] as List?)?.cast<Map<String, dynamic>>() ?? [];
  return items.map(normaliseBeer).toList();
}

Future<Map<String, dynamic>> getBeer(String beerId) async {
  final uri = Uri.parse('$_baseUrl/beer/$beerId');
  final response = await _httpClient.get(
    uri,
    headers: {HttpHeaders.authorizationHeader: _authHeader()},
  );
  if (response.statusCode == 404) {
    throw CatalogBeerException(404, 'Beer not found');
  }
  if (response.statusCode != 200) {
    throw CatalogBeerException(response.statusCode, response.body);
  }
  return normaliseBeer(jsonDecode(response.body) as Map<String, dynamic>);
}

Map<String, dynamic> normaliseBrewer(Map<String, dynamic> raw) {
  return {
    'brewerId': raw['id'],
    'name': raw['name'],
    'city': raw['city'],
    'country': raw['country'],
  };
}

Future<List<Map<String, dynamic>>> searchBrewers(String query) async {
  final uri = Uri.parse(
    '$_baseUrl/brewer/search',
  ).replace(queryParameters: {'q': query});
  final response = await _httpClient.get(
    uri,
    headers: {HttpHeaders.authorizationHeader: _authHeader()},
  );
  if (response.statusCode != 200) {
    throw CatalogBeerException(response.statusCode, response.body);
  }
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  final items = (data['data'] as List?)?.cast<Map<String, dynamic>>() ?? [];
  return items.map(normaliseBrewer).toList();
}

Future<List<Map<String, dynamic>>> getBrewerBeers(String brewerId) async {
  final uri = Uri.parse('$_baseUrl/brewer/$brewerId/beer');
  final response = await _httpClient.get(
    uri,
    headers: {HttpHeaders.authorizationHeader: _authHeader()},
  );
  if (response.statusCode == 404) {
    throw CatalogBeerException(404, 'Brewer not found');
  }
  if (response.statusCode != 200) {
    throw CatalogBeerException(response.statusCode, response.body);
  }
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  final items = (data['data'] as List?)?.cast<Map<String, dynamic>>() ?? [];
  return items.map(normaliseBeer).toList();
}

/// Checks usage and logs a warning if above 800 requests this month.
Future<void> checkUsage() async {
  try {
    final uri = Uri.parse('$_baseUrl/usage/my-usage');
    final response = await _httpClient.get(
      uri,
      headers: {HttpHeaders.authorizationHeader: _authHeader()},
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final count = (data['count'] as num?)?.toInt() ?? 0;
      if (count > 800) {
        // ignore: avoid_print
        print('[catalog.beer] WARNING: usage this month is $count / 1000');
      }
    }
  } catch (_) {}
}

class CatalogBeerException implements Exception {
  CatalogBeerException(this.statusCode, this.message);
  final int statusCode;
  final String message;
  @override
  String toString() => 'CatalogBeerException($statusCode): $message';
}
