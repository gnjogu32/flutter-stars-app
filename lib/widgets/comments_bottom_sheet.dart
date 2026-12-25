import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import '../models/comment_model.dart';
import '../models/user_model.dart';
import '../services/comment_service.dart';
import '../services/user_service.dart';
import '../services/media_service.dart';
import '../services/content_moderation_service.dart';
import '../utils/mention_utils.dart';
import '../utils/auth_guard.dart';
import '../utils/time_utils.dart';
import '../utils/gif_utils.dart';
import '../screens/profile_screen.dart';

void _openCommentAuthorProfile(BuildContext context, String userId) {
  if (userId.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute(builder: (context) => ProfileScreen(userId: userId)),
  );
}

class CommentComposerFooter extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isSending;
  final VoidCallback onSend;
  final VoidCallback onAddMedia;
  final VoidCallback onPickGif;
  final int charCount;
  final bool isOverLimit;
  final String? replyToName;
  final String? replyToContent;
  final VoidCallback? onCancelReply;

  const CommentComposerFooter({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isSending,
    required this.onSend,
    required this.onAddMedia,
    required this.onPickGif,
    required this.charCount,
    required this.isOverLimit,
    this.replyToName,
    this.replyToContent,
    this.onCancelReply,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      elevation: 8,
      color: theme.colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 1,
            color: theme.dividerColor.withValues(alpha: 0.6),
          ),
          if (replyToName != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                border: Border(
                  top: BorderSide(color: theme.dividerColor, width: 0.5),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.reply, size: 16, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Replying to $replyToName',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if ((replyToContent ?? '').isNotEmpty)
                          Text(
                            replyToContent!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (onCancelReply != null)
                    IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: onCancelReply,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 8, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    minLines: 1,
                    maxLines: 3,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Add a comment...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: isSending ? null : onSend,
                  icon: isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.send,
                          color: theme.colorScheme.primary,
                          size: 22,
                        ),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 8, 4),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  onPressed: onAddMedia,
                  tooltip: 'Add media',
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(8),
                ),
                IconButton(
                  icon: const Icon(Icons.gif_box_outlined, size: 18),
                  onPressed: onPickGif,
                  tooltip: 'Search GIFs',
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(8),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    '$charCount/280',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isOverLimit ? Colors.red : theme.hintColor,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CommentsBottomSheet extends StatefulWidget {
  final String postId;
  final String postAuthorId;
  final String currentUserId;
  final String? postContent;
  final bool autoFocus;
  final ScrollController? scrollController;

  const CommentsBottomSheet({
    super.key,
    required this.postId,
    required this.postAuthorId,
    required this.currentUserId,
    this.postContent,
    this.autoFocus = false,
    this.scrollController,
  });

  @override
  State<CommentsBottomSheet> createState() => _CommentsBottomSheetState();
}

class _CommentsBottomSheetState extends State<CommentsBottomSheet> {
  final CommentService _commentService = CommentService();
  final UserService _userService = UserService();
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();
  final MediaService _mediaService = MediaService();
  bool _isSending = false;

  CommentModel? _replyTo;
  XFile? _selectedMedia;
  bool _isSelectedVideo = false;
  String? _selectedGifUrl;
  bool _isUploading = false;
  final Set<String> _expandedCommentIds = {};

  List<UserModel> _mentionableUsers = [];
  List<UserModel> _filteredMentionUsers = [];
  String? _activeMentionQuery;
  bool _isLoadingMentionUsers = false;

  @override
  void initState() {
    super.initState();
    _commentController.addListener(_handleMentionInputChanged);
    _commentController.addListener(_onTextChanged);
    if (widget.autoFocus) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _commentFocusNode.requestFocus();
      });
    }
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _commentController.removeListener(_handleMentionInputChanged);
    _commentController.removeListener(_onTextChanged);
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  Future<void> _ensureMentionableUsersLoaded() async {
    if (_mentionableUsers.isNotEmpty || _isLoadingMentionUsers) return;
    _isLoadingMentionUsers = true;
    try {
      final users = await _userService.getAllUsers();
      if (mounted) setState(() => _mentionableUsers = users);
    } finally {
      _isLoadingMentionUsers = false;
    }
  }

  void _handleMentionInputChanged() async {
    final query = MentionUtils.activeMentionQuery(
      _commentController.text,
      _commentController.selection,
    );
    if (query == null) {
      if (_activeMentionQuery != null || _filteredMentionUsers.isNotEmpty) {
        setState(() {
          _activeMentionQuery = null;
          _filteredMentionUsers = const [];
        });
      }
      return;
    }
    await _ensureMentionableUsersLoaded();
    if (!mounted) return;
    final normalizedQuery = query.toLowerCase();
    final matchingUsers = _mentionableUsers
        .where((user) {
          if (user.uid == widget.currentUserId) return false;
          final handle =
              user.username ??
              MentionUtils.normalizeDisplayNameToHandle(user.displayName);
          return normalizedQuery.isEmpty ||
              handle.startsWith(normalizedQuery) ||
              user.displayName.toLowerCase().contains(normalizedQuery);
        })
        .take(5)
        .toList();
    setState(() {
      _activeMentionQuery = query;
      _filteredMentionUsers = matchingUsers;
    });
  }

  void _insertMentionHandle(String handle) {
    _commentController.value = MentionUtils.insertMention(
      text: _commentController.text,
      selection: _commentController.selection,
      handle: handle,
    );
    setState(() {
      _activeMentionQuery = null;
      _filteredMentionUsers = const [];
    });
    _commentFocusNode.requestFocus();
  }

  Future<void> _sendComment() async {
    HapticFeedback.lightImpact();
    final content = _commentController.text.trim();
    if (content.isEmpty && _selectedMedia == null && _selectedGifUrl == null) {
      return;
    }
    if (!await AuthGuard.check(context, widget.currentUserId)) return;
    setState(() => _isSending = true);
    try {
      String? imageUrl = _selectedGifUrl;
      String? videoUrl;

      if (_selectedMedia != null) {
        setState(() => _isUploading = true);
        final downloadUrl = await _mediaService.uploadCommentMedia(
          widget.postId,
          _selectedMedia!,
        );
        if (_isSelectedVideo) {
          videoUrl = downloadUrl;
        } else {
          imageUrl = downloadUrl;
        }
        setState(() => _isUploading = false);
      }

      final currentUser = await _userService.getUser(widget.currentUserId);
      if (currentUser == null) throw Exception('Profile not found');
      final parentId = _replyTo != null
          ? (_replyTo!.parentId.isEmpty
                ? _replyTo!.commentId
                : _replyTo!.parentId)
          : '';

      await _commentService.addComment(
        postId: widget.postId,
        authorId: widget.currentUserId,
        authorName: currentUser.displayName,
        authorUsername: currentUser.username,
        authorImageUrl: currentUser.profileImageUrl,
        content: content,
        imageUrl: imageUrl,
        videoUrl: videoUrl,
        postAuthorId: widget.postAuthorId,
        parentId: parentId,
        replyToName: _replyTo?.authorName,
      );

      if (parentId.isNotEmpty) {
        _expandedCommentIds.add(parentId);
      }

      _commentController.clear();
      setState(() {
        _replyTo = null;
        _selectedMedia = null;
        _isSelectedVideo = false;
        _selectedGifUrl = null;
        _isSending = false;
      });
      _commentFocusNode.unfocus();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSending = false;
          _isUploading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to post comment.')),
        );
      }
    }
  }

  Future<void> _pickMedia(ImageSource source, {bool isVideo = false}) async {
    HapticFeedback.selectionClick();
    final picker = ImagePicker();
    final media = isVideo
        ? await picker.pickVideo(source: source)
        : await picker.pickImage(source: source, imageQuality: 70);

    if (media != null) {
      setState(() {
        _selectedMedia = media;
        _isSelectedVideo = isVideo;
        _selectedGifUrl = null;
      });
    }
  }

  void _showMediaSourceSelector() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pick Image'),
              onTap: () {
                Navigator.pop(context);
                _pickMedia(ImageSource.gallery, isVideo: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: const Text('Pick Video'),
              onTap: () {
                Navigator.pop(context);
                _pickMedia(ImageSource.gallery, isVideo: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(context);
                _pickMedia(ImageSource.camera, isVideo: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Record Video'),
              onTap: () {
                Navigator.pop(context);
                _pickMedia(ImageSource.camera, isVideo: true);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showGifPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _GifPickerSheet(
        onGifSelected: (url) {
          setState(() {
            _selectedGifUrl = GifUtils.normalizeGifUrl(url);
            _selectedMedia = null;
          });
        },
      ),
    );
  }

  void _editComment(BuildContext context, CommentModel comment) async {
    final controller = TextEditingController(text: comment.content);
    final newContent = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Comment'),
        content: TextField(
          controller: controller,
          maxLines: null,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Edit your comment...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (newContent != null &&
        newContent.isNotEmpty &&
        newContent != comment.content) {
      await _commentService.updateComment(
        commentId: comment.commentId,
        content: newContent,
        authorId: widget.currentUserId,
      );
    }
  }

  Widget _buildMentionSuggestions() {
    if (_activeMentionQuery == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final showFollowers = 'followers'.startsWith(
      _activeMentionQuery!.toLowerCase(),
    );

    if (!showFollowers && _filteredMentionUsers.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      constraints: const BoxConstraints(maxHeight: 180),
      color: theme.colorScheme.surface,
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: [
          if (showFollowers)
            ListTile(
              dense: true,
              leading: const Icon(Icons.campaign_outlined),
              title: const Text('@followers'),
              onTap: () => _insertMentionHandle('followers'),
            ),
          ..._filteredMentionUsers.map((user) {
            final handle =
                user.username ??
                MentionUtils.normalizeDisplayNameToHandle(user.displayName);
            return ListTile(
              leading: CircleAvatar(
                radius: 14,
                backgroundImage: user.profileImageUrl != null
                    ? CachedNetworkImageProvider(user.profileImageUrl!)
                    : null,
                child: user.profileImageUrl == null
                    ? const Icon(Icons.person, size: 14)
                    : null,
              ),
              title: Text(
                user.displayName,
                style: const TextStyle(fontSize: 13),
              ),
              subtitle: Text('@$handle', style: const TextStyle(fontSize: 11)),
              onTap: () => _insertMentionHandle(handle),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 6),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
              child: Row(
                children: [
                  Text(
                    'Comments',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(context),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.all(6),
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            Expanded(
              child: StreamBuilder<List<CommentModel>>(
                stream: _commentService.getCommentsByPost(widget.postId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final comments = snapshot.data ?? [];
                  if (comments.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.comment_outlined,
                              size: 48,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'No comments yet. Start the conversation!',
                              style: TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView.builder(
                    controller: widget.scrollController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: comments.length,
                    itemBuilder: (context, index) => _CommentItem(
                      comment: comments[index],
                      currentUserId: widget.currentUserId,
                      postAuthorId: widget.postAuthorId,
                      isExpanded: _expandedCommentIds.contains(
                        comments[index].commentId,
                      ),
                      onToggleExpand: (expanded) {
                        setState(() {
                          if (expanded) {
                            _expandedCommentIds.add(comments[index].commentId);
                          } else {
                            _expandedCommentIds.remove(
                              comments[index].commentId,
                            );
                          }
                        });
                      },
                      onReply: (comment) {
                        setState(() => _replyTo = comment);
                        _commentFocusNode.requestFocus();
                      },
                      commentService: _commentService,
                    ),
                  );
                },
              ),
            ),

            if (_isUploading) const LinearProgressIndicator(minHeight: 2),

            // Footer Interaction Area
            _buildMentionSuggestions(),
            if (_selectedMedia != null || _selectedGifUrl != null)
              Container(
                height: 90,
                padding: const EdgeInsets.all(8),
                alignment: Alignment.centerLeft,
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _selectedGifUrl != null
                          ? CachedNetworkImage(
                              imageUrl: _selectedGifUrl!,
                              height: 70,
                              width: 70,
                              fit: BoxFit.cover,
                            )
                          : (_isSelectedVideo
                                ? Container(
                                    height: 70,
                                    width: 70,
                                    color: Colors.black87,
                                    child: const Icon(
                                      Icons.videocam,
                                      color: Colors.white,
                                    ),
                                  )
                                : Image.file(
                                    File(_selectedMedia!.path),
                                    height: 70,
                                    width: 70,
                                    fit: BoxFit.cover,
                                  )),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _selectedMedia = null;
                          _isSelectedVideo = false;
                          _selectedGifUrl = null;
                        }),
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    if (_isUploading)
                      const Positioned.fill(
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                  ],
                ),
              ),
            CommentComposerFooter(
              controller: _commentController,
              focusNode: _commentFocusNode,
              isSending: _isSending,
              onSend: _sendComment,
              onAddMedia: _showMediaSourceSelector,
              onPickGif: _showGifPicker,
              charCount: _commentController.text.length,
              isOverLimit: _commentController.text.length > 280,
              replyToName: _replyTo?.authorName,
              replyToContent: _replyTo?.content,
              onCancelReply: _replyTo == null
                  ? null
                  : () => setState(() => _replyTo = null),
            ),
          ],
        ),
      ),
    );
  }
}

class _GifPickerSheet extends StatefulWidget {
  final Function(String) onGifSelected;
  const _GifPickerSheet({required this.onGifSelected});

  @override
  State<_GifPickerSheet> createState() => _GifPickerSheetState();
}

class _GifPickerSheetState extends State<_GifPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  List<String> _gifs = [];
  bool _isLoading = false;
  String? _error;
  final String _apiKey = 'dc6zaTOxFJmzC';

  static const List<String> _fallbackGifs = [
    'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExOHY5bXF6ZXZydzV1bnlhODFxbDZ0bWR0dzg1ZzJrdWFmZzBnNXRzeSZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/3o7TKSjRrfIPjeiVyM/giphy.gif',
    'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExbDVqbmphZXR0ZWpncXRzZGVsaDVmNjkyOTZoc2NldnR0NDRsaWpycyZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/l0HlHFRiuvosevAYU/giphy.gif',
    'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExMjdyOTc5bnkydzEzbTVjNzF6eDE4MWE3OHl1Mm9pdHBxejExYmVndSZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/10UeedrT5M6TX2/giphy.gif',
    'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExM3ZtMmF0dWFwcnpzOHpzYmxnaWF2dTVxdG0ybXhldDlhMWZtZXZ1biZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/g9582DNuQppxC/giphy.gif',
    'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExcnk3aW1sYmlocjE2cnkxMWpobmFnOWRxd3o5ZWFicWRsa2Y1MXg0ZSZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/l0AMJzvhOiyJVfqLu/giphy.gif',
    'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExNWYwZmV0MGJ3azJldWRmZHdxOTQ1ZzB6Zms5azFnd3ExOXJtMnBsYiZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/26u4cqiYI30juCOGY/giphy.gif',
    'https://upload.wikimedia.org/wikipedia/commons/2/2c/Rotating_earth_%28large%29.gif',
    'https://upload.wikimedia.org/wikipedia/commons/7/71/Chess_anim.gif',
  ];

  static final Map<String, List<String>> _categorizedGifs = {
    'funny': [
      'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExOHY5bXF6ZXZydzV1bnlhODFxbDZ0bWR0dzg1ZzJrdWFmZzBnNXRzeSZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/3o7TKSjRrfIPjeiVyM/giphy.gif',
      'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExNWYwZmV0MGJ3azJldWRmZHdxOTQ1ZzB6Zms5azFnd3ExOXJtMnBsYiZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/26u4cqiYI30juCOGY/giphy.gif',
    ],
    'dance': [
      'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExMjdyOTc5bnkydzEzbTVjNzF6eDE4MWE3OHl1Mm9pdHBxejExYmVndSZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/10UeedrT5M6TX2/giphy.gif',
      'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExcnk3aW1sYmlocjE2cnkxMWpobmFnOWRxd3o5ZWFicWRsa2Y1MXg0ZSZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/l0AMJzvhOiyJVfqLu/giphy.gif',
    ],
    'happy': [
      'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExM3ZtMmF0dWFwcnpzOHpzYmxnaWF2dTVxdG0ybXhldDlhMWZtZXZ1biZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/g9582DNuQppxC/giphy.gif',
      'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExOHY5bXF6ZXZydzV1bnlhODFxbDZ0bWR0dzg1ZzJrdWFmZzBnNXRzeSZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/3o7TKSjRrfIPjeiVyM/giphy.gif',
    ],
    'love': [
      'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExM3ZtMmF0dWFwcnpzOHpzYmxnaWF2dTVxdG0ybXhldDlhMWZtZXZ1biZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/g9582DNuQppxC/giphy.gif',
      'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExNWYwZmV0MGJ3azJldWRmZHdxOTQ1ZzB6Zms5azFnd3ExOXJtMnBsYiZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/26u4cqiYI30juCOGY/giphy.gif',
    ],
    'fire': [
      'https://media.giphy.com/media/v1.Y2lkPTc5MGI3NjExcnk3aW1sYmlocjE2cnkxMWpobmFnOWRxd3o5ZWFicWRsa2Y1MXg0ZSZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/l0AMJzvhOiyJVfqLu/giphy.gif',
      'https://upload.wikimedia.org/wikipedia/commons/2/2c/Rotating_earth_%28large%29.gif',
    ],
    'star': [
      'https://upload.wikimedia.org/wikipedia/commons/2/2c/Rotating_earth_%28large%29.gif',
      'https://upload.wikimedia.org/wikipedia/commons/7/71/Chess_anim.gif',
    ],
  };

  @override
  void initState() {
    super.initState();
    _fetchTrendingGifs();
  }

  Future<void> _fetchTrendingGifs() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final client = HttpClient();
      final uri = Uri.parse(
        "https://api.giphy.com/v1/gifs/trending?api_key=$_apiKey&limit=20&rating=g",
      );
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final data = jsonDecode(body);
        final List results = data['data'];
        if (mounted) {
          setState(() {
            _gifs = results
                .map((g) => g['images']['fixed_height_small']['url'] as String)
                .toList();
            _isLoading = false;
          });
        }
      } else {
        _useFallbackGifs();
      }
    } catch (_) {
      _useFallbackGifs();
    }
  }

  void _useFallbackGifs([String? query]) {
    if (!mounted) return;
    setState(() {
      if (query != null && query.trim().isNotEmpty) {
        final normalized = GifUtils.normalizeGifUrl(query);
        final q = query.trim().toLowerCase();
        if (q.startsWith('http') ||
            q.endsWith('.gif') ||
            q.contains('giphy.com') ||
            q.contains('tenor.com')) {
          _gifs = [normalized, ..._fallbackGifs];
        } else {
          final matches = <String>[];
          _categorizedGifs.forEach((key, list) {
            if (key.contains(q) || q.contains(key)) {
              matches.addAll(list);
            }
          });
          if (matches.isNotEmpty) {
            _gifs = matches.toSet().toList();
          } else {
            _gifs = _fallbackGifs;
          }
        }
      } else {
        _gifs = _fallbackGifs;
      }
      _isLoading = false;
      _error = null;
    });
  }

  Future<void> _searchGifs(String query) async {
    if (query.isEmpty) {
      _fetchTrendingGifs();
      return;
    }
    if (query.startsWith('http') || query.endsWith('.gif')) {
      _useFallbackGifs(query);
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final client = HttpClient();
      final uri = Uri.parse(
        "https://api.giphy.com/v1/gifs/search?api_key=$_apiKey&q=${Uri.encodeComponent(query)}&limit=20&rating=g",
      );
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final data = jsonDecode(body);
        final List results = data['data'];
        if (mounted) {
          setState(() {
            _gifs = results
                .map((g) => g['images']['fixed_height_small']['url'] as String)
                .toList();
            _isLoading = false;
          });
        }
      } else {
        _useFallbackGifs(query);
      }
    } catch (_) {
      _useFallbackGifs(query);
    }
  }

  Widget _buildCategoryChips(ThemeData theme) {
    final categories = [
      'Trending',
      'Funny',
      'Dance',
      'Happy',
      'Love',
      'Fire',
      'Star',
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Row(
        children: categories.map((cat) {
          final isSelected =
              _searchController.text.toLowerCase() == cat.toLowerCase() ||
              (_searchController.text.isEmpty && cat == 'Trending');
          return Padding(
            padding: const EdgeInsets.only(right: 6.0),
            child: ChoiceChip(
              label: Text(cat, style: const TextStyle(fontSize: 12)),
              selected: isSelected,
              onSelected: (_) {
                if (cat == 'Trending') {
                  _searchController.clear();
                  _fetchTrendingGifs();
                } else {
                  _searchController.text = cat;
                  _searchGifs(cat);
                }
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search GIPHY or paste GIF URL...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: _searchGifs,
              ),
            ),
            _buildCategoryChips(theme),
            const SizedBox(height: 8),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? const Center(child: Text('Unable to load GIFs.'))
                  : GridView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.all(8),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            childAspectRatio: 1.5,
                          ),
                      itemCount: _gifs.length,
                      itemBuilder: (context, index) => GestureDetector(
                        onTap: () {
                          widget.onGifSelected(_gifs[index]);
                          Navigator.pop(context);
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: _gifs[index],
                            fit: BoxFit.cover,
                            memCacheWidth: 360,
                            memCacheHeight: 240,
                            placeholder: (context, url) => Container(
                              color: Colors.grey[200],
                              child: const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: Text(
                'Powered by GIPHY',
                style: TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentItem extends StatelessWidget {
  final CommentModel comment;
  final String currentUserId;
  final String postAuthorId;
  final Function(CommentModel) onReply;
  final CommentService commentService;
  final bool isExpanded;
  final Function(bool) onToggleExpand;

  const _CommentItem({
    required this.comment,
    required this.currentUserId,
    required this.postAuthorId,
    required this.onReply,
    required this.commentService,
    required this.isExpanded,
    required this.onToggleExpand,
  });

  void _showActionMenu(BuildContext context, CommentModel comment) {
    final isAuthor = currentUserId == comment.authorId;
    final isPostAuthor = currentUserId == postAuthorId;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1A1D23) : null,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isPostAuthor) ...[
              ListTile(
                leading: Icon(
                  comment.isPinned ? Icons.push_pin_outlined : Icons.push_pin,
                  color: theme.colorScheme.primary,
                ),
                title: Text(comment.isPinned ? 'Unpin Comment' : 'Pin Comment'),
                onTap: () async {
                  Navigator.pop(context);
                  try {
                    await commentService.pinComment(
                      postId: comment.postId,
                      commentId: comment.commentId,
                      isPinned: !comment.isPinned,
                      postAuthorId: postAuthorId,
                      currentUserId: currentUserId,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            comment.isPinned
                                ? 'Comment unpinned'
                                : 'Comment pinned by author',
                          ),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  }
                },
              ),
            ],
            if (isAuthor) ...[
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('Edit Comment'),
                onTap: () {
                  Navigator.pop(context);
                  _triggerEdit(context, comment);
                },
              ),
            ],
            if (isAuthor || isPostAuthor) ...[
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: Text(
                  isAuthor ? 'Delete Comment' : 'Remove Comment (Creator)',
                  style: const TextStyle(color: Colors.red),
                ),
                onTap: () async {
                  Navigator.pop(context);
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete Comment'),
                      content: const Text(
                        'Are you sure? This cannot be undone.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text(
                            'Delete',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    await commentService.deleteComment(
                      commentId: comment.commentId,
                      postId: comment.postId,
                    );
                  }
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy Text'),
              onTap: () {
                Navigator.pop(context);
                Clipboard.setData(ClipboardData(text: comment.content));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied to clipboard')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _triggerEdit(BuildContext context, CommentModel comment) {
    final state = context.findAncestorStateOfType<_CommentsBottomSheetState>();
    if (state != null) state._editComment(context, comment);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLiked = comment.likes.contains(currentUserId);

    return GestureDetector(
      onLongPress: () => _showActionMenu(context, comment),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (comment.isPinned) ...[
              Padding(
                padding: const EdgeInsets.only(left: 48, bottom: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.push_pin,
                      size: 13,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Pinned by Author',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () =>
                      _openCommentAuthorProfile(context, comment.authorId),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundImage: comment.authorImageUrl != null
                        ? CachedNetworkImageProvider(comment.authorImageUrl!)
                        : null,
                    child: comment.authorImageUrl == null
                        ? const Icon(Icons.person, size: 18)
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => _openCommentAuthorProfile(
                              context,
                              comment.authorId,
                            ),
                            child: Text(
                              comment.authorName,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (comment.authorId == postAuthorId) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Creator',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 8),
                          Text(
                            TimeUtils.formatShorthand(comment.createdAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(comment.content, style: theme.textTheme.bodyMedium),
                      if (comment.imageUrl != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: GestureDetector(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (context) => Dialog(
                                  backgroundColor: Colors.transparent,
                                  insetPadding: EdgeInsets.zero,
                                  child: InteractiveViewer(
                                    child: CachedNetworkImage(
                                      imageUrl: comment.imageUrl!,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                              );
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: CachedNetworkImage(
                                imageUrl: comment.imageUrl!,
                                placeholder: (context, url) => const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () => onReply(comment),
                            child: Text(
                              'Reply',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Colors.grey[600],
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              if (isLiked) {
                                commentService.unlikeComment(
                                  commentId: comment.commentId,
                                  userId: currentUserId,
                                );
                              } else {
                                commentService.likeComment(
                                  commentId: comment.commentId,
                                  userId: currentUserId,
                                );
                              }
                            },
                            child: Row(
                              children: [
                                Icon(
                                  isLiked
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  size: 14,
                                  color: isLiked
                                      ? Colors.red
                                      : Colors.grey[600],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${comment.likes.length}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            StreamBuilder<List<CommentModel>>(
              stream: commentService.getReplies(comment.commentId),
              builder: (context, snapshot) {
                final replies = snapshot.data ?? [];
                if (replies.isEmpty) return const SizedBox.shrink();

                return Padding(
                  padding: const EdgeInsets.only(left: 48.0, top: 4.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => onToggleExpand(!isExpanded),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Text(
                            isExpanded
                                ? 'Hide replies'
                                : 'View ${replies.length} ${replies.length == 1 ? 'reply' : 'replies'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      if (isExpanded)
                        ...replies.map(
                          (reply) => _ReplyItem(
                            reply: reply,
                            currentUserId: currentUserId,
                            commentService: commentService,
                            onReply: onReply,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ReplyItem extends StatelessWidget {
  final CommentModel reply;
  final String currentUserId;
  final CommentService commentService;
  final Function(CommentModel) onReply;
  const _ReplyItem({
    required this.reply,
    required this.currentUserId,
    required this.commentService,
    required this.onReply,
  });

  void _editComment(BuildContext context, CommentModel comment) async {
    final controller = TextEditingController(text: comment.content);
    final newContent = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Reply'),
        content: TextField(
          controller: controller,
          maxLines: null,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Edit your reply...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (newContent != null &&
        newContent.isNotEmpty &&
        newContent != comment.content) {
      await commentService.updateComment(
        commentId: comment.commentId,
        content: newContent,
        authorId: currentUserId,
      );
    }
  }

  void _showActionMenu(BuildContext context, CommentModel comment) {
    final isAuthor = currentUserId == comment.authorId;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1A1D23) : null,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isAuthor) ...[
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('Edit Reply'),
                onTap: () {
                  Navigator.pop(context);
                  _editComment(context, comment);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text(
                  'Delete Reply',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () async {
                  Navigator.pop(context);
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete Reply'),
                      content: const Text(
                        'Are you sure? This cannot be undone.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text(
                            'Delete',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    await commentService.deleteComment(
                      commentId: comment.commentId,
                      postId: comment.postId,
                    );
                  }
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy Text'),
              onTap: () {
                Navigator.pop(context);
                Clipboard.setData(ClipboardData(text: comment.content));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied to clipboard')),
                );
              },
            ),
            if (!isAuthor)
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report Comment'),
                onTap: () {
                  Navigator.pop(context);
                  ContentModerationService.showReportDialog(
                    context,
                    contentType: ModerationContentType.comment,
                    targetId: comment.commentId,
                    targetAuthorId: comment.authorId,
                    targetAuthorName: comment.authorName,
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLiked = reply.likes.contains(currentUserId);
    return GestureDetector(
      onLongPress: () => _showActionMenu(context, reply),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => _openCommentAuthorProfile(context, reply.authorId),
              child: CircleAvatar(
                radius: 12,
                backgroundImage: reply.authorImageUrl != null
                    ? CachedNetworkImageProvider(reply.authorImageUrl!)
                    : null,
                child: reply.authorImageUrl == null
                    ? const Icon(Icons.person, size: 12)
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _openCommentAuthorProfile(
                            context,
                            reply.authorId,
                          ),
                          child: Text(
                            reply.authorName,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        TimeUtils.formatShorthand(reply.createdAt),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.grey,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  if (reply.replyToName != null)
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '@${reply.replyToName} ',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextSpan(
                            text: reply.content,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )
                  else
                    Text(reply.content, style: theme.textTheme.bodySmall),
                  if (reply.imageUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6.0),
                      child: GestureDetector(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (context) => Dialog(
                              backgroundColor: Colors.transparent,
                              insetPadding: EdgeInsets.zero,
                              child: InteractiveViewer(
                                child: CachedNetworkImage(
                                  imageUrl: reply.imageUrl!,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          );
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: reply.imageUrl!,
                            placeholder: (context, url) => const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () => onReply(reply),
                        child: Text(
                          'Reply',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[600],
                            fontSize: 10,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          if (isLiked) {
                            commentService.unlikeComment(
                              commentId: reply.commentId,
                              userId: currentUserId,
                            );
                          } else {
                            commentService.likeComment(
                              commentId: reply.commentId,
                              userId: currentUserId,
                            );
                          }
                        },
                        child: Row(
                          children: [
                            Icon(
                              isLiked ? Icons.favorite : Icons.favorite_border,
                              size: 12,
                              color: isLiked ? Colors.red : Colors.grey[600],
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${reply.likes.length}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.grey[600],
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
