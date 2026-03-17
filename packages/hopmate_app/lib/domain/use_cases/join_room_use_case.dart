import 'package:hopmate_shared/hopmate_shared.dart';

import '../../data/repositories/room_repository.dart';
import '../../data/services/ws_service.dart';

class JoinRoomUseCase {
  final RoomRepository _roomRepository;
  final WsService _wsService;

  JoinRoomUseCase(this._roomRepository, this._wsService);

  /// Joins a room, creates the guest participant, and opens the WS connection.
  Future<({Room room, Participant participant})> call(
    String code,
    String displayName,
  ) async {
    final result = await _roomRepository.joinRoom(code, displayName);
    await _wsService.connect(
      result.room.code,
      participantId: result.participant.id,
    );
    return result;
  }
}
