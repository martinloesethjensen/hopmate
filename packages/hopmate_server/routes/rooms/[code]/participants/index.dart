import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:pocketbase/pocketbase.dart';

Future<Response> onRequest(RequestContext context, String code) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  final pb = context.read<PocketBase>();

  late final RecordModel room;
  try {
    room = await pb.collection('rooms').getFirstListItem('code = "$code"');
  } on ClientException catch (e) {
    if (e.statusCode == 404) {
      return Response(statusCode: HttpStatus.notFound, body: 'Room not found');
    }
    rethrow;
  }

  final body = await context.request.json() as Map<String, dynamic>;
  final displayName = (body['displayName'] as String?)?.trim();
  if (displayName == null || displayName.isEmpty) {
    return Response(
      statusCode: HttpStatus.badRequest,
      body: 'displayName is required',
    );
  }

  final participant = await pb.collection('participants').create(
    body: {'room_id': room.id, 'display_name': displayName},
  );

  return Response.json(
    statusCode: HttpStatus.created,
    body: {'room': room.toJson(), 'participant': participant.toJson()},
  );
}
