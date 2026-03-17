import 'package:hopmate_shared/hopmate_shared.dart';

import '../services/api_service.dart';
import '../services/ws_service.dart';

abstract class RoomRepository {
  Stream<WsEvent> get events;
  Stream<void> get reconnects;

  Future<({Room room, Participant participant})> createRoom(String displayName);

  Future<({Room room, Participant participant})> joinRoom(
    String code,
    String displayName,
  );

  Future<Room> getRoom(String code);

  /// Returns the current participants list for [roomCode].
  Future<List<Participant>> getParticipants(String roomCode);

  /// Returns the current nominations list for [roomCode].
  Future<List<Nomination>> getNominations(String roomCode);

  Future<Nomination> addNomination({
    required String roomCode,
    required String participantId,
    required String beerId,
    required String beerName,
    String? beerStyle,
    double? abv,
    int? ibu,
    String? brewerName,
  });

  Future<void> removeNomination(String roomCode, String beerId);

  Future<void> closeVoting(String roomCode);
}

class RoomRepositoryImpl implements RoomRepository {
  final ApiService _apiService;
  final WsService _wsService;

  RoomRepositoryImpl(this._apiService, this._wsService);

  @override
  Stream<WsEvent> get events => _wsService.events;

  @override
  Stream<void> get reconnects => _wsService.reconnects;

  @override
  Future<({Room room, Participant participant})> createRoom(
    String displayName,
  ) async {
    final result = await _apiService.createRoom(displayName);
    print('room_repo: createRoom result: ' + result.toString());
    return result;
  }

  @override
  Future<({Room room, Participant participant})> joinRoom(
    String code,
    String displayName,
  ) => _apiService.joinRoom(code, displayName);

  @override
  Future<Room> getRoom(String code) => _apiService.getRoom(code);

  @override
  Future<List<Participant>> getParticipants(String roomCode) =>
      _apiService.getParticipants(roomCode);

  @override
  Future<List<Nomination>> getNominations(String roomCode) =>
      _apiService.getNominations(roomCode);

  @override
  Future<Nomination> addNomination({
    required String roomCode,
    required String participantId,
    required String beerId,
    required String beerName,
    String? beerStyle,
    double? abv,
    int? ibu,
    String? brewerName,
  }) => _apiService.addNomination(
    roomCode: roomCode,
    participantId: participantId,
    beerId: beerId,
    beerName: beerName,
    beerStyle: beerStyle,
    abv: abv,
    ibu: ibu,
    brewerName: brewerName,
  );

  @override
  Future<void> removeNomination(String roomCode, String beerId) =>
      _apiService.removeNomination(roomCode, beerId);

  @override
  Future<void> closeVoting(String roomCode) =>
      _apiService.closeVoting(roomCode);
}
