import 'dart:convert';
import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/catalog_beer_client.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  final q = context.request.uri.queryParameters['q']?.trim() ?? '';
  if (q.isEmpty) {
    return Response(statusCode: HttpStatus.badRequest, body: 'q is required');
  }

  try {
    final results = await searchBrewers(q);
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
