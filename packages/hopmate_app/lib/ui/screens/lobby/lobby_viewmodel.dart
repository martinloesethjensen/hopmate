import 'dart:async';

import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:signals/signals.dart';

import '../../../data/repositories/room_repository.dart';

class LobbyViewModel {
  final RoomRepository _roomRepository;
  final String roomCode;
  final Participant? currentParticipant;

  LobbyViewModel(
    this._roomRepository,
    this.roomCode, {
    this.currentParticipant,
  });

  final room = signal<Room?>(null);
  final participants = signal<List<Participant>>([]);
  final isLoading = signal(false);
  final error = signal<String?>(null);
  final winnerBeerName = signal<String?>(null);
  final winnerBeerId = signal<String?>(null);

  StreamSubscription<WsEvent>? _eventSub;
  StreamSubscription<void>? _reconnectSub;

  Future<void> load() async {
    isLoading.value = true;
    error.value = null;
    try {
      final r = await _roomRepository.getRoom(roomCode);
      room.value = r;
      participants.value = await _roomRepository.getParticipants(roomCode);
    } catch (e) {
      error.value = e.toString();
    } finally {
      isLoading.value = false;
    }

    _eventSub = _roomRepository.events.listen(_handleEvent);
    _reconnectSub = _roomRepository.reconnects.listen((_) => load());
  }

  void _handleEvent(WsEvent event) {
    switch (event) {
      case RoomJoined(:final participantId, :final displayName):
        final joined = Participant(
          id: participantId,
          roomId: room.value?.id ?? '',
          displayName: displayName,
        );
        if (!participants.value.any((p) => p.id == participantId)) {
          participants.value = [...participants.value, joined];
        }
      case RoomLeft(:final participantId):
        participants.value = [
          for (final p in participants.value)
            if (p.id != participantId) p,
        ];
      case VotingClosed(:final winnerBeerId, :final winnerBeerName):
        this.winnerBeerId.value = winnerBeerId;
        this.winnerBeerName.value = winnerBeerName;
      default:
        break;
    }
  }

  void dispose() {
    _eventSub?.cancel();
    _reconnectSub?.cancel();
  }
}
