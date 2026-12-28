import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/notifications/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/profiles/profile_controller.dart';
import 'features/profiles/ui/profile_picker_screen.dart';
import 'features/profiles/ui/create_first_profile_screen.dart';
import 'features/finances/ui/screens/root_shell.dart';
import 'l10n/l10n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_VE', null);
  await initializeDateFormatting('en_US', null);
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {
    prefs = null;
  }
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  await container.read(notificationServiceProvider).initialize();
  runApp(
    UncontrolledProviderScope(container: container, child: const FinanzasApp()),
  );
}

class FinanzasApp extends ConsumerWidget {
  const FinanzasApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const _L10nSync(child: _AppLifecycleLock(child: _RootGate())),
    );
  }
}

/// Sincroniza el acceso global a traducciones usado por controladores y
/// repositorio con el locale activo de la app.
class _L10nSync extends StatelessWidget {
  final Widget child;
  const _L10nSync({required this.child});

  @override
  Widget build(BuildContext context) {
    L10n.update(AppLocalizations.of(context));
    return child;
  }
}

/// Decide la pantalla raíz según el estado de sesión / perfiles.
/// - Sin perfiles → crear el primero
/// - Con perfiles pero sin sesión → picker / unlock
/// - Con sesión → shell principal (bottom nav)
class _RootGate extends ConsumerWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(profileControllerProvider);
    if (state.hasSession) return const RootShell();
    if (state.profiles.isEmpty) return const CreateFirstProfileScreen();
    return const ProfilePickerScreen();
  }
}

/// Bloquea el perfil automáticamente solo al cerrar la app (`detached`).
/// No bloquea en `hidden`, `paused` ni `inactive` para evitar perder la sesión
/// al cambiar de app o abrir diálogos del sistema (cámara, biometría, etc.).
class _AppLifecycleLock extends ConsumerStatefulWidget {
  final Widget child;
  const _AppLifecycleLock({required this.child});

  @override
  ConsumerState<_AppLifecycleLock> createState() => _AppLifecycleLockState();
}

class _AppLifecycleLockState extends ConsumerState<_AppLifecycleLock>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      ref.read(profileControllerProvider.notifier).lock();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
