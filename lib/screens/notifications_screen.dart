import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
import '../services/post_service.dart';
import '../utils/animation_utils.dart';
import '../screens/profile_screen.dart';
import '../screens/chat_screen.dart';
import '../widgets/post_details_sheet.dart';
import '../widgets/author_profile_avatar.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => NotificationsScreenState();
}

class NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ScrollController scrollController = ScrollController();
  static const _storage = FlutterSecureStorage();
  List<NotificationModel>? _cachedNotifications;

  @override
  void initState() {
    super.initState();
    _loadCachedNotifications();
  }

  Future<void> _loadCachedNotifications() async {
    try {
      final jsonStr = await _storage.read(key: 'cached_notifications');
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final List decoded = jsonDecode(jsonStr);
        final cached = decoded
            .map(
              (item) =>
                  NotificationModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList();

        if (mounted && cached.isNotEmpty && _cachedNotifications == null) {
          setState(() {
            _cachedNotifications = cached;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading cached notifications: $e');
    }
  }

  Future<void> _saveNotificationsToStorage(
    List<NotificationModel> notifications,
  ) async {
    try {
      if (notifications.isEmpty) return;
      final data = notifications.take(30).map((n) => n.toJson()).toList();
      await _storage.write(
        key: 'cached_notifications',
        value: jsonEncode(data),
      );
    } catch (e) {
      debugPrint('Error saving notifications: $e');
    }
  }

  void scrollToTop() {
    if (scrollController.hasClients) {
      scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Notifications'),
          centerTitle: true,
          elevation: 0,
        ),
        body: _LoginPromptBody(
          icon: Icons.notifications_outlined,
          message: 'Log in to see your notifications.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: const AuthorProfileAvatar(),
        title: const Text('Notifications'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all),
            tooltip: 'Mark all as read',
            onPressed: () async {
              await _notificationService.markAllAsRead(userId);
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'settings') {
                Navigator.of(context).pushNamed('/settings');
              } else if (value == 'delete_all') {
                _showDeleteAllDialog(context, userId);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined),
                    SizedBox(width: 8),
                    Text('Settings'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete_all',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep_outlined, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Delete all', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: StreamBuilder<List<NotificationModel>>(
        stream: _notificationService.getNotificationsStream(userId),
        builder: (context, snapshot) {
          if (snapshot.hasData && snapshot.data!.isNotEmpty) {
            _cachedNotifications = snapshot.data;
            _saveNotificationsToStorage(snapshot.data!);
          }

          if (snapshot.hasError &&
              (_cachedNotifications == null || _cachedNotifications!.isEmpty)) {
            debugPrint('Notifications error: ${snapshot.error}');
            return const Center(child: Text('Unable to load notifications.'));
          }

          final notifications = _cachedNotifications ?? snapshot.data ?? [];

          if (notifications.isEmpty) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No notifications yet',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'When people follow you, like your posts,\nor comment, you\'ll see it here.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              await Future.delayed(const Duration(milliseconds: 400));
              if (mounted) setState(() {});
            },
            child: ListView.builder(
              controller: scrollController,
              itemCount: notifications.length,
              physics: const BouncingScrollPhysics(),
              itemBuilder: (context, index) {
                return AnimationUtils.slideUpAnimation(
                  duration: const Duration(milliseconds: 400),
                  delayMilliseconds: index * 50,
                  child: _buildNotificationItem(
                    context,
                    notifications[index],
                    userId,
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildNotificationItem(
    BuildContext context,
    NotificationModel notification,
    String currentUserId,
  ) {
    return _NotificationItem(
      key: ValueKey(notification.notificationId),
      notification: notification,
      currentUserId: currentUserId,
    );
  }

  void _showDeleteAllDialog(BuildContext context, String userId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete All Notifications'),
        content: const Text(
          'Are you sure you want to delete all your notifications? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.pop(ctx);
              await _notificationService.deleteAllNotifications(userId);
              if (!mounted) return;
              messenger.showSnackBar(
                const SnackBar(content: Text('All notifications deleted')),
              );
            },
            child: const Text(
              'Delete All',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationItem extends StatefulWidget {
  final NotificationModel notification;
  final String currentUserId;

  const _NotificationItem({
    super.key,
    required this.notification,
    required this.currentUserId,
  });

  @override
  State<_NotificationItem> createState() => _NotificationItemState();
}

class _NotificationItemState extends State<_NotificationItem>
    with AutomaticKeepAliveClientMixin {
  final NotificationService _notificationService = NotificationService();

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final notification = widget.notification;
    final currentUserId = widget.currentUserId;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final Color backgroundColor = notification.isRead
        ? Colors.transparent
        : theme.colorScheme.primary.withValues(alpha: isDark ? 0.2 : 0.08);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      color: backgroundColor,
      child: ListTile(
        leading: GestureDetector(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) =>
                    ProfileScreen(userId: notification.triggeredBy),
              ),
            );
          },
          child: AnimatedScale(
            duration: const Duration(milliseconds: 300),
            scale: notification.isRead ? 1.0 : 1.05,
            child: CircleAvatar(
              backgroundImage: notification.triggeredByImageUrl != null
                  ? CachedNetworkImageProvider(
                      notification.triggeredByImageUrl!,
                    )
                  : null,
              child: notification.triggeredByImageUrl == null
                  ? const Icon(Icons.person)
                  : null,
            ),
          ),
        ),
        title: Text(
          notification.content,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: notification.isRead
                ? FontWeight.normal
                : FontWeight.w600,
          ),
        ),
        subtitle: Text(
          _formatTime(notification.createdAt),
          style: Theme.of(context).textTheme.labelSmall,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!notification.isRead)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              splashRadius: 24,
              icon: const Icon(Icons.more_vert, size: 22),
              onSelected: (value) async {
                final messenger = ScaffoldMessenger.of(context);
                if (value == 'delete') {
                  await _notificationService.deleteNotification(
                    currentUserId,
                    notification.notificationId,
                  );
                  if (!mounted) return;
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Notification deleted')),
                  );
                } else if (value == 'mark_read') {
                  await _notificationService.markAsRead(
                    currentUserId,
                    notification.notificationId,
                  );
                }
              },
              itemBuilder: (context) => [
                if (!notification.isRead)
                  const PopupMenuItem(
                    value: 'mark_read',
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline),
                        SizedBox(width: 8),
                        Text('Mark as read'),
                      ],
                    ),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, color: Colors.red),
                      SizedBox(width: 8),
                      Text('Delete', style: TextStyle(color: Colors.red)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        onTap: () async {
          // Mark as read
          if (!notification.isRead) {
            await _notificationService.markAsRead(
              currentUserId,
              notification.notificationId,
            );
          }

          if (!context.mounted) return;
          final navigator = Navigator.of(context);

          // Navigate based on notification type
          if (notification.type == 'follow') {
            navigator.push(
              MaterialPageRoute(
                builder: (context) =>
                    ProfileScreen(userId: notification.triggeredBy),
              ),
            );
          } else if (notification.type == 'message') {
            navigator.push(
              MaterialPageRoute(
                builder: (context) => ChatScreen(
                  conversationId: _getConversationId(
                    currentUserId,
                    notification.triggeredBy,
                  ),
                  otherUserId: notification.triggeredBy,
                  otherUserName: notification.triggeredByName,
                ),
              ),
            );
          } else if (notification.type == 'like_post' ||
              notification.type == 'comment' ||
              notification.type == 'mention_followers' ||
              notification.type == 'mention_user' ||
              notification.type == 'repost_post' ||
              notification.type == 'like_comment') {
            if (notification.postId != null && context.mounted) {
              await _openPostDetails(
                context,
                notification.postId!,
                currentUserId,
              );
            }
          }
        },
        onLongPress: () {
          _showNotificationMenu(context, notification, currentUserId);
        },
      ),
    );
  }

  String _getConversationId(String userId1, String userId2) {
    final ids = [userId1, userId2]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  Future<void> _openPostDetails(
    BuildContext context,
    String postId,
    String currentUserId,
  ) async {
    try {
      // Show loading indicator
      if (!context.mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(child: CircularProgressIndicator()),
      );

      final post = await PostService().getPost(postId);

      if (!context.mounted) return;
      Navigator.of(context).pop(); // Dismiss loading indicator

      if (post != null) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (sheetContext) => DraggableScrollableSheet(
            expand: false,
            minChildSize: 0.3,
            maxChildSize: 0.85,
            builder: (sheetContext, scrollController) => PostDetailsSheet(
              post: post,
              currentUserId: currentUserId,
              scrollController: scrollController,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This post is no longer available.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        // Only try to pop if we might still be showing the dialog
        // This is tricky without a more robust state management,
        // but adding context.mounted check helps.
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading post: $e')));
      }
    }
  }

  void _showNotificationMenu(
    BuildContext context,
    NotificationModel notification,
    String currentUserId,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Delete'),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(ctx);
                await _notificationService.deleteNotification(
                  currentUserId,
                  notification.notificationId,
                );
                if (!mounted) return;
                messenger.showSnackBar(
                  const SnackBar(content: Text('Notification deleted')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${dateTime.month}/${dateTime.day}/${dateTime.year}';
    }
  }
}

/// Reusable login prompt shown in place of screens that need authentication.
class _LoginPromptBody extends StatelessWidget {
  final IconData icon;
  final String message;
  const _LoginPromptBody({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: cs.primaryContainer,
              child: Icon(icon, size: 40, color: cs.primary),
            ),
            const SizedBox(height: 20),
            Text(message, textAlign: TextAlign.center, style: tt.bodyLarge),
            const SizedBox(height: 28),
            SizedBox(
              width: 200,
              child: FilledButton(
                onPressed: () => Navigator.of(
                  context,
                  rootNavigator: true,
                ).pushNamed('/login'),
                child: const Text('Log In'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 200,
              child: OutlinedButton(
                onPressed: () => Navigator.of(
                  context,
                  rootNavigator: true,
                ).pushNamed('/signup'),
                child: const Text('Create Account'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
