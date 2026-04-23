# DeQuem-aVez

Solução feita pra eu e Leandro dividirmos o volante nas horas vagas.

App Flutter que roda em **Windows** e **Android**, com um calendário de blocos
arrastáveis pra marcar quem usa o volante em cada dia (ou meia-dia). Blocos de
dias consecutivos do mesmo dono se fundem automaticamente.

## O que tem

- Calendário mensal com células divididas em manhã/tarde
- Tocar um dia vazio → cria bloco (dia inteiro, manhã, tarde ou período)
- Tocar um bloco existente → abre editor (trocar dono, mudar tipo, excluir)
- Segurar e arrastar um bloco → mover para outro dia
- Merge automático: ao salvar, se o bloco encostar num vizinho do mesmo dono,
  vira um bloco só
- Tela de configurações: trocar qual amigo é você, e definir o código da sala
  (pra sincronizar com o outro)
- Sincronização via Firestore (opcional — ligar quando quiser)

## Setup (primeira vez)

Pré-requisitos:

- Flutter 3.24+ (`flutter --version`). Instalação:
  https://docs.flutter.dev/get-started/install/windows
- Visual Studio 2022 com workload *Desktop development with C++* (pro alvo
  Windows)
- Android Studio com SDK + emulador, ou um dispositivo Android com depuração
  USB

```bash
# Na raiz do repo:
flutter config --enable-windows-desktop
flutter create --platforms=windows,android .   # gera as pastas android/ e windows/
flutter pub get
```

> ⚠️ `flutter create .` pode tentar sobrescrever `pubspec.yaml`. Se acontecer,
> descarte a versão gerada e mantenha a deste repo (`git checkout pubspec.yaml`).

Rodar:

```bash
flutter devices                       # confirma que Windows/Android aparecem
flutter run -d windows                # desktop
flutter run -d android                # celular conectado ou emulador
```

## Fluxo de trabalho (dev loop)

Com `flutter run` ativo e o celular plugado (ou rodando no Windows desktop):

- **Hot reload** (< 1s): edita um arquivo em `lib/`, salva, aperta `r` no terminal →
  código Dart trocado em execução, estado preservado. É o modo de trabalhar 90%
  do tempo.
- **Hot restart** (~3s): aperta `R` maiúsculo → recria a árvore Flutter do zero,
  mas não recompila o APK. Usar quando mexeu em providers/state ou `main.dart`.
- **Rebuild completo** (~30s se o cache já tá quente): se alterou `pubspec.yaml`,
  código nativo, `AndroidManifest.xml`, ícones, etc. Encerra com `q` e roda
  `flutter run` de novo.

Pra só atualizar o APK no celular sem abrir sessão de debug:

```bash
flutter install -d <device-id>        # ex: RQCY506FY6H (veja em flutter devices)
```

### Depois de desplugar o celular

O APK instalado é um app Android normal — aparece na gaveta de apps, abre sem
precisar do PC, e os dados em `shared_preferences` persistem entre aberturas.
Sem o PC conectado não tem hot reload; pra instalar uma versão nova do app,
pluga de novo e roda `flutter install` ou `flutter run`.

### O que rola por baixo num `flutter run -d android`

1. Gradle compila: Dart → bytecode Flutter, Kotlin + plugins nativos → `.so`,
   empacota tudo num `app-debug.apk`
2. Na primeira vez baixa o que faltar (NDK, CMake, Build-Tools, Platforms) — pode
   levar 5-10 min só nos downloads
3. Via ADB instala o APK no celular e inicia a Activity principal
4. Abre um canal de debug de volta pro PC (hot reload + DevTools)

Se o passo 4 falhar com `Error connecting to the service protocol`, normalmente
é o firewall do Windows bloqueando a porta que o Flutter escolheu. Libera quando
ele pedir permissão, ou reseta a conexão ADB:

```bash
adb kill-server && adb start-server
```

O app em si (passos 1-3) já está rodando no celular mesmo com o canal de debug
quebrado — só que sem hot reload até reconectar.

### O que rola por baixo num `flutter run -d windows`

Sem cabo nem ADB — o "dispositivo" é a própria máquina. `flutter run -d windows`
compila e abre uma janela nativa aqui mesmo, com hot reload igual ao Android.

