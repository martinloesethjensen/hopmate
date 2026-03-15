import 'dart:convert';

import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class RoomHub {
  RoomHub._();
  static final instance = RoomHub._();

  final _rooms = <String, Set<WebSocketChannel>>{};

  void join(String code, WebSocketChannel channel) =>
      _rooms.putIfAbsent(code, () => {}).add(channel);

  void leave(String code, WebSocketChannel channel) {
    _rooms[code]?.remove(channel);
    if (_rooms[code]?.isEmpty ?? false) _rooms.remove(code);
  }

  void broadcast(String code, WsEvent event) {
    final clients = _rooms[code];
    if (clients == null || clients.isEmpty) return;
    final message = jsonEncode(event.toJson());
    for (final channel in List<WebSocketChannel>.from(clients)) {
      try {
        channel.sink.add(message);
      } catch (_) {}
    }
  }
}
