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
  final beerId = body['beerId'] as String?;
  if (beerId == null || beerId.isEmpty) {
    return Response(
      statusCode: HttpStatus.badRequest,
      body: 'beerId is required',
    );
  }

  // Check for duplicate nomination
  final existing = await pb
      .collection('nominations')
      .getList(
        filter: 'room_id = "$roomId" && beer_id = "$beerId"',
        perPage: 1,
      );
  if (existing.items.isNotEmpty) {
    return Response(
      statusCode: HttpStatus.conflict,
      body: 'Beer already nominated in this room',
    );
  }

  final record = await pb
      .collection('nominations')
      .create(
        body: {
          'room_id': roomId,
          'nominated_by': body['nominatedBy'],
          'beer_id': beerId,
          'beer_name': body['beerName'],
          'beer_style': body['beerStyle'],
          'abv': body['abv'],
          'ibu': body['ibu'],
          'brewer_name': body['brewerName'],
        },
      );

  hub.broadcast(
    code,
    WsEvent.beerNominated(nomination: Nomination.fromJson(record.toJson())),
  );

  return Response.json(statusCode: HttpStatus.created, body: record.toJson());
}
