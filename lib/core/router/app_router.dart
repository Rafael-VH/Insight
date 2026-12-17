import 'package:go_router/go_router.dart';
import 'package:insight/features/history/presentation/screens/history_screen.dart';
import 'package:insight/features/insights/presentation/screens/details/session_detail_screen.dart';
import 'package:insight/features/navigation/presentation/screens/main_screen.dart';
import 'package:insight/features/settings/presentation/screens/settings_screen.dart';
import 'package:insight/features/upload/domain/entities/upload_type.dart';
import 'package:insight/features/upload/presentation/screens/home/upload_home_screen.dart';
import 'package:insight/features/upload/presentation/screens/upload/upload_screen.dart';

/// Configuración de rutas nombradas de la aplicación.
///
/// Rutas definidas:
/// - `/` → Redirige a `/inicio`
/// - `/inicio` → UploadHomeScreen (pantalla de inicio con tarjetas de carga)
/// - `/historial` → HistoryScreen
/// - `/configuracion` → SettingsScreen
/// - `/upload` → UploadScreen (captura OCR, parámetro opcional ?type=byModes)
/// - `/detalle/:sessionId` → SessionDetailScreen (detalle de sesión)
final GoRouter appRouter = GoRouter(
  initialLocation: '/inicio',
  routes: [
    GoRoute(
      path: '/',
      redirect: (context, state) => '/inicio',
    ),
    GoRoute(
      path: '/inicio',
      builder: (context, state) => const MainScreen(),
    ),
    GoRoute(
      path: '/historial',
      builder: (context, state) => const HistoryScreen(),
    ),
    GoRoute(
      path: '/configuracion',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/upload',
      builder: (context, state) {
        final uploadType = state.uri.queryParameters['type'] == 'byModes'
            ? StatsUploadType.byModes
            : StatsUploadType.total;
        return UploadScreen(uploadType: uploadType);
      },
    ),
    GoRoute(
      path: '/detalle/:sessionId',
      builder: (context, state) {
        // TODO: Implementar carga de sesión por ID desde HistoryRepository.
        // Por ahora redirige a historial.
        context.go('/historial');
        return const HistoryScreen();
      },
    ),
  ],
);
