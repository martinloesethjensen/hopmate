import 'package:hopmate_shared/hopmate_shared.dart';
import 'package:signals/signals.dart';

import '../../../domain/use_cases/create_room_use_case.dart';

class CreateRoomViewModel {
  final CreateRoomUseCase _createRoomUseCase;

  CreateRoomViewModel(this._createRoomUseCase);

  final displayName = signal('');
  final isLoading = signal(false);
  final error = signal<String?>(null);

  Future<({Room room, Participant participant})?> createRoom() async {
    isLoading.value = true;
    error.value = null;
    try {
      return await _createRoomUseCase(displayName.value);
    } catch (e) {
      error.value = e.toString();
      return null;
    } finally {
      isLoading.value = false;
    }
  }
}
