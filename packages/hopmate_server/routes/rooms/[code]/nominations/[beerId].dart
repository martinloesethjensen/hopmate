import 'package:dart_frog/dart_frog.dart';
import 'package:hopmate_server/hub.dart';
import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:pocketbase/pocketbase.dart';

Future<Response> onRequest(
  RequestContext context,
  String code,
  String beerId,
) async {
  if (context.request.method != HttpMethod.delete) {
    return Response(statusCode: 405);
  }

  final pb = context.read<PocketBase>();
  final hub = context.read<RoomHub>();

  late final RecordModel room;
  try {
    room = await pb.collection('rooms').getFirstListItem('code = "$code"');
  } on ClientException catch (e) {
    if (e.statusCode == 404) {
      return Response(statusCode: 404, body: 'Room not found');
    }
    rethrow;
  }
  final roomId = room.id;

  final nominations = await pb.collection('nominations').getList(
    filter: 'room_id = "$roomId" && beer_id = "$beerId"',
    perPage: 1,
  );
  if (nominations.items.isEmpty) {
    return Response(statusCode: 404, body: 'Nomination not found');
  }

  await pb.collection('nominations').delete(nominations.items.first.id);

  hub.broadcast(code, WsEvent.beerRetracted(beerId: beerId));

  return Response(statusCode: 204);
}
