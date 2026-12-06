// «سلامتی کا سفر» (owner, 2 Dec 2026). Mirrors GET /api/v1/journey.
int _i(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);
int? _ni(dynamic v) => v == null ? null : _i(v);

class JourneyLevel {
  final int number;
  final String nameUr;
  final int min;
  final int? nextNumber;
  final String? nextNameUr;
  final int? nextMin;
  final int toNext;
  const JourneyLevel({required this.number, required this.nameUr, required this.min, this.nextNumber, this.nextNameUr, this.nextMin, required this.toNext});

  factory JourneyLevel.fromJson(Map<String, dynamic> j) => JourneyLevel(
        number: _i(j['number']),
        nameUr: j['name_ur']?.toString() ?? '',
        min: _i(j['min']),
        nextNumber: _ni(j['next_number']),
        nextNameUr: j['next_name_ur']?.toString(),
        nextMin: _ni(j['next_min']),
        toNext: _i(j['to_next']),
      );
}

class JourneyModule {
  final String key;
  final String labelUr;
  final bool joined;
  final bool verified;
  final String? route;
  const JourneyModule({required this.key, required this.labelUr, required this.joined, required this.verified, this.route});
  factory JourneyModule.fromJson(Map<String, dynamic> j) => JourneyModule(
        key: j['key'].toString(),
        labelUr: j['label_ur']?.toString() ?? '',
        joined: j['joined'] == true,
        verified: j['verified'] == true,
        route: j['route']?.toString(),
      );
}

class JourneyBadge {
  final String code;
  final String titleUr;
  final bool earned;
  final int progress;
  final int target;
  final bool private;
  const JourneyBadge({required this.code, required this.titleUr, required this.earned, required this.progress, required this.target, required this.private});
  factory JourneyBadge.fromJson(Map<String, dynamic> j) => JourneyBadge(
        code: j['code'].toString(),
        titleUr: j['title_ur']?.toString() ?? '',
        earned: j['earned'] == true,
        progress: _i(j['progress']),
        target: _i(j['target']),
        private: j['private'] == true,
      );
}

class JourneyStarPart {
  final String labelUr;
  final int count;
  final int stars;
  const JourneyStarPart({required this.labelUr, required this.count, required this.stars});
  factory JourneyStarPart.fromJson(Map<String, dynamic> j) =>
      JourneyStarPart(labelUr: j['label_ur']?.toString() ?? '', count: _i(j['count']), stars: _i(j['stars']));
}

// Today's tasks (levels plan, part 2, owner 5 Dec 2026). Mirrors journey.daily.
class DailyTask {
  final String key;
  final String label;
  final int stars;
  final bool done;
  final String? route;
  const DailyTask({required this.key, required this.label, required this.stars, required this.done, this.route});
  factory DailyTask.fromJson(Map<String, dynamic> j) => DailyTask(
        key: j['key'].toString(),
        label: j['label_ur']?.toString() ?? '',
        stars: _i(j['stars']),
        done: j['done'] == true,
        route: j['route']?.toString(),
      );
}

class DailyContentItem {
  final String type;
  final String? arabic;
  final String translation;
  final String? reference;
  const DailyContentItem({required this.type, this.arabic, required this.translation, this.reference});
}

class JourneyDaily {
  final List<DailyTask> tasks;
  final int doneCount;
  final bool allDone;
  final int bonus;
  final int starsToday;
  final int cap;
  final int streak;
  final DailyContentItem? content;
  const JourneyDaily({required this.tasks, required this.doneCount, required this.allDone, required this.bonus, required this.starsToday, required this.cap, required this.streak, this.content});

  bool get readDone => tasks.any((t) => t.key == 'read' && t.done);

