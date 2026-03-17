import 'package:signals/signals.dart';

class ResultViewModel {
  final winnerBeerName = signal<String?>(null);
  final winnerBeerId = signal<String?>(null);

  ResultViewModel({String? initialWinnerBeerName, String? initialWinnerBeerId}) {
    winnerBeerName.value = initialWinnerBeerName;
    winnerBeerId.value = initialWinnerBeerId;
  }
}
