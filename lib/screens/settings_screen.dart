import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import '../providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendsProvider);
    final currentId = ref.watch(currentUserIdProvider);
    final roomCode = ref.watch(roomCodeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Quem é você?',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...friends.map(
            (f) => RadioListTile<String>(
              value: f.id,
              groupValue: currentId,
              onChanged: (v) {
                if (v != null) {
                  ref.read(currentUserIdProvider.notifier).set(v);
                }
              },
              title: Text(f.name),
              secondary: CircleAvatar(backgroundColor: f.color, radius: 10),
            ),
          ),
          const Divider(height: 32),
          Text('Sincronização',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (!kUseFirestore)
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Sincronização está desativada. Rode '
                  '`flutterfire configure` no repositório e mude '
                  '`kUseFirestore` para `true` em lib/core/config.dart.',
                ),
              ),
            )
          else
            ListTile(
              title: const Text('Código da sala'),
              subtitle: Text(
                roomCode ?? 'Não definido — toque para configurar',
              ),
              trailing: const Icon(Icons.edit),
              onTap: () => _editRoomCode(context, ref, roomCode),
            ),
        ],
      ),
    );
  }

  Future<void> _editRoomCode(
    BuildContext context,
    WidgetRef ref,
    String? current,
  ) async {
    final controller = TextEditingController(text: current ?? '');
    final result = await showDialog<String?>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Código da sala'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'ex: volante-do-leandro',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (result == null) return;
    await ref.read(roomCodeProvider.notifier).set(result);
  }
}
