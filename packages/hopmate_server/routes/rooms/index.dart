import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/room_code.dart';
import 'package:pocketbase/pocketbase.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  final body = await context.request.json() as Map<String, dynamic>;
  final displayName = (body['displayName'] as String?)?.trim();
  if (displayName == null || displayName.isEmpty) {
    return Response(
      statusCode: HttpStatus.badRequest,
      body: 'displayName is required',
    );
  }

  final pb = context.read<PocketBase>();
  final code = await generateUniqueRoomCode(pb);

  // Create host participant (room_id left empty until room exists)
  final participantRecord = await pb
      .collection('participants')
      .create(
        body: {'display_name': displayName},
      );

  // Create room
  final roomRecord = await pb
      .collection('rooms')
      .create(
        body: {
          'code': code,
          'host_user_id': participantRecord.id,
          'status': 'nominating',
        },
      );

  // Link participant to room
  await pb
      .collection('participants')
      .update(
        participantRecord.id,
        body: {'room_id': roomRecord.id},
      );

  final participantJson = participantRecord.toJson()
    ..['room_id'] = roomRecord.id;

  return Response.json(
    statusCode: HttpStatus.created,
    body: {'room': roomRecord.toJson(), 'participant': participantJson},
  );
}
