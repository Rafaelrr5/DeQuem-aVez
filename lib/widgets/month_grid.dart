import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/block.dart';
import '../models/friend.dart';
import '../providers.dart';
import 'day_cell.dart';

class DragPayload {
  const DragPayload({required this.block, required this.grabbedDay});
  final Block block;
  final DateTime grabbedDay;
}

class MonthGrid extends ConsumerWidget {
  const MonthGrid({
    required this.month,
    required this.onTapDay,
    required this.onTapBlock,
    super.key,
  });

  final DateTime month; // any day in the target month
  final void Function(DateTime day) onTapDay;
  final void Function(Block block) onTapBlock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocks = ref.watch(sortedBlocksProvider);
    final friends = ref.watch(friendsProvider);
    final today = DateTime.now();
    final gridStart = _gridStart(month);

    final days = List.generate(42, (i) => gridStart.add(Duration(days: i)));
    final weekdays = _weekdayHeaders();

    return Column(
      children: [
        Row(
          children: [
            for (final w in weekdays)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      w,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ),
              ),
          ],
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cellHeight = constraints.maxHeight / 6;
              return Column(
                children: [
                  for (int row = 0; row < 6; row++)
                    SizedBox(
                      height: cellHeight,
                      child: Row(
                        children: [
                          for (int col = 0; col < 7; col++)
                            Expanded(
                              child: _buildCell(
                                context: context,
                                ref: ref,
                                day: days[row * 7 + col],
                                month: month,
                                today: today,
                                blocks: blocks,
                                friends: friends,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCell({
    required BuildContext context,
    required WidgetRef ref,
    required DateTime day,
    required DateTime month,
    required DateTime today,
    required List<Block> blocks,
    required List<Friend> friends,
  }) {
    final data = _dayData(day, month, blocks);
    final isToday = _sameDay(day, today);
    final primaryBlock = data.morning ?? data.afternoon;

    final cell = DayCell(
      data: data,
      friends: friends,
      isToday: isToday,
      onTap: () {
        if (data.hasAnyBlock) {
          onTapBlock(primaryBlock!);
        } else {
          onTapDay(day);
        }
      },
    );

    // Wrap in DragTarget so any cell can receive a dropped block.
    final target = DragTarget<DragPayload>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) {
        final payload = details.data;
        final deltaDays =
            DateTime(day.year, day.month, day.day)
                .difference(DateTime(
                  payload.grabbedDay.year,
                  payload.grabbedDay.month,
                  payload.grabbedDay.day,
                ))
                .inDays;
        if (deltaDays == 0) return;
        ref
            .read(blocksControllerProvider)
            .move(payload.block, deltaDays * 2);
      },
      builder: (context, candidates, rejected) {
        final highlighted = candidates.isNotEmpty;
        return Container(
          foregroundDecoration: highlighted
              ? BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withOpacity(0.2),
                )
              : null,
          child: cell,
        );
      },
    );

    if (primaryBlock == null) return target;

    final payload = DragPayload(block: primaryBlock, grabbedDay: day);
    final feedback = _dragFeedback(context, primaryBlock, friends);
    final childWhenDragging = Opacity(opacity: 0.4, child: target);

    // Desktop: immediate drag with the mouse. Mobile: long-press so taps still
    // open the editor without accidental drags.
    if (_isDesktopPlatform) {
      return Draggable<DragPayload>(
        data: payload,
        feedback: feedback,
        childWhenDragging: childWhenDragging,
        child: target,
      );
    }
    return LongPressDraggable<DragPayload>(
      data: payload,
      feedback: feedback,
      childWhenDragging: childWhenDragging,
      child: target,
    );
  }

  static bool get _isDesktopPlatform =>
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;

  Widget _dragFeedback(
    BuildContext context,
    Block block,
    List<Friend> friends,
  ) {
    final color = friends
            .firstWhere(
              (f) => f.id == block.ownerId,
              orElse: () => defaultFriends.first,
            )
            .color;
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          '${block.durationHalfDays / 2} dia(s)',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  DayCellData _dayData(DateTime day, DateTime month, List<Block> blocks) {
    final morningSlot = Block.slotOf(day, afternoon: false);
    final afternoonSlot = Block.slotOf(day, afternoon: true);

    Block? morning;
    Block? afternoon;
    for (final b in blocks) {
      if (morningSlot >= b.startSlot && morningSlot <= b.endSlot) {
        morning = b;
      }
      if (afternoonSlot >= b.startSlot && afternoonSlot <= b.endSlot) {
        afternoon = b;
      }
    }

    return DayCellData(
      date: day,
      inCurrentMonth: day.month == month.month && day.year == month.year,
      morning: morning,
      afternoon: afternoon,
    );
  }

  /// Returns the Monday of the first week shown for [month].
  static DateTime _gridStart(DateTime month) {
    final firstOfMonth = DateTime(month.year, month.month, 1);
    // In Dart, Monday = 1 ... Sunday = 7.
    final shift = firstOfMonth.weekday - DateTime.monday;
    return firstOfMonth.subtract(Duration(days: shift));
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static List<String> _weekdayHeaders() => const [
        'Seg',
        'Ter',
        'Qua',
        'Qui',
        'Sex',
        'Sáb',
        'Dom',
      ];
}
