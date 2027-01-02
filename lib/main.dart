
import 'dart:convert';
import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/app_theme.dart';
import 'core/supabase_service.dart';
import 'core/app_colors.dart';
import 'features/auth/phone_auth_screen.dart' as auth;
import 'features/Posts/Post_service.dart';
import 'core/media_storage_service.dart';
import 'package:video_player/video_player.dart';
import 'features/profile/follow_service.dart';
import 'dart:async';
import 'features/auth/update_password_screen.dart';
import 'features/messages/message_service.dart';
import 'features/messages/chat_screen.dart';
import 'features/messages/new_message_screen.dart';
import 'features/messages/presence_service.dart';
import 'features/settings/settings_screen.dart';
import 'features/moderation/report_service.dart';
import 'features/moderation/block_service.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SupabaseService.initialize();

  runApp(const SafeSpaceApp());
}

// ============================================================
// APP THEME
// ============================================================

class SafeSpaceApp extends StatefulWidget {
  const SafeSpaceApp({super.key});

  @override
  State<SafeSpaceApp> createState() => _SafeSpaceAppState();
}

class _SafeSpaceAppState extends State<SafeSpaceApp> {
  
  final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();
    bool _recoveryScreenOpen = false;

  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();

    _authSubscription =
        Supabase.instance.client.auth.onAuthStateChange.listen(
      (data) {
        if (data.event == AuthChangeEvent.passwordRecovery &&
    !_recoveryScreenOpen) {
  _recoveryScreenOpen = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (_) => UpdatePasswordScreen(
                  onPasswordUpdated: () {
                    _recoveryScreenOpen = false;
                    _navigatorKey.currentState?.pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (_) =>
                            const MainNavigationContainer(),
                      ),
                      (route) => false,
                    );
                  },
                ),
              ),
            );
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Safe Space',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: Supabase.instance.client.auth.currentSession != null
          ? const MainNavigationContainer()
          : auth.PhoneAuthScreen(
              onAuthenticated: (context) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MainNavigationContainer(),
                  ),
                );
              },
            ),
    );
  }
}


// ============================================================
// USER PROFILE MODEL
// ============================================================

class UserProfile {
  final String? id;
  final String name;
  final String role;
  final String location;
  final String bio;
  final String? avatarUrl;

 const UserProfile({
    this.id,
    required this.name, 
    required this.role,
    required this.location,
    required this.bio,
    this.avatarUrl,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id']?.toString(),
      name: json['display_name'] ??
          json['name'] ??
          'Safe Space Member',
      role: json['role'] ?? 'Community Member',
      location: json['location'] ?? 'Kenya',
      bio: json['bio'] ?? 'Welcome to my Safe Space profile.',
      avatarUrl: json['avatar_url'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'display_name': name,
      'role': role,
      'location': location,
      'bio': bio,
      'avatar_url': avatarUrl,
    };
  }
}

// ============================================================
// POST AND COMMENT MODELS
// ============================================================

class CommentItem {
  final String author;
  final String text;
  final String time;

  CommentItem({
    required this.author,
    required this.text,
    required this.time,
  });

  Map<String, dynamic> toJson() => {
        'author': author,
        'text': text,
        'time': time,
      };

  factory CommentItem.fromJson(Map<String, dynamic> json) {
    return CommentItem(
      author: json['author'] ?? 'Member',
      text: json['text'] ?? '',
      time: json['time'] ?? 'Just now',
    );
  }
}

class PostItem {
  final String id;
  final String? authorId;
  final String? avatarUrl;
  final String author;
  final String role;
  final String location;
  final String category;
  final String content;
  final String? mediaPath;
  final String mediaType;
  final String time;
  final List<String> likes;
  final List<CommentItem> comments;

  PostItem({
    required this.id,
    this.authorId,
    this.avatarUrl,
    required this.author,
    required this.role,
    required this.location,
    required this.category,
    required this.content,
    this.mediaPath,
    this.mediaType = 'none',
    required this.time,
    List<String>? likes,
    List<CommentItem>? comments,
  })  : likes = likes ?? [],
        comments = comments ?? [];

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'authorId': authorId,
      'avatarUrl': avatarUrl,
      'author': author,
      'role': role,
      'location': location,
      'category': category,
      'content': content,
      'mediaPath': mediaPath,
      'mediaType': mediaType,
      'time': time,
      'likes': likes,
      'comments': comments.map((e) => e.toJson()).toList(),
    };
  }

  factory PostItem.fromJson(Map<String, dynamic> json) {     
    return PostItem(
      id: json['id'] ?? '',
      authorId: json['authorId']?.toString(),
      avatarUrl: json['avatarUrl']?.toString(),
      author: json['author'] ?? 'Member',
      role: json['role'] ?? 'Community Member',
      location: json['location'] ?? 'Kenya',
      category: json['category'] ?? 'General',
      content: json['content'] ?? '',
      mediaPath: json['mediaPath'],
      mediaType: json['mediaType'] ?? 'none',
      time: json['time'] ?? 'Recently',
      likes: List<String>.from(json['likes'] ?? []),
      comments: (json['comments'] as List? ?? [])
          .map((e) => CommentItem.fromJson(
                Map<String, dynamic>.from(e),
              ))
          .toList(),
    );
  }
}

// ============================================================
// MAIN NAVIGATION
// ============================================================

class MainNavigationContainer extends StatefulWidget {
  const MainNavigationContainer({super.key});

  @override
  State<MainNavigationContainer> createState() =>
      _MainNavigationContainerState();
}

class _MainNavigationContainerState
    extends State<MainNavigationContainer>
    with WidgetsBindingObserver {
  int currentIndex = 0;
  bool profileLoaded = false;

  UserProfile profile = const UserProfile(
    name: 'Safe Space Member',
    role: 'Community Member',
    location: 'Kenya',
    bio: 'Welcome to my Safe Space profile.',
  );

  List<PostItem> posts = [];
  final PostService postService = PostService();
  final PresenceService _presenceService = PresenceService();
  // Feed pagination state
static const int _postPageSize = 20;

int _nextPostOffset = 0;
bool _isLoadingPosts = false;
bool _isLoadingMorePosts = false;
bool _hasMorePosts = true;

  @override
void initState() {
  super.initState();
  WidgetsBinding.instance.addObserver(this);
  _presenceService.connect().catchError((error) {
  debugPrint('Presence connection failed: $error');
});
  loadData().then((_) {
    loadPostsFromSupabase();
  });
}

  
Future<void> loadData() async {
  final prefs = await SharedPreferences.getInstance();

final client = Supabase.instance.client;
final user = client.auth.currentUser;

final profileKey = user == null
    ? 'safe_profile'
    : 'safe_profile_${user.id}';

UserProfile loadedProfile = profile;
final profileString = prefs.getString(profileKey);

  if (profileString != null) {
    try {
      loadedProfile = UserProfile.fromJson(
        jsonDecode(profileString),
      );
    } catch (_) {}
  }

  // Fetch the latest profile from Supabase.
  try {

    if (user != null) {
      final remoteProfile = await client
          .from('profiles')
          .select('id, display_name, bio, avatar_url')
          .eq('id', user.id)
          .maybeSingle();

      if (remoteProfile != null) {
        loadedProfile = UserProfile(
              id: remoteProfile['id']?.toString(),
              name: remoteProfile['display_name'] ?? '',
          role: loadedProfile.role,
          location: loadedProfile.location,
          bio: remoteProfile['bio'] ?? loadedProfile.bio,
          avatarUrl: remoteProfile['avatar_url'] ??
              loadedProfile.avatarUrl,
        );
      }
    }
  } catch (error) {
    debugPrint('Could not load profile from Supabase: $error');
  }

  // Load locally saved posts.
  List<PostItem> loadedPosts = [];
  final postsString = prefs.getString('saved_community_posts');

  if (postsString != null) {
    try {
      final decoded = jsonDecode(postsString) as List;
      loadedPosts = decoded
          .map((e) => PostItem.fromJson(
                Map<String, dynamic>.from(e),
              ))
          .toList();
    } catch (_) {}
  }

  if (!mounted) return;

  // Save the refreshed profile locally.
  await prefs.setString(
  profileKey,
  jsonEncode(loadedProfile.toJson()),
);

  if (!mounted) return;

 
  setState(() {
    profile = loadedProfile;
    posts = loadedPosts;
    profileLoaded = true;
  });
}
  

  
Future<void> loadPostsFromSupabase({bool loadMore = false}) async {
  if (_isLoadingPosts || _isLoadingMorePosts) return;
  if (loadMore && !_hasMorePosts) return;

  if (loadMore) {
  setState(() {
    _isLoadingMorePosts = true;
  });
} else {
  setState(() {
    _isLoadingPosts = true;
    _nextPostOffset = 0;
    _hasMorePosts = true;
  });
  }

  try {
    final data = await postService.fetchPostsPage(
      from: _nextPostOffset,
      pageSize: _postPageSize,
    );

    final List<PostItem> supabasePosts = data.map((item) {
      final authorProfile =
          item['profiles'] as Map<String, dynamic>?;

      return PostItem(
        id: item['id'].toString(),
        authorId: item['author_id']?.toString(),
        avatarUrl: authorProfile?['avatar_url']?.toString(),
        author: authorProfile?['display_name'] ??
            authorProfile?['username'] ?? 'Member',
        role: 'Community Member',
        location: 'Kenya',
        category: item['category'] ?? 'General',
        content: item['content'] ?? '',
        mediaPath: item['media_url'],
        mediaType: item['media_type'] ?? 'none',
        time: item['created_at']?.toString() ?? 'Recently',
        likes: (item['likes'] as List? ?? [])
            .map((like) => like['user_id'].toString())
            .toList(),
        comments: (item['comments'] as List? ?? []).map((comment) {
          final profile =
              comment['profiles'] as Map<String, dynamic>?;

          return CommentItem(
            author: profile?['display_name'] ??
                profile?['username'] ?? 'Member',
            text: comment['content'] ?? '',
            time: comment['created_at']?.toString() ?? 'Recently',
          );
        }).toList(),
      );
    }).toList();

    if (!mounted) return;

    setState(() {
      if (loadMore) {
        final existingIds = posts.map((post) => post.id).toSet();

        posts.addAll(
          supabasePosts.where(
            (post) => !existingIds.contains(post.id),
          ),
        );
      } else {
  posts
    ..clear()
    ..addAll(supabasePosts);
      }

      _nextPostOffset += data.length;
      _hasMorePosts = data.length == _postPageSize;
    });
  } catch (error) {
    debugPrint('Error loading Supabase posts: $error');
  } finally {
    if (mounted) {
      setState(() {
        _isLoadingPosts = false;
        _isLoadingMorePosts = false;
      });
    }
  }
}
  

  
Future<void> saveProfile(UserProfile updated) async {
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in.');
    }

    await client
        .from('profiles')
        .update({
          'display_name': updated.name,
          'bio': updated.bio,
          'avatar_url': updated.avatarUrl,
        })
        .eq('id', user.id);

    final prefs = await SharedPreferences.getInstance();


final profileKey = user == null
    ? 'safe_profile'
    : 'safe_profile_${user.id}';

await prefs.setString(
  profileKey,
  jsonEncode(updated.toJson()),
);

    if (!mounted) return;

    setState(() => profile = updated);
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Could not save profile: $error'),
      ),
    );
  }
}
  

  Future<void> savePosts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'saved_community_posts',
      jsonEncode(posts.map((e) => e.toJson()).toList()),
    );
  }

  void addPost(PostItem post) {
    setState(() => posts.insert(0, post));
    savePosts();
  }

  void updatePost(PostItem updated) {
    final index = posts.indexWhere((p) => p.id == updated.id);
    if (index == -1) return;

    setState(() => posts[index] = updated);
    savePosts();
  }

  void openCreatePost() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => CreatePostSheet(
        profile: profile,
        onPostCreated: addPost,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!profileLoaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final screens = [
      HomeScreen(
        profile: profile,
        posts: posts,
        onCreatePost: openCreatePost,
        onPostUpdated: updatePost,
        onLoadMorePosts: () {
  loadPostsFromSupabase(loadMore: true);
          
},
        isLoadingMorePosts: _isLoadingMorePosts,
      ),
      const ResourcesHubScreen(),
      const DirectMessagesScreen(),
      ProfileScreen(
        profile: profile,
        onProfileUpdated: saveProfile,
        onLogout: () async {
  await Supabase.instance.client.auth.signOut();

  if (!context.mounted) return;

  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(
      builder: (_) => auth.PhoneAuthScreen(
        onAuthenticated: (authContext) {
          Navigator.pushReplacement(
            authContext,
            MaterialPageRoute(
              builder: (_) => const MainNavigationContainer(),
            ),
          );
        },
      ),
    ),
    (route) => false,
  );
},
      ),
      ];
    return Scaffold(
      body: IndexedStack(
        index: currentIndex,
        children: screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: (index) => setState(() => currentIndex = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.explore_outlined),
            activeIcon: Icon(Icons.explore),
            label: 'Discover',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline),
            activeIcon: Icon(Icons.chat_bubble),
            label: 'Messages',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
  @override
void didChangeAppLifecycleState(AppLifecycleState state) {
  if (state == AppLifecycleState.paused ||
      state == AppLifecycleState.hidden) {
    _presenceService.disconnect();
  } else if (state == AppLifecycleState.resumed) {
    _presenceService.connect().catchError((error) {
      debugPrint('Presence reconnection failed: $error');
    });
  }
}
  @override
void dispose() {
  WidgetsBinding.instance.removeObserver(this);
  _presenceService.disconnect();
  super.dispose();
}
}

// ============================================================
// HOME FEED
// ============================================================

class HomeScreen extends StatefulWidget {
  final UserProfile profile;
  final List<PostItem> posts;
  final VoidCallback onCreatePost;
  final Function(PostItem) onPostUpdated;
  final VoidCallback onLoadMorePosts;
  final bool isLoadingMorePosts;

