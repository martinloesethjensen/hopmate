import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../../../core/app_strings.dart';
import 'vote_viewmodel.dart';

class VoteScreen extends StatefulWidget {
  const VoteScreen({super.key});

  @override
  State<VoteScreen> createState() => _VoteScreenState();
}

class _VoteScreenState extends State<VoteScreen> {
  @override
  void initState() {
    super.initState();
    context.read<VoteViewModel>().load();
  }

  @override
  void dispose() {
    context.read<VoteViewModel>().dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.read<VoteViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vote'),
        actions: [
          Watch(
            (context) => vm.isHost.value
                ? TextButton(
                    onPressed: vm.isLoading.value
                        ? null
                        : () => vm.closeVoting(),
                    child: const Text('Close voting'),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: Watch((context) {
        // Navigate to ResultScreen when voting is closed.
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

        if (vm.isLoading.value && vm.nominations.value.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (vm.hasVoted.value)
              Container(
                color: Theme.of(context).colorScheme.secondaryContainer,
                padding: const EdgeInsets.all(12),
                child: const Text(
                  AppStrings.alreadyVoted,
                  textAlign: TextAlign.center,
                ),
              ),
            if (vm.error.value != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  vm.error.value!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: vm.nominations.value.length,
                itemBuilder: (context, index) {
                  final n = vm.nominations.value[index];
                  final count = vm.voteCounts.value[n.beerId] ?? 0;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              n.beerName,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          if (count > 0)
                            Chip(
                              label: Text('$count vote${count == 1 ? '' : 's'}'),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      subtitle: Text(
                        [
                          if (n.beerStyle != null) n.beerStyle!,
                          if (n.abv != null) '${n.abv}% ABV',
                          if (n.ibu != null) '${n.ibu} IBU',
                          if (n.brewerName != null) n.brewerName!,
                        ].join(' · '),
                      ),
                      trailing: FilledButton(
                        onPressed: vm.hasVoted.value
                            ? null
                            : () => vm.castVote(n.beerId),
                        child: const Text(AppStrings.castVote),
                      ),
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
