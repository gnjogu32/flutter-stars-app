import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import 'services/auth_service.dart';
import 'services/push_notification_service.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/signup_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/change_password_screen.dart';
import 'screens/main_app.dart';
import 'screens/create_post_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/edit_post_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/single_post_screen.dart';
import 'models/post_model.dart';
import 'firebase_options.dart';
import 'utils/time_utils.dart';

/// Global navigator key so PushNotificationService can route from background.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Global theme mode notifier for appearance preferences (System, Light, Dark).
final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(
  ThemeMode.system,
);
bool _servicesInitialized = false;

Future<void> updateThemeMode(ThemeMode mode) async {
  themeModeNotifier.value = mode;
  try {
    const storage = FlutterSecureStorage();
    String modeString = 'system';
    if (mode == ThemeMode.light) modeString = 'light';
    if (mode == ThemeMode.dark) modeString = 'dark';
    await storage.write(key: 'theme_mode', value: modeString);
  } catch (e) {
    debugPrint('Error writing theme_mode: $e');
  }
}

Future<void> _loadSavedThemeMode() async {
  try {
    const storage = FlutterSecureStorage();
    final savedMode = await storage.read(key: 'theme_mode');
    if (savedMode == 'light') {
      themeModeNotifier.value = ThemeMode.light;
    } else if (savedMode == 'dark') {
      themeModeNotifier.value = ThemeMode.dark;
    } else {
      themeModeNotifier.value = ThemeMode.system;
    }
  } catch (e) {
    debugPrint('Error loading saved theme_mode: $e');
  }
}

Future<void> _initializeAppServices() async {
  if (_servicesInitialized) {
    return;
  }

  try {
    await PushNotificationService.initialize(navigatorKey: navigatorKey);
    _servicesInitialized = true;
  } catch (e) {
    debugPrint('PushNotificationService async init warning: $e');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  TimeUtils.init();
  _loadSavedThemeMode().ignore();

  if (Firebase.apps.isEmpty) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } on FirebaseException catch (e) {
      if (e.code != 'duplicate-app') {
        rethrow;
      }
    }
  }

  // Instant UI frame render without blocking main thread
  runApp(const MyApp());

  // Non-blocking background service initialization
  _initializeAppServices().ignore();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  ThemeData _buildLightTheme() {
    final colorScheme = ColorScheme.fromSeed(seedColor: Colors.deepPurple);
    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFF2F2F7),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(fontWeight: FontWeight.w500),
        bodyMedium: TextStyle(fontWeight: FontWeight.w500),
        titleLarge: TextStyle(fontWeight: FontWeight.bold),
        titleMedium: TextStyle(fontWeight: FontWeight.bold),
        titleSmall: TextStyle(fontWeight: FontWeight.bold),
      ),
      appBarTheme: const AppBarTheme(elevation: 0, centerTitle: true),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  ThemeData _buildDarkTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: Colors.deepPurple,
      brightness: Brightness.dark,
    );
    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.black,
      canvasColor: Colors.black,
      dialogTheme: const DialogThemeData(backgroundColor: Color(0xFF0A0A0A)),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF0A0A0A),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(fontWeight: FontWeight.w500, color: Colors.white),
        bodyMedium: TextStyle(
          fontWeight: FontWeight.w500,
          color: Colors.white70,
        ),
        titleLarge: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        titleMedium: TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        titleSmall: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF0A0A0A),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF2D323C)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [Provider<AuthService>(create: (_) => AuthService())],
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeModeNotifier,
        builder: (context, themeMode, child) {
          return MaterialApp(
            title: 'Starpage',
            navigatorKey: navigatorKey,
            theme: _buildLightTheme(),
            darkTheme: _buildDarkTheme(),
            themeMode: themeMode,
            home: const AuthWrapper(),
            routes: {
              '/login': (context) => const LoginScreen(),
              '/signup': (context) => const SignUpScreen(),
              '/edit-profile': (context) => const EditProfileScreen(),
              '/trending': (context) =>
                  const MainApp(initialIndex: 2, initialSubIndex: 1),
              '/forgot-password': (context) => const ForgotPasswordScreen(),
              '/change-password': (context) => const ChangePasswordScreen(),
              '/notifications': (context) => const MainApp(initialIndex: 4),
              '/messages': (context) => const MainApp(initialIndex: 3),
              '/settings': (context) => const SettingsScreen(),
            },
            onGenerateRoute: (settings) {
              if (settings.name == '/create-post') {
                final String? initialContent = settings.arguments as String?;
                return PageRouteBuilder(
                  opaque: true,
                  barrierColor: Colors.black,
                  pageBuilder: (context, animation, secondaryAnimation) =>
                      CreatePostScreen(initialContent: initialContent),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) {
                        const begin = Offset(0.0, 1.0);
                        const end = Offset.zero;
                        const curve = Curves.easeOutCubic;
                        final tween = Tween(
                          begin: begin,
                          end: end,
                        ).chain(CurveTween(curve: curve));
                        return SlideTransition(
                          position: animation.drive(tween),
                          child: child,
                        );
                      },
                );
              }
              if (settings.name == '/edit-post') {
                if (settings.arguments == null) {
                  debugPrint('ERROR: /edit-post called with null arguments');
                  return null;
                }
                try {
                  final post = settings.arguments as PostModel;
                  debugPrint('Opening EditPostScreen for post: ${post.postId}');
                  return MaterialPageRoute(
                    builder: (context) => EditPostScreen(post: post),
                  );
                } catch (e) {
                  debugPrint('ERROR casting arguments to PostModel: $e');
                  return null;
                }
              }
              if (settings.name != null) {
                final routeName = settings.name!;
                if (routeName.contains('/post/')) {
                  final postId = routeName
                      .split('/post/')
                      .last
                      .split('?')[0]
                      .split('/')[0];
                  if (postId.isNotEmpty) {
                    final postArg = settings.arguments is PostModel
                        ? settings.arguments as PostModel
                        : null;
                    return MaterialPageRoute(
                      builder: (context) => SinglePostScreen(
                        postId: postId,
                        initialPost: postArg,
                      ),
                    );
                  }
                }
              }
              return null;
            },
          );
        },
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        precacheImage(const AssetImage('assets/icon.png'), context);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          if (currentUser != null) {
            return const MainApp();
          }
          return const LoginScreen();
        }

        if (snapshot.hasData && snapshot.data != null) {
          return const MainApp();
        }

        return const LoginScreen();
      },
    );
  }
}
