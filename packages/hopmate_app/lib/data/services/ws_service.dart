import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

// ── Abstract interface ────────────────────────────────────────────────────────

abstract class WsService {
  Stream<WsEvent> get events;

  /// Fires each time the service successfully re-establishes a dropped
  /// connection (not on the initial connect).
  Stream<void> get reconnects;

  Future<void> connect(String roomCode, {String? participantId});
  Future<void> disconnect();
}

// ── Fake implementation ───────────────────────────────────────────────────────

class FakeWsService implements WsService {
  @override
  Stream<WsEvent> get events => const Stream.empty();

  @override
  Stream<void> get reconnects => const Stream.empty();

  @override
  Future<void> connect(String roomCode, {String? participantId}) async {}

  @override
  Future<void> disconnect() async {}
}

// ── Real implementation ───────────────────────────────────────────────────────

class WsServiceImpl implements WsService {
  final String _baseUrl;

  WsServiceImpl(this._baseUrl);

  String? _roomCode;
  String? _participantId;
  WebSocketChannel? _channel;

  final _eventController = StreamController<WsEvent>.broadcast();
  final _reconnectController = StreamController<void>.broadcast();

  Timer? _pingTimer;
  Timer? _pongTimer;
  Timer? _reconnectTimer;

  int _reconnectAttempts = 0;
  bool _pongReceived = false;
  bool _disposed = false;
  bool _isInitialConnect = true;

  String get _wsBaseUrl => _baseUrl
      .replaceFirst('https://', 'wss://')
      .replaceFirst('http://', 'ws://');

  @override
  Stream<WsEvent> get events => _eventController.stream;

  @override
  Stream<void> get reconnects => _reconnectController.stream;

  @override
  Future<void> connect(String roomCode, {String? participantId}) async {
    _roomCode = roomCode;
    _participantId = participantId;
    _reconnectAttempts = 0;
    _isInitialConnect = true;
    await _doConnect();
  }

  Future<void> _doConnect() async {
    if (_disposed) return;

    _pingTimer?.cancel();
    _pongTimer?.cancel();
    _reconnectTimer?.cancel();

    try {
      final params = <String, String>{};
      if (_participantId != null) params['participantId'] = _participantId!;

      final uri = Uri.parse(
        '$_wsBaseUrl/rooms/$_roomCode/ws',
      ).replace(queryParameters: params.isEmpty ? null : params);

      _channel = WebSocketChannel.connect(uri);

      _channel!.stream.listen(
        _handleMessage,
        onDone: _handleDisconnect,
        onError: (_) => _handleDisconnect(),
        cancelOnError: false,
      );

      if (!_isInitialConnect) {
        _reconnectController.add(null);
      }
      _isInitialConnect = false;
      _reconnectAttempts = 0;
      _startPingTimer();
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _handleMessage(dynamic data) {
    if (data is! String) return;
    if (data == 'pong') {
      _pongReceived = true;
      _pongTimer?.cancel();
      return;
    }
    try {
      final json = jsonDecode(data) as Map<String, dynamic>;
      if (json['type'] == 'snapshot') return; // initial snapshot; skip
      _eventController.add(WsEvent.fromJson(json));
    } catch (_) {}
  }

  void _handleDisconnect() {
    _pingTimer?.cancel();
    _pongTimer?.cancel();
    if (!_disposed) _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    final delaySecs = min(30, pow(2, _reconnectAttempts).toInt());
    _reconnectAttempts++;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySecs), _doConnect);
  }

  void _startPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _pongReceived = false;
      _channel?.sink.add('ping');
      _pongTimer?.cancel();
      _pongTimer = Timer(const Duration(seconds: 5), () {
        if (!_pongReceived) {
          _channel?.sink.close();
          _handleDisconnect();
        }
      });
    });
  }

  @override
  Future<void> disconnect() async {
    _disposed = true;
    _pingTimer?.cancel();
    _pongTimer?.cancel();
    _reconnectTimer?.cancel();
    await _channel?.sink.close();
    await _eventController.close();
    await _reconnectController.close();
  }
}
