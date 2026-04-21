import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import '../models/block.dart';

abstract class BlockRepository {
  Stream<List<Block>> watch();
  Future<void> upsert(Block block);
  Future<void> delete(String id);
  Future<void> replaceAll(List<Block> blocks);
}

class LocalBlockRepository implements BlockRepository {
  LocalBlockRepository(this._prefs);

  final SharedPreferences _prefs;
  final _controller = StreamController<List<Block>>.broadcast();

  List<Block> _read() {
    final raw = _prefs.getString(StorageKeys.blocks);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Block.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> _write(List<Block> blocks) async {
    await _prefs.setString(
      StorageKeys.blocks,
      jsonEncode(blocks.map((b) => b.toJson()).toList()),
    );
    _controller.add(List.unmodifiable(blocks));
  }

  @override
  Stream<List<Block>> watch() async* {
    yield _read();
    yield* _controller.stream;
  }

  @override
  Future<void> upsert(Block block) async {
    final blocks = _read();
    final idx = blocks.indexWhere((b) => b.id == block.id);
    if (idx >= 0) {
      blocks[idx] = block;
    } else {
      blocks.add(block);
    }
    await _write(blocks);
  }

  @override
  Future<void> delete(String id) async {
    final blocks = _read()..removeWhere((b) => b.id == id);
    await _write(blocks);
  }

  @override
  Future<void> replaceAll(List<Block> blocks) => _write(blocks);
}

class FirestoreBlockRepository implements BlockRepository {
  FirestoreBlockRepository(this.roomCode)
      : _col = FirebaseFirestore.instance
            .collection('rooms')
            .doc(roomCode)
            .collection('blocks');

  final String roomCode;
  final CollectionReference<Map<String, dynamic>> _col;

  @override
  Stream<List<Block>> watch() => _col.snapshots().map(
        (snap) => snap.docs
            .map((d) => Block.fromJson({...d.data(), 'id': d.id}))
            .toList(),
      );

  @override
  Future<void> upsert(Block block) =>
      _col.doc(block.id).set(block.toJson()..remove('id'));

  @override
  Future<void> delete(String id) => _col.doc(id).delete();

  @override
  Future<void> replaceAll(List<Block> blocks) async {
    final batch = FirebaseFirestore.instance.batch();
    final existing = await _col.get();
    for (final d in existing.docs) {
      batch.delete(d.reference);
    }
    for (final b in blocks) {
      batch.set(_col.doc(b.id), b.toJson()..remove('id'));
    }
    await batch.commit();
  }
}

BlockRepository buildBlockRepository({
  required SharedPreferences prefs,
  required String? roomCode,
}) {
  if (kUseFirestore && roomCode != null && roomCode.isNotEmpty) {
    return FirestoreBlockRepository(roomCode);
  }
  return LocalBlockRepository(prefs);
}
