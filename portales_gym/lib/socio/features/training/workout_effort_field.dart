import 'package:flutter/material.dart';

import '../../../core/domain/services/progressive_overload_service.dart';

class WorkoutEffortField extends StatelessWidget {
  const WorkoutEffortField({super.key, required this.value, this.onChanged});
  final String value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: const InputDecoration(
      labelText: 'Esfuerzo de la serie',
      prefixIcon: Icon(Icons.speed_outlined),
    ),
    items: [
      for (final effort in ProgressiveOverloadService.effortOptions)
        DropdownMenuItem(value: effort, child: Text(effort)),
    ],
    onChanged: onChanged == null
        ? null
        : (next) {
            if (next != null) onChanged!(next);
          },
  );
}
