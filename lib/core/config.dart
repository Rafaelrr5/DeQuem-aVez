/// Flip to `true` after running `flutterfire configure` at the repo root.
///
/// When false, the app uses the local shared_preferences repository (no sync).
/// When true, blocks and friends sync via Firestore under `rooms/{roomCode}`.
const bool kUseFirestore = false;

/// Shared_preferences keys.
class StorageKeys {
  static const blocks = 'blocks.v1';
  static const friends = 'friends.v1';
  static const roomCode = 'roomCode.v1';
  static const currentUserId = 'currentUserId.v1';
}
