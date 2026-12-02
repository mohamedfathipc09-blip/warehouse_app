import 'package:flutter/material.dart';

import '../domain/purchase_request.dart';

/// Status colors per the user's spec:
/// مطلوب رمادي، معتمد أزرق، اتطلب برتقالي، اتورد تركواز، اتسلم أخضر، مرفوض أحمر.
Color requestStatusColor(String s) => switch (s) {
      RequestStatus.submitted => Colors.grey,
      RequestStatus.approved => Colors.blue,
      RequestStatus.ordered => Colors.orange,
      RequestStatus.delivered => Colors.teal,
      RequestStatus.received => Colors.green,
      RequestStatus.rejected => Colors.red,
      _ => Colors.blueGrey, // ملغي
    };

class RequestStatusChip extends StatelessWidget {
  const RequestStatusChip(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final c = requestStatusColor(status);
    final dark = HSLColor.fromColor(c).withLightness(0.32).toColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.6)),
      ),
      child: Text(
        RequestStatus.label(status),
        style: TextStyle(color: dark, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

/// Small red-toned chip for the مستعجل priority (renders nothing for عادي).
class PriorityChip extends StatelessWidget {
  const PriorityChip(this.priority, {super.key});
  final String priority;

  @override
  Widget build(BuildContext context) {
    if (priority != RequestPriority.urgent) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.red.withValues(alpha: 0.6)),
      ),
      child: const Text('مستعجل',
          style: TextStyle(
              color: Color(0xFFB3261E),
              fontWeight: FontWeight.w600,
              fontSize: 12)),
    );
  }
}
