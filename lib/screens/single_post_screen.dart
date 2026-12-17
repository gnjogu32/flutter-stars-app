import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/post_model.dart';
import '../services/post_service.dart';
import '../widgets/post_widget.dart';
import '../widgets/post_skeleton.dart';

class SinglePostScreen extends StatefulWidget {
  final String postId;
  final PostModel? initialPost;

  const SinglePostScreen({
    super.key,
    required this.postId,
    this.initialPost,
  });

  @override
  State<SinglePostScreen> createState() => _SinglePostScreenState();
}

class _SinglePostScreenState extends State<SinglePostScreen> {
  final PostService _postService = PostService();
  late Future<PostModel?> _postFuture;

  @override
  void initState() {
    super.initState();
    if (widget.initialPost != null) {
      _postFuture = Future.value(widget.initialPost);
    } else {
      _postFuture = _postService.getPost(widget.postId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Post'),
        centerTitle: true,
      ),
      body: FutureBuilder<PostModel?>(
        future: _postFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(16.0),
              child: PostSkeleton(),
            );
          }

          if (snapshot.hasError || !snapshot.hasData || snapshot.data == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.article_outlined,
                      size: 64,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Post Not Found',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This post may have been removed or is temporarily unavailable.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        } else {
                          Navigator.of(context).pushReplacementNamed('/');
                        }
                      },
                      child: const Text('Go Home'),
                    ),
                  ],
                ),
              ),
            );
          }

          final post = snapshot.data!;
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: PostWidget(
              post: post,
              currentUserId: currentUserId,
              autoPlayEnabled: true,
            ),
          );
        },
      ),
    );
  }
}
