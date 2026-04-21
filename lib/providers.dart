import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config.dart';
import 'data/block_repository.dart';
import 'data/friend_repository.dart';
import 'models/block.dart';
import 'models/friend.dart';

/// Overridden in main() after `SharedPreferences.getInstance()` resolves.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider in ProviderScope'),
);

final roomCodeProvider = NotifierProvider<RoomCodeNotifier, String?>(
  RoomCodeNotifier.new,
);

class RoomCodeNotifier extends Notifier<String?> {
  @override
  String? build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final v = prefs.getString(StorageKeys.roomCode);
    return (v == null || v.isEmpty) ? null : v;
  }

  Future<void> set(String? code) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (code == null || code.isEmpty) {
      await prefs.remove(StorageKeys.roomCode);
      state = null;
    } else {
      await prefs.setString(StorageKeys.roomCode, code);
      state = code;
    }
  }
}

final currentUserIdProvider =
    NotifierProvider<CurrentUserNotifier, String>(CurrentUserNotifier.new);

class CurrentUserNotifier extends Notifier<String> {
  @override
  String build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getString(StorageKeys.currentUserId) ?? defaultFriends.first.id;
  }

  Future<void> set(String id) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(StorageKeys.currentUserId, id);
    state = id;
  }
}

final blockRepositoryProvider = Provider<BlockRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final roomCode = ref.watch(roomCodeProvider);
  return buildBlockRepository(prefs: prefs, roomCode: roomCode);
});

final friendRepositoryProvider = Provider<FriendRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final roomCode = ref.watch(roomCodeProvider);
  final repo = buildFriendRepository(prefs: prefs, roomCode: roomCode);
  repo.seedIfEmpty(defaultFriends);
  return repo;
});

final blocksStreamProvider = StreamProvider<List<Block>>((ref) {
  return ref.watch(blockRepositoryProvider).watch();
});

final friendsStreamProvider = StreamProvider<List<Friend>>((ref) {
  return ref.watch(friendRepositoryProvider).watch();
});

/// Sorted view of blocks.
final sortedBlocksProvider = Provider<List<Block>>((ref) {
  final blocks = ref.watch(blocksStreamProvider).valueOrNull ?? const [];
  final copy = [...blocks]..sort((a, b) => a.startSlot.compareTo(b.startSlot));
  return copy;
});

final friendsProvider = Provider<List<Friend>>((ref) {
  final friends = ref.watch(friendsStreamProvider).valueOrNull ?? defaultFriends;
  return friends;
});

/// Actions on blocks — handles merging with same-owner neighbors on save.
final blocksControllerProvider = Provider<BlocksController>((ref) {
  return BlocksController(ref);
});

class BlocksController {
  BlocksController(this._ref);
  final Ref _ref;

  BlockRepository get _repo => _ref.read(blockRepositoryProvider);
  List<Block> get _current => _ref.read(sortedBlocksProvider);

  /// Save a block, automatically merging with adjacent same-owner blocks.
  Future<void> save(Block block) async {
    final others = _current.where((b) => b.id != block.id).toList();
    var merged = block;
    final consumed = <String>{};
    var changed = true;
    while (changed) {
      changed = false;
      for (final other in others) {
        if (consumed.contains(other.id)) continue;
        if (merged.canMergeWith(other)) {
          merged = merged.mergeWith(other);
          consumed.add(other.id);
          changed = true;
        }
      }
    }
    for (final id in consumed) {
      await _repo.delete(id);
    }
    await _repo.upsert(merged);
  }

  Future<void> delete(String id) => _repo.delete(id);

  /// Shift [block] by [deltaSlots] half-days (used by drag-to-move).
  Future<void> move(Block block, int deltaSlots) async {
    if (deltaSlots == 0) return;
    await _repo.delete(block.id);
    await save(block.shiftedBy(deltaSlots));
  }

  /// Split a single-slot or multi-slot block into halves for fine editing.
  Future<void> splitToHalfDay(Block block, {required bool keepMorning}) async {
    if (!block.isSingleDay) return;
    final date = block.startDate;
    final replacement = Block.halfDay(
      date: date,
      afternoon: !keepMorning,
      ownerId: block.ownerId,
      id: block.id,
    );
    await _repo.upsert(replacement);
  }

  Future<void> convertToFullDay(Block block) async {
    if (!block.isSingleDay) return;
    final replacement = Block.fullDay(
      date: block.startDate,
      ownerId: block.ownerId,
      id: block.id,
    );
    await save(replacement);
  }
}
