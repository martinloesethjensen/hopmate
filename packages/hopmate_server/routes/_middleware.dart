import 'dart:async';
import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/catalog_beer_client.dart';
import 'package:hopmate_server/hub.dart';
import 'package:hopmate_server/pb_client.dart';
import 'package:pocketbase/pocketbase.dart';

bool _usageChecked = false;

const _corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, DELETE, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
};

Handler middleware(Handler handler) {
  final inner = handler
      .use(provider<RoomHub>((_) => RoomHub.instance))
      .use(provider<PocketBase>((_) => pbClient));

  return (context) async {
    // Handle CORS preflight
    if (context.request.method == HttpMethod.options) {
      return Response(statusCode: HttpStatus.noContent, headers: _corsHeaders);
    }

    // Authenticate on first request; re-auth if token has expired
    if (!pbClient.authStore.isValid) {
      await authenticatePocketBase();
    }

    // Check catalog.beer usage once per server lifetime (fire-and-forget)
    if (!_usageChecked &&
        Platform.environment['CATALOG_BEER_API_KEY'] != null) {
      _usageChecked = true;
      unawaited(checkUsage());
    }

    final response = await inner(context);
    return response.copyWith(headers: {...response.headers, ..._corsHeaders});
  };
}
