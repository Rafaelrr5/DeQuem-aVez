import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/block.dart';
import '../models/friend.dart';
import '../providers.dart';

enum _BlockShape { fullDay, morning, afternoon, range }

class BlockEditorSheet extends ConsumerStatefulWidget {
  const BlockEditorSheet({this.initial, this.initialDate, super.key});

  final Block? initial;
  final DateTime? initialDate;

  static Future<void> show(
    BuildContext context, {
    Block? initial,
    DateTime? initialDate,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BlockEditorSheet(
        initial: initial,
        initialDate: initialDate,
      ),
    );
  }

  @override
  ConsumerState<BlockEditorSheet> createState() => _BlockEditorSheetState();
}

class _BlockEditorSheetState extends ConsumerState<BlockEditorSheet> {
  late DateTime _start;
  late DateTime _end;
  late _BlockShape _shape;
  late String _ownerId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _start = initial.startDate;
      _end = initial.endDate;
      _ownerId = initial.ownerId;
      if (initial.isFullSingleDay) {
        _shape = _BlockShape.fullDay;
      } else if (initial.isSingleDay &&
          !initial.startsAtAfternoon &&
          initial.endsAtMorning) {
        _shape = _BlockShape.morning;
      } else if (initial.isSingleDay &&
          initial.startsAtAfternoon &&
          !initial.endsAtMorning) {
        _shape = _BlockShape.afternoon;
      } else {
        _shape = _BlockShape.range;
      }
    } else {
      final d = widget.initialDate ?? _dateOnly(DateTime.now());
      _start = d;
      _end = d;
      _shape = _BlockShape.fullDay;
      _ownerId = ref.read(currentUserIdProvider);
    }
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(friendsProvider);
    final isEditing = widget.initial != null;
    final df = DateFormat('EEE, d MMM', 'pt_BR');

    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        // viewInsets.bottom covers the keyboard; viewPadding.bottom covers the
        // system navigation bar on Android.
        bottom: media.viewInsets.bottom + media.viewPadding.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isEditing ? 'Editar bloco' : 'Novo bloco',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          _label('De quem?'),
          Wrap(
            spacing: 8,
            children: [
              for (final f in friends)
                ChoiceChip(
                  label: Text(f.name),
                  avatar: CircleAvatar(backgroundColor: f.color, radius: 8),
                  selected: f.id == _ownerId,
                  onSelected: (_) => setState(() => _ownerId = f.id),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _label('Tipo de bloco'),
          SegmentedButton<_BlockShape>(
            // Hide the check icon — on narrow phones it steals room from
            // labels and forces "Manhã" to wrap to two lines.
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: _BlockShape.fullDay,
                label: Text('Dia todo'),
              ),
              ButtonSegment(
                value: _BlockShape.morning,
                label: Text('Manhã'),
              ),
              ButtonSegment(
                value: _BlockShape.afternoon,
                label: Text('Tarde'),
              ),
              ButtonSegment(
                value: _BlockShape.range,
                label: Text('Período'),
              ),
            ],
            selected: {_shape},
            onSelectionChanged: (s) {
              setState(() {
                _shape = s.first;
                if (_shape != _BlockShape.range) {
                  _end = _start;
                }
              });
            },
          ),
          const SizedBox(height: 16),
          _label(_shape == _BlockShape.range ? 'Início' : 'Data'),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today, size: 16),
            label: Text(df.format(_start)),
            onPressed: () => _pickDate(start: true),
          ),
          if (_shape == _BlockShape.range) ...[
            const SizedBox(height: 12),
            _label('Fim'),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 16),
              label: Text(df.format(_end)),
              onPressed: () => _pickDate(start: false),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              if (isEditing)
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Excluir'),
                  onPressed: _delete,
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                ),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _save,
                child: Text(isEditing ? 'Salvar' : 'Adicionar'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelLarge,
        ),
      );

  Future<void> _pickDate({required bool start}) async {
    final initial = start ? _start : _end;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = _dateOnly(picked);
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = _dateOnly(picked);
        if (_start.isAfter(_end)) _start = _end;
      }
    });
  }

  Future<void> _save() async {
    final controller = ref.read(blocksControllerProvider);
    final Block block;
    switch (_shape) {
      case _BlockShape.fullDay:
        block = Block.fullDay(
          date: _start,
          ownerId: _ownerId,
          id: widget.initial?.id,
        );
      case _BlockShape.morning:
        block = Block.halfDay(
          date: _start,
          afternoon: false,
          ownerId: _ownerId,
          id: widget.initial?.id,
        );
      case _BlockShape.afternoon:
        block = Block.halfDay(
          date: _start,
          afternoon: true,
          ownerId: _ownerId,
          id: widget.initial?.id,
        );
      case _BlockShape.range:
        block = Block.range(
          start: _start,
          end: _end,
          ownerId: _ownerId,
          id: widget.initial?.id,
        );
    }
    await controller.save(block);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final id = widget.initial?.id;
    if (id == null) return;
    await ref.read(blocksControllerProvider).delete(id);
    if (mounted) Navigator.of(context).pop();
  }
}
