import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/block.dart';
import '../providers.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/block_editor_sheet.dart';
import '../widgets/friend_legend.dart';
import '../widgets/month_grid.dart';
import 'settings_screen.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  void _prev() => setState(
        () => _month = DateTime(_month.year, _month.month - 1),
      );
  void _next() => setState(
        () => _month = DateTime(_month.year, _month.month + 1),
      );

  @override
  Widget build(BuildContext context) {
    final monthLabel = DateFormat('MMMM yyyy', 'pt_BR').format(_month);

    final isMobile = MediaQuery.of(context).size.width < 720;

    return Scaffold(
      appBar: AppBar(
        title: const Text('De Quem a Vez?'),
        actions: [
          IconButton(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => BlockEditorSheet.show(
          context,
          initialDate: DateTime.now(),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Novo bloco'),
      ),
      // On mobile the upcoming strip lives in bottomNavigationBar so the
      // Scaffold automatically lifts the FAB above it. On desktop the upcoming
      // list is shown in a side panel instead.
      bottomNavigationBar: isMobile ? _upcomingBottomBar() : null,
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: AdaptiveLayout(
          mobile: _mobileLayout(monthLabel),
          desktop: _desktopLayout(monthLabel),
        ),
      ),
    );
  }

  Widget _monthNav(String monthLabel) => Row(
        children: [
          IconButton(
            onPressed: _prev,
            icon: const Icon(Icons.chevron_left),
          ),
          Text(
            _capitalize(monthLabel),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          IconButton(
            onPressed: _next,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      );

  Widget _desktopHeader(String monthLabel) => Row(
        children: [
          _monthNav(monthLabel),
          const Spacer(),
          const Flexible(child: FriendLegend()),
        ],
      );

  Widget _mobileLayout(String monthLabel) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _monthNav(monthLabel),
          const SizedBox(height: 4),
          const FriendLegend(),
          const SizedBox(height: 8),
          Expanded(
            child: MonthGrid(
              month: _month,
              onTapDay: (day) =>
                  BlockEditorSheet.show(context, initialDate: day),
              onTapBlock: (block) =>
                  BlockEditorSheet.show(context, initial: block),
            ),
          ),
        ],
      );

  Widget? _upcomingBottomBar() {
    final blocks = ref.watch(sortedBlocksProvider);
    final today = DateTime.now();
    final todaySlot = Block.slotOf(today, afternoon: false);
    final hasAny = blocks.any((b) => b.endSlot >= todaySlot);
    if (!hasAny) return null;
    return SafeArea(
      top: false,
      child: Padding(
        // Extra right padding so chips don't tuck under the extended FAB.
        padding: const EdgeInsets.fromLTRB(12, 4, 160, 4),
        child: _upcomingStrip(maxItems: 3),
      ),
    );
  }

  Widget _desktopLayout(String monthLabel) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 3,
            child: Column(
              children: [
                _desktopHeader(monthLabel),
                const SizedBox(height: 8),
                Expanded(
                  child: MonthGrid(
                    month: _month,
                    onTapDay: (day) =>
                        BlockEditorSheet.show(context, initialDate: day),
                    onTapBlock: (block) =>
                        BlockEditorSheet.show(context, initial: block),
                  ),
                ),
              ],
            ),
          ),
          const VerticalDivider(width: 24),
          SizedBox(
            width: 280,
            child: _sidePanel(),
          ),
        ],
      );

  Widget _sidePanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Próximos blocos',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Expanded(child: _upcomingList()),
      ],
    );
  }

  Widget _upcomingList() {
    final blocks = ref.watch(sortedBlocksProvider);
    final friends = ref.watch(friendsProvider);
    final today = DateTime.now();
    final todaySlot = Block.slotOf(today, afternoon: false);
    final upcoming =
        blocks.where((b) => b.endSlot >= todaySlot).toList();

    if (upcoming.isEmpty) {
      return const Center(
        child: Text('Nenhum bloco agendado.',
            style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView.builder(
      itemCount: upcoming.length,
      itemBuilder: (_, i) {
        final b = upcoming[i];
        final owner = friends.firstWhere(
          (f) => f.id == b.ownerId,
          orElse: () => friends.first,
        );
        return ListTile(
          leading: CircleAvatar(backgroundColor: owner.color, radius: 10),
          title: Text(_blockLabel(b)),
          subtitle: Text(owner.name),
          onTap: () => BlockEditorSheet.show(context, initial: b),
        );
      },
    );
  }

  Widget _upcomingStrip({required int maxItems}) {
    final blocks = ref.watch(sortedBlocksProvider);
    final friends = ref.watch(friendsProvider);
    final today = DateTime.now();
    final todaySlot = Block.slotOf(today, afternoon: false);
    final upcoming = blocks.where((b) => b.endSlot >= todaySlot).take(maxItems);
    if (upcoming.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 60,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final b in upcoming)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: CircleAvatar(
                  backgroundColor: friends
                      .firstWhere(
                        (f) => f.id == b.ownerId,
                        orElse: () => friends.first,
                      )
                      .color,
                  radius: 8,
                ),
                label: Text(_blockLabel(b)),
                onPressed: () =>
                    BlockEditorSheet.show(context, initial: b),
              ),
            ),
        ],
      ),
    );
  }

  String _blockLabel(Block b) {
    final df = DateFormat('d MMM', 'pt_BR');
    if (b.isFullSingleDay) return df.format(b.startDate);
    if (b.isSingleDay && !b.startsAtAfternoon && b.endsAtMorning) {
      return '${df.format(b.startDate)} manhã';
    }
    if (b.isSingleDay && b.startsAtAfternoon && !b.endsAtMorning) {
      return '${df.format(b.startDate)} tarde';
    }
    return '${df.format(b.startDate)} → ${df.format(b.endDate)}';
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}
