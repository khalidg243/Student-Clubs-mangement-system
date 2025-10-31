import 'dart:async';                       // ← for StreamSubscription
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'constants.dart';
import 'state/feed_state.dart';
import 'state/chat_state.dart';
import 'state/theme_state.dart';
import 'Screens/feed/feed_page.dart';
import 'Screens/welcome/welcome_screen.dart';
import 'Screens/director/director_dashboard.dart';  // ← Import DirectorDashboard
import '../components/theme_toggle.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );

  // Initialize notifications
  final notificationService = NotificationService();
  await notificationService.initialize();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  Session? _session;
  String? _role;
  late final StreamSubscription<AuthState> _authSub;

  @override
  void initState() {
    super.initState();
    // 1) Get the persisted session
    _session = Supabase.instance.client.auth.currentSession;
    // 2) Listen for sign-in / sign-out / token refresh events
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      setState(() {
        _session = data.session;
        _role = null; // reset role on auth change
      });
      _fetchUserRole();
    });
    // Fetch role if session already exists
    _fetchUserRole();
  }

  @override
  void dispose() {
    _authSub.cancel();
    super.dispose();
  }

  /// Fetches the user's role from the 'users' table
  Future<void> _fetchUserRole() async {
    final session = _session;
    if (session == null) return;
    try {
      final user = session.user;
      final res = await Supabase.instance.client
          .from('users')
          .select('role')
          .eq('id', user.id)
          .single();
      final data = res as Map<String, dynamic>?;
      setState(() {
        // Default to 'student' if role is null or missing
        _role = data != null && data['role'] != null
            ? data['role'] as String
            : 'student';
      });
    } catch (e) {
      debugPrint('Error fetching user role, defaulting to student: $e');
      // Prevent infinite loader: default to 'student'
      setState(() {
        _role = 'student';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => FeedState()..initFeed()),
        ChangeNotifierProvider(create: (_) => ChatState()),
        ChangeNotifierProvider(create: (_) => ThemeState()),
      ],
      child: Consumer<ThemeState>(
        builder: (context, themeState, child) {
          return MaterialApp(
            title: 'Digital Club Management (Dev)',
            debugShowCheckedModeBanner: true,
            theme: themeState.currentTheme,
            home: _buildHome(),
          );
        },
      ),
    );
  }

  Widget _buildHome() {
    // If no session, go to welcome screen
    if (_session == null) {
      return const WelcomeScreen();
    }
    // If session exists but role not yet loaded, show a loader
    if (_role == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    // If user is a director, navigate to DirectorDashboard
    if (_role == 'director') {
      return const DirectorDashboard();
    }
    // Otherwise, show the standard feed page (student or other roles)
    return const FeedPage();
  }
}
