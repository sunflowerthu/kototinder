import 'package:material_ui/material_ui.dart';

class LoadFailure extends StatelessWidget {
  const LoadFailure({super.key, required this.message, required this.retry});

  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Semantics(
            key: const ValueKey('retry_button'),
            identifier: 'retry_button',
            child: FilledButton(
              onPressed: retry,
              child: const Text('Повторить'),
            ),
          ),
        ],
      ),
    ),
  );
}
