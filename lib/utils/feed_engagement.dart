/// Beğeni ve yeniden paylaşım için gönderi başına tek uçuş.
///
/// İkinci dokunuş, ilki bitene kadar yok sayılır. Sayaç bu yüzden bir kez değişir.
class FeedEngagementGuard {
  final Set<String> _inFlight = <String>{};

  bool tryBegin(String postId) {
    if (postId.isEmpty) return false;
    return _inFlight.add(postId);
  }

  void end(String postId) {
    _inFlight.remove(postId);
  }

  bool isInFlight(String postId) => _inFlight.contains(postId);
}

int feedCount(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

Map<String, dynamic> cloneFeedPost(Map<String, dynamic> post) {
  final Map<String, dynamic> clone = Map<String, dynamic>.from(post);
  final dynamic payload = post['payload'];
  if (payload is Map) {
    clone['payload'] = Map<String, dynamic>.from(payload);
  }
  return clone;
}

/// [action] `like` veya `repost`. Girdiği haritayı değiştirmez.
Map<String, dynamic> toggleFeedEngagement(
  Map<String, dynamic> post,
  String action,
) {
  final Map<String, dynamic> next = cloneFeedPost(post);
  final dynamic rawPayload = next['payload'];
  final Map<String, dynamic> payload = rawPayload is Map
      ? Map<String, dynamic>.from(rawPayload)
      : <String, dynamic>{};
  next['payload'] = payload;

  if (action == 'like') {
    final bool liked = payload['userLiked'] == true;
    final int likes = feedCount(payload['likes']);
    if (liked) {
      payload['likes'] = likes > 0 ? likes - 1 : 0;
      payload['userLiked'] = false;
    } else {
      payload['likes'] = likes + 1;
      payload['userLiked'] = true;
    }
    return next;
  }

  final bool retweeted = payload['userRetweeted'] == true;
  final int retweets = feedCount(payload['retweets']);
  if (retweeted) {
    payload['retweets'] = retweets > 0 ? retweets - 1 : 0;
    payload['userRetweeted'] = false;
  } else {
    payload['retweets'] = retweets + 1;
    payload['userRetweeted'] = true;
  }
  return next;
}

/// Uçuştaki ikinci dokunuş null döner; sayaç uygulanmaz.
class FeedEngagement {
  FeedEngagement({FeedEngagementGuard? guard})
      : guard = guard ?? FeedEngagementGuard();

  final FeedEngagementGuard guard;

  Map<String, dynamic>? beginToggle(Map<String, dynamic> post, String action) {
    final String postId = post['id']?.toString() ?? '';
    if (!guard.tryBegin(postId)) return null;
    return toggleFeedEngagement(post, action);
  }

  void end(String postId) => guard.end(postId);
}
