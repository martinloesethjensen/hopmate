import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_strings.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.appTitle,
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Group beer voting made easy.',
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 64),
              FilledButton(
                onPressed: () => context.push('/room/create'),
                child: const Text(AppStrings.startSession),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => context.push('/room/join'),
                child: const Text(AppStrings.joinWithCode),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
