import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/catalog_beer_client.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: 405);
  }

  final q = context.request.uri.queryParameters['q']?.trim() ?? '';
  if (q.isEmpty) {
    return Response(statusCode: 400, body: 'q is required');
  }

  try {
    final results = await searchBrewers(q);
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
