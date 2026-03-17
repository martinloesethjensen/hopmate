import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../../../core/app_strings.dart';
import 'lobby_viewmodel.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  @override
  void initState() {
    super.initState();
    context.read<LobbyViewModel>().load();
  }

  @override
  void dispose() {
    context.read<LobbyViewModel>().dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.read<LobbyViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('Lobby')),
      body: Watch((context) {
        // Navigate to ResultScreen if voting closed while on this screen.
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

        if (vm.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.shareCode,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: vm.roomCode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Code copied!')),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 24,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        vm.roomCode,
                        style: Theme.of(
                          context,
                        ).textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 8,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AppStrings.tapToCopy,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Participants (${vm.participants.value.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: vm.participants.value.length,
                  itemBuilder: (context, index) {
                    final p = vm.participants.value[index];
                    return ListTile(
                      leading: const Icon(Icons.person),
                      title: Text(p.displayName),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              if (vm.error.value != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    vm.error.value!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              FilledButton(
                onPressed: () {
                  context.go(
                    '/room/${vm.roomCode}/nominate',
                    extra: vm.currentParticipant,
                  );
                },
                child: const Text(AppStrings.startVoting),
              ),
            ],
          ),
        );
      }),
    );
  }
}
