import 'dart:async';
import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:dart_frog_web_socket/dart_frog_web_socket.dart';
import 'package:hopmate_server/hub.dart';
import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:pocketbase/pocketbase.dart';

FutureOr<Response> onRequest(RequestContext context, String code) {
  final pb = context.read<PocketBase>();
  final hub = context.read<RoomHub>();

  return webSocketHandler((WebSocketChannel channel, String? protocol) {
    final participantId = context.request.uri.queryParameters['participantId'];

    hub.join(code, channel);
    unawaited(_sendSnapshot(pb, code, channel));

    if (participantId != null) {
      unawaited(
        pb
            .collection('participants')
            .getOne(participantId)
            .then((p) {
              hub.broadcast(
                code,
                WsEvent.roomJoined(
                  participantId: participantId,
                  displayName: p.get<String>('display_name'),
                ),
              );
            })
            .catchError((_) {}),
      );
    }

    channel.stream.listen(
      (message) {
        if (message == 'ping') channel.sink.add('pong');
      },
      onDone: () {
        hub.leave(code, channel);
        if (participantId != null) {
          hub.broadcast(code, WsEvent.roomLeft(participantId: participantId));
        }
      },
      onError: (_) => hub.leave(code, channel),
      cancelOnError: true,
    );
  })(context);
}

Future<void> _sendSnapshot(
  PocketBase pb,
  String code,
  WebSocketChannel channel,
) async {
  try {
    late final RecordModel room;
    try {
      room = await pb.collection('rooms').getFirstListItem('code = "$code"');
    } on ClientException catch (e) {
      if (e.statusCode == 404) return;
      rethrow;
    }
    final roomId = room.id;
    final participants = await pb
        .collection('participants')
        .getFullList(filter: 'room_id = "$roomId"');
    final nominations = await pb
        .collection('nominations')
        .getFullList(filter: 'room_id = "$roomId"');

    channel.sink.add(
      jsonEncode({
        'type': 'snapshot',
        'room': room.toJson(),
        'participants': participants.map((r) => r.toJson()).toList(),
        'nominations': nominations.map((r) => r.toJson()).toList(),
      }),
    );
  } catch (_) {}
}
