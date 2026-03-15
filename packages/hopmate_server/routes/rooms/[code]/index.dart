import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:pocketbase/pocketbase.dart';

Future<Response> onRequest(RequestContext context, String code) async {
  if (context.request.method != HttpMethod.get) {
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

  final roomId = room.id;
  final participants = await pb
      .collection('participants')
      .getFullList(filter: 'room_id = "$roomId"');
  final nominations = await pb
      .collection('nominations')
      .getFullList(filter: 'room_id = "$roomId"');

  return Response.json(
    body: {
      'room': room.toJson(),
      'participants': participants.map((r) => r.toJson()).toList(),
      'nominations': nominations.map((r) => r.toJson()).toList(),
    },
  );
}
