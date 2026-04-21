import 'package:uuid/uuid.dart';

/// A scheduled use of the racing wheel.
///
/// Internally represented as a contiguous range of half-day slots. Slot
/// numbering is: `daysSinceAnchor * 2 + (morning ? 0 : 1)`. This makes
/// adjacency/merge checks a single integer comparison.
class Block {
  Block({
    required this.id,
    required this.startSlot,
    required this.endSlot,
    required this.ownerId,
    required this.updatedAt,
  }) : assert(endSlot >= startSlot);

  factory Block.fullDay({
    required DateTime date,
    required String ownerId,
    String? id,
  }) {
    final morning = slotOf(date, afternoon: false);
    return Block(
      id: id ?? _uuid.v4(),
      startSlot: morning,
      endSlot: morning + 1,
      ownerId: ownerId,
      updatedAt: DateTime.now(),
    );
  }

  factory Block.halfDay({
    required DateTime date,
    required bool afternoon,
    required String ownerId,
    String? id,
  }) {
    final slot = slotOf(date, afternoon: afternoon);
    return Block(
      id: id ?? _uuid.v4(),
      startSlot: slot,
      endSlot: slot,
      ownerId: ownerId,
      updatedAt: DateTime.now(),
    );
  }

  factory Block.range({
    required DateTime start,
    required DateTime end,
    required String ownerId,
    bool startsAtAfternoon = false,
    bool endsAtMorning = false,
    String? id,
  }) {
    final startSlot = slotOf(start, afternoon: startsAtAfternoon);
    final endSlot = slotOf(end, afternoon: !endsAtMorning);
    return Block(
      id: id ?? _uuid.v4(),
      startSlot: startSlot,
      endSlot: endSlot,
      ownerId: ownerId,
      updatedAt: DateTime.now(),
    );
  }

  factory Block.fromJson(Map<String, dynamic> json) => Block(
        id: json['id'] as String,
        startSlot: json['startSlot'] as int,
        endSlot: json['endSlot'] as int,
        ownerId: json['ownerId'] as String,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );

  final String id;
  final int startSlot;
  final int endSlot;
  final String ownerId;
  final DateTime updatedAt;

  DateTime get startDate => dateOf(startSlot);
  DateTime get endDate => dateOf(endSlot);
  bool get startsAtAfternoon => startSlot.isOdd;
  bool get endsAtMorning => endSlot.isEven;
  bool get isSingleSlot => startSlot == endSlot;
  bool get isSingleDay => startDate == endDate;
  bool get isFullSingleDay =>
      isSingleDay && !startsAtAfternoon && !endsAtMorning;
  int get durationHalfDays => endSlot - startSlot + 1;

  /// Two blocks are mergeable when they share an owner and either overlap
  /// or touch without a gap.
  bool canMergeWith(Block other) {
    if (ownerId != other.ownerId) return false;
    return other.startSlot <= endSlot + 1 && startSlot <= other.endSlot + 1;
  }

  Block mergeWith(Block other) {
    assert(canMergeWith(other));
    return Block(
      id: id,
      startSlot:
          startSlot < other.startSlot ? startSlot : other.startSlot,
      endSlot: endSlot > other.endSlot ? endSlot : other.endSlot,
      ownerId: ownerId,
      updatedAt: DateTime.now(),
    );
  }

  /// True when this block covers any portion of [date].
  bool coversDate(DateTime date) {
    final morning = slotOf(date, afternoon: false);
    return morning + 1 >= startSlot && morning <= endSlot;
  }

  /// Shift every slot by [deltaSlots] half-days.
  Block shiftedBy(int deltaSlots) => Block(
        id: id,
        startSlot: startSlot + deltaSlots,
        endSlot: endSlot + deltaSlots,
        ownerId: ownerId,
        updatedAt: DateTime.now(),
      );

  Block copyWith({
    int? startSlot,
    int? endSlot,
    String? ownerId,
  }) =>
      Block(
        id: id,
        startSlot: startSlot ?? this.startSlot,
        endSlot: endSlot ?? this.endSlot,
        ownerId: ownerId ?? this.ownerId,
        updatedAt: DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'startSlot': startSlot,
        'endSlot': endSlot,
        'ownerId': ownerId,
        'updatedAt': updatedAt.toIso8601String(),
      };

  static const _uuid = Uuid();

  /// Anchor for slot numbering. Keep stable — changing this invalidates
  /// every persisted block.
  static final DateTime anchor = DateTime.utc(2000, 1, 1);

  static int slotOf(DateTime date, {required bool afternoon}) {
    final d = DateTime.utc(date.year, date.month, date.day);
    final days = d.difference(anchor).inDays;
    return days * 2 + (afternoon ? 1 : 0);
  }

  static DateTime dateOf(int slot) {
    final days = slot ~/ 2;
    return anchor.add(Duration(days: days));
  }
}
