import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';

// Core
import 'package:frontend/core/api_client.dart';
import 'package:frontend/core/theme.dart';
import 'package:frontend/core/theme_provider.dart';

// Services
import 'package:frontend/features/auth/services/auth_service.dart';
import 'package:frontend/features/events/services/event_service.dart';
import 'package:frontend/features/tickets/services/ticket_service.dart';
import 'package:frontend/features/admin/services/admin_service.dart';

// Providers
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/features/events/providers/event_provider.dart';
import 'package:frontend/features/tickets/providers/ticket_provider.dart';
import 'package:frontend/features/admin/providers/admin_provider.dart';

// UI - Auth
import 'package:frontend/features/auth/ui/splash_screen.dart';
import 'package:frontend/features/auth/ui/login_screen.dart';
import 'package:frontend/features/auth/ui/signup_screen.dart';
import 'package:frontend/features/auth/ui/profile_screen.dart';

// UI - User
import 'package:frontend/features/events/ui/event_list_screen.dart';
import 'package:frontend/features/events/ui/event_details_screen.dart';
import 'package:frontend/features/tickets/ui/my_tickets_screen.dart';
import 'package:frontend/features/tickets/ui/ticket_details_screen.dart';
import 'package:frontend/features/tickets/models/ticket.dart';

// UI - Admin
import 'package:frontend/features/admin/ui/admin_dashboard.dart';
import 'package:frontend/features/admin/ui/create_event_screen.dart';
import 'package:frontend/features/admin/ui/edit_event_screen.dart';
import 'package:frontend/features/admin/ui/event_registrations_screen.dart';
import 'package:frontend/features/admin/ui/qr_scanner_screen.dart';

import 'package:frontend/features/events/models/event.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final apiClient = ApiClient();
  final authProvider = AuthProvider(AuthService(apiClient.dio));
  apiClient.onUnauthorized = authProvider.handleUnauthorized;

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(
          create: (_) => EventProvider(EventService(apiClient.dio)),
        ),
        ChangeNotifierProvider(
          create: (_) => TicketProvider(TicketService(apiClient.dio)),
        ),
        ChangeNotifierProvider(
          create: (_) => AdminProvider(AdminService(apiClient.dio)),
        ),
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
        ),
      ],
      child: const EventSphereApp(),
    ),
  );
}

CustomTransitionPage<void> _smoothPage(
  GoRouterState state,
  Widget child, {
  bool modal = false,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final slide = Tween<Offset>(
        begin: modal ? const Offset(0, 0.05) : const Offset(0.03, 0),
        end: Offset.zero,
      ).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}

class EventSphereApp extends StatefulWidget {
  const EventSphereApp({super.key});

  @override
  State<EventSphereApp> createState() => _EventSphereAppState();
}

class _EventSphereAppState extends State<EventSphereApp> {
  late final GoRouter _router;
  late final AuthProvider _authProvider;

  @override
  void initState() {
    super.initState();
    _authProvider = context.read<AuthProvider>();

    _router = GoRouter(
      initialLocation: '/',
      refreshListenable: _authProvider,
      redirect: (context, state) {
        final isInitializing = _authProvider.isInitializing;
        final isAuthenticated = _authProvider.isAuthenticated;
        final isAdmin = _authProvider.isAdmin;
        final isAuthRoute =
            state.matchedLocation == '/login' || state.matchedLocation == '/signup';
        final isSplashRoute = state.matchedLocation == '/';

        if (isInitializing) {
          return isSplashRoute ? null : '/';
        }

        if (!isAuthenticated) {
          if (!isAuthRoute) return '/login';
          return null;
        }

        if (isAuthenticated && (isAuthRoute || isSplashRoute)) {
          return isAdmin ? '/admin' : '/events';
        }

        final isAdminRoute = state.matchedLocation.startsWith('/admin');
        final isProfileRoute = state.matchedLocation == '/profile';
        if (isAdminRoute && !isAdmin) {
          return '/events';
        }
        if (!isAdminRoute && !isProfileRoute && isAdmin && state.matchedLocation != '/') {
          return '/admin';
        }

        return null;
      },
      routes: [
        GoRoute(
          path: '/',
          pageBuilder: (context, state) => _smoothPage(state, const SplashScreen()),
        ),
        GoRoute(
          path: '/login',
          pageBuilder: (context, state) => _smoothPage(state, const LoginScreen()),
        ),
        GoRoute(
          path: '/signup',
          pageBuilder: (context, state) =>
              _smoothPage(state, const SignupScreen(), modal: true),
        ),
        GoRoute(
          path: '/events',
          pageBuilder: (context, state) => _smoothPage(state, const EventListScreen()),
        ),
        GoRoute(
          path: '/profile',
          pageBuilder: (context, state) =>
              _smoothPage(state, const ProfileScreen(), modal: true),
        ),
        GoRoute(
          path: '/events/:id',
          pageBuilder: (context, state) {
            final id = state.pathParameters['id']!;
            return _smoothPage(state, EventDetailsScreen(eventId: id));
          },
        ),
        GoRoute(
          path: '/tickets',
          pageBuilder: (context, state) => _smoothPage(state, const MyTicketsScreen()),
        ),
        GoRoute(
          path: '/tickets/:id',
          pageBuilder: (context, state) {
            final ticket = state.extra;
            return _smoothPage(
              state,
              ticket is Ticket
                  ? TicketDetailsScreen(ticket: ticket)
                  : const MyTicketsScreen(),
              modal: true,
            );
          },
        ),
        GoRoute(
          path: '/admin',
          pageBuilder: (context, state) => _smoothPage(state, const AdminDashboard()),
        ),
        GoRoute(
          path: '/admin/create-event',
          pageBuilder: (context, state) =>
              _smoothPage(state, const CreateEventScreen(), modal: true),
        ),
        GoRoute(
          path: '/admin/events/:id/edit',
          pageBuilder: (context, state) {
            final event = state.extra as Event;
            return _smoothPage(state, EditEventScreen(event: event), modal: true);
          },
        ),
        GoRoute(
          path: '/admin/events/:id/registrations',
          pageBuilder: (context, state) {
            final event = state.extra as Event;
            return _smoothPage(state, EventRegistrationsScreen(event: event));
          },
        ),
        GoRoute(
          path: '/admin/events/:id/scan',
          pageBuilder: (context, state) {
            final eventId = state.pathParameters['id']!;
            return _smoothPage(state, QRScannerScreen(eventId: eventId), modal: true);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, _) {
        return MaterialApp.router(
          title: 'EventSphere',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeProvider.themeMode,
          routerConfig: _router,
        );
      },
    );
  }
}
