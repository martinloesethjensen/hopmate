import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../../../core/app_strings.dart';
import 'nominate_viewmodel.dart';

class NominateScreen extends StatefulWidget {
  const NominateScreen({super.key});

  @override
  State<NominateScreen> createState() => _NominateScreenState();
}

class _NominateScreenState extends State<NominateScreen> {
  @override
  void initState() {
    super.initState();
    context.read<NominateViewModel>().load();
  }

  @override
  void dispose() {
    context.read<NominateViewModel>().dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.read<NominateViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nominate Beers'),
        actions: [
          TextButton(
            onPressed: () => context.go(
              '/room/${vm.roomCode}/vote',
              extra: vm.currentParticipant,
            ),
            child: const Text(AppStrings.castVote),
          ),
        ],
      ),
      body: Watch((context) {
        // Navigate to ResultScreen if voting was closed remotely.
        final winner = vm.winnerBeerName.value;
        if (winner != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              context.go(
                '/room/${vm.roomCode}/result',
                extra: {
                  'winnerBeerName': winner,
                  'winnerBeerId': vm.winnerBeerId.value,
                },
              );
            }
          });
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: AppStrings.searchBeers,
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: vm.search,
              ),
            ),
            if (vm.error.value != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  vm.error.value!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            if (vm.isSearching.value) const LinearProgressIndicator(),
            if (vm.searchResults.value.isNotEmpty)
              Expanded(
                flex: 2,
                child: ListView.builder(
                  itemCount: vm.searchResults.value.length,
                  itemBuilder: (context, index) {
                    final beer = vm.searchResults.value[index];
                    final alreadyNominated = vm.nominations.value
                        .any((n) => n.beerId == beer.beerId);
                    return ListTile(
                      title: Text(beer.name),
                      subtitle: Text(
                        [
                          if (beer.style != null) beer.style!,
                          if (beer.abv != null) '${beer.abv}% ABV',
                          if (beer.brewerName != null) beer.brewerName!,
                        ].join(' · '),
                      ),
                      trailing: alreadyNominated
                          ? const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                            )
                          : vm.isNominating.value
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : IconButton(
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: () => vm.nominate(beer.beerId),
                              tooltip: AppStrings.nominate,
                            ),
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppStrings.nominatedBeers,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            if (vm.nominations.value.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(AppStrings.noNominations),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: vm.nominations.value.length,
                  itemBuilder: (context, index) {
                    final n = vm.nominations.value[index];
                    return ListTile(
                      title: Text(n.beerName),
                      subtitle: Text(
                        [
                          if (n.beerStyle != null) n.beerStyle!,
                          if (n.abv != null) '${n.abv}% ABV',
                          if (n.brewerName != null) n.brewerName!,
                        ].join(' · '),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => vm.retract(n.beerId),
                        tooltip: AppStrings.retract,
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      }),
    );
  }
}
