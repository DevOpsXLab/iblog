import '../../../shared/http/page.dart';

class Post {
  const Post({
    required this.id,
    required this.title,
    this.subtitle = '',
    required this.slug,
    this.status = 'published',
    this.body = '',
    this.readingTime = 1,
    this.publishedAt,
    this.publishAt,
    this.author = '',
    this.userId = 0,
    this.publicationId = 0,
    this.coverUrl = '',
    this.tags = const [],
    this.claps = 0,
    this.myClaps = 0,
    this.commentsCount = 0,
    this.views = 0,
    this.bookmarked = false,
    this.createdAt = '',
    this.updatedAt = '',
  });

  factory Post.fromJson(Map<String, dynamic> j) => Post(
        id: asInt(j['id']),
        title: asStr(j['title']),
        subtitle: asStr(j['subtitle']),
        slug: asStr(j['slug']),
        status: asStr(j['status'], 'published'),
        body: asStr(j['body']),
        readingTime: j['reading_time'] == null ? 1 : asInt(j['reading_time']),
        publishedAt: asStrOrNull(j['published_at']),
        publishAt: asStrOrNull(j['publish_at']),
        author: asStr(j['author']),
        userId: asInt(j['user_id']),
        publicationId: asInt(j['publication_id']),
        coverUrl: asStr(j['cover_url']),
        tags: asStrings(j['tags']),
        claps: asInt(j['claps']),
        myClaps: asInt(j['my_claps']),
        commentsCount: asInt(j['comments_count']),
        views: asInt(j['views']),
        bookmarked: asBool(j['bookmarked']),
        createdAt: asStr(j['created_at']),
        updatedAt: asStr(j['updated_at']),
      );

  final int id;
  final String title, subtitle, slug, status, body;
  final int readingTime;
  final String? publishedAt, publishAt;
  final String author;
  final int userId, publicationId;
  final String coverUrl;
  final List<String> tags;
  final int claps, myClaps, commentsCount, views;
  final bool bookmarked;
  final String createdAt, updatedAt;

  Post copyWith({int? claps, int? myClaps, bool? bookmarked, int? commentsCount}) => Post(
        id: id,
        title: title,
        subtitle: subtitle,
        slug: slug,
        status: status,
        body: body,
        readingTime: readingTime,
        publishedAt: publishedAt,
        publishAt: publishAt,
        author: author,
        userId: userId,
        publicationId: publicationId,
        coverUrl: coverUrl,
        tags: tags,
        claps: claps ?? this.claps,
        myClaps: myClaps ?? this.myClaps,
        commentsCount: commentsCount ?? this.commentsCount,
        views: views,
        bookmarked: bookmarked ?? this.bookmarked,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  /// "/@author/slug"; anonymous posts fall back to /p/slug.
  String get path => author.isNotEmpty ? '/@$author/$slug' : '/p/$slug';
}

class Profile {
  const Profile({
    required this.id,
    required this.username,
    this.displayName = '',
    this.bio = '',
    this.avatarUrl = '',
    this.createdAt = '',
    this.posts = 0,
    this.followers = 0,
    this.following = 0,
    this.isFollowing = false,
    this.isSubscribed = false,
    this.pinnedPostId = 0,
  });

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: asInt(j['id']),
        username: asStr(j['username']),
        displayName: asStr(j['display_name']),
        bio: asStr(j['bio']),
        avatarUrl: asStr(j['avatar_url']),
        createdAt: asStr(j['created_at']),
        posts: asInt(j['posts']),
        followers: asInt(j['followers']),
        following: asInt(j['following']),
        isFollowing: asBool(j['is_following']),
        isSubscribed: asBool(j['is_subscribed']),
        pinnedPostId: asInt(j['pinned_post_id']),
      );

  final int id;
  final String username, displayName, bio, avatarUrl, createdAt;
  final int posts, followers, following;
  final bool isFollowing, isSubscribed;
  final int pinnedPostId;

  String get name => displayName.trim().isEmpty ? username : displayName.trim();
}

/// Minimal user row: suggestions, followers, blocks, mutes, members.
class UserSummary {
  const UserSummary({required this.id, required this.username, this.displayName = '', this.avatarUrl = '', this.followers = 0});

  factory UserSummary.fromJson(Map<String, dynamic> j) => UserSummary(
        id: asInt(j['id'] ?? j['user_id']),
        username: asStr(j['username']),
        displayName: asStr(j['display_name']),
        avatarUrl: asStr(j['avatar_url']),
        followers: asInt(j['followers']),
      );

  final int id;
  final String username, displayName, avatarUrl;
  final int followers;

  String get name => displayName.trim().isEmpty ? username : displayName.trim();
}

class Tag {
  const Tag(this.name, [this.count = 0]);
  factory Tag.fromJson(Map<String, dynamic> j) => Tag(asStr(j['name']), asInt(j['count']));
  final String name;
  final int count;
}

/// Which list a feed shows.
sealed class FeedSource {
  const FeedSource();
  (String, Map<String, Object?>) get endpoint;
}

class LatestFeed extends FeedSource {
  const LatestFeed();
  @override
  (String, Map<String, Object?>) get endpoint => ('/posts', {});
}

class ForYouFeed extends FeedSource {
  const ForYouFeed();
  @override
  (String, Map<String, Object?>) get endpoint => ('/me/for-you', {});
}

class FollowingFeed extends FeedSource {
  const FollowingFeed();
  @override
  (String, Map<String, Object?>) get endpoint => ('/me/feed', {});
}

class TagFeed extends FeedSource {
  const TagFeed(this.tag);
  final String tag;
  @override
  (String, Map<String, Object?>) get endpoint => ('/posts', {'tag': tag});
}

class SearchFeed extends FeedSource {
  const SearchFeed(this.q);
  final String q;
  @override
  (String, Map<String, Object?>) get endpoint => ('/posts', {'q': q});
}

class UserFeed extends FeedSource {
  const UserFeed(this.username);
  final String username;
  @override
  (String, Map<String, Object?>) get endpoint => ('/users/${Uri.encodeComponent(username)}/posts', {});
}

class BookmarksFeed extends FeedSource {
  const BookmarksFeed();
  @override
  (String, Map<String, Object?>) get endpoint => ('/me/bookmarks', {});
}

class PublicationFeed extends FeedSource {
  const PublicationFeed(this.slug);
  final String slug;
  @override
  (String, Map<String, Object?>) get endpoint => ('/publications/${Uri.encodeComponent(slug)}/posts', {});
}

class ListFeed extends FeedSource {
  const ListFeed(this.slug);
  final String slug;
  @override
  (String, Map<String, Object?>) get endpoint => ('/lists/${Uri.encodeComponent(slug)}/posts', {});
}

class MineFeed extends FeedSource {
  const MineFeed(this.status);

  /// published | draft | scheduled
  final String status;
  @override
  (String, Map<String, Object?>) get endpoint => ('/me/posts', {'status': status});
}
