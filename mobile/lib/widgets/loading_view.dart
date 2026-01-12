import 'package:flutter/material.dart';

class LoadingView extends StatelessWidget {
  final String? text;
  const LoadingView({super.key, this.text});

  @override
  Widget build(BuildContext context) {
    final t = text;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (t != null) ...[
            const SizedBox(height: 12),
            Text(t, textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}
