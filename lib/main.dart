import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'features/app_lock/presentation/app_lock_screen.dart';
import 'features/app_lock/providers/app_lock_provider.dart';
import 'shared/widgets/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Safely load environment configuration if present (.env or .env.example fallback)
  try {
    await dotenv.load(fileName: '.env.example');
  } catch (_) {}

  runApp(
    const ProviderScope(
      child: TeleVaultApp(),
    ),
  );
}

class TeleVaultApp extends ConsumerStatefulWidget {
  const TeleVaultApp({super.key});

  @override
  ConsumerState<TeleVaultApp> createState() => _TeleVaultAppState();
}

class _TeleVaultAppState extends ConsumerState<TeleVaultApp>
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
    if (state == AppLifecycleState.paused) {
      ref.read(appLockProvider.notifier).lockIfEnabled();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(appLockProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: lockState.isLocked ? const AppLockScreen() : const AppShell(),
    );
  }
}
