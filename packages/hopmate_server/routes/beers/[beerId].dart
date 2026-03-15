import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/catalog_beer_client.dart';

Future<Response> onRequest(RequestContext context, String beerId) async {
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: 405);
  }

  try {
    final beer = await getBeer(beerId);
    return Response(
      body: jsonEncode(beer),
      headers: {'Content-Type': 'application/json'},
    );
  } on CatalogBeerException catch (e) {
    return Response(statusCode: e.statusCode, body: e.message);
  }
}
