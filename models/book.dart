class Book {
  final String stringId;
  final String title;
  final String author;
  final String? coverUrl;
  final String? description;
  final double? rating;
  final List<String> genres;
  final String? url;

  // Atributele din datingProfile (și fallback la nivel principal, dacă e cazul)
  final String? tagline;
  final String? bio;
  final String? vibe;
  final String? relationshipType;
  final String? loveLanguage;
  final List<String> greenFlags;
  final List<String> redFlags;
  final String? icebreaker;

  bool isMatched; // Starea de match direct în memorie

  Book({
    required this.stringId,
    required this.title,
    required this.author,
    this.coverUrl,
    this.description,
    this.rating,
    required this.genres,
    this.url,
    this.tagline,
    this.bio,
    this.vibe,
    this.relationshipType,
    this.loveLanguage,
    required this.greenFlags,
    required this.redFlags,
    this.icebreaker,
    this.isMatched = false,
  });

  static String? _parseTrimmedString(dynamic value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static List<String> _parseStringList(dynamic value) {
    if (value is! List) return const [];
    return value
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }

  factory Book.fromJson(Map<String, dynamic> json) {
    final rawDating = json['datingProfile'] ?? json['dating_profile'];
    final datingProfile = rawDating is Map<String, dynamic>
        ? rawDating
        : rawDating is Map
        ? Map<String, dynamic>.from(rawDating)
        : <String, dynamic>{};

    final description = _parseTrimmedString(json['description']);

    return Book(
      stringId: _parseTrimmedString(json['stringId'] ?? json['id']) ?? '',
      title: _parseTrimmedString(json['title']) ?? '',
      author: _parseTrimmedString(json['author']) ?? '',
      coverUrl: _parseTrimmedString(json['coverUrl'] ?? json['cover_url']),
      description: description,
      rating: _parseDouble(json['rating']),
      genres: _parseStringList(json['genres']),
      url: _parseTrimmedString(json['url']) ?? '',
      tagline: _parseTrimmedString(datingProfile['tagline'] ?? json['tagline']),
      bio: _parseTrimmedString(datingProfile['bio'] ?? json['bio']) ?? description,
      vibe: _parseTrimmedString(datingProfile['vibe'] ?? json['vibe']),
      relationshipType: _parseTrimmedString(
        datingProfile['relationshipType'] ?? json['relationship_type'] ?? json['relationshipType'],
      ),
      loveLanguage: _parseTrimmedString(
        datingProfile['loveLanguage'] ?? json['love_language'] ?? json['loveLanguage'],
      ),
      greenFlags: _parseStringList(
        datingProfile['greenFlags'] ??
            datingProfile['green_flags'] ??
            json['greenFlags'] ??
            json['green_flags'],
      ),
      redFlags: _parseStringList(
        datingProfile['redFlags'] ??
            datingProfile['red_flags'] ??
            json['redFlags'] ??
            json['red_flags'],
      ),
      icebreaker: _parseTrimmedString(
        datingProfile['icebreaker'] ?? json['ice_breaker'] ?? json['icebreaker'],
      ),
      isMatched: (json['isMatched'] ?? json['is_matched']) == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'stringId': stringId,
    'title': title,
    'author': author,
    'coverUrl': coverUrl,
    'description': description,
    'rating': rating,
    'genres': genres,
    'url': url,
    'datingProfile': {
      'tagline': tagline,
      'bio': bio,
      'vibe': vibe,
      'relationshipType': relationshipType,
      'loveLanguage': loveLanguage,
      'greenFlags': greenFlags,
      'redFlags': redFlags,
      'icebreaker': icebreaker,
    },
    'isMatched': isMatched,
  };

  Book copyWith({
    String? stringId,
    String? title,
    String? author,
    String? coverUrl,
    String? description,
    double? rating,
    List<String>? genres,
    String? url,
    String? tagline,
    String? bio,
    String? vibe,
    String? relationshipType,
    String? loveLanguage,
    List<String>? greenFlags,
    List<String>? redFlags,
    String? icebreaker,
    bool? isMatched,
  }) {
    return Book(
      stringId: stringId ?? this.stringId,
      title: title ?? this.title,
      author: author ?? this.author,
      coverUrl: coverUrl ?? this.coverUrl,
      description: description ?? this.description,
      rating: rating ?? this.rating,
      genres: genres ?? List<String>.from(this.genres),
      url: url ?? this.url,
      tagline: tagline ?? this.tagline,
      bio: bio ?? this.bio,
      vibe: vibe ?? this.vibe,
      relationshipType: relationshipType ?? this.relationshipType,
      loveLanguage: loveLanguage ?? this.loveLanguage,
      greenFlags: greenFlags ?? List<String>.from(this.greenFlags),
      redFlags: redFlags ?? List<String>.from(this.redFlags),
      icebreaker: icebreaker ?? this.icebreaker,
      isMatched: isMatched ?? this.isMatched,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is Book && runtimeType == other.runtimeType && stringId == other.stringId;

  @override
  int get hashCode => stringId.hashCode;
}