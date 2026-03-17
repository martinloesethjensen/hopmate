import '../services/api_service.dart';

abstract class VoteRepository {
  Future<void> castVote(
    String roomCode,
    String participantId,
    String beerId,
  );
}

class VoteRepositoryImpl implements VoteRepository {
  final ApiService _apiService;

  VoteRepositoryImpl(this._apiService);

  @override
  Future<void> castVote(
    String roomCode,
    String participantId,
    String beerId,
  ) => _apiService.castVote(roomCode, participantId, beerId);
}