  const HomeScreen({
    super.key,
    required this.profile,
    required this.posts,
    required this.onCreatePost,
    required this.onPostUpdated,
    required this.onLoadMorePosts,
    required this.isLoadingMorePosts,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
void initState() {
  super.initState();
  _feedScrollController.addListener(_handleFeedScroll);
  WidgetsBinding.instance.addPostFrameCallback((_) {
  if (mounted) {
    _handleFeedScroll();
  }
});
}
  @override
void didUpdateWidget(covariant HomeScreen oldWidget) {
  super.didUpdateWidget(oldWidget);

  if (oldWidget.posts.length != widget.posts.length) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _handleFeedScroll();
      }
    });
  }
}
  final PostService postService = PostService();
  String selectedCategory = 'All';
  final ScrollController _feedScrollController = ScrollController();

  final categories = const [
    'All',
    'Mechanics & Tech',
    'Business & Trade',
    'General',
  ];
  void _handleFeedScroll() {
  if (!_feedScrollController.hasClients) return;

  final position = _feedScrollController.position;

  if (position.extentAfter < 500 &&
    !widget.isLoadingMorePosts) {
    widget.onLoadMorePosts();
  }
  }

  @override
  Widget build(BuildContext context) {
    final filteredPosts = selectedCategory == 'All'
        ? widget.posts
        : widget.posts
            .where((p) => p.category == selectedCategory)
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Safe Space',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              'Your world. Your community.',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 11,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const NotificationsScreen(),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: widget.onCreatePost,
        child: const Icon(Icons.add),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.delayed(const Duration(milliseconds: 400));
        },
        child: ListView(
           controller: _feedScrollController, // ADD THIS LINE
           padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
           children: [
            _welcomeCard(),
            const SizedBox(height: 20),
            _createPostPrompt(),
            const SizedBox(height: 22),
            const Text(
              'Explore your feed',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                  final category = categories[index];
                  final selected = category == selectedCategory;

                  return ChoiceChip(
                    label: Text(category),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => selectedCategory = category);
                    },
                    selectedColor: AppColors.emerald,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      color: selected
                          ? Colors.white
                          : AppColors.muted,
                    ),
                    side: const BorderSide(
                      color: AppColors.border,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            if (filteredPosts.isEmpty)
              _emptyFeed()
            else
              ...filteredPosts.map(
                (post) => PostCard(
                  post: post,
                  onLike: () async {
                    final updated = PostItem(
                      id: post.id,
                      authorId: post.authorId,
                      avatarUrl: post.avatarUrl,
                      author: post.author,
                      role: post.role,
                      location: post.location,
                      category: post.category,
                      content: post.content,
                      mediaPath: post.mediaPath,
                      mediaType: post.mediaType,
                      time: post.time,
                      likes: List<String>.from(post.likes),
                      comments: List<CommentItem>.from(post.comments),
                    );

                    final currentUser = Supabase.instance.client.auth.currentUser;

if (currentUser == null) {
  showMessage(context, 'Please log in to like posts.');
  return;
}

final alreadyLiked = updated.likes.contains(currentUser.id);

try {
  if (alreadyLiked) {
    await postService.unlikePost(post.id);
    updated.likes.remove(currentUser.id);
  } else {
    await postService.likePost(post.id);
    updated.likes.add(currentUser.id);
  }

  widget.onPostUpdated(updated);
} catch (error) {
  if (!mounted) return;

  final errorMessage = error.toString().toLowerCase();

  final isBlocked = errorMessage.contains('42501') ||
      errorMessage.contains('row-level security') ||
      errorMessage.contains('forbidden');

  showMessage(
    context,
    isBlocked
        ? 'You cannot like this post because of the current block settings.'
        : 'Could not update your like. Please try again.',
  );
}
                  },
                  onOpen: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PostDetailScreen(
                          post: post,
                          onPostUpdated: widget.onPostUpdated,
                        ),
                      ),
                    );
                  },
                  onAuthorTap: () {
  final authorId = post.authorId;

  if (authorId == null) return;

  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PublicProfileScreen(
        userId: authorId,
      ),
    ),
  );
},
                ),
              ),
             if (widget.isLoadingMorePosts)
  const Padding(
    padding: EdgeInsets.symmetric(vertical: 20),
    child: Center(
      child: CircularProgressIndicator(),
    ),
  ),
          ],
        ),
      ),
    );
  }

  Widget _welcomeCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF087653),
            Color(0xFF123F30),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'WELCOME TO YOUR SPACE',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Hello, ${widget.profile.name}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Share knowledge. Discover opportunities. '
            'Connect with people who understand your world.',
            style: TextStyle(
              color: Colors.white,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          const Row(
            children: [
              Icon(Icons.public, color: Colors.white70, size: 16),
              SizedBox(width: 6),
              Text(
                'Born in Kenya. Built for the world.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _createPostPrompt() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppColors.emeraldDark,
              child: Icon(Icons.person, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: widget.onCreatePost,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: const Text(
                    'What would you like to share?',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: widget.onCreatePost,
              icon: const Icon(
                Icons.image_outlined,
                color: AppColors.emerald,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyFeed() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.forum_outlined,
            size: 42,
            color: AppColors.emerald,
          ),
          SizedBox(height: 12),
          Text(
            'Your feed is waiting.',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Be the first to share something with the community.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
  @override
void dispose() {
  _feedScrollController.removeListener(_handleFeedScroll);
  _feedScrollController.dispose();
  super.dispose();
}
}


// ============================================================
// POST CARD
// ============================================================

class PostCard extends StatelessWidget {
  final PostItem post;
  final VoidCallback onLike;
  final VoidCallback onOpen;
  final VoidCallback onAuthorTap;

  const PostCard({
    super.key,
    required this.post,
    required this.onLike,
    required this.onOpen,
    required this.onAuthorTap,
  });
  Future<void> _showReportDialog(BuildContext context) async {
  final detailsController = TextEditingController();

  String selectedReason = 'Harassment or bullying';
  bool isSubmitting = false;

  final reasons = [
    'Harassment or bullying',
    'Hate speech',
    'Violence or threats',
    'Spam or misleading content',
    'Inappropriate content',
    'Other',
  ];

  await showDialog(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Report post'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Why are you reporting this post?',
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedReason,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Reason',
                    border: OutlineInputBorder(),
                  ),
                  items: reasons.map((reason) {
                    return DropdownMenuItem<String>(
                      value: reason,
                      child: Text(reason),
                    );
                  }).toList(),
                  onChanged: isSubmitting
                      ? null
                      : (value) {
                          if (value != null) {
                            setDialogState(() {
                              selectedReason = value;
                            });
                          }
                        },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: detailsController,
                  maxLines: 3,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Additional details (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        setDialogState(() {
                          isSubmitting = true;
                        });

                        try {
                          await ReportService().reportPost(
                            postId: post.id,
                            reason: selectedReason,
                            details: detailsController.text.trim().isEmpty
                                ? null
                                : detailsController.text.trim(),
                          );

                          if (!dialogContext.mounted) return;

                          Navigator.pop(dialogContext);

                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Thank you. Your report was submitted.',
                              ),
                            ),
                          );
                        } catch (error) {
  setDialogState(() {
    isSubmitting = false;
  });

  final errorMessage = error.toString().toLowerCase();

  final isDuplicate = errorMessage.contains('23505') ||
      errorMessage.contains('duplicate key') ||
      errorMessage.contains('unique constraint');

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        isDuplicate
            ? 'You have already reported this post. Thank you for helping keep Safe Space safe.'
            : 'Could not submit your report. Please try again.',
      ),
    ),
  );
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Submit report'),
              ),
            ],
          );
        },
      );
    },
  );

  detailsController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId =
    Supabase.instance.client.auth.currentUser?.id;