1. CMake configura o projeto (runner C++ + plugins nativos)
2. MSBuild compila o runner, o engine do Flutter, e todas as libs (Firestore,
   Abseil, libcurl, etc.) → `build\windows\x64\runner\Debug\dequem_avez.exe`
3. Dart VM compila e liga ao processo; a janela abre, hot reload conecta

Primeira build leva ~3-6 min (compila muito C++). Builds seguintes são em
segundos, porque o cache do MSBuild é persistente — só o que você mudou
recompila.

Durante o link do Firestore aparecem dezenas de warnings **LNK4099** do tipo
`PDB '…firestore.pdb' was not found` (idem pra Abseil, gRPC, etc.). Essas libs
pré-compiladas não shippam com símbolos de debug, então você não consegue
stepar em C++ dentro delas. **Não impede o build** — pode ignorar.

Se depois de atualizar plugins ou dar pull a build falhar logo no início com
`PathExistsException: Cannot create link` em `windows\flutter\ephemeral\.plugin_symlinks\`,
são symlinks velhos. Resolve com:

```bash
flutter clean
flutter pub get
flutter run -d windows
```

(O `flutter clean` apaga `build\`, `.dart_tool\` e a pasta `ephemeral\` — a
próxima build regenera tudo do zero, então vai levar os 3-6 min cheios de
novo.)

## Sincronizar entre celular e PC (Firestore)

Por padrão o app guarda tudo localmente (shared_preferences) — cada dispositivo
tem sua própria agenda. Pra sincronizar entre os dispositivos de uma pessoa e
entre os dois amigos:

1. Crie um projeto Firebase grátis em https://console.firebase.google.com
2. Ative o **Cloud Firestore** no modo de produção
3. Instale o CLI e conecte o projeto:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   Isso vai gerar o `lib/firebase_options.dart` real (substituindo o stub).
4. Edite `lib/core/config.dart` e mude `kUseFirestore` pra `true`.
5. Recompile (`flutter run -d windows` ou `android`).
6. No app, abra **Configurações → Código da sala** e digite uma string combinada
   entre os dois (ex: `volante-leandro-amigo`). Ambos usam o mesmo código.

Regras mínimas do Firestore (sem auth, uso privado entre amigos de confiança —
o "código da sala" funciona como segredo compartilhado):

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /rooms/{roomId}/{document=**} {
      allow read, write: if true;
    }
  }
}
```

> Quem souber o código consegue ler/escrever. Se quiser segurança de verdade,
> adicione Firebase Auth (anônimo ou e-mail) e aperte as regras — mas pro caso
> de dois amigos combinando volante isso normalmente é excesso.

## Estrutura

```
lib/
├── main.dart                  # bootstrap (window_manager, Firebase, prefs)
├── app.dart                   # MaterialApp + localização pt-BR
├── theme.dart
├── core/config.dart           # kUseFirestore flag + chaves de storage
├── models/
│   ├── block.dart             # bloco = faixa de half-days com dono
│   └── friend.dart
├── data/
│   ├── block_repository.dart  # Local (prefs) + Firestore
│   └── friend_repository.dart
├── providers.dart             # Riverpod
├── screens/
│   ├── calendar_screen.dart
│   └── settings_screen.dart
└── widgets/
    ├── month_grid.dart        # grid 6×7 com drag-and-drop
    ├── day_cell.dart
    ├── block_editor_sheet.dart
    ├── friend_legend.dart
    └── adaptive_layout.dart
```

## Build de release

```bash
# Android
flutter build apk --release --split-per-abi

# Windows (pasta portátil)
flutter build windows --release
# → build/windows/x64/runner/Release/ — zipar e mandar pro amigo
```

Pra instalador Windows tradicional, ver Inno Setup ou `msix` (dart run msix:create).

## Modelo interno (pra quem for mexer)

Cada bloco guarda dois inteiros: `startSlot` e `endSlot`. Um slot é um
half-day — `slot = dias_desde_2000-01-01 * 2 + (manhã ? 0 : 1)`. Assim:

- Dia cheio em `2026-04-20` → slots `N` e `N+1`
- Só a manhã do dia 20 → slot `N`
- Só a tarde → slot `N+1`
- Intervalo 20-22 cheios → slots `N` a `N+5`

Dois blocos podem ser fundidos quando têm o mesmo dono e
`other.startSlot <= endSlot + 1` em qualquer ordem — isto é, se tocam ou se
sobrepõem. O merge é automático em `BlocksController.save()`.
