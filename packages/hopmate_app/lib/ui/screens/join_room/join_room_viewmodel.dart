import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:signals/signals.dart';

import '../../../domain/use_cases/join_room_use_case.dart';

class JoinRoomViewModel {
  final JoinRoomUseCase _joinRoomUseCase;

  JoinRoomViewModel(this._joinRoomUseCase);

  final displayName = signal('');
  final roomCode = signal('');
  final isLoading = signal(false);
  final error = signal<String?>(null);

  Future<({Room room, Participant participant})?> joinRoom() async {
    isLoading.value = true;
    error.value = null;
    try {
      return await _joinRoomUseCase(
        roomCode.value.toUpperCase().trim(),
        displayName.value.trim(),
      );
    } catch (e) {
      error.value = e.toString();
      return null;
    } finally {
      isLoading.value = false;
    }
  }
}