final liked = currentUserId != null &&
    post.likes.contains(currentUserId);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
  backgroundColor: AppColors.emeraldDark,
  backgroundImage:
      post.avatarUrl != null && post.avatarUrl!.isNotEmpty
          ? NetworkImage(post.avatarUrl!)
          : null,
  child: post.avatarUrl == null || post.avatarUrl!.isEmpty
      ? const Icon(Icons.person, color: Colors.white)
      : null,
),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
  onTap: onAuthorTap,
  child: Text(
    post.author,
    style: const TextStyle(
      fontWeight: FontWeight.bold,
    ),
  ),
),
                      const SizedBox(height: 3),
                      Text(
                        '${post.role} • ${post.location} • ${post.time}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                  PopupMenuButton<String>(
  icon: const Icon(
    Icons.more_horiz,
    color: AppColors.muted,
  ),
  onSelected: (value) {
  if (value == 'report') {
    _showReportDialog(context);
  }
},
  itemBuilder: (context) => [
    const PopupMenuItem<String>(
      value: 'report',
      child: Row(
        children: [
          Icon(
            Icons.flag_outlined,
            color: Colors.redAccent,
          ),
          SizedBox(width: 10),
          Text('Report post'),
        ],
      ),
    ),
  ],
),
              ],
            ),
            const SizedBox(height: 14),
            if (post.content.isNotEmpty)
              Text(
                post.content,
                style: const TextStyle(height: 1.5),
              ),
            if (post.content.isNotEmpty)
              const SizedBox(height: 12),
            if (post.mediaPath != null)
              _postMedia(),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                post.category,
                style: const TextStyle(
                  color: Color(0xFF6ED6AC),
                  fontSize: 11,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  '${post.likes.length} likes',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                Text(
                  '${post.comments.length} comments',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const Divider(height: 22, color: AppColors.border),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: onLike,
                    icon: Icon(
                      liked
                          ? Icons.favorite
                          : Icons.favorite_border,
                      color: liked
                          ? Colors.redAccent
                          : AppColors.muted,
                    ), 
                    label: Text(
                      'Like',
                      style: TextStyle(
                        color: liked
                            ? Colors.redAccent
                            : AppColors.muted,
                        ),
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(
                      Icons.chat_bubble_outline,
                      color: AppColors.muted,
                    ),
                    label: const Text(
                      'Comment',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(
                      Icons.share_outlined,
                      color: AppColors.muted,
                    ),
                    label: const Text(
                      'Share',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  

Widget _postMedia() {
  final path = post.mediaPath;

  if (path == null || path.isEmpty) {
    return _missingMedia();
  }

  if (post.mediaType == 'image') {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        path,
        width: double.infinity,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) {
          return Container(
            height: 180,
            width: double.infinity,
            color: AppColors.surfaceLight,
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.wifi_off,
                    color: AppColors.muted,
                    size: 32,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Image unavailable. Check your connection.',
                    style: TextStyle(
                      color: AppColors.muted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  return VideoPostPlayer(videoUrl: path);
}
  
  

  Widget _missingMedia() {
    return Container(
      height: 150,
      width: double.infinity,
      color: AppColors.surfaceLight,
      child: const Center(
        child: Text(
          'Media file is no longer available.',
          style: TextStyle(color: AppColors.muted),
        ),
      ),
    );
  }
}

class VideoPostPlayer extends StatefulWidget {
  final String videoUrl;

  const VideoPostPlayer({
    super.key,
    required this.videoUrl,
  });

  @override
  State<VideoPostPlayer> createState() =>
      _VideoPostPlayerState();
}

class _VideoPostPlayerState extends State<VideoPostPlayer> {
  VideoPlayerController? controller;

  bool isLoading = true;
  bool hasError = false;

  @override
  void initState() {
    super.initState();
    initializeVideo();
  }

  Future<void> initializeVideo() async {
    final previousController = controller;
    controller = null;

    await previousController?.dispose();

    if (!mounted) return;

    setState(() {
      isLoading = true;
      hasError = false;
    });

    final newController = VideoPlayerController.networkUrl(
      Uri.parse(widget.videoUrl),
    );

    controller = newController;

    try {
      await newController.initialize().timeout(
        const Duration(seconds: 15),
      );

      if (!mounted || controller != newController) return;

      setState(() {
        isLoading = false;
        hasError = false;
      });
    } catch (error) {
      if (!mounted || controller != newController) return;

      setState(() {
        isLoading = false;
        hasError = true;
      });

      debugPrint('Video loading failed: $error');
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const SizedBox(
        height: 220,
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (hasError || controller == null) {
      return Container(
        height: 220,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off,
                color: AppColors.muted,
                size: 35,
              ),
              const SizedBox(height: 10),
              const Text(
                'Video unavailable. Check your connection.',
                style: TextStyle(
                  color: AppColors.muted,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: initializeVideo,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: controller!.value.aspectRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(controller!),
            IconButton(
              iconSize: 56,
              color: Colors.white,
              icon: Icon(
                controller!.value.isPlaying
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_fill,
              ),
              onPressed: () {
                setState(() {
                  if (controller!.value.isPlaying) {
                    controller!.pause();
                  } else {
                    controller!.play();
                  }
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}



// ============================================================
// CREATE POST
// ============================================================

class CreatePostSheet extends StatefulWidget {
  final UserProfile profile;
  final Function(PostItem) onPostCreated;

  const CreatePostSheet({
    super.key,
    required this.profile,
    required this.onPostCreated,
  });

  @override
  State<CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<CreatePostSheet> {
  final PostService postService = PostService();
  final contentController = TextEditingController();
  final picker = ImagePicker();

  String category = 'General';
  XFile? selectedMedia;
  String mediaType = 'none';

  final categories = const [
    'General',
    'Mechanics & Tech',
    'Business & Trade',
  ];

  @override
  void dispose() {
    contentController.dispose();
    super.dispose();
  }

  Future<void> pickMedia(bool video) async {
    try {
      final file = video
          ? await picker.pickVideo(source: ImageSource.gallery)
          : await picker.pickImage(source: ImageSource.gallery);

      if (file == null) return;

      setState(() {
        selectedMedia = file;
        mediaType = video ? 'video' : 'image';
      });
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Could not select that media file.');
      }
    }
  }

  
Future<void> publishPost() async {
  final content = contentController.text.trim();
  final selectedFile = selectedMedia;

  if (content.isEmpty && selectedFile == null) {
    showMessage(context, 'Write something or select media first.');
    return;
  }

  try {
    String? mediaUrl;
    final postMediaType =
        selectedFile == null ? 'none' : mediaType;

    if (selectedFile != null) {
      final extension =
          selectedFile.path.split('.').last.toLowerCase();

      const contentTypes = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
        'heic': 'image/heic',
        'mp4': 'video/mp4',
        'mov': 'video/quicktime',
        'm4v': 'video/x-m4v',
        '3gp': 'video/3gpp',
        'webm': 'video/webm',
      };

      final contentType = contentTypes[extension];

      if (contentType == null) {
        throw Exception('Unsupported media format: .$extension');
      }

      mediaUrl = await MediaStorageService().uploadFile(
        file: File(selectedFile.path),
        folder: 'posts',
        contentType: contentType,
      );
    }

    final postId = await postService.createPost(
      content: content,
      category: category,
      mediaUrl: mediaUrl,
      mediaType: selectedFile == null ? null : postMediaType,
    );

    if (!mounted) return;

    final post = PostItem(
      id: postId,
      authorId: widget.profile.id,
      author: widget.profile.name,
      role: widget.profile.role,
      location: widget.profile.location,
      category: category,
      content: content,
      mediaPath: mediaUrl,
      mediaType: postMediaType,
      time: 'Just now',
    );

    widget.onPostCreated(post);
    Navigator.pop(context);
    showMessage(context, 'Your post has been published.');
    } catch (error) {
    if (!mounted) return;

    final errorMessage = error.toString();

    final isFileTooLarge =
        errorMessage.contains('larger than 50 MB');

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Unable to publish post'),
          content: Text(
            isFileTooLarge
                ? 'This file is larger than 50 MB. Please choose a smaller file.'
                : 'Could not publish your post. Please try again.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
}
}
  

  

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 20,
        bottom: bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Create a post',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: contentController,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                hintText: 'What would you like to share?',
                border: InputBorder.none,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Choose a category',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: categories.map((item) {
                return ChoiceChip(
                  label: Text(item),
                  selected: category == item,
                  onSelected: (_) => setState(() => category = item),
                  selectedColor: AppColors.emerald,
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            if (selectedMedia != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      mediaType == 'image'
                          ? Icons.image
                          : Icons.video_file,
                      color: AppColors.emerald,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        selectedMedia!.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          selectedMedia = null;
                          mediaType = 'none';
                        });
                      },
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => pickMedia(false),
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Photo'),
                ),
                TextButton.icon(
                  onPressed: () => pickMedia(true),
                  icon: const Icon(Icons.video_library_outlined),
                  label: const Text('Video'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: publishPost,
                child: const Text('Publish post'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// POST DETAILS AND COMMENTS
// ============================================================

class PostDetailScreen extends StatefulWidget {
  final PostItem post;
  final Function(PostItem) onPostUpdated;

  const PostDetailScreen({
    super.key,
    required this.post,
    required this.onPostUpdated,
    });

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late PostItem post;
  final commentController = TextEditingController();
  final PostService postService = PostService();

  @override
  void initState() {
    super.initState();
    post = widget.post;
  }

  @override
  void dispose() {
    commentController.dispose();
    super.dispose();
  }

  Future<void> addComment() async {
  final text = commentController.text.trim();

  if (text.isEmpty) return;

  try {
    await postService.createComment(
      postId: post.id,
      content: text,
    );

    if (!mounted) return;

    final updated = PostItem(
      id: post.id,
      authorId: post.authorId,
      avatarUrl: post.avatarUrl,
      author: post.author,
      role: post.role,
      location: post.location,
      category: post.category,
      content: post.content,
      mediaPath: post.mediaPath,
      mediaType: post.mediaType,
      time: post.time,
      likes: List<String>.from(post.likes),
      comments: [
        ...post.comments,
        CommentItem(
          author: 'You',
          text: text,
          time: 'Just now',
        ),
      ],
    );

    setState(() => post = updated);
    widget.onPostUpdated(updated);
    commentController.clear();
  }  catch (error) {
  if (!mounted) return;

  final errorMessage = error.toString().toLowerCase();

  final isBlocked = errorMessage.contains('42501') ||
      errorMessage.contains('row-level security') ||
      errorMessage.contains('forbidden');

  showMessage(
    context,
    isBlocked
        ? 'You cannot comment on this post because of the current block settings.'
        : 'Could not add your comment. Please try again.',
  );
  }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Post')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                PostCard(
                  post: post,
                  onLike: () {
                    final updated = PostItem(
                      id: post.id,
                      authorId: post.authorId,
                      author: post.author,
                      role: post.role,
                      location: post.location,
                      category: post.category,
                      content: post.content,
                      mediaPath: post.mediaPath,
                      mediaType: post.mediaType,
                      time: post.time,
                      likes: List<String>.from(post.likes),
                      comments:
                      List<CommentItem>.from(post.comments),
                    );

                    if (updated.likes.contains('You')) {
                      updated.likes.remove('You');
                    } else {
                      updated.likes.add('You');
                    }

                    setState(() => post = updated);
                    widget.onPostUpdated(updated);
                  },
                  onOpen: () {},
                  onAuthorTap: () {
  final authorId = post.authorId;

  if (authorId == null) return;

  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PublicProfileScreen(
        userId: authorId,
      ),
    ),
  );
},
                ),
                const SizedBox(height: 12),
                const Text(
                  'Comments',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                if (post.comments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        'No comments yet. Start the conversation.',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ),
                  ),
                ...post.comments.map(
                  (comment) => Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          comment.author,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(comment.text),
                        const SizedBox(height: 5),
                        Text(
                          comment.time,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: commentController,
                      decoration: const InputDecoration(
                        hintText: 'Write a comment...',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: addComment,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// DISCOVER / RESOURCES
// ============================================================

class ResourceItem {
  final String title;
  final String description;
  final String category;
  final IconData icon;

  const ResourceItem({
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
  });
}
class ResourcesHubScreen extends StatefulWidget {
  const ResourcesHubScreen({super.key});

  @override
  State<ResourcesHubScreen> createState() =>
      _ResourcesHubScreenState();
}

class _ResourcesHubScreenState extends State<ResourcesHubScreen> {
  final searchController = TextEditingController();
  String searchQuery = '';

  final resources = const [
    ResourceItem(
      title: 'Motorcycle maintenance',
      description:
          'Learn about engine servicing, troubleshooting and repairs.',
      category: 'Mechanics & Tech',
      icon: Icons.two_wheeler,
    ),
    ResourceItem(
      title: 'Electrical systems',
      description:
          'Explore motorcycle wiring, charging systems and diagnostics.',
      category: 'Mechanics & Tech',
      icon: Icons.electrical_services,
    ),
    ResourceItem(
      title: 'Business skills',
      description:
          'Ideas for starting, managing and growing a small business.',
      category: 'Business & Trade',
      icon: Icons.storefront_outlined,
    ),
    ResourceItem(
      title: 'Community opportunities',
      description:
          'A place to discover useful opportunities and share knowledge.',
      category: 'Community',
      icon: Icons.groups_outlined,
    ),
    ResourceItem(
      title: 'Learning and development',
      description:
          'Build practical skills and expand your knowledge.',
      category: 'Education',
      icon: Icons.school_outlined,
    ),
    ResourceItem(
      title: 'Transport information',
      description:
          'Explore transport-related information and useful guidance.',
      category: 'Transport',
      icon: Icons.directions_bus_outlined,
    ),
  ];

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = resources.where((item) {
      final query = searchQuery.toLowerCase();
      return item.title.toLowerCase().contains(query) ||
          item.description.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Discover',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Explore knowledge and opportunities.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: searchController,
            onChanged: (value) {
              setState(() => searchQuery = value);
            },
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search resources...',
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Explore resources',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No matching resources found.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            ),
          
...filtered.map(
  (item) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => ResourceDetailScreen(
              resource: item,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 48,
              width: 48,
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                item.icon,
                color: AppColors.emerald,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.description,
                    style: const TextStyle(
                      color: AppColors.muted,
                      height: 1.4,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    item.category,
                    style: const TextStyle(
                      color: Color(0xFF6ED6AC),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    ),
  ),
),
          
          const SizedBox(height: 15),
          const Text(
            'Resources shown here are starter content. '
            'External suppliers and opportunities have not been verified.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}


class ResourceDetailScreen extends StatelessWidget {
  final ResourceItem resource;

  const ResourceDetailScreen({
    super.key,
    required this.resource,
  });

  @override
  Widget build(BuildContext context) {
    if (resource.title == 'Motorcycle maintenance') {
      return const MotorcycleMaintenanceLessonsScreen();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Resource details'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              height: 85,
              width: 85,
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                resource.icon,
                size: 42,
                color: AppColors.emerald,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            resource.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            resource.category,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF6ED6AC),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            resource.description,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 30),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  const Icon(
                    Icons.menu_book_outlined,
                    size: 35,
                    color: AppColors.emerald,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Learning materials coming soon',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Detailed learning content for this topic '
                    'has not been added yet. We are preparing '
                    'resources for this section.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.muted,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MotorcycleMaintenanceLessonsScreen
    extends StatelessWidget {
  const MotorcycleMaintenanceLessonsScreen({super.key});

  static const lessons = [
    {
      'title': 'Four-stroke engine fundamentals',
      'description':
          'Understand the four strokes and how an engine produces power.',
      'number': '01',
    },
    {
      'title': 'Engine lubrication',
      'description':
          'Learn about oil circulation, lubrication and oil selection.',
      'number': '02',
    },
    {
      'title': 'Engine cooling',
      'description':
          'Understand cooling systems, overheating and heat management.',
      'number': '03',
    },
    {
      'title': 'Engine diagnostics',
      'description':
          'Explore compression testing, engine symptoms and fault diagnosis.',
      'number': '04',
    },
    {
  'title': 'Motorcycle electrical systems',
  'description':
      'Learn about batteries, charging systems, ignition circuits, wiring and electrical fault diagnosis.',
  'number': '05',
},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Motorcycle maintenance'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Learn motorcycle engineering step by step.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Learning modules',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
           
...lessons.map(
  (lesson) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      

onTap: lesson['number'] == '01'
    ? () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) =>
                const FourStrokeLessonScreen(),
          ),
        );
      }
    : lesson['number'] == '02'
        ? () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) =>
                    const EngineLubricationLessonScreen(),
              ),
            );
          }
        : lesson['number'] == '03'
            ? () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) =>
                        const EngineCoolingLessonScreen(),
                  ),
                );
              }
            : lesson['number'] == '04'
    ? () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) =>
                const EngineDiagnosticsLessonScreen(),
          ),
        );
      }
    : lesson['number'] == '05'
        ? () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) =>
                    const MotorcycleElectricalLessonScreen(),
              ),
            );
          }
        : null,
      
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 45,
              width: 45,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(
                  alpha: 0.13,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                lesson['number']!,
                style: const TextStyle(
                  color: AppColors.emerald,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson['title']!,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    lesson['description']!,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    lesson['number'] == '01' ||
                    lesson['number'] == '02' ||
                    lesson['number'] == '03' ||
                    lesson['number'] == '04' ||
                    lesson['number'] == '05'
                      ? 'Start learning'
                      : 'Content coming soon',
                    style: const TextStyle(
                      color: Color(0xFF6ED6AC),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            
            const Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    ),
  ),
),
          
        ],
      ),
    );
  }
}

class FourStrokeLessonScreen extends StatelessWidget {
  const FourStrokeLessonScreen({super.key});

  Widget lessonSection(
    String title,
    String explanation,
    IconData icon,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  color: AppColors.emerald,
                  size: 23,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              explanation,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Four-stroke engine'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            '01 · ENGINE FUNDAMENTALS',
            style: TextStyle(
              color: Color(0xFF6ED6AC),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Understanding the four-stroke engine',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'A four-stroke engine converts the chemical energy '
            'of fuel into mechanical work through four piston '
            'strokes. These are intake, compression, power '
            'and exhaust.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 14,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 20),

ClipRRect(
  borderRadius: BorderRadius.circular(14),
  child: Image.asset(
    'assets/images/four_stroke_engine_diagram.png',
    width: double.infinity,
    fit: BoxFit.contain,
  ),
),

const SizedBox(height: 20),
          const SizedBox(height: 22),

          lessonSection(
            '1. Intake stroke',
            'The piston moves from top dead centre (TDC) '
            'towards bottom dead centre (BDC). The intake '
            'valve opens, allowing the fresh air-fuel mixture '
            'into a petrol engine. The exhaust valve remains '
            'closed.',
            Icons.south,
          ),

          lessonSection(
            '2. Compression stroke',
            'The piston moves upwards from BDC towards TDC. '
            'Both valves are closed, trapping the charge '
            'inside the cylinder. The rising piston compresses '
            'the mixture, preparing it for combustion.',
            Icons.compress,
          ),

          lessonSection(
            '3. Power stroke',
            'Near TDC, the spark plug ignites the compressed '
            'air-fuel mixture in a conventional spark-ignition '
            'petrol engine. Expanding gases push the piston '
            'downwards. This is the stroke that delivers '
            'useful power to the crankshaft.',
            Icons.bolt,
          ),

          lessonSection(
            '4. Exhaust stroke',
            'The piston moves upwards from BDC towards TDC. '
            'The exhaust valve opens, allowing burnt gases '
            'to leave the cylinder. The intake valve is '
            'normally closed during most of this stroke.',
            Icons.north,
          ),

          const SizedBox(height: 12),
          const Text(
            'Understanding crankshaft movement',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'One complete four-stroke cycle requires two '
            'complete crankshaft revolutions, equal to '
            '720 degrees. In a conventional four-stroke '
            'engine, the camshaft rotates once for every '
            'two crankshaft revolutions.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 14,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 22),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Workshop knowledge',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'When inspecting an engine, remember that '
                    'valve timing, compression sealing and '
                    'ignition timing all influence engine '
                    'performance.',
                    style: TextStyle(
                      color: AppColors.muted,
                      height: 1.5,
                    ),
                  ),
                 const SizedBox(height: 20),

SizedBox(
  width: double.infinity,
  child: ElevatedButton.icon(
    onPressed: () {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) =>
              const FourStrokeQuizScreen(),
        ),
      );
    },
    icon: const Icon(Icons.quiz_outlined),
    label: const Text('Test your knowledge'),
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.emerald,
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 15),
    ),
  ),
), 
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EngineLubricationLessonScreen extends StatelessWidget {
  const EngineLubricationLessonScreen({super.key});

  Widget lessonSection(
    String title,
    String explanation,
    IconData icon,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: AppColors.emerald,
              size: 27,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    explanation,
                    style: const TextStyle(
                      color: AppColors.muted,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Engine lubrication'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'MODULE 02',
            style: TextStyle(
              color: AppColors.emerald,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Understanding Engine Lubrication',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Engine lubrication is essential for reducing friction, '
            'controlling heat and protecting moving components from '
            'premature wear. Without an adequate supply of clean oil, '
            'an engine can suffer serious damage.',
            style: TextStyle(
              color: AppColors.muted,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 25),

          lessonSection(
            '1. Functions of engine oil',
            'Engine oil performs several important functions:\n\n'
            '• Reduces friction between moving surfaces.\n'
            '• Minimizes wear on bearings, piston rings and cylinder walls.\n'
            '• Carries heat away from lubricated components.\n'
            '• Helps suspend dirt and combustion contaminants until '
            'they are removed by the oil filter or during an oil change.\n'
            '• Helps protect internal metal surfaces against corrosion.\n'
            '• Assists sealing between piston rings and cylinder walls.',
            Icons.oil_barrel,
          ),

          lessonSection(
            '2. Wet-sump lubrication system',
            'Many small four-stroke motorcycle engines use a wet-sump '
            'lubrication system.\n\n'
            'In this arrangement, engine oil is stored in the lower '
            'crankcase or sump. An oil pump draws oil from the sump '
            'through a strainer and delivers it under pressure to '
            'important engine components.\n\n'
            'After lubricating the components, the oil drains back '
            'into the sump and the circulation cycle continues.',
            Icons.settings,
          ),

          lessonSection(
            '3. Oil pump and oil circulation',
            'The oil pump is responsible for circulating oil through '
            'the engine.\n\n'
            'Depending on the engine design, oil is delivered through '
            'oil passages to components such as the crankshaft '
            'bearings, connecting rod, camshaft, rocker arms and '
            'other moving parts.\n\n'
            'Some engines use splash lubrication alongside pressure '
            'lubrication. Always refer to the engine lubrication '
            'diagram when diagnosing oil-flow problems.',
            Icons.sync,
          ),

          lessonSection(
            '4. Oil viscosity and specifications',
            'Viscosity describes how easily oil flows at a particular '
            'temperature.\n\n'
            'For example, SAE 10W-40 is a multigrade oil. The 10W '
            'indicates its cold-temperature viscosity classification, '
            'while 40 indicates its high-temperature classification.\n\n'
            'Motorcycle oil must meet the manufacturer’s recommended '
            'viscosity and performance specifications. For wet-clutch '
            'motorcycles, check whether the oil meets the required '
            'JASO MA or MA2 specification.',
            Icons.water_drop,
          ),

          lessonSection(
            '5. Oil starvation and lubrication failure',
            'Oil starvation occurs when engine components do not '
            'receive sufficient lubrication.\n\n'
            'Possible causes include:\n'
            '• Low engine oil level.\n'
            '• Blocked oil strainer or oil passages.\n'
            '• Worn or damaged oil pump.\n'
            '• Incorrect oil viscosity.\n'
            '• Oil leakage or excessive oil consumption.\n\n'
            'Possible consequences include overheating, bearing '
            'damage, camshaft wear, piston and cylinder damage, '
            'and engine seizure.',
            Icons.warning_amber,
          ),

          lessonSection(
            '6. Oil inspection and maintenance',
            'Correct oil maintenance extends engine life.\n\n'
            'Workshop inspection procedure:\n'
            '• Park the motorcycle on level ground.\n'
            '• Follow the manufacturer’s procedure for checking oil '
            'level, including whether the engine should be warm or cold.\n'
            '• Check for oil leaks around seals, gaskets and drain plugs.\n'
            '• Inspect the drained oil for unusual metallic particles '
            'or contamination.\n'
            '• Replace the oil and filter or clean the strainer '
            'according to the service schedule.\n'
            '• Refill with the specified oil quantity and verify '
            'the level using the correct procedure.',
            Icons.build,
          ),

          const SizedBox(height: 12),

          Card(
            color: AppColors.emerald.withValues(alpha: 0.10),
            child: const Padding(
              padding: EdgeInsets.all(17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'WORKSHOP KNOWLEDGE',
                    style: TextStyle(
                      color: AppColors.emerald,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'If an engine develops abnormal mechanical noise '
                    'after an oil change, do not immediately assume '
                    'that the engine needs rebuilding.\n\n'
                    'First verify the oil level, correct oil grade, '
                    'oil circulation and oil pressure where a pressure '
                    'test is specified. Inspect the strainer, pump '
                    'and oil passages before concluding that internal '
                    'components have failed.',
                    style: TextStyle(
                      color: AppColors.muted,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 25),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                       const EngineLubricationQuizScreen(),
                       
                  ),
                );
              },
              icon: const Icon(Icons.quiz),
              label: const Text('Test your knowledge'),
            ),
          ),
        ],
      ),
    );
  }
}

class EngineCoolingLessonScreen extends StatelessWidget {
  const EngineCoolingLessonScreen({super.key});

  Widget lessonSection(
    String title,
    String explanation,
    IconData icon,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: AppColors.emerald,
              size: 27,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    explanation,
                    style: const TextStyle(
                      color: AppColors.muted,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Engine cooling'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'MODULE 03',
            style: TextStyle(
              color: AppColors.emerald,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Understanding Engine Cooling',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'An internal combustion engine produces a significant '
            'amount of heat during operation. The cooling system '
            'controls engine temperature and prevents excessive '
            'heat from damaging internal components.',
            style: TextStyle(
              color: AppColors.muted,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 25),

          lessonSection(
            '1. Why engines need cooling',
            'During combustion, fuel releases thermal energy. '
            'Some of this energy produces mechanical work, while '
            'the remaining energy is transferred into the engine '
            'components and exhaust.\n\n'
            'Cooling is necessary to:\n'
            '• Prevent excessive engine temperatures.\n'
            '• Maintain proper operating clearances.\n'
            '• Protect pistons, cylinders, valves and bearings.\n'
            '• Help maintain lubricating oil performance.\n'
            '• Reduce the risk of overheating and engine seizure.\n\n'
            'An engine must also reach its designed operating '
            'temperature. Excessive cooling can affect efficiency '
            'and engine performance.',
            Icons.thermostat,
          ),

          lessonSection(
            '2. Air-cooling systems',
            'Air-cooled engines transfer heat directly from the '
            'engine surfaces into the surrounding air.\n\n'
            'Cooling fins are formed around the cylinder and '
            'cylinder head to increase the surface area exposed '
            'to airflow.\n\n'
            'As air passes over these fins, heat moves from the '
            'hot metal surfaces into the air.\n\n'
            'Some motorcycles use forced airflow from a fan, '
            'while many rely mainly on air movement as the '
            'motorcycle travels.\n\n'
            'Workshop inspection:\n'
            '• Check for damaged or broken cooling fins.\n'
            '• Remove dirt and debris blocking airflow.\n'
            '• Inspect fan operation where fitted.',
            Icons.air,
          ),

          lessonSection(
            '3. Liquid-cooling systems',
            'Liquid-cooled engines use coolant to transfer heat '
            'away from hot engine components.\n\n'
            'A typical system contains:\n'
            '• Radiator: transfers heat from coolant to air.\n'
            '• Water pump: circulates coolant.\n'
            '• Coolant passages: carry coolant through the engine.\n'
            '• Thermostat: regulates coolant flow according to '
            'temperature.\n'
            '• Cooling fan: helps move air through the radiator '
            'when necessary.\n'
            '• Hoses: connect the cooling-system components.\n\n'
            'Coolant absorbs heat inside the engine and carries '
            'it to the radiator, where the heat is released into '
            'the surrounding air.',
            Icons.water_drop,
          ),

          lessonSection(
            '4. Understanding heat transfer',
            'Engine cooling involves three main heat-transfer '
            'processes:\n\n'
            'Conduction: heat moves through solid materials, '
            'such as from the cylinder wall into cooling fins.\n\n'
            'Convection: heat transfers between a surface and '
            'a moving fluid, such as air passing over cooling '
            'fins or coolant flowing through engine passages.\n\n'
            'Radiation: heat is transferred through electromagnetic '
            'waves without requiring direct contact.\n\n'
            'In motorcycle cooling systems, conduction and '
            'convection play particularly important roles.',
            Icons.device_thermostat,
          ),

          lessonSection(
            '5. Engine overheating',
            'Overheating occurs when the engine cannot remove '
            'heat quickly enough to maintain its intended '
            'operating temperature.\n\n'
            'Possible causes in air-cooled engines:\n'
            '• Blocked cooling fins.\n'
            '• Insufficient airflow.\n'
            '• Incorrect fuel mixture or ignition timing.\n'
            '• Excessive engine load.\n\n'
            'Possible causes in liquid-cooled engines:\n'
            '• Low coolant level or coolant leakage.\n'
            '• Faulty water pump.\n'
            '• Blocked radiator.\n'
            '• Faulty thermostat.\n'
            '• Cooling fan failure.\n'
            '• Air trapped in the cooling system.\n\n'
            'Continued overheating can cause loss of lubrication, '
            'distortion of engine components and serious engine '
            'damage.',
            Icons.warning_amber,
          ),

          lessonSection(
            '6. Cooling-system inspection and maintenance',
            'A systematic inspection helps identify cooling '
            'problems before they cause serious engine damage.\n\n'
            'For air-cooled engines:\n'
            '• Inspect cooling fins for damage.\n'
            '• Clean accumulated dirt and debris.\n'
            '• Check the airflow path and fan where fitted.\n\n'
            'For liquid-cooled engines:\n'
            '• Check coolant level when the engine is cold.\n'
            '• Inspect hoses, clamps and radiator for leakage.\n'
            '• Check radiator condition and airflow.\n'
            '• Verify cooling fan operation.\n'
            '• Check thermostat and water-pump operation where '
            'necessary.\n'
            '• Use the manufacturer-recommended coolant and '
            'service procedure.\n\n'
            'Never remove a radiator cap from a hot, pressurized '
            'cooling system.',
            Icons.build,
          ),

          const SizedBox(height: 12),

          Card(
            color: AppColors.emerald.withValues(alpha: 0.10),
            child: const Padding(
              padding: EdgeInsets.all(17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'WORKSHOP KNOWLEDGE',
                    style: TextStyle(
                      color: AppColors.emerald,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'When diagnosing an overheating motorcycle, '
                    'do not immediately replace the thermostat or '
                    'water pump.\n\n'
                    'Start by identifying whether the engine is '
                    'air-cooled or liquid-cooled. Check the '
                    'relevant cooling components and verify the '
                    'actual temperature using an appropriate '
                    'measuring method.\n\n'
                    'For liquid-cooled engines, inspect coolant '
                    'level, leaks, radiator airflow, fan operation '
                    'and circulation. Follow the manufacturer’s '
                    'diagnostic procedure before replacing parts.',
                    style: TextStyle(
                      color: AppColors.muted,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 25),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const EngineCoolingQuizScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.quiz),
              label: const Text('Test your knowledge'),
            ),
          ),
        ],
      ),
    );
  }
}

class EngineDiagnosticsLessonScreen extends StatelessWidget {
  const EngineDiagnosticsLessonScreen({super.key});

  static const sections = [
    {
      'title': '1. Introduction to engine diagnostics',
      'content':
          'Engine diagnostics is the systematic process of identifying faults by observing symptoms, performing tests and interpreting results.\n\n'
          'Start by confirming the complaint. Check the engine oil, fuel supply, wiring and visible connections before dismantling anything.\n\n'
          'A good mechanic tests before replacing parts.'
    },
    {
      'title': '2. Compression testing',
      'content':
          'A compression test measures the pressure developed inside the cylinder during cranking.\n\n'
          'Low compression may result from worn piston rings, damaged valves, incorrect valve clearance, poor valve sealing or a damaged head gasket.\n\n'
          'Disable ignition and fuel safely, remove the spark plug, fit the correct compression gauge and crank the engine consistently. Compare readings with the manufacturer specification.'
    },
    {
      'title': '3. Spark and ignition testing',
      'content':
          'The ignition system produces the high voltage needed to create a spark at the spark plug.\n\n'
          'Inspect the plug for fouling, cracks, worn electrodes and incorrect gap. Check the plug cap, ignition coil, wiring, earth connections and CDI system where fitted.\n\n'
          'Use an appropriate spark tester. Never hold a spark plug or ignition lead by hand while testing.'
    },
    {
      'title': '4. Fuel system diagnosis',
      'content':
          'An engine needs the correct fuel supply and air-fuel mixture to run properly.\n\n'
          'Check fuel level, tank ventilation, fuel tap, hoses, filter and carburettor passages. A blocked pilot jet may cause poor idling, while a blocked main jet can affect higher throttle operation.\n\n'
          'Also inspect the air filter and intake manifold for restrictions or air leaks.'
    },
    {
      'title': '5. Valve clearance and timing',
      'content':
          'Valve clearance allows room for expansion as engine components heat up.\n\n'
          'Too little clearance may prevent a valve from closing fully, causing compression loss. Excessive clearance can produce tapping noise and alter valve operation.\n\n'
          'Check clearance with a feeler gauge when the engine is cold unless the manufacturer specifies otherwise. Confirm the crankshaft timing mark and camshaft timing marks are correctly aligned.'
    },
    {
      'title': '6. Mechanical noise diagnosis',
      'content':
          'Different mechanical faults can produce different noises.\n\n'
          'Tapping may be associated with valve clearance or valve train wear. Knocking may indicate bearing, piston or connecting rod problems. Rattling can come from loose components or timing-chain wear.\n\n'
          'Noise alone does not confirm a fault. Identify when it occurs, where it comes from and whether it changes with engine speed or load.'
    },
    {
      'title': '7. Systematic troubleshooting',
      'content':
          'Use a consistent diagnostic sequence:\n\n'
          '1. Confirm the reported symptom.\n'
          '2. Inspect the engine visually.\n'
          '3. Check fuel, air and ignition.\n'
          '4. Measure compression when necessary.\n'
          '5. Check valve clearance and timing.\n'
          '6. Investigate mechanical noise.\n'
          '7. Repair the confirmed fault and retest.\n\n'
          'Record your findings. Avoid replacing components based only on assumptions.'
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Engine Diagnostics'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'ENGINE DIAGNOSTICS',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Learn how to identify engine faults through observation, testing and technical reasoning.',
            style: TextStyle(fontSize: 15),
          ),
          const SizedBox(height: 20),

          ...sections.map((section) {
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ExpansionTile(
                title: Text(
                  section['title']!,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(
                  16, 0, 16, 16,
                ),
                children: [
                  Text(
                    section['content']!,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 16),
          const Text(
            'Workshop knowledge is built through careful testing, accurate measurements and correct interpretation of results.',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),

          ElevatedButton.icon(
  onPressed: () {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            const EngineDiagnosticsQuizScreen(),
      ),
    );
  },
  icon: const Icon(Icons.quiz),
  label: const Text('Take Engine Diagnostics Quiz'),
),
        ],
      ),
    );
  }
}

class EngineDiagnosticsQuizScreen extends StatefulWidget {
  const EngineDiagnosticsQuizScreen({super.key});

  @override
  State<EngineDiagnosticsQuizScreen> createState() =>
      _EngineDiagnosticsQuizScreenState();
}

class _EngineDiagnosticsQuizScreenState
    extends State<EngineDiagnosticsQuizScreen> {
  static const questions = [
    {
      'question': 'What is the main purpose of engine diagnostics?',
      'options': [
        'To replace engine parts regularly',
        'To identify faults through observation and testing',
        'To increase engine weight',
        'To change engine colour',
      ],
      'correct': 1,
      'explanation':
          'Engine diagnostics helps identify the actual cause of a problem before repairs are made.'
    },
    {
      'question': 'What does a compression test measure?',
      'options': [
        'Fuel tank pressure',
        'Battery voltage',
        'Pressure developed inside the cylinder',
        'Oil temperature',
      ],
      'correct': 2,
      'explanation':
          'A compression gauge measures the pressure developed inside the cylinder during cranking.'
    },
    {
      'question': 'Which tool is appropriate for checking ignition spark safely?',
      'options': [
        'Feeler gauge',
        'Spark tester',
        'Torque wrench',
        'Vernier caliper',
      ],
      'correct': 1,
      'explanation':
          'A suitable spark tester allows you to check ignition output without holding an ignition lead or spark plug by hand.'
    },
    {
      'question': 'What can a blocked pilot jet cause?',
      'options': [
        'Poor engine idling',
        'Excessive tyre pressure',
        'A damaged battery case',
        'Loose wheel spokes',
      ],
      'correct': 0,
      'explanation':
          'The pilot jet supplies fuel for low-throttle operation. A blockage can cause poor or unstable idling.'
    },
    {
      'question': 'What can happen when valve clearance is too small?',
      'options': [
        'The fuel tank becomes pressurised',
        'A valve may fail to close fully',
        'The battery voltage increases',
        'The chain becomes tighter',
      ],
      'correct': 1,
      'explanation':
          'Insufficient valve clearance can prevent a valve from closing fully and may cause compression loss.'
    },
    {
      'question': 'What may cause excessive tapping noise in an engine?',
      'options': [
        'Excessive valve clearance',
        'Correct tyre pressure',
        'A full fuel tank',
        'A clean air filter',
      ],
      'correct': 0,
      'explanation':
          'Excessive valve clearance can produce tapping noise, although other mechanical causes should also be investigated.'
    },
    {
      'question': 'What should a mechanic do before replacing a suspected faulty component?',
      'options': [
        'Replace several parts at once',
        'Ignore the symptoms',
        'Perform tests to confirm the fault',
        'Increase engine speed immediately',
      ],
      'correct': 2,
      'explanation':
          'A systematic mechanic confirms the fault through inspection and testing instead of replacing parts based on assumptions.'
    },
  ];

  late List<int?> selectedAnswers;

  @override
  void initState() {
    super.initState();
    selectedAnswers = List<int?>.filled(questions.length, null);
  }

  int get answeredCount =>
      selectedAnswers.where((answer) => answer != null).length;

  int get score {
    int total = 0;

    for (int i = 0; i < questions.length; i++) {
      if (selectedAnswers[i] == questions[i]['correct']) {
        total++;
      }
    }

    return total;
  }

  void answerQuestion(int questionIndex, int answerIndex) {
    if (selectedAnswers[questionIndex] != null) return;

    setState(() {
      selectedAnswers[questionIndex] = answerIndex;
    });
  }

  void restartQuiz() {
    setState(() {
      selectedAnswers =
          List<int?>.filled(questions.length, null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final quizCompleted = answeredCount == questions.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Engine Diagnostics Quiz'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'TEST YOUR KNOWLEDGE',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Answer each question to test your understanding of engine diagnostics.',
            style: TextStyle(fontSize: 15),
          ),
          const SizedBox(height: 16),

          LinearProgressIndicator(
            value: answeredCount / questions.length,
            minHeight: 7,
          ),
          const SizedBox(height: 8),

          Text(
            '$answeredCount of ${questions.length} questions answered',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 16),

          ...List.generate(questions.length, (index) {
            final question = questions[index];
            final options = question['options'] as List<String>;
            final correctAnswer = question['correct'] as int;
            final selected = selectedAnswers[index];

            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Question ${index + 1}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.teal,
                      ),
                    ),
                    const SizedBox(height: 8),

                    Text(
                      question['question'] as String,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),

                    ...List.generate(options.length, (optionIndex) {
                      final isSelected = selected == optionIndex;
                      final isCorrect = optionIndex == correctAnswer;

                      Color? tileColor;

                      if (selected != null && isCorrect) {
                        tileColor = Colors.green.withOpacity(0.15);
                      } else if (isSelected && !isCorrect) {
                        tileColor = Colors.red.withOpacity(0.15);
                      }

                      return Card(
                        color: tileColor,
                        child: ListTile(
                          title: Text(options[optionIndex]),
                          leading: Icon(
                            selected != null && isCorrect
                                ? Icons.check_circle
                                : isSelected
                                    ? Icons.cancel
                                    : Icons.circle_outlined,
                            color: selected != null && isCorrect
                                ? Colors.green
                                : isSelected
                                    ? Colors.red
                                    : null,
                          ),
                          onTap: selected == null
                              ? () => answerQuestion(
                                    index,
                                    optionIndex,
                                  )
                              : null,
                        ),
                      );
                    }),

                    if (selected != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        selected == correctAnswer
                            ? 'Correct answer!'
                            : 'Incorrect answer.',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: selected == correctAnswer
                              ? Colors.green
                              : Colors.red,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        question['explanation'] as String,
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),

          if (quizCompleted) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(
                      Icons.emoji_events,
                      size: 45,
                      color: Colors.amber,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Quiz completed!',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'You passed $score out of ${questions.length} questions.',
                      style: const TextStyle(fontSize: 17),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: restartQuiz,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class MotorcycleElectricalLessonScreen extends StatelessWidget {
  const MotorcycleElectricalLessonScreen({super.key});

  static const sections = [
    {
      'title': '1. Electrical fundamentals',
      'content':
          'A motorcycle electrical system uses electrical energy to operate ignition, lighting, starting and other components.\n\n'
          'Voltage (V) is electrical potential difference. Current (A) is the flow of electric charge. Resistance (Ω) opposes current flow. Power (W) is the rate of electrical energy transfer.\n\n'
          'Ohm’s law: V = I × R.\n'
          'Electrical power: P = V × I.\n\n'
          'Understanding these relationships helps you diagnose wiring and component faults.'
    },
    {
      'title': '2. Battery systems',
      'content':
          'The battery stores electrical energy and supplies power to electrical components, especially during engine starting.\n\n'
          'Many motorcycles use a 12-volt lead-acid or AGM battery. Some newer motorcycles use lithium batteries.\n\n'
          'Inspect battery terminals for corrosion and loose connections. Check battery voltage with a multimeter and compare it with the battery manufacturer’s specifications.\n\n'
          'A battery can show reasonable resting voltage but still fail under load. A load test helps assess its condition.'
    },
    {
      'title': '3. Charging systems',
      'content':
          'The charging system replenishes battery energy while the engine runs.\n\n'
          'A typical motorcycle charging system includes a stator, rotor, regulator-rectifier and battery.\n\n'
          'The stator generates alternating current (AC). The rectifier converts AC into direct current (DC), while the regulator controls charging voltage.\n\n'
          'Charging faults may result from damaged stator windings, faulty regulator-rectifiers, poor connectors or damaged wiring.\n\n'
          'Test according to the manufacturer’s procedure and specifications.'
    },
    {
      'title': '4. Ignition circuits',
      'content':
          'The ignition system creates a high-voltage spark to ignite the compressed air-fuel mixture.\n\n'
          'A common CDI ignition system includes a pickup coil, CDI unit, ignition coil and spark plug.\n\n'
          'AC CDI systems obtain operating energy from an exciter winding. DC CDI systems receive power from the battery supply.\n\n'
          'A faulty pickup, wiring connection, CDI unit, ignition coil or spark plug can interrupt ignition.\n\n'
          'Use a suitable spark tester and follow safe testing procedures. Never handle exposed ignition leads during operation.'
    },
    {
      'title': '5. Starting systems',
      'content':
          'An electric starting system uses battery power to turn the engine until combustion can continue independently.\n\n'
          'Its main components include the battery, starter switch, starter relay or solenoid, starter motor and connecting cables.\n\n'
          'If the starter does not turn, inspect battery condition, terminals, fuses, switches, safety interlocks and wiring before testing the relay and motor.\n\n'
          'A clicking relay does not automatically mean the starter motor is faulty.'
    },
    {
      'title': '6. Lighting and wiring',
      'content':
          'The electrical wiring harness connects the battery, switches, lamps, sensors and other electrical components.\n\n'
          'Fuses protect circuits against excessive current. A fuse that repeatedly blows may indicate a short circuit or an overloaded circuit.\n\n'
          'Inspect connectors, insulation, earth connections and wiring for corrosion, heat damage, loose terminals and broken conductors.\n\n'
          'Never replace a fuse with one of a higher rating to hide an electrical fault.'
    },
    {
      'title': '7. Electrical fault diagnosis',
      'content':
          'A multimeter is one of the most important tools for motorcycle electrical diagnosis.\n\n'
          'Voltage mode measures potential difference. Resistance mode checks resistance and continuity. Current mode measures current when the meter is correctly connected in series.\n\n'
          'Always select the correct meter function, range and socket. Never measure resistance on an energised circuit. Never connect a meter in current mode directly across a battery.\n\n'
          'A systematic diagnostic process:\n\n'
          '1. Confirm the electrical complaint.\n'
          '2. Inspect the battery, fuses and connectors.\n'
          '3. Check voltage and earth connections.\n'
          '4. Test the relevant circuit using the wiring diagram.\n'
          '5. Isolate the faulty component or connection.\n'
          '6. Repair and retest the circuit.\n\n'
          'Accurate measurements are more reliable than guessing and replacing parts.'
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Motorcycle Electrical Systems'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'MOTORCYCLE ELECTRICAL SYSTEMS',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Understand electrical components, circuits, measurements and practical motorcycle troubleshooting.',
            style: TextStyle(fontSize: 15),
          ),
          const SizedBox(height: 20),

          ...sections.map((section) {
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ExpansionTile(
                title: Text(
                  section['title']!,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(
                  16, 0, 16, 16,
                ),
                children: [
                  Text(
                    section['content']!,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 16),
          const Text(
            'Workshop knowledge: Always use the correct wiring diagram, protect electrical circuits and verify your measurements before replacing components.',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),

          ElevatedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Motorcycle electrical systems quiz will be added next.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.quiz),
            label: const Text(
              'Take Electrical Systems Quiz',
            ),
          ),
        ],
      ),
    );
  }
}

class MotorcycleElectricalQuizScreen extends StatefulWidget {
  const MotorcycleElectricalQuizScreen({super.key});

  @override
  State<MotorcycleElectricalQuizScreen> createState() =>
      _MotorcycleElectricalQuizScreenState();
}

class _MotorcycleElectricalQuizScreenState
    extends State<MotorcycleElectricalQuizScreen> {
  static const questions = [
    {
      'question': 'What does voltage measure?',
      'options': [
        'Electrical potential difference',
        'Resistance to mechanical movement',
        'Fuel pressure',
        'Engine temperature',
      ],
      'correct': 0,
      'explanation':
          'Voltage is the electrical potential difference between two points in a circuit.'
    },
    {
      'question': 'What is the main purpose of a motorcycle battery?',
      'options': [
        'To increase engine compression',
        'To store and supply electrical energy',
        'To cool the engine',
        'To regulate tyre pressure',
      ],
      'correct': 1,
      'explanation':
          'The battery stores electrical energy and supplies power to electrical components, especially during starting.'
    },
    {
      'question': 'What does a regulator-rectifier do?',
      'options': [
        'Controls fuel delivery',
        'Converts AC to DC and regulates charging voltage',
        'Increases engine compression',
        'Controls valve clearance',
      ],
      'correct': 1,
      'explanation':
          'The rectifier converts AC into DC, while the regulator controls the charging voltage.'
    },
    {
      'question': 'What is the function of a pickup coil in a typical CDI ignition system?',
      'options': [
        'To measure battery capacity',
        'To provide an ignition timing signal',
        'To operate the headlight',
        'To charge the battery directly',
      ],
      'correct': 1,
      'explanation':
          'The pickup coil provides a timing signal that helps trigger the CDI ignition system.'
    },
    {
      'question': 'Which component switches high current to the starter motor?',
      'options': [
        'Starter relay or solenoid',
        'Spark plug',
        'Headlight switch',
        'Fuel tap',
      ],
      'correct': 0,
      'explanation':
          'The starter relay or solenoid switches the high current needed by the starter motor.'
    },
    {
      'question': 'What is the purpose of an electrical fuse?',
      'options': [
        'To increase battery voltage',
        'To protect a circuit from excessive current',
        'To improve engine lubrication',
        'To increase spark plug temperature',
      ],
      'correct': 1,
      'explanation':
          'A fuse opens the circuit when excessive current flows, helping protect wiring and components.'
    },
    {
      'question': 'When should resistance be measured with a multimeter?',
      'options': [
        'On an energised circuit',
        'While the engine is running',
        'On a de-energised circuit',
        'Directly across a running alternator',
      ],
      'correct': 2,
      'explanation':
          'Resistance should be measured on a de-energised circuit to protect the meter and obtain reliable readings.'
    },
  ];

  late List<int?> selectedAnswers;

  @override
  void initState() {
    super.initState();
    selectedAnswers = List<int?>.filled(questions.length, null);
  }

  int get answeredCount =>
      selectedAnswers.where((answer) => answer != null).length;

  int get score {
    int total = 0;

    for (int i = 0; i < questions.length; i++) {
      if (selectedAnswers[i] == questions[i]['correct']) {
        total++;
      }
    }

    return total;
  }

  void answerQuestion(int questionIndex, int answerIndex) {
    if (selectedAnswers[questionIndex] != null) return;

    setState(() {
      selectedAnswers[questionIndex] = answerIndex;
    });
  }

  void restartQuiz() {
    setState(() {
      selectedAnswers =
          List<int?>.filled(questions.length, null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final quizCompleted = answeredCount == questions.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Electrical Systems Quiz'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'TEST YOUR KNOWLEDGE',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Test your understanding of motorcycle electrical systems.',
            style: TextStyle(fontSize: 15),
          ),
          const SizedBox(height: 16),

          LinearProgressIndicator(
            value: answeredCount / questions.length,
            minHeight: 7,
          ),
          const SizedBox(height: 8),

          Text(
            '$answeredCount of ${questions.length} questions answered',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 16),

          ...List.generate(questions.length, (index) {
            final question = questions[index];
            final options = question['options'] as List<String>;
            final correctAnswer = question['correct'] as int;
            final selected = selectedAnswers[index];

            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Question ${index + 1}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.teal,
                      ),
                    ),
                    const SizedBox(height: 8),

                    Text(
                      question['question'] as String,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),

                    ...List.generate(options.length, (optionIndex) {
                      final isSelected = selected == optionIndex;
                      final isCorrect = optionIndex == correctAnswer;

                      Color? tileColor;

                      if (selected != null && isCorrect) {
                        tileColor = Colors.green.withOpacity(0.15);
                      } else if (isSelected && !isCorrect) {
                        tileColor = Colors.red.withOpacity(0.15);
                      }

                      return Card(
                        color: tileColor,
                        child: ListTile(
                          title: Text(options[optionIndex]),
                          leading: Icon(
                            selected != null && isCorrect
                                ? Icons.check_circle
                                : isSelected
                                    ? Icons.cancel
                                    : Icons.circle_outlined,
                            color: selected != null && isCorrect
                                ? Colors.green
                                : isSelected
                                    ? Colors.red
                                    : null,
                          ),
                          onTap: selected == null
                              ? () => answerQuestion(
                                    index,
                                    optionIndex,
                                  )
                              : null,
                        ),
                      );
                    }),

                    if (selected != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        selected == correctAnswer
                            ? 'Correct answer!'
                            : 'Incorrect answer.',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: selected == correctAnswer
                              ? Colors.green
                              : Colors.red,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        question['explanation'] as String,
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),

          if (quizCompleted) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(
                      Icons.emoji_events,
                      size: 45,
                      color: Colors.amber,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Quiz completed!',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'You passed $score out of ${questions.length} questions.',
                      style: const TextStyle(fontSize: 17),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: restartQuiz,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
class EngineCoolingQuizScreen extends StatefulWidget {
  const EngineCoolingQuizScreen({super.key});

  @override
  State<EngineCoolingQuizScreen> createState() =>
      _EngineCoolingQuizScreenState();
}

class _EngineCoolingQuizScreenState
    extends State<EngineCoolingQuizScreen> {
  int currentQuestion = 0;
  int? selectedAnswer;
  int score = 0;
  bool completed = false;

  final List<Map<String, dynamic>> questions = [
    {
      'question': 'Why does an engine need a cooling system?',
      'options': [
        'To increase engine friction',
        'To prevent excessive operating temperatures',
        'To increase exhaust noise',
        'To reduce fuel tank capacity',
      ],
      'answer': 1,
      'explanation':
          'Cooling removes excess heat and helps protect internal '
          'components from overheating and damage.',
    },
    {
      'question': 'What is the main purpose of cooling fins?',
      'options': [
        'To increase the engine weight',
        'To store engine oil',
        'To increase surface area for heat dissipation',
        'To control ignition timing',
      ],
      'answer': 2,
      'explanation':
          'Cooling fins increase the surface area exposed to air, '
          'allowing heat to transfer more effectively from the engine.',
    },
    {
      'question': 'Which component circulates coolant in a '
          'typical liquid-cooled motorcycle engine?',
      'options': [
        'Water pump',
        'Oil filter',
        'Carburettor',
        'Clutch assembly',
      ],
      'answer': 0,
      'explanation':
          'The water pump circulates coolant through the engine '
          'and radiator to carry heat away from hot components.',
    },
    {
      'question': 'What is the main function of a radiator?',
      'options': [
        'To increase fuel pressure',
        'To store engine oil',
        'To increase compression',
        'To transfer heat from coolant to surrounding air',
      ],
      'answer': 3,
      'explanation':
          'The radiator releases heat from the hot coolant into '
          'the surrounding air as air passes through its core.',
    },
    {
      'question': 'What does a thermostat do in a liquid-cooling system?',
      'options': [
        'Controls ignition spark',
        'Regulates coolant flow according to temperature',
        'Increases engine compression',
        'Controls fuel injection pressure',
      ],
      'answer': 1,
      'explanation':
          'The thermostat regulates coolant flow to help the engine '
          'reach and maintain its designed operating temperature.',
    },
    {
      'question': 'Which of these can cause engine overheating?',
      'options': [
        'Correct coolant level',
        'Clean cooling fins',
        'Blocked radiator or cooling passages',
        'Proper airflow',
      ],
      'answer': 2,
      'explanation':
          'A blocked radiator or cooling passage can restrict heat '
          'transfer or coolant circulation, causing overheating.',
    },
    {
      'question': 'Why should a mechanic never remove a radiator cap '
          'from a hot pressurized cooling system?',
      'options': [
        'Hot coolant and steam can escape and cause severe burns',
        'It increases tyre pressure',
        'It damages the battery',
        'It changes ignition timing',
      ],
      'answer': 0,
      'explanation':
          'A hot cooling system can be pressurized. Opening it can '
          'release boiling coolant and steam, causing serious burns. '
          'Allow it to cool before inspection.',
    },
  ];

  void selectAnswer(int index) {
    if (selectedAnswer != null) return;

    setState(() {
      selectedAnswer = index;

      if (index == questions[currentQuestion]['answer']) {
        score++;
      }
    });
  }

  void nextQuestion() {
    if (currentQuestion < questions.length - 1) {
      setState(() {
        currentQuestion++;
        selectedAnswer = null;
      });
    } else {
      setState(() {
        completed = true;
      });
    }
  }

  void restartQuiz() {
    setState(() {
      currentQuestion = 0;
      selectedAnswer = null;
      score = 0;
      completed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (completed) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Quiz results'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.emoji_events,
                  color: AppColors.emerald,
                  size: 65,
                ),
                const SizedBox(height: 18),
                const Text(
                  'Lesson completed!',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '$score out of ${questions.length}',
                  style: const TextStyle(
                    color: AppColors.emerald,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  score == questions.length
                      ? 'Excellent work! You answered every question correctly.'
                      : 'Good effort! Review the explanations and try again.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 25),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: restartQuiz,
                    child: const Text('Try again'),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back to lesson'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final question = questions[currentQuestion];
    final options = question['options'] as List<String>;
    final correctAnswer = question['answer'] as int;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Knowledge check'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'QUESTION ${currentQuestion + 1} OF ${questions.length}',
            style: const TextStyle(
              color: AppColors.emerald,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: (currentQuestion + 1) / questions.length,
            backgroundColor:
                AppColors.muted.withValues(alpha: 0.2),
            color: AppColors.emerald,
          ),
          const SizedBox(height: 28),
          Text(
            question['question'] as String,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),

          ...List.generate(options.length, (index) {
            final isSelected = selectedAnswer == index;
            final isCorrect = index == correctAnswer;

            Color borderColor = Colors.transparent;

            if (selectedAnswer != null && isCorrect) {
              borderColor = AppColors.emerald;
            } else if (isSelected && !isCorrect) {
              borderColor = Colors.redAccent;
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: borderColor,
                  width: 1.5,
                ),
              ),
              child: ListTile(
                title: Text(options[index]),
                leading: Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: isSelected
                      ? AppColors.emerald
                      : AppColors.muted,
                ),
                onTap: selectedAnswer == null
                    ? () => selectAnswer(index)
                    : null,
              ),
            );
          }),

          if (selectedAnswer != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedAnswer == correctAnswer
                          ? 'Correct answer!'
                          : 'Not quite. The correct answer is '
                              '${options[correctAnswer]}.',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: selectedAnswer == correctAnswer
                            ? AppColors.emerald
                            : Colors.redAccent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      question['explanation'] as String,
                      style: const TextStyle(
                        color: AppColors.muted,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: nextQuestion,
                child: Text(
                  currentQuestion == questions.length - 1
                      ? 'View results'
                      : 'Next question',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
class EngineLubricationQuizScreen extends StatefulWidget {
  const EngineLubricationQuizScreen({super.key});

  @override
  State<EngineLubricationQuizScreen> createState() =>
      _EngineLubricationQuizScreenState();
}

class _EngineLubricationQuizScreenState
    extends State<EngineLubricationQuizScreen> {
  int currentQuestion = 0;
  int? selectedAnswer;
  int score = 0;
  bool completed = false;

  final List<Map<String, dynamic>> questions = [
    {
      'question': 'What is the primary purpose of engine oil?',
      'options': [
        'To increase engine noise',
        'To reduce friction and wear',
        'To increase fuel consumption',
        'To cool the exhaust pipe',
      ],
      'answer': 1,
      'explanation':
          'Engine oil forms a lubricating film between moving surfaces, '
          'reducing friction and wear. It also helps control heat and '
          'protect internal components.',
    },
    {
      'question': 'Where is engine oil stored in a typical wet-sump system?',
      'options': [
        'Inside the fuel tank',
        'Inside the exhaust system',
        'In the lower crankcase or sump',
        'Inside the air filter',
      ],
      'answer': 2,
      'explanation':
          'A wet-sump system stores its oil in the engine sump. '
          'The oil pump draws oil from this reservoir and circulates it '
          'through the engine.',
    },
    {
      'question': 'What is the main function of the oil pump?',
      'options': [
        'To circulate oil through the engine',
        'To pump fuel into the carburettor',
        'To increase compression',
        'To control ignition timing',
      ],
      'answer': 0,
      'explanation':
          'The oil pump moves engine oil through lubrication passages '
          'so that important moving components receive an adequate '
          'supply of lubricant.',
    },
    {
      'question': 'What does oil viscosity describe?',
      'options': [
        'The colour of the oil',
        'The smell of the oil',
        'The amount of oil in the engine',
        'The resistance of oil to flow',
      ],
      'answer': 3,
      'explanation':
          'Viscosity describes a fluid’s resistance to flow. '
          'Oil viscosity changes with temperature, which is why '
          'the correct SAE grade is important.',
    },
    {
      'question': 'Which condition can cause oil starvation?',
      'options': [
        'Correct oil level',
        'Blocked oil passages',
        'Correct oil circulation',
        'Regular oil maintenance',
      ],
      'answer': 1,
      'explanation':
          'Blocked oil passages can prevent lubricant from reaching '
          'engine components. Low oil level, pump failure and oil '
          'leaks can also cause oil starvation.',
    },
    {
      'question': 'What can happen when an engine operates without '
          'sufficient lubrication?',
      'options': [
        'Reduced mechanical wear',
        'Improved bearing life',
        'Overheating and component damage',
        'Increased oil circulation',
      ],
      'answer': 2,
      'explanation':
          'Insufficient lubrication increases friction and heat. '
          'This can damage bearings, piston assemblies and other '
          'internal components, potentially causing engine seizure.',
    },
    {
      'question': 'What should a mechanic check before refilling '
          'engine oil?',
      'options': [
        'The oil specification recommended by the manufacturer',
        'The colour of the motorcycle paint',
        'The tyre pressure only',
        'The headlight brightness',
      ],
      'answer': 0,
      'explanation':
          'Always identify the manufacturer’s recommended oil grade, '
          'performance specification and refill quantity before '
          'servicing the engine.',
    },
  ];

  void selectAnswer(int index) {
    if (selectedAnswer != null) return;

    setState(() {
      selectedAnswer = index;

      if (index == questions[currentQuestion]['answer']) {
        score++;
      }
    });
  }

  void nextQuestion() {
    if (currentQuestion < questions.length - 1) {
      setState(() {
        currentQuestion++;
        selectedAnswer = null;
      });
    } else {
      setState(() {
        completed = true;
      });
    }
  }

  void restartQuiz() {
    setState(() {
      currentQuestion = 0;
      selectedAnswer = null;
      score = 0;
      completed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (completed) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Quiz results'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.emoji_events,
                  color: AppColors.emerald,
                  size: 65,
                ),
                const SizedBox(height: 18),
                const Text(
                  'Lesson completed!',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '$score out of ${questions.length}',
                  style: const TextStyle(
                    color: AppColors.emerald,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  score == questions.length
                      ? 'Excellent work! You answered every question correctly.'
                      : 'Good effort! Review the explanations and try again.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 25),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: restartQuiz,
                    child: const Text('Try again'),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back to lesson'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final question = questions[currentQuestion];
    final options = question['options'] as List<String>;
    final correctAnswer = question['answer'] as int;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Knowledge check'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'QUESTION ${currentQuestion + 1} OF ${questions.length}',
            style: const TextStyle(
              color: AppColors.emerald,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: (currentQuestion + 1) / questions.length,
            backgroundColor: AppColors.muted.withValues(alpha: 0.2),
            color: AppColors.emerald,
          ),
          const SizedBox(height: 28),
          Text(
            question['question'] as String,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),

          ...List.generate(options.length, (index) {
            final isSelected = selectedAnswer == index;
            final isCorrect = index == correctAnswer;

            Color borderColor = Colors.transparent;

            if (selectedAnswer != null && isCorrect) {
              borderColor = AppColors.emerald;
            } else if (isSelected && !isCorrect) {
              borderColor = Colors.redAccent;
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: borderColor,
                  width: 1.5,
                ),
              ),
              child: ListTile(
                title: Text(options[index]),
                leading: Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: isSelected
                      ? AppColors.emerald
                      : AppColors.muted,
                ),
                onTap: selectedAnswer == null
                    ? () => selectAnswer(index)
                    : null,
              ),
            );
          }),

          if (selectedAnswer != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedAnswer == correctAnswer
                          ? 'Correct answer!'
                          : 'Not quite. The correct answer is '
                              '${options[correctAnswer]}.',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: selectedAnswer == correctAnswer
                            ? AppColors.emerald
                            : Colors.redAccent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      question['explanation'] as String,
                      style: const TextStyle(
                        color: AppColors.muted,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: nextQuestion,
                child: Text(
                  currentQuestion == questions.length - 1
                      ? 'View results'
                      : 'Next question',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}



class FourStrokeQuizScreen extends StatefulWidget {
  const FourStrokeQuizScreen({super.key});

  @override
  State<FourStrokeQuizScreen> createState() =>
      _FourStrokeQuizScreenState();
}

class _FourStrokeQuizScreenState
    extends State<FourStrokeQuizScreen> {
  int currentQuestion = 0;
  int score = 0;
  int? selectedAnswer;
  bool completed = false;

  final List<Map<String, dynamic>> questions = [
    {
      'question': 'Which stroke draws the fresh charge into the cylinder?',
      'options': [
        'Power stroke',
        'Intake stroke',
        'Exhaust stroke',
        'Compression stroke',
      ],
      'answer': 1,
      'explanation':
          'During intake, the intake valve opens and the descending piston draws in the fresh charge.',
    },
    {
      'question': 'What happens during the compression stroke?',
      'options': [
        'Both valves are closed and the charge is compressed.',
        'The exhaust valve opens.',
        'The piston pushes burnt gases out.',
        'The crankshaft stops rotating.',
      ],
      'answer': 0,
      'explanation':
          'The piston moves upwards with both valves normally closed, compressing the charge.',
    },
    {
      'question': 'Which stroke produces useful power?',
      'options': [
        'Intake stroke',
        'Exhaust stroke',
        'Power stroke',
        'Compression stroke',
      ],
      'answer': 2,
      'explanation':
          'Combustion raises cylinder pressure and pushes the piston down during the power stroke.',
    },
    {
      'question': 'What is the piston doing during the exhaust stroke?',
      'options': [
        'Moving down to draw in fresh charge.',
        'Moving up to expel burnt gases.',
        'Remaining stationary.',
        'Compressing fresh charge.',
      ],
      'answer': 1,
      'explanation':
          'The piston moves upwards while the exhaust valve is open, pushing burnt gases out.',
    },
    {
      'question': 'How many crankshaft revolutions complete one four-stroke cycle?',
      'options': [
        'One revolution',
        'Three revolutions',
        'Four revolutions',
        'Two revolutions',
      ],
      'answer': 3,
      'explanation':
          'A complete four-stroke cycle takes 720 degrees, equal to two crankshaft revolutions.',
    },
  ];

  void selectAnswer(int index) {
    if (selectedAnswer != null) return;

    setState(() {
      selectedAnswer = index;

      if (index == questions[currentQuestion]['answer']) {
        score++;
      }
    });
  }

  void nextQuestion() {
    if (currentQuestion == questions.length - 1) {
      setState(() {
        completed = true;
      });
      return;
    }

    setState(() {
      currentQuestion++;
      selectedAnswer = null;
    });
  }

  void restartQuiz() {
    setState(() {
      currentQuestion = 0;
      score = 0;
      selectedAnswer = null;
      completed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (completed) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Quiz results'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.emoji_events_outlined,
                  color: AppColors.emerald,
                  size: 65,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Lesson completed!',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '$score out of ${questions.length}',
                  style: const TextStyle(
                    color: AppColors.emerald,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  score == questions.length
                      ? 'Excellent work! You answered every question correctly.'
                      : 'Good effort! Review the explanations and try again.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 25),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: restartQuiz,
                    child: const Text('Try again'),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back to lesson'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final question = questions[currentQuestion];
    final options = question['options'] as List<String>;
    final correctAnswer = question['answer'] as int;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Knowledge check'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'QUESTION ${currentQuestion + 1} OF ${questions.length}',
            style: const TextStyle(
              color: AppColors.emerald,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: (currentQuestion + 1) / questions.length,
            backgroundColor: AppColors.muted.withValues(alpha: 0.2),
            color: AppColors.emerald,
          ),
          const SizedBox(height: 28),
          Text(
            question['question'] as String,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),

          ...List.generate(options.length, (index) {
            final isSelected = selectedAnswer == index;
            final isCorrect = index == correctAnswer;

            Color borderColor = Colors.transparent;

            if (selectedAnswer != null && isCorrect) {
              borderColor = AppColors.emerald;
            } else if (isSelected && !isCorrect) {
              borderColor = Colors.redAccent;
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: borderColor,
                  width: 1.5,
                ),
              ),
              child: ListTile(
                title: Text(options[index]),
                leading: Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: isSelected
                      ? AppColors.emerald
                      : AppColors.muted,
                ),
                onTap: selectedAnswer == null
                    ? () => selectAnswer(index)
                    : null,
              ),
            );
          }),

          if (selectedAnswer != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedAnswer == correctAnswer
                          ? 'Correct answer!'
                          : 'Not quite. The correct answer is ${options[correctAnswer]}.',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: selectedAnswer == correctAnswer
                            ? AppColors.emerald
                            : Colors.redAccent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      question['explanation'] as String,
                      style: const TextStyle(
                        color: AppColors.muted,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: nextQuestion,
                child: Text(
                  currentQuestion == questions.length - 1
                      ? 'View results'
                      : 'Next question',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}



// ============================================================
// DIRECT MESSAGES
// ============================================================


class DirectMessagesScreen extends StatefulWidget {
  const DirectMessagesScreen({super.key});

  @override
  State<DirectMessagesScreen> createState() =>
      _DirectMessagesScreenState();
}

class _DirectMessagesScreenState
    extends State<DirectMessagesScreen> {
  final MessageService _messageService = MessageService();
  final PresenceService _presenceService = PresenceService();
  Stream<Set<String>> get _onlineUsers =>
    _presenceService.onlineUsers;
  late StreamSubscription<Set<String>> _presenceSubscription;

Set<String> _previousOnlineUsers = {};

  late Future<List<Map<String, dynamic>>> _inboxFuture;

  @override
void initState() {
  super.initState();
  _loadInbox();

  _previousOnlineUsers =
      _presenceService.currentOnlineUsers;

  _presenceSubscription = _onlineUsers.listen((onlineUsers) {
    final wentOffline =
        _previousOnlineUsers.difference(onlineUsers);

    _previousOnlineUsers = onlineUsers;

    if (wentOffline.isNotEmpty && mounted) {
      setState(() {
        _loadInbox();
      });
    }
  });
}

  void _loadInbox() {
    _inboxFuture = _messageService.fetchInbox();
  }

  String _formatTime(String? value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return '';

    final now = DateTime.now();

    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
      final minute = date.minute.toString().padLeft(2, '0');
      final period = date.hour >= 12 ? 'PM' : 'AM';

      return '$hour:$minute $period';
    }

    return '${date.day}/${date.month}/${date.year}';
  }
  String _formatLastSeen(String? value) {
  if (value == null) return 'Offline';

  final lastSeen = DateTime.tryParse(value)?.toLocal();

  if (lastSeen == null) return 'Offline';

  final difference = DateTime.now().difference(lastSeen);

  if (difference.inSeconds < 60) {
    return 'Last seen just now';
  }

  if (difference.inMinutes < 60) {
    return 'Last seen ${difference.inMinutes}m ago';
  }

  if (difference.inHours < 24) {
    return 'Last seen ${difference.inHours}h ago';
  }

  if (difference.inDays < 7) {
    return 'Last seen ${difference.inDays}d ago';
  }

  return 'Last seen ${lastSeen.day}/'
      '${lastSeen.month}/${lastSeen.year}';
  }

  void _openConversation(Map<String, dynamic> conversation) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          conversationId: conversation['id'].toString(),
          otherUserName: conversation['name'].toString(),
        ),
      ),
    ).then((_) {
      if (!mounted) return;

      setState(() {
        _loadInbox();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Messages',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
  IconButton(
    onPressed: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const NewMessageScreen(),
        ),
      ).then((_) {
        if (!mounted) return;

        setState(() {
          _loadInbox();
        });
      });
    },
    icon: const Icon(Icons.edit_square),
    tooltip: 'New message',
  ),
  IconButton(
    onPressed: () {
      setState(() {
        _loadInbox();
      });
    },
    icon: const Icon(Icons.refresh),
  ),
],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _inboxFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Unable to load conversations. Check your internet connection and try again.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final conversations = snapshot.data ?? [];

          if (conversations.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No conversations yet.\n'
                  'Visit a member profile and tap Message to start chatting.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            );
          }

          return StreamBuilder<Set<String>>(
  stream: _onlineUsers,
  initialData: _presenceService.currentOnlineUsers,
  builder: (context, presenceSnapshot) {
    final onlineUsers = presenceSnapshot.data ?? {};

    return ListView(
      padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Your conversations',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 15),
              ...conversations.map((conversation) {
                final avatarUrl =
                    conversation['avatar_url']?.toString();

                return ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 6),
                  leading: Stack(
  children: [
    CircleAvatar(
      backgroundColor: AppColors.emeraldDark,
      backgroundImage:
          avatarUrl != null && avatarUrl.isNotEmpty
              ? NetworkImage(avatarUrl)
              : null,
      child: avatarUrl == null || avatarUrl.isEmpty
          ? const Icon(
              Icons.person,
              color: Colors.white,
            )
          : null,
    ),
    if (onlineUsers.contains(
      conversation['other_user_id']?.toString(),
    ))
      Positioned(
        right: 0,
        bottom: 0,
        child: Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            color: Colors.green,
            shape: BoxShape.circle,
            border: Border.all(
              color: Theme.of(context).scaffoldBackgroundColor,
              width: 2,
            ),
          ),
        ),
      ),
  ],
),
                  title: Text(
                    conversation['name'].toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      conversation['last_message'].toString(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: AppColors.muted,
      ),
    ),
    if (conversation['show_online_status'] == true &&
        !onlineUsers.contains(
          conversation['other_user_id']?.toString(),
        ))
      Text(
        _formatLastSeen(
          conversation['last_seen_at']?.toString(),
        ),
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 11,
        ),
      ),
  ],
),
                  
trailing: Column(
  mainAxisAlignment: MainAxisAlignment.center,
  crossAxisAlignment: CrossAxisAlignment.end,
  children: [
    Text(
      _formatTime(
        conversation['created_at']?.toString(),
      ),
      style: const TextStyle(
        color: AppColors.muted,
        fontSize: 10,
      ),
    ),
    const SizedBox(height: 6),
    if ((conversation['unread_count'] as int? ?? 0) > 0)
      Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 7,
          vertical: 3,
        ),
        decoration: const BoxDecoration(
          color: AppColors.emeraldDark,
          shape: BoxShape.circle,
        ),
        child: Text(
          '${conversation['unread_count']}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
  ],
),
                  
                  onTap: () => _openConversation(conversation),
                );
              }),
            ],
          );
        },
       );
      },
     ),
    );
  }
  @override
void dispose() {
  _presenceSubscription.cancel();
  super.dispose();
}
}


// ============================================================
// NOTIFICATIONS
// ============================================================

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> notifications = [];
bool isLoading = true;
  RealtimeChannel? _notificationsChannel;

  @override
void initState() {
  super.initState();
  subscribeToNotifications();
  loadNotifications();
}
  @override
void dispose() {
  if (_notificationsChannel != null) {
    Supabase.instance.client.removeChannel(
      _notificationsChannel!,
    );
  }

  super.dispose();
}

  Future<void> loadNotifications() async {
  try {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) return;

    final data = await Supabase.instance.client
        .from('notifications')
        .select('''
          id,
          recipient_id,
          actor_id,
          type,
          post_id,
          created_at,
          read_at,
          profiles!notifications_actor_id_fkey(
            display_name,
            username,
            avatar_url
          )
        ''')
        .eq('recipient_id', user.id)
        .order('created_at', ascending: false);

    if (!mounted) return;

    setState(() {
      notifications = List<Map<String, dynamic>>.from(data);
      isLoading = false;
    });
  } catch (error) {
    debugPrint('Error loading notifications: $error');

    if (!mounted) return;

    setState(() {
      isLoading = false;
    });
  }
  }
  void subscribeToNotifications() {
  final user = Supabase.instance.client.auth.currentUser;

  if (user == null) return;

  _notificationsChannel = Supabase.instance.client
      .channel('notifications_${user.id}')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'notifications',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'recipient_id',
          value: user.id,
        ),
        callback: (payload) {
          if (!mounted) return;

          loadNotifications();
        },
      )
      .subscribe();
  }
  Future<void> clearAllNotifications() async {
  final user = Supabase.instance.client.auth.currentUser;

  if (user == null) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Clear all notifications?'),
      content: const Text(
        'This will permanently delete all your notifications. '
        'This action cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(dialogContext, false);
          },
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(dialogContext, true);
          },
          child: const Text(
            'Clear all',
            style: TextStyle(color: Colors.redAccent),
          ),
        ),
      ],
    ),
  );

  if (confirmed != true || !mounted) return;

  try {
    await Supabase.instance.client
        .from('notifications')
        .delete()
        .eq('recipient_id', user.id);

    if (!mounted) return;

    setState(() {
      notifications.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('All notifications cleared.'),
      ),
    );
  } catch (error) {
    debugPrint('Error clearing notifications: $error');

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not clear notifications.'),
      ),
    );
  }
  }

  
