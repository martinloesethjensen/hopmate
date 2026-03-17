import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../../../core/app_strings.dart';
import 'join_room_viewmodel.dart';

class JoinRoomScreen extends StatelessWidget {
  const JoinRoomScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.read<JoinRoomViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.joinRoom)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              decoration: const InputDecoration(
                labelText: AppStrings.yourName,
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
              onChanged: (v) => vm.displayName.value = v,
            ),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(
                labelText: AppStrings.roomCodeLabel,
                border: OutlineInputBorder(),
                hintText: 'e.g. ABC123',
              ),
              textCapitalization: TextCapitalization.characters,
              maxLength: 6,
              onChanged: (v) => vm.roomCode.value = v,
            ),
            const SizedBox(height: 8),
            Watch((context) {
              if (vm.error.value != null) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    vm.error.value!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            }),
            Watch((context) {
              final loading = vm.isLoading.value;
              return FilledButton(
                onPressed: loading
                    ? null
                    : () async {
                        final result = await vm.joinRoom();
                        if (result != null && context.mounted) {
                          context.go(
                            '/room/${result.room.code}/nominate',
                            extra: result.participant,
                          );
                        }
                      },
                child: loading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(AppStrings.joinRoom),
              );
            }),
          ],
        ),
      ),
    );
  }
}
