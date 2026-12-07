// Trends & Challenges (owner, 2 Dec 2026). Mirrors the backend's
// Api\V1\ChallengeController payload. `me` is the signed-in member's own
// progress (private); `counters` are community totals only.
int _i(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);

class ChallengeWindow {
  final String type;
  final String? start;
  final String? end;
  final String? labelUr;
  final bool openNow;

  const ChallengeWindow({required this.type, this.start, this.end, this.labelUr, required this.openNow});

  factory ChallengeWindow.fromJson(Map<String, dynamic> j) => ChallengeWindow(
        type: j['type']?.toString() ?? 'any',
        start: j['start']?.toString(),
        end: j['end']?.toString(),
        labelUr: j['label_ur']?.toString(),
        openNow: j['open_now'] == true,
      );
}

// One day of the challenge by its real date: done, missed, today, today_done.
class ChallengeDay {
  final String date;
  final String state;
  const ChallengeDay(this.date, this.state);
}

class ChallengeMe {
  // Each day from joining to today (detail screen only; empty in lists).
  final List<ChallengeDay> calendar;
  final bool joined;
  final int daysDone;
  final int currentStreak;
  final int bestStreak;
  final bool checkedInToday;
  final bool completed;

  const ChallengeMe({
    this.calendar = const [],
    required this.joined,
    required this.daysDone,
    required this.currentStreak,
    required this.bestStreak,
    required this.checkedInToday,
    required this.completed,
  });

  factory ChallengeMe.fromJson(Map<String, dynamic> j) => ChallengeMe(
        joined: j['joined'] == true,
        daysDone: _i(j['days_done']),
        currentStreak: _i(j['current_streak']),
        bestStreak: _i(j['best_streak']),
        checkedInToday: j['checked_in_today'] == true,
        completed: j['completed'] == true,
        calendar: j['calendar'] is List
            ? (j['calendar'] as List).map((e) => ChallengeDay('${(e as Map)['date']}', '${e['state']}')).toList()
            : const [],
      );
}

class Challenge {
  final int id;
  final String slug;
  final String title;
  final String? coverUrl;
  final int targetDays;
  final bool isWorship;
  final String checkinLabel;
  final ChallengeWindow window;
  final int joinedCount;
  final int todayCount;
  final String shareUrl;
  final ChallengeMe me;
  final String? description;
  final String? whyText;
  final String? whyRef;
  final String? shareText;
  // Owner (5 Dec 2026): rules in both languages, WhatsApp group, follow icons.
  final List<String> rulesUr;
  final List<String> rulesEn;
  final String? whatsappGroupUrl;
  final Map<String, String> social;

  const Challenge({
    required this.id,
    required this.slug,
    required this.title,
    this.coverUrl,
    required this.targetDays,
    required this.isWorship,
    required this.checkinLabel,
    required this.window,
    required this.joinedCount,
    required this.todayCount,
    required this.shareUrl,
    required this.me,
    this.description,
    this.whyText,
    this.whyRef,
    this.shareText,
    this.rulesUr = const [],
    this.rulesEn = const [],
    this.whatsappGroupUrl,
    this.social = const {},
  });

  factory Challenge.fromJson(Map<String, dynamic> j) {
    final counters = Map<String, dynamic>.from((j['counters'] ?? {}) as Map);
    return Challenge(
      id: _i(j['id']),
      slug: j['slug'].toString(),
      title: j['title']?.toString() ?? '',
      coverUrl: j['cover_url']?.toString(),
      targetDays: _i(j['target_days']),
      isWorship: j['is_worship'] == true,
      checkinLabel: j['checkin_label']?.toString() ?? '',
      window: ChallengeWindow.fromJson(Map<String, dynamic>.from((j['window'] ?? {}) as Map)),
      joinedCount: _i(counters['joined']),
      todayCount: _i(counters['today']),
      shareUrl: j['share_url']?.toString() ?? '',
      me: ChallengeMe.fromJson(Map<String, dynamic>.from((j['me'] ?? {}) as Map)),
      description: j['description']?.toString(),
      whyText: j['why_text']?.toString(),
      whyRef: j['why_ref']?.toString(),
      shareText: j['share_text']?.toString(),
      rulesUr: _strings(j['rules_ur']),
      rulesEn: _strings(j['rules_en']),
      whatsappGroupUrl: (j['whatsapp_group_url']?.toString() ?? '').isEmpty ? null : j['whatsapp_group_url'].toString(),
      social: j['social'] is Map
          ? Map<String, dynamic>.from(j['social'] as Map).map((k, v) => MapEntry(k, v.toString()))
          : const {},
    );
  }
}

List<String> _strings(dynamic v) => v is List ? v.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList() : const [];