Future<PostItem?> loadNotificationPost(String postId) async {
  try {
    final item = await PostService().fetchPostById(postId);

    if (item == null) return null;

    final authorProfile =
        item['profiles'] as Map<String, dynamic>?;

    return PostItem(
      id: item['id'].toString(),
      authorId: item['author_id']?.toString(),
      avatarUrl: authorProfile?['avatar_url']?.toString(),
      author: authorProfile?['display_name'] ??
          authorProfile?['username'] ??
          'Member',
      role: 'Community Member',
      location: 'Kenya',
      category: item['category'] ?? 'General',
      content: item['content'] ?? '',
      mediaPath: item['media_url'],
      mediaType: item['media_type'] ?? 'none',
      time: item['created_at']?.toString() ?? 'Recently',
      likes: (item['likes'] as List? ?? [])
          .map((like) => like['user_id'].toString())
          .toList(),
      comments: (item['comments'] as List? ?? []).map((comment) {
        final profile =
            comment['profiles'] as Map<String, dynamic>?;

        return CommentItem(
          author: profile?['display_name'] ??
              profile?['username'] ??
              'Member',
          text: comment['content'] ?? '',
          time: comment['created_at']?.toString() ?? 'Recently',
        );
      }).toList(),
    );
  } catch (error) {
    debugPrint('Error loading notification post: $error');
    return null;
  }
}
  
  String formatNotificationTime(String? timestamp) {
  if (timestamp == null) return '';

  final date = DateTime.tryParse(timestamp);
  if (date == null) return '';

  final difference = DateTime.now().difference(date.toLocal());

  if (difference.inSeconds < 60) {
    return 'Just now';
  } else if (difference.inMinutes < 60) {
    final minutes = difference.inMinutes;
    return '$minutes ${minutes == 1 ? 'minute' : 'minutes'} ago';
  } else if (difference.inHours < 24) {
    final hours = difference.inHours;
    return '$hours ${hours == 1 ? 'hour' : 'hours'} ago';
  } else if (difference.inDays == 1) {
    return 'Yesterday';
  } else if (difference.inDays < 7) {
    return '${difference.inDays} days ago';
  }

  return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(
  title: const Text('Notifications'),
  actions: [
    if (notifications.isNotEmpty)
      TextButton(
        onPressed: clearAllNotifications,
        child: const Text(
          'Clear all',
          style: TextStyle(
            color: Colors.redAccent,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
  ],
),
      body: isLoading
    ? const Center(child: CircularProgressIndicator())
    : notifications.isEmpty
        ? const Center(
            child: Text('No notifications yet.'),
          )
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final item = notifications[index];

              final profile =
                  item['profiles'] as Map<String, dynamic>?;

              final name = profile?['display_name'] ??
                  profile?['username'] ??
                  'Someone';

              final avatarUrl = profile?['avatar_url'];

              final isUnread = item['read_at'] == null;

return Card(
  color: isUnread
      ? AppColors.emerald.withValues(alpha: 0.08)
      : null,
  child: ListTile(
  contentPadding: const EdgeInsets.all(12),
  onTap: () async {
  final notificationId = item['id']?.toString();
  final actorId = item['actor_id']?.toString();
  final user = Supabase.instance.client.auth.currentUser;

  // Mark notification as read.
  if (notificationId != null &&
      user != null &&
      item['read_at'] == null) {
    try {
      final readAt = DateTime.now().toUtc().toIso8601String();

      await Supabase.instance.client
          .from('notifications')
          .update({'read_at': readAt})
          .eq('id', notificationId)
          .eq('recipient_id', user.id);

      if (!mounted) return;

      setState(() {
        item['read_at'] = readAt;
      });
    } catch (error) {
      debugPrint('Error marking notification as read: $error');
    }
  }
    
final type = item['type']?.toString();
final postId = item['post_id']?.toString();

if (type == 'like' || type == 'comment') {
  if (postId == null || postId.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This post is no longer available.'),
      ),
    );
    return;
  }

  final notificationPost = await loadNotificationPost(postId);

  if (!mounted) return;

  if (notificationPost == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not load this post.'),
      ),
    );
    return;
  }

  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PostDetailScreen(
        post: notificationPost,
        onPostUpdated: (updated) {},
      ),
    ),
  );
} else {
  if (actorId == null || actorId.isEmpty) return;

  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PublicProfileScreen(
        userId: actorId,
      ),
    ),
  );
}
},
                  leading: CircleAvatar(
                    backgroundColor: AppColors.emerald
                        .withValues(alpha: 0.15),
                    backgroundImage:
                        avatarUrl != null &&
                                avatarUrl.toString().isNotEmpty
                            ? NetworkImage(avatarUrl.toString())
                            : null,
                    child: avatarUrl == null ||
                            avatarUrl.toString().isEmpty
                        ? const Icon(
                            Icons.person,
                            color: AppColors.emerald,
                          )
                        : null,
                  ),
                  title: Text(
  item['type'] == 'follow'
      ? '$name started following you'
      : item['type'] == 'like'
          ? '$name liked your post'
          : item['type'] == 'comment'
              ? '$name commented on your post'
              : '$name interacted with your post',
  style: const TextStyle(
    fontWeight: FontWeight.bold,
  ),
),
                    
                  subtitle: Text(
  formatNotificationTime(item['created_at']?.toString()),
  style: const TextStyle(
    color: AppColors.muted,
  ),
),
    trailing: IconButton(
  icon: const Icon(
    Icons.delete_outline,
    color: Colors.redAccent,
  ),
  tooltip: 'Delete notification',
  onPressed: () async {
    final notificationId = item['id']?.toString();
    final user = Supabase.instance.client.auth.currentUser;

    if (notificationId == null || user == null) return;

    try {
      await Supabase.instance.client
          .from('notifications')
          .delete()
          .eq('id', notificationId)
          .eq('recipient_id', user.id);

      if (!mounted) return;

      setState(() {
        notifications.removeWhere(
          (notification) =>
              notification['id'].toString() == notificationId,
        );
      });
    } catch (error) {
      debugPrint('Error deleting notification: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete notification.'),
        ),
      );
    }
  },
),
                ),
              );
            },
          ),
    );
  }
}

