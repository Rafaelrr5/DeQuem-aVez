import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import '../models/friend.dart';

abstract class FriendRepository {
  Stream<List<Friend>> watch();
  Future<void> upsert(Friend friend);
  Future<void> seedIfEmpty(List<Friend> defaults);
}

class LocalFriendRepository implements FriendRepository {
  LocalFriendRepository(this._prefs);

  final SharedPreferences _prefs;
  final _controller = StreamController<List<Friend>>.broadcast();

  List<Friend> _read() {
    final raw = _prefs.getString(StorageKeys.friends);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Friend.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> _write(List<Friend> friends) async {
    await _prefs.setString(
      StorageKeys.friends,
      jsonEncode(friends.map((f) => f.toJson()).toList()),
    );
    _controller.add(List.unmodifiable(friends));
  }

  @override
  Stream<List<Friend>> watch() async* {
    yield _read();
    yield* _controller.stream;
  }

  @override
  Future<void> upsert(Friend friend) async {
    final friends = _read();
    final idx = friends.indexWhere((f) => f.id == friend.id);
    if (idx >= 0) {
      friends[idx] = friend;
    } else {
      friends.add(friend);
    }
    await _write(friends);
  }

  @override
  Future<void> seedIfEmpty(List<Friend> defaults) async {
    if (_read().isNotEmpty) return;
    await _write(defaults);
  }
}

class FirestoreFriendRepository implements FriendRepository {
  FirestoreFriendRepository(this.roomCode)
      : _col = FirebaseFirestore.instance
            .collection('rooms')
            .doc(roomCode)
            .collection('friends');

  final String roomCode;
  final CollectionReference<Map<String, dynamic>> _col;

  @override
  Stream<List<Friend>> watch() => _col.snapshots().map(
        (snap) => snap.docs
            .map((d) => Friend.fromJson({...d.data(), 'id': d.id}))
            .toList(),
      );

  @override
  Future<void> upsert(Friend friend) =>
      _col.doc(friend.id).set(friend.toJson()..remove('id'));

  @override
  Future<void> seedIfEmpty(List<Friend> defaults) async {
    final existing = await _col.limit(1).get();
    if (existing.docs.isNotEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final f in defaults) {
      batch.set(_col.doc(f.id), f.toJson()..remove('id'));
    }
    await batch.commit();
  }
}

FriendRepository buildFriendRepository({
  required SharedPreferences prefs,
  required String? roomCode,
}) {
  if (kUseFirestore && roomCode != null && roomCode.isNotEmpty) {
    return FirestoreFriendRepository(roomCode);
  }
  return LocalFriendRepository(prefs);
}
