import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Add this widget to the Home/Dashboard page where you want the action card.
class DeathVerificationCard extends StatelessWidget {
  const DeathVerificationCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const CircleAvatar(child: Icon(Icons.health_and_safety_outlined)),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Death Verification',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Nominees can submit a certificate for review.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => context.push('/death-verification'),
              child: const Text('Open'),
            ),
          ],
        ),
      ),
    );
  }
}