// ============================================================
// PROFILE SCREEN
// ============================================================

class ProfileScreen extends StatelessWidget {
  final UserProfile profile;
  final Future<void> Function(UserProfile) onProfileUpdated;
  final VoidCallback onLogout;

  const ProfileScreen({
    super.key,
    required this.profile,
    required this.onProfileUpdated,
    required this.onLogout,
  });

  
Future<void> changeProfilePicture(BuildContext context) async {
  try {
    final picker = ImagePicker();

    final image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null) return;

    final extension = image.path.split('.').last.toLowerCase();

    final contentType = extension == 'png'
        ? 'image/png'
        : extension == 'webp'
            ? 'image/webp'
            : 'image/jpeg';

    final imageUrl = await MediaStorageService().uploadFile(
      file: File(image.path),
      folder: 'avatars',
      contentType: contentType,
    );

    final updatedProfile = UserProfile(
      id: profile.id,
      name: profile.name,
      role: profile.role,
      location: profile.location,
      bio: profile.bio,
      avatarUrl: imageUrl,
    );

    await onProfileUpdated(updatedProfile);

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile picture updated successfully.'),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Profile picture upload failed: $error'),
      ),
    );
  }
}

  
Future<void> editProfile(BuildContext context) async {
  final nameController = TextEditingController(text: profile.name);
  final roleController = TextEditingController(text: profile.role);
  final locationController =
      TextEditingController(text: profile.location);
  final bioController = TextEditingController(text: profile.bio);

  final result = await showDialog<UserProfile>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Edit profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: roleController,
                decoration: const InputDecoration(
                  labelText: 'Profession or role',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: locationController,
                decoration: const InputDecoration(
                  labelText: 'Location',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bioController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'About you',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(
                dialogContext,
                UserProfile(
                      id: profile.id,
                      name: nameController.text.trim().isEmpty
                      ? profile.name
                      : nameController.text.trim(),
                  role: roleController.text.trim().isEmpty
                      ? profile.role
                      : roleController.text.trim(),
                  location: locationController.text.trim().isEmpty
                      ? profile.location
                      : locationController.text.trim(),
                  bio: bioController.text.trim().isEmpty
                      ? profile.bio
                      : bioController.text.trim(),
                  avatarUrl: profile.avatarUrl,
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      );
    },
  );

  nameController.dispose();
  roleController.dispose();
  locationController.dispose();
  bioController.dispose();

  if (result != null) {
    await onProfileUpdated(result);
  }
}
  Future<int> loadUnreadNotificationCount() async {
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;

  if (user == null) return 0;

  final data = await client
      .from('notifications')
      .select('id')
      .eq('recipient_id', user.id)
      .filter('read_at', 'is', null);

  return data.length;
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Profile',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
  IconButton(
    onPressed: () => editProfile(context),
    icon: const Icon(Icons.edit_outlined),
    tooltip: 'Edit profile',
  ),
  IconButton(
    onPressed: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const SettingsScreen(),
        ),
      );
    },
    icon: const Icon(Icons.settings_outlined),
    tooltip: 'Settings',
  ),
],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                
                
