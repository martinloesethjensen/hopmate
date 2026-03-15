import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/hub.dart';
import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:pocketbase/pocketbase.dart';

Future<Response> onRequest(RequestContext context, String code) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  final pb = context.read<PocketBase>();
  final hub = context.read<RoomHub>();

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

  final body = await context.request.json() as Map<String, dynamic>;
  final participantId = body['participantId'] as String?;
  final beerId = body['beerId'] as String?;

  if (participantId == null || beerId == null) {
    return Response(
      statusCode: HttpStatus.badRequest,
      body: 'participantId and beerId are required',
    );
  }

  // Check for duplicate vote
  final existing = await pb
      .collection('votes')
      .getList(
        filter: 'room_id = "$roomId" && participant_id = "$participantId"',
        perPage: 1,
      );
  if (existing.items.isNotEmpty) {
    return Response(
      statusCode: HttpStatus.conflict,
      body: 'Already voted in this room',
    );
  }

  await pb
      .collection('votes')
      .create(
        body: {
          'room_id': roomId,
          'participant_id': participantId,
          'beer_id': beerId,
        },
      );

  // Tally votes for this beer (broadcast count only — no participant identity)
  final tally = await pb
      .collection('votes')
      .getFullList(filter: 'room_id = "$roomId" && beer_id = "$beerId"');

  hub.broadcast(code, WsEvent.voteCast(beerId: beerId, count: tally.length));

  return Response(statusCode: HttpStatus.created);
}
