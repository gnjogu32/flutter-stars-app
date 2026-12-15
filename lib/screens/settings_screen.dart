import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../services/review_service.dart';
import '../models/user_model.dart';
import '../widgets/app_walkthrough.dart';
import 'activity_management_screen.dart';
import 'analytics_dashboard_screen.dart';
import 'main_app.dart';
import '../main.dart' show themeModeNotifier, updateThemeMode;

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final UserService _userService = UserService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  @override
  Widget build(BuildContext context) {
    final userId = _auth.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), centerTitle: true),
      body: userId == null
          ? const Center(child: Text('Please log in to view settings.'))
          : FutureBuilder<UserModel?>(
              future: _userService.getUser(userId),
              builder: (context, snapshot) {
                final user = snapshot.data;
                final notificationsEnabled = user?.notificationsEnabled ?? true;
                final autoPlayEnabled = user?.autoPlayEnabled ?? true;

                return ListView(
                  children: [
                    _buildSectionHeader(context, 'Account Details'),
                    ListTile(
                      leading: const Icon(Icons.email_outlined),
                      title: const Text('Email'),
                      subtitle: Text(user?.email ?? 'Not available'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.calendar_today_outlined),
                      title: const Text('Joined'),
                      subtitle: Text(
                        user != null
                            ? DateFormat('MMMM dd, yyyy').format(user.createdAt)
                            : 'Not available',
                      ),
                    ),

                    _buildSectionHeader(context, 'Account Management'),
                    ListTile(
                      leading: const Icon(Icons.person_outline),
                      title: const Text('Edit Profile'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          Navigator.of(context).pushNamed('/edit-profile'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: const Text('Change Password'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          Navigator.of(context).pushNamed('/change-password'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.person_add_alt_1_outlined),
                      title: const Text('Add or Create Account'),
                      subtitle: const Text(
                        'Sign in to another account or create a new one',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showAddAccountOptions(context),
                    ),

                    _buildSectionHeader(context, 'Creator Tools'),
                    ListTile(
                      leading: const Icon(Icons.bar_chart_outlined),
                      title: const Text('Content Analytics'),
                      subtitle: const Text(
                        'Track your performance and engagement',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AnalyticsDashboardScreen(),
                          ),
                        );
                      },
                    ),

                    _buildSectionHeader(context, 'Notifications'),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.notifications_active_outlined,
                      ),
                      title: const Text('Enable Notifications'),
                      subtitle: const Text(
                        'Receive alerts for likes, follows, etc.',
                      ),
                      value: notificationsEnabled,
                      onChanged: (bool value) async {
                        await _userService.updateNotificationSettings(
                          userId,
                          value,
                        );
                        setState(() {});
                      },
                    ),

                    _buildSectionHeader(context, 'Activities'),
                    ListTile(
                      leading: const Icon(Icons.favorite_outline),
                      title: const Text('Liked Posts'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ActivityManagementScreen(
                              initialTabIndex: 0,
                            ),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.bookmark_outline),
                      title: const Text('Saved Posts'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ActivityManagementScreen(
                              initialTabIndex: 1,
                            ),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.person_off_outlined),
                      title: const Text('Muted Authors'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ActivityManagementScreen(
                              initialTabIndex: 2,
                            ),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.visibility_off_outlined),
                      title: const Text('Muted Posts'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ActivityManagementScreen(
                              initialTabIndex: 3,
                            ),
                          ),
                        );
                      },
                    ),

                    _buildSectionHeader(context, 'Privacy & Safety'),
                    ListTile(
                      leading: const Icon(Icons.block_flipped),
                      title: const Text('Blocked Users'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ActivityManagementScreen(
                              initialTabIndex: 4,
                            ),
                          ),
                        );
                      },
                    ),

                    _buildSectionHeader(context, 'Preferences & Appearance'),
                    SwitchListTile(
                      secondary: const Icon(Icons.play_circle_outline),
                      title: const Text('Media Autoplay'),
                      subtitle: const Text(
                        'Videos and audios play automatically in feeds',
                      ),
                      value: autoPlayEnabled,
                      onChanged: (bool value) async {
                        await _userService.updateAutoPlaySettings(
                          userId,
                          value,
                        );
                        setState(() {});
                      },
                    ),
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: themeModeNotifier,
                      builder: (context, mode, child) {
                        String subtitle =
                            'System Default (Matches device theme)';
                        IconData icon = Icons.brightness_auto;
                        if (mode == ThemeMode.light) {
                          subtitle = 'Light Mode (Bright theme)';
                          icon = Icons.light_mode_outlined;
                        } else if (mode == ThemeMode.dark) {
                          subtitle = 'Dark Mode (AMOLED theme)';
                          icon = Icons.dark_mode_outlined;
                        }

                        return ListTile(
                          leading: Icon(icon),
                          title: const Text('Theme & Appearance'),
                          subtitle: Text(subtitle),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _showThemeOptionsDialog(context, mode),
                        );
                      },
                    ),

                    _buildSectionHeader(context, 'About'),
                    ListTile(
                      leading: const Icon(Icons.explore_outlined),
                      title: const Text('App walkthrough'),
                      subtitle: const Text('See how to explore Starpage'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        AppWalkthrough.show(
                          context,
                          onSelectTab: (index) {
                            navigator.pop();
                            navigator.pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => MainApp(initialIndex: index),
                              ),
                            );
                          },
                          onCreatePost: () {
                            navigator.pop();
                            navigator.pushNamed('/create-post');
                          },
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.star_rate_outlined),
                      title: const Text('Rate Starpage'),
                      subtitle: const Text('Leave us a rating or feedback'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        ReviewService().showRatingDialog(context);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('Starpage Version'),
                      trailing: const Text(
                        '1.1.18+24',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),

                    const SizedBox(height: 32),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: OutlinedButton.icon(
                        onPressed: () => _showAddAccountOptions(context),
                        icon: const Icon(Icons.person_add_alt_1_outlined),
                        label: const Text('Add or Create Account'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: OutlinedButton(
                        onPressed: () => _showLogoutDialog(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Logout'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextButton(
                        onPressed: () => _showDeleteAccountDialog(context),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red.withValues(alpha: 0.7),
                        ),
                        child: const Text('Delete Account'),
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account'),
        content: const Text(
          'Are you sure you want to delete your account? This action is permanent and cannot be undone. All your data will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(context);
              try {
                Navigator.pop(ctx);
                await AuthService().deleteAccount();
                if (mounted) {
                  navigator.pushNamedAndRemoveUntil('/login', (route) => false);
                }
              } catch (e) {
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        'Error deleting account: ${e.toString().contains('requires-recent-login') ? 'Please log out and log in again before deleting your account for security.' : e.toString()}',
                      ),
                    ),
                  );
                }
              }
            },
            child: const Text(
              'Delete Forever',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final navigator = Navigator.of(context);
              Navigator.pop(ctx);
              navigator.pushNamedAndRemoveUntil('/login', (route) => false);
              AuthService().logout().ignore();
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showThemeOptionsDialog(BuildContext context, ThemeMode currentMode) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Theme & Appearance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.brightness_auto),
              title: const Text('System Default'),
              subtitle: const Text('Match device theme settings'),
              trailing: currentMode == ThemeMode.system
                  ? const Icon(Icons.check_circle, color: Colors.blueAccent)
                  : null,
              onTap: () {
                updateThemeMode(ThemeMode.system);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.light_mode_outlined),
              title: const Text('Light Theme'),
              subtitle: const Text('Bright, clear appearance'),
              trailing: currentMode == ThemeMode.light
                  ? const Icon(Icons.check_circle, color: Colors.blueAccent)
                  : null,
              onTap: () {
                updateThemeMode(ThemeMode.light);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.dark_mode_outlined),
              title: const Text('Dark Theme'),
              subtitle: const Text('Sleek AMOLED dark appearance'),
              trailing: currentMode == ThemeMode.dark
                  ? const Icon(Icons.check_circle, color: Colors.blueAccent)
                  : null,
              onTap: () {
                updateThemeMode(ThemeMode.dark);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAddAccountOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final theme = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[400],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Add or Create Account',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Choose an option to sign in with another account or create a new Starpage account.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.login_outlined,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  title: const Text('Log In to Existing Account'),
                  subtitle: const Text(
                    'Sign in with a different Starpage account',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final navigator = Navigator.of(context);
                    await AuthService().logout();
                    if (mounted) {
                      navigator.pushNamedAndRemoveUntil(
                        '/login',
                        (route) => false,
                      );
                    }
                  },
                ),
                const Divider(),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.person_add_alt_1_outlined,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  title: const Text('Create New Account'),
                  subtitle: const Text(
                    'Register a brand new Starpage creator profile',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final navigator = Navigator.of(context);
                    await AuthService().logout();
                    if (mounted) {
                      navigator.pushNamedAndRemoveUntil(
                        '/signup',
                        (route) => false,
                      );
                    }
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }
}