GestureDetector(
  onTap: () => changeProfilePicture(context),
  child: CircleAvatar(
    radius: 43,
    backgroundColor: AppColors.emeraldDark,
    backgroundImage: profile.avatarUrl != null &&
            profile.avatarUrl!.isNotEmpty
        ? NetworkImage(profile.avatarUrl!)
        : null,
    child: profile.avatarUrl == null ||
            profile.avatarUrl!.isEmpty
        ? const Icon(
            Icons.person,
            size: 46,
            color: Colors.white,
          )
        : null,
  ),
),
                
                const SizedBox(height: 14),
                Text(
                  profile.name,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  profile.role,
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      profile.location,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  profile.bio,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: () => editProfile(context),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit profile'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Account',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
            ),
          FutureBuilder<int>(
  future: loadUnreadNotificationCount(),
  builder: (context, snapshot) {
    return _profileOption(
      icon: Icons.notifications_outlined,
      title: 'Notifications',
      subtitle: 'Notification preferences',
      badgeCount: snapshot.data ?? 0,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const NotificationsScreen(),
          ),
        );
      },
    );
  },
),
          _profileOption(
            icon: Icons.lock_outline,
            title: 'Privacy and security',
            subtitle: 'Account protection settings',
            onTap: () {
              showMessage(
                context,
                'Privacy settings will be added in a future update.',
              );
            },
          ),
          _profileOption(
            icon: Icons.info_outline,
            title: 'About Safe Space',
            subtitle: 'Born in Kenya. Built for the world.',
            onTap: () {
              showAboutDialog(
                context: context,
                applicationName: 'Safe Space',
                applicationVersion: 'Prototype 1.0',
                applicationLegalese:
                    'A community platform prototype.',
              );
            },
          ),
          const SizedBox(height: 22),
          OutlinedButton.icon(
            onPressed: onLogout,
            icon: const Icon(
              Icons.logout,
              color: AppColors.danger,
            ),
            label: const Text(
              'Log out',
              style: TextStyle(color: AppColors.danger),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.all(14),
            ),
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text(
              'SAFE SPACE • PROTOTYPE',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    int? badgeCount,
  }) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppColors.emerald),
        title: Text(title),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
          ),
        ),
        trailing: Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    if (badgeCount != null && badgeCount > 0)
      Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
        decoration: const BoxDecoration(
          color: AppColors.emerald,
          shape: BoxShape.circle,
        ),
        child: Text(
          badgeCount > 99 ? '99+' : '$badgeCount',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    const SizedBox(width: 8),
    const Icon(
      Icons.chevron_right,
      color: AppColors.muted,
    ),
  ],
),
      ),
    );
  }
}

