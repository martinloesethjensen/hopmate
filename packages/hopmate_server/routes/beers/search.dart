import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/catalog_beer_client.dart';
import 'package:hopmate_server/search_cache.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: 405);
  }

  final q = context.request.uri.queryParameters['q']?.trim() ?? '';
  if (q.isEmpty) {
    return Response(statusCode: 400, body: 'q is required');
  }

  final countParam = context.request.uri.queryParameters['count'];
  final count = int.tryParse(countParam ?? '') ?? 25;

  final cacheKey = '$q:$count';
  final cached = SearchCache.instance.get(cacheKey);
  if (cached != null) {
    return Response(
      body: jsonEncode(cached),
      headers: {'Content-Type': 'application/json'},
    );
  }

  try {
    final results = await searchBeers(q, count: count);
    SearchCache.instance.set(cacheKey, results);
    return Response(
      body: jsonEncode(results),
      headers: {'Content-Type': 'application/json'},
    );
  } on CatalogBeerException catch (e) {
    return Response(
      statusCode: 502,
      body: 'catalog.beer error: ${e.message}',
    );
  }
}
