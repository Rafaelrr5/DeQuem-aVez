import 'package:flutter/material.dart';

import '../models/block.dart';
import '../models/friend.dart';

class DayCellData {
  const DayCellData({
    required this.date,
    required this.inCurrentMonth,
    this.morning,
    this.afternoon,
  });

  final DateTime date;
  final bool inCurrentMonth;
  final Block? morning;
  final Block? afternoon;

  bool get hasAnyBlock => morning != null || afternoon != null;

  Block? get uniqueBlock {
    if (morning != null && afternoon != null && morning!.id == afternoon!.id) {
      return morning;
    }
    return morning ?? afternoon;
  }
}

class DayCell extends StatelessWidget {
  const DayCell({
    required this.data,
    required this.friends,
    required this.isToday,
    required this.onTap,
    super.key,
  });

  final DayCellData data;
  final List<Friend> friends;
  final bool isToday;
  final VoidCallback onTap;

  Color? _colorFor(Block? block) {
    if (block == null) return null;
    for (final f in friends) {
      if (f.id == block.ownerId) return f.color;
    }
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final morningColor = _colorFor(data.morning);
    final afternoonColor = _colorFor(data.afternoon);
    final inMonth = data.inCurrentMonth;

    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: isToday
                ? theme.colorScheme.primary
                : theme.dividerColor.withOpacity(0.4),
            width: isToday ? 2 : 0.5,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                color: morningColor?.withOpacity(inMonth ? 0.85 : 0.35),
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                color: afternoonColor?.withOpacity(inMonth ? 0.85 : 0.35),
              ),
            ),
          ],
        ),
      ).withOverlay(
        Padding(
          padding: const EdgeInsets.all(4),
          child: Align(
            alignment: Alignment.topLeft,
            child: Text(
              '${data.date.day}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: inMonth
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurface.withOpacity(0.35),
                fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

extension _WithOverlay on Widget {
  Widget withOverlay(Widget overlay) =>
      Stack(children: [Positioned.fill(child: this), overlay]);
}