class PublicProfileScreen extends StatefulWidget {
  final String userId;

  const PublicProfileScreen({
    super.key,
    required this.userId,
  });

  @override
  State<PublicProfileScreen> createState() =>
      _PublicProfileScreenState();
}

class _PublicProfileScreenState
    extends State<PublicProfileScreen> {
  final FollowService _followService = FollowService();
  final PostService _postService = PostService();
  final BlockService _blockService = BlockService();

  UserProfile? profile;

  int followersCount = 0;
  int followingCount = 0;

  bool isFollowing = false;
  bool isLoading = true;
  bool isBusy = false;
  bool isOpeningChat = false;
  bool isBlocked = false;
  bool isBlocking = false;

  List<PostItem> userPosts = [];
  
  @override
void initState() {
  super.initState();
  loadPublicProfile();
}

Future<void> loadPublicProfile() async {
  try {
    final client = SupabaseService.client;

    final result = await client
        .from('profiles')
        .select('id, username, display_name, bio, avatar_url')
        .eq('id', widget.userId)
        .maybeSingle();

    if (result == null) {
      throw Exception('Profile not found.');
    }

    final loadedProfile = UserProfile(
      id: result['id']?.toString(),
      name: result['display_name'] ??
          result['username'] ??
          'Safe Space Member',
      role: 'Community Member',
      location: 'Kenya',
      bio: result['bio'] ?? '',
      avatarUrl: result['avatar_url'],
    );

    final results = await Future.wait([
  _followService.getFollowersCount(widget.userId),
  _followService.getFollowingCount(widget.userId),
  _followService.isFollowing(widget.userId),
  _blockService.isUserBlocked(
    blockedUserId: widget.userId,
  ),
]);

    if (!mounted) return;

    setState(() {
      profile = loadedProfile;
      followersCount = results[0] as int;
      followingCount = results[1] as int;
      isFollowing = results[2] as bool;
      isBlocked = results[3] as bool;
      isLoading = false;
    });
    await loadUserPosts();
  } catch (error) {
    if (!mounted) return;

    setState(() {
      isLoading = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Could not load profile: $error'),
      ),
    );
  }
}
  
Future<void> openChat() async {
  if (isOpeningChat) return;

  final currentUser = SupabaseService.client.auth.currentUser;

  if (currentUser == null) return;

  if (currentUser.id == widget.userId) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('You cannot message yourself.'),
      ),
    );
    return;
  }

  setState(() {
    isOpeningChat = true;
  });

  try {
    final conversationId =
        await MessageService().getOrCreateConversation(
      widget.userId,
    );

    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          conversationId: conversationId,
          otherUserName: profile?.name ?? 'Member',
        ),
      ),
    );
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Could not open conversation: $error'),
      ),
    );
  } finally {
    if (mounted) {
      setState(() {
        isOpeningChat = false;
      });
    }
  }
}
  
  Future<void> toggleFollow() async {
  if (isBusy) return;

  setState(() {
    isBusy = true;
  });

  try {
    if (isFollowing) {
      await _followService.unfollowUser(widget.userId);
    } else {
      await _followService.followUser(widget.userId);
    }

    final updatedCount =
        await _followService.getFollowersCount(widget.userId);

    if (!mounted) return;

    setState(() {
      isFollowing = !isFollowing;
      followersCount = updatedCount;
      isBusy = false;
    });
  } catch (error) {
    if (!mounted) return;

    setState(() {
      isBusy = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Follow action failed: $error'),
      ),
    );
  }
 }
  