  factory JourneyDaily.fromJson(Map<String, dynamic> j) {
    final c = j['content'] is Map ? Map<String, dynamic>.from(j['content'] as Map) : null;
    return JourneyDaily(
      tasks: ((j['tasks'] ?? []) as List).map((e) => DailyTask.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      doneCount: _i(j['done_count']),
      allDone: j['all_done'] == true,
      bonus: _i(j['bonus']),
      starsToday: _i(j['stars_today']),
      cap: _i(j['cap']),
      streak: _i(j['streak']),
      content: c == null
          ? null
          : DailyContentItem(type: c['type']?.toString() ?? 'ayah', arabic: c['arabic_text']?.toString(), translation: c['translation']?.toString() ?? '', reference: c['reference']?.toString()),
    );
  }
}

// One of the 10 ranks, for the achievement path (owner, 6 Dec 2026).
class JourneyTier {
  final int number;
  final String color;
  final String nameUr;
  final String nameEn;
  final int from;
  final int to;
  final int minStars;
  final bool reached;
  final bool complete;
  const JourneyTier({required this.number, required this.color, required this.nameUr, required this.nameEn, required this.from, required this.to, required this.minStars, required this.reached, required this.complete});

  factory JourneyTier.fromJson(Map<String, dynamic> j) => JourneyTier(
        number: _i(j['number']),
        color: j['color']?.toString() ?? '#10b981',
        nameUr: j['name_ur']?.toString() ?? '',
        nameEn: j['name_en']?.toString() ?? '',
        from: _i(j['from']),
        to: _i(j['to']),
        minStars: _i(j['min_stars']),
        reached: j['reached'] == true,
        complete: j['complete'] == true,
      );
}

// The member's invite link (levels plan, referral stars).
class JourneyReferral {
  final String code;
  final String link;
  final int friends;
  final int opens;
  const JourneyReferral({required this.code, required this.link, required this.friends, required this.opens});

  factory JourneyReferral.fromJson(Map<String, dynamic> j) => JourneyReferral(
        code: j['code']?.toString() ?? '',
        link: j['link']?.toString() ?? '',
        friends: _i(j['friends']),
        opens: _i(j['opens']),
      );
}

class Journey {
  final int stars;
  final JourneyLevel level;
  final int memberDays;
  final int attendanceStreak;
  final int badgesEarned;
  final List<JourneyStarPart> breakdown;
  final List<JourneyModule> modules;
  final List<JourneyBadge> badges;
  final String noteUr;
  final JourneyDaily? daily;
  final JourneyReferral? referral;
  final List<JourneyTier> tiers;

  const Journey({
    required this.stars,
    required this.level,
    required this.memberDays,
    required this.attendanceStreak,
    required this.badgesEarned,
    required this.breakdown,
    required this.modules,
    required this.badges,
    required this.noteUr,
    this.daily,
    this.referral,
    this.tiers = const [],
  });

  double get progressToNext {
    final next = level.nextMin;
    if (next == null) return 1;
    final span = next - level.min;
    return span <= 0 ? 1 : ((stars - level.min) / span).clamp(0.0, 1.0);
  }

  factory Journey.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> l(String k) => ((j[k] ?? []) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final att = Map<String, dynamic>.from((j['attendance'] ?? {}) as Map);
    return Journey(
      stars: _i(j['stars']),
      level: JourneyLevel.fromJson(Map<String, dynamic>.from(j['level'] as Map)),
      memberDays: _i(j['member_days']),
      attendanceStreak: _i(att['streak']),
      badgesEarned: _i(j['badges_earned']),
      breakdown: l('stars_breakdown').map(JourneyStarPart.fromJson).toList(),
      modules: l('modules').map(JourneyModule.fromJson).toList(),
      badges: l('badges').map(JourneyBadge.fromJson).toList(),
      noteUr: j['note_ur']?.toString() ?? '',
      daily: j['daily'] is Map ? JourneyDaily.fromJson(Map<String, dynamic>.from(j['daily'] as Map)) : null,
      referral: j['referral'] is Map ? JourneyReferral.fromJson(Map<String, dynamic>.from(j['referral'] as Map)) : null,
      tiers: l('tiers').map(JourneyTier.fromJson).toList(),
    );
  }
}
