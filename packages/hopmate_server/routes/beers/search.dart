import 'dart:convert';
import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/catalog_beer_client.dart';
import 'package:hopmate_server/search_cache.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  final q = context.request.uri.queryParameters['q']?.trim() ?? '';
  if (q.isEmpty) {
    return Response(statusCode: HttpStatus.badRequest, body: 'q is required');
  }

  final countParam = context.request.uri.queryParameters['count'];
  final count = int.tryParse(countParam ?? '') ?? 25;

  final cacheKey = '$q:$count';
  final cached = SearchCache.instance.get(cacheKey);

  if (cached != null && cached.isNotEmpty) {
    return Response(
      body: jsonEncode(cached),
      headers: {HttpHeaders.contentTypeHeader: ContentType.json.mimeType},
    );
  }

  try {
    final results = await searchBeers(q, count: count);
    SearchCache.instance.set(cacheKey, results);
    return Response(
      body: jsonEncode(results),
      headers: {HttpHeaders.contentTypeHeader: ContentType.json.mimeType},
    );
  } on CatalogBeerException catch (e) {
    return Response(
      statusCode: HttpStatus.badGateway,
      body: 'catalog.beer error: ${e.message}',
    );
  }
}
