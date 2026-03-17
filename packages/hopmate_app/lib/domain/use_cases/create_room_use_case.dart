import 'package:hopmate_shared/hopmate_shared.dart';

import '../../data/repositories/room_repository.dart';
import '../../data/services/ws_service.dart';

class CreateRoomUseCase {
  final RoomRepository _roomRepository;
  final WsService _wsService;

  CreateRoomUseCase(this._roomRepository, this._wsService);

  /// Creates a room, stores the host participant, and opens the WS connection.
  Future<({Room room, Participant participant})> call(
    String displayName,
  ) async {
    final result = await _roomRepository.createRoom(displayName);
    print(result);
    await _wsService.connect(
      result.room.code,
      participantId: result.participant.id,
    );
    return result;
  }
}
