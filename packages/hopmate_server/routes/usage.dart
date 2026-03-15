import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/catalog_beer_client.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  await checkUsage();
  return Response(body: 'ok');
}
