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

  await pb.collection('rooms').update(roomId, body: {'status': 'closed'});

  // Find winner: most votes, first by beerId if tie
  final votes = await pb
      .collection('votes')
      .getFullList(filter: 'room_id = "$roomId"');

  if (votes.isEmpty) {
    return Response(
      statusCode: HttpStatus.unprocessableEntity,
      body: 'No votes cast',
    );
  }

  // Tally in Dart
  final tally = <String, int>{};
  for (final v in votes) {
    final beerId = v.toJson()['beer_id'] as String;
    tally[beerId] = (tally[beerId] ?? 0) + 1;
  }
  final winnerBeerId = tally.entries
      .reduce((a, b) => a.value >= b.value ? a : b)
      .key;

  late final String winnerBeerName;
  try {
    final nomination = await pb
        .collection('nominations')
        .getFirstListItem('room_id = "$roomId" && beer_id = "$winnerBeerId"');
    winnerBeerName = nomination.get<String>('beer_name');
  } on ClientException {
    winnerBeerName = 'Unknown Beer';
  }

  hub.broadcast(
    code,
    WsEvent.votingClosed(
      winnerBeerId: winnerBeerId,
      winnerBeerName: winnerBeerName,
    ),
  );

  return Response.json(
    body: {'winnerBeerId': winnerBeerId, 'winnerBeerName': winnerBeerName},
  );
}
