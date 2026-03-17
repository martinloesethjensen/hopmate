import '../services/api_service.dart';

abstract class BeerRepository {
  Future<List<BeerSummary>> searchBeers(String query, {int count = 25});
  Future<BeerSummary> getBeer(String beerId);
}

class BeerRepositoryImpl implements BeerRepository {
  final ApiService _apiService;

  BeerRepositoryImpl(this._apiService);

  // Cache the last query result to avoid redundant requests.
  String? _lastQuery;
  List<BeerSummary>? _cachedResults;

  @override
  Future<List<BeerSummary>> searchBeers(String query, {int count = 25}) async {
    if (query == _lastQuery && _cachedResults != null) {
      return _cachedResults!;
    }
    final results = await _apiService.searchBeers(query, count: count);
    _lastQuery = query;
    _cachedResults = results;
    return results;
  }

  @override
  Future<BeerSummary> getBeer(String beerId) => _apiService.getBeer(beerId);
}
