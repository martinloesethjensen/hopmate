import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../../../core/app_strings.dart';
import 'create_room_viewmodel.dart';

class CreateRoomScreen extends StatelessWidget {
  const CreateRoomScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.read<CreateRoomViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.createRoom)),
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
            const SizedBox(height: 24),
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
                        final result = await vm.createRoom();
                        if (result != null && context.mounted) {
                          context.go(
                            '/room/${result.room.code}/lobby',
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
                    : const Text(AppStrings.createRoom),
              );
            }),
          ],
        ),
      ),
    );
  }
}
