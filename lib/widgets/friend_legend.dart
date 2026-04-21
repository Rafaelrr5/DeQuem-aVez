import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

class FriendLegend extends ConsumerWidget {
  const FriendLegend({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendsProvider);
    final currentId = ref.watch(currentUserIdProvider);
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: [
        for (final f in friends)
          InputChip(
            avatar: CircleAvatar(backgroundColor: f.color),
            label: Text(f.name),
            selected: f.id == currentId,
            onSelected: (_) =>
                ref.read(currentUserIdProvider.notifier).set(f.id),
          ),
      ],
    );
  }
}