Future<void> toggleBlock() async {
  if (isBlocking) return;

  final action = isBlocked ? 'Unblock' : 'Block';

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('$action this user?'),
      content: Text(
        isBlocked
            ? 'This user will be unblocked.'
            : 'Are you sure you want to block this user?',
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(dialogContext, false);
          },
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(dialogContext, true);
          },
          child: Text(action),
        ),
      ],
    ),
  );

  if (confirmed != true || !mounted) return;

  setState(() {
    isBlocking = true;
  });

  try {
    if (isBlocked) {
      await _blockService.unblockUser(
        blockedUserId: widget.userId,
      );
    } else {
      await _blockService.blockUser(
        blockedUserId: widget.userId,
      );
    }

    if (!mounted) return;

    setState(() {
      isBlocked = !isBlocked;
      isBlocking = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isBlocked
              ? 'User blocked successfully.'
              : 'User unblocked successfully.',
        ),
      ),
    );
  } catch (error) {
    if (!mounted) return;

    setState(() {
      isBlocking = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Block action failed: $error'),
      ),
    );
  }
}
  
  Future<void> loadUserPosts() async {
  try {
    final data = await _postService.fetchUserPosts(widget.userId);

    final loadedPosts = data.map((item) {
      final authorProfile =
          item['profiles'] as Map<String, dynamic>?;

      return PostItem(
        id: item['id'].toString(),
        authorId: item['author_id']?.toString(),
        author: authorProfile?['display_name'] ??
            authorProfile?['username'] ??
            'Member',
        role: 'Community Member',
        location: 'Kenya',
        category: item['category'] ?? 'General',
        content: item['content'] ?? '',
        mediaPath: item['media_url'],
        mediaType: item['media_type'] ?? 'none',
        time: item['created_at']?.toString() ?? 'Recently',
        likes: (item['likes'] as List? ?? [])
            .map((like) => like['user_id'].toString())
            .toList(),
        comments: (item['comments'] as List? ?? []).map((comment) {
          final commentProfile =
              comment['profiles'] as Map<String, dynamic>?;

          return CommentItem(
            author: commentProfile?['display_name'] ??
                commentProfile?['username'] ??
                'Member',
            text: comment['content'] ?? '',
            time: comment['created_at']?.toString() ?? 'Recently',
          );
        }).toList(),
      );
    }).toList();

    if (!mounted) return;

    setState(() {
      userPosts = loadedPosts;
    });
  } catch (error) {
    debugPrint('Error loading user posts: $error');
  }
  }
  @override
Widget build(BuildContext context) {
  if (isLoading) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

  if (profile == null) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: const Center(
        child: Text('Profile could not be loaded.'),
      ),
    );
  }

  return Scaffold(
    appBar: AppBar(
      title: Text(profile!.name),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: CircleAvatar(
            radius: 45,
            backgroundColor: AppColors.emeraldDark,
            backgroundImage: profile!.avatarUrl != null
                ? NetworkImage(profile!.avatarUrl!)
                : null,
            child: profile!.avatarUrl == null
                ? const Icon(
                    Icons.person,
                    size: 45,
                    color: Colors.white,
                  )
                : null,
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            profile!.name,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            profile!.bio,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _profileStat('Posts', userPosts.length),
            _profileStat('Followers', followersCount),
            _profileStat('Following', followingCount),
          ],
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: isBusy ? null : toggleFollow,
            child: Text(
              isBusy
                  ? 'Please wait...'
                  : isFollowing
                      ? 'Following'
                      : 'Follow',
            ),
          ),
        ),
        
const SizedBox(height: 10),

SizedBox(
  width: double.infinity,
  child: OutlinedButton.icon(
    onPressed: isOpeningChat ? null : openChat,
    icon: const Icon(Icons.message_outlined),
    label: Text(
      isOpeningChat ? 'Opening chat...' : 'Message',
    ),
  ),
),
        
const SizedBox(height: 10),

SizedBox(
  width: double.infinity,
  child: OutlinedButton.icon(
    onPressed: isBlocking ? null : toggleBlock,
    icon: Icon(
      isBlocked ? Icons.lock_open : Icons.block,
    ),
    label: Text(
      isBlocking
          ? 'Please wait...'
          : isBlocked
              ? 'Unblock user'
              : 'Block user',
    ),
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.redAccent,
    ),
  ),
),
        
        
        const SizedBox(height: 20),
        const Text(
          'Posts',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (userPosts.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('No posts yet.'),
            ),
          ),
        ...userPosts.map(
          (post) => Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.content,
                    style: const TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${post.likes.length} likes • ${post.comments.length} comments',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
  Widget _profileStat(String label, int count) {
  return Column(
    children: [
      Text(
        count.toString(),
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      Text(
        label,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 12,
        ),
      ),
    ],
  );
  }
}
// ============================================================
// SHARED HELPER
// ============================================================

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message)),
    );
}


                
                
      
                      
        

              
