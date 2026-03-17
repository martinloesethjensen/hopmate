import 'package:hopmate_shared/hopmate_shared.dart';

import '../../data/repositories/beer_repository.dart';
import '../../data/repositories/room_repository.dart';

class NominateBeerUseCase {
  final RoomRepository _roomRepository;
  final BeerRepository _beerRepository;

  NominateBeerUseCase(this._roomRepository, this._beerRepository);

  /// Fetches full beer details then creates the nomination.
  Future<Nomination> call({
    required String roomCode,
    required String participantId,
    required String beerId,
  }) async {
    final beer = await _beerRepository.getBeer(beerId);
    return _roomRepository.addNomination(
      roomCode: roomCode,
      participantId: participantId,
      beerId: beer.beerId,
      beerName: beer.name,
      beerStyle: beer.style,
      abv: beer.abv,
      ibu: beer.ibu,
      brewerName: beer.brewerName,
    );
  }
}
