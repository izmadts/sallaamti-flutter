import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/language_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/otp_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/update_required_screen.dart';
import '../../features/nikah/presentation/nikah_verification_info_screen.dart';
import '../config/play_payments.dart';
import '../update/app_version_checker.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/auth/state/auth_controller.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/members/presentation/member_profile_screen.dart';
import '../../features/journey/presentation/daily_content_screen.dart';
import '../../features/members/presentation/privacy_settings_screen.dart';
import '../../features/faq/presentation/faq_screen.dart';
import '../../features/nikah/presentation/nikah_blocked_screen.dart';
import '../../features/nikah/presentation/nikah_browse_screen.dart';
import '../../features/nikah/presentation/nikah_counselor_chat_screen.dart';
import '../../features/nikah/data/nikah_hire_repository.dart';
import '../../features/nikah/presentation/nikah_counselor_picker_screen.dart';
import '../../features/nikah/presentation/nikah_hire_package_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/presentation/change_password_screen.dart';
import '../../features/family/presentation/family_screen.dart';
import '../../features/nikah/presentation/nikah_home_screen.dart';
import '../../features/nikah/presentation/nikah_interests_screen.dart';
import '../../features/nikah/presentation/nikah_matchmaking_screen.dart';
import '../../features/nikah/presentation/nikah_messages_screen.dart';
import '../../features/nikah/presentation/nikah_payment_screen.dart';
import '../../features/nikah/presentation/nikah_profile_detail_screen.dart';
import '../../features/nikah/presentation/nikah_saved_screen.dart';
import '../../features/nikah/presentation/who_viewed_me_screen.dart';
import '../../features/nikah/presentation/wizard/nikah_review_screen.dart';
import '../../features/nikah/presentation/wizard/nikah_step1_screen.dart';
import '../../features/nikah/presentation/wizard/nikah_step2_screen.dart';
import '../../features/nikah/presentation/wizard/nikah_step3_screen.dart';
import '../../features/nikah/presentation/wizard/nikah_step4_screen.dart';
import '../../features/nikah/presentation/wizard/nikah_step5_screen.dart';
import '../../features/community/data/community_repository.dart';
import '../../features/community/presentation/community_hub_screen.dart';
import '../../features/community/presentation/post_compose_screen.dart';
import '../../features/community/presentation/blog_article_detail_screen.dart';
import '../../features/community/presentation/post_detail_screen.dart';
import '../../features/community/presentation/posts_screen.dart';
import '../../features/community/presentation/testimonial_compose_screen.dart';
import '../../features/community/presentation/testimonials_screen.dart';
import '../../features/counseling/presentation/counseling_booking_detail_screen.dart';
import '../../features/counseling/presentation/counseling_bookings_screen.dart';
import '../../features/counseling/presentation/counseling_screen.dart';
import '../../features/donation/presentation/donation_screen.dart';
import '../../features/learning/presentation/learning_certificates_screen.dart';
import '../../features/learning/presentation/learning_course_detail_screen.dart';
import '../../features/learning/presentation/learning_courses_screen.dart';
import '../../features/learning/presentation/learning_lesson_screen.dart';
import '../../features/learning/presentation/learning_my_courses_screen.dart';
import '../../features/learning/presentation/learning_quiz_screen.dart';
import '../../features/library/domain/library_item.dart';
import '../../features/library/presentation/library_detail_screen.dart';
import '../../features/library/presentation/library_reader_screen.dart';
import '../../features/library/presentation/library_screen.dart';
import '../../features/challenges/presentation/challenges_screen.dart';
import '../../features/challenges/presentation/challenge_detail_screen.dart';
import '../../features/journey/presentation/journey_screen.dart';
import '../../features/qa/presentation/qa_screen.dart';
import '../../features/support/presentation/support_chat_screen.dart';
import '../../features/quran_live/presentation/quran_hub_screen.dart';
import '../../features/quran_live/presentation/quran_live_admission_screen.dart';
import '../../features/quran_live/presentation/quran_live_course_detail_screen.dart';
import '../../features/quran_live/presentation/quran_live_courses_screen.dart';
import '../../features/quran_live/presentation/quran_live_my_class_screen.dart';
import '../../features/quran_live/presentation/quran_live_my_progress_screen.dart';
import '../../features/quran_live/presentation/quran_live_subscribe_screen.dart';
import '../../features/volunteer/presentation/volunteer_screen.dart';
import '../../features/wall/presentation/wall_item_screen.dart';
import '../../features/wall/presentation/wall_screen.dart';
import '../../shared/modules.dart';
import '../state/locale_controller.dart';
import '../state/navigation_state.dart';

// A tiny ChangeNotifier bridge so GoRouter's redirect re-evaluates whenever
// auth or locale state changes, without recreating the router (which would
// lose the navigation stack) on every rebuild.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(authControllerProvider, (_, _) => notifyListeners());
    ref.listen(localeControllerProvider, (_, _) => notifyListeners());
  }
}

// AppBottomNav lives in the outer Scaffold's bottomNavigationBar slot (see
// main.dart), which is a SIBLING of body (and therefore of this Router and
// its Navigator) in the widget tree — not a descendant. context.go()/push()
// and showModalBottomSheet() both walk ANCESTORS looking for a GoRouter/
// Navigator, so calling them from AppBottomNav's own context finds neither,
// no matter how correctly everything else is wired. This key gives that
// widget a real, Navigator-descended BuildContext to hand to
// showModalBottomSheet(); GoRouter navigation itself sidesteps the problem
// entirely by calling the router instance's own go()/push() methods
// directly (via ref.read(routerProvider)) instead of the context extension.
final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final locale = ref.read(localeControllerProvider);
      final auth = ref.read(authControllerProvider);
      final path = state.matchedLocation;

      if (path == '/') return null; // splash decides the first hop itself
      // A forced update blocks regardless of locale/auth state — it must
      // never bounce to /language or /welcome once SplashScreen has routed
      // here.
      if (path == '/update-required') return null;

      if (locale == null) return '/language';

      const guestOnly = ['/language', '/welcome', '/login', '/register', '/otp', '/forgot-password'];
      final isGuestOnlyRoute = guestOnly.contains(path);

      if (auth.status == AuthStatus.checking) return null;

      if (auth.status == AuthStatus.unauthenticated && !isGuestOnlyRoute) {
        return '/welcome';
      }

      if (auth.status == AuthStatus.authenticated && isGuestOnlyRoute && path != '/language') {
        return '/dashboard';
      }

      // Side effect, not a redirect decision — feeds the global bottom nav
      // (AppBottomNav) both the active-tab highlight and the "recently
      // opened module" 3rd tab. Scheduled for after this build/frame since
      // redirect runs during routing itself, and mutating a provider mid-
      // routing can trigger a rebuild while the router is still resolving.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(currentPathProvider.notifier).state = path;
        final module = moduleForPath(path);
        if (module != null) {
          ref.read(recentModuleProvider.notifier).state = module;
        }
      });

      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(
        path: '/update-required',
        builder: (context, state) {
          final extra = state.extra;
          return extra is AppUpdateStatus
              ? UpdateRequiredScreen(updateUrl: extra.updateUrl, notesUr: extra.notesUr, notesEn: extra.notesEn)
              : UpdateRequiredScreen(updateUrl: extra is String ? extra : null);
        },
      ),
      GoRoute(path: '/language', builder: (context, state) => const LanguageScreen()),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => WelcomeScreen(autoGoogle: state.uri.queryParameters['auto'] == '1'),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
      GoRoute(path: '/otp', builder: (context, state) => const OtpScreen()),
      GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordScreen()),
      GoRoute(path: '/dashboard', builder: (context, state) => const DashboardScreen()),
      GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
      GoRoute(path: '/change-password', builder: (context, state) => const ChangePasswordScreen()),
      GoRoute(
        path: '/faq/:module',
        builder: (context, state) => FaqScreen(module: state.pathParameters['module']!),
      ),
      GoRoute(path: '/nikah', builder: (context, state) => const NikahHomeScreen()),
      GoRoute(path: '/family', builder: (context, state) => const FamilyScreen()),
      GoRoute(path: '/volunteer', builder: (context, state) => const VolunteerScreen()),
      GoRoute(path: '/donate', builder: (context, state) => const DonationScreen()),
      GoRoute(
        path: '/wall',
        builder: (context, state) => WallScreen(initialTag: state.uri.queryParameters['tag']),
      ),
      // One Wall post or dua, opened from its comment/reaction/new-post
      // notification (owner, 22 Dec 2026). ?comments=1 also opens its
      // comments, for a comment notification.
      GoRoute(
        path: '/wall/item/:type/:id',
        builder: (context, state) => WallItemScreen(
          type: state.pathParameters['type']!,
          id: int.parse(state.pathParameters['id']!),
          openComments: state.uri.queryParameters['comments'] == '1',
        ),
      ),
      GoRoute(path: '/counseling', builder: (context, state) => const CounselingScreen()),
      GoRoute(path: '/counseling/bookings', builder: (context, state) => const CounselingBookingsScreen()),
      GoRoute(
        path: '/counseling/bookings/:id',
        builder: (context, state) => CounselingBookingDetailScreen(bookingId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(path: '/quran-hub', builder: (context, state) => const QuranHubScreen()),
      GoRoute(path: '/quran-live', builder: (context, state) => const QuranLiveCoursesScreen()),
      GoRoute(path: '/quran-live/my-class', builder: (context, state) => const QuranLiveMyClassScreen()),
      GoRoute(
        path: '/quran-live/my-progress',
        builder: (context, state) {
          final child = state.uri.queryParameters['child'];
          return QuranLiveMyProgressScreen(childId: child != null ? int.tryParse(child) : null);
        },
      ),
      GoRoute(
        path: '/quran-live/:id',
        builder: (context, state) => QuranLiveCourseDetailScreen(courseId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/quran-live/:id/admission',
        builder: (context, state) => QuranLiveAdmissionScreen(courseId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/quran-live/:id/subscribe/:admissionId',
        redirect: (context, state) => kInAppPayments ? null : '/quran-live/${state.pathParameters['id']}',
        builder: (context, state) => QuranLiveSubscribeScreen(
          courseId: int.parse(state.pathParameters['id']!),
          admissionId: int.parse(state.pathParameters['admissionId']!),
        ),
      ),
      // Community — open to every member: Sallaamti's own staff-authored
      // blog (read-only), member-authored posts (auto-published for
      // posts.manage/admin/blogger accounts, reviewed for everyone else —
      // see Post::isAutoPublishedFor()), and testimonials. The compose
      // routes take the item being edited via `extra` rather than
      // refetching it by id: the caller already has it, and passing it
      // keeps the form from flashing empty while a redundant request lands.
      GoRoute(path: '/community', builder: (context, state) => const CommunityHubScreen()),
      GoRoute(path: '/community/posts', builder: (context, state) => const PostsScreen()),
      GoRoute(
        path: '/community/posts/compose',
        builder: (context, state) => PostComposeScreen(existing: state.extra as MemberPost?),
      ),
      GoRoute(
        path: '/community/posts/:id',
        builder: (context, state) => PostDetailScreen(postId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/community/blog/:id',
        builder: (context, state) => BlogArticleDetailScreen(articleId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(path: '/community/testimonials', builder: (context, state) => const TestimonialsScreen()),
      GoRoute(
        path: '/community/testimonials/compose',
        builder: (context, state) => TestimonialComposeScreen(existing: state.extra as MemberTestimonial?),
      ),
      GoRoute(
        path: '/qa',
        builder: (context, state) => QaScreen(focusQuestionId: int.tryParse(state.uri.queryParameters['question'] ?? '')),
      ),
      // «سلامتی کا سفر» (owner, 2 Dec 2026)
      GoRoute(path: '/journey', builder: (context, state) => const JourneyScreen()),
      // Public profile, follow and privacy (levels plan, Phase 2)
      GoRoute(
        path: '/members/:id',
        builder: (context, state) => MemberProfileScreen(memberId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0),
      ),
      GoRoute(path: '/settings/privacy', builder: (context, state) => const PrivacySettingsScreen()),
      // Today's verse or hadith: read, copy, share (owner, 6 Dec 2026)
      GoRoute(path: '/daily-content', builder: (context, state) => const DailyContentScreen()),
      // Trends & Challenges (owner, 2 Dec 2026)
      GoRoute(path: '/challenges', builder: (context, state) => const ChallengesScreen()),
      GoRoute(
        path: '/challenges/:slug',
        builder: (context, state) => ChallengeDetailScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(path: '/library', builder: (context, state) => const LibraryScreen()),
      GoRoute(
        path: '/library/:slug',
        builder: (context, state) => LibraryDetailScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/library/:slug/read',
        builder: (context, state) => LibraryReaderScreen(item: state.extra as LibraryItem),
      ),
      GoRoute(path: '/support', builder: (context, state) => const SupportChatScreen()),

      // Self-paced learning. Each segment after /learning is a distinct
      // static prefix (track/course/lesson/...) rather than a bare
      // '/learning/:something', so no route can shadow another regardless of
      // declaration order.
      GoRoute(path: '/learning/my-courses', builder: (context, state) => const LearningMyCoursesScreen()),
      GoRoute(path: '/learning/certificates', builder: (context, state) => const LearningCertificatesScreen()),
      GoRoute(
        path: '/learning/track/:track',
        builder: (context, state) => LearningCoursesScreen(trackKey: state.pathParameters['track']!),
      ),
      GoRoute(
        path: '/learning/course/:id',
        builder: (context, state) => LearningCourseDetailScreen(courseId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/learning/course/:id/quiz',
        builder: (context, state) => LearningQuizScreen(
          ownerId: int.parse(state.pathParameters['id']!),
          isFinal: true,
          trackKey: state.uri.queryParameters['track'] ?? 'quran',
        ),
      ),
      GoRoute(
        path: '/learning/lesson/:id',
        builder: (context, state) => LearningLessonScreen(lessonId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/learning/lesson/:id/quiz',
        builder: (context, state) => LearningQuizScreen(
          ownerId: int.parse(state.pathParameters['id']!),
          isFinal: false,
          trackKey: state.uri.queryParameters['track'] ?? 'quran',
        ),
      ),
      GoRoute(path: '/nikah/wizard/step1', builder: (context, state) => const NikahStep1Screen()),
      GoRoute(path: '/nikah/wizard/step2', builder: (context, state) => const NikahStep2Screen()),
      GoRoute(path: '/nikah/wizard/step3', builder: (context, state) => const NikahStep3Screen()),
      GoRoute(path: '/nikah/wizard/step4', builder: (context, state) => const NikahStep4Screen()),
      GoRoute(path: '/nikah/wizard/step5', builder: (context, state) => const NikahStep5Screen()),
      GoRoute(path: '/nikah/wizard/review', builder: (context, state) => const NikahReviewScreen()),
      // Google Play Payments policy: no fee screen in the app (core/config/play_payments.dart).
      GoRoute(path: '/nikah/payment', builder: (context, state) => kInAppPayments ? const NikahPaymentScreen() : const NikahVerificationInfoScreen()),
      GoRoute(path: '/nikah/browse', builder: (context, state) => const NikahBrowseScreen()),
      GoRoute(
        path: '/nikah/interests',
        builder: (context, state) => NikahInterestsScreen(initialTabIndex: state.uri.queryParameters['tab'] == 'sent' ? 1 : 0),
      ),
      GoRoute(path: '/nikah/matchmaking', builder: (context, state) => const NikahMatchmakingScreen()),
      GoRoute(path: '/nikah/saved', builder: (context, state) => const NikahSavedScreen()),
      GoRoute(path: '/nikah/who-viewed-me', builder: (context, state) => const WhoViewedMeScreen()),
      GoRoute(path: '/nikah/blocked', builder: (context, state) => const NikahBlockedScreen()),
      GoRoute(
        path: '/nikah/counselor/pick',
        builder: (context, state) => NikahCounselorPickerScreen(pendingPackage: state.extra is PendingPackageChoice ? state.extra as PendingPackageChoice : null),
      ),
      GoRoute(
        path: '/nikah/counselor/package',
        redirect: (context, state) => kInAppPayments ? null : '/nikah',
        builder: (context, state) => NikahHirePackageScreen(beforeCounselor: state.uri.queryParameters['first'] == '1'),
      ),
      GoRoute(
        path: '/nikah/counselor/chat/:leadId',
        builder: (context, state) => NikahCounselorChatScreen(leadId: int.parse(state.pathParameters['leadId']!)),
      ),
      GoRoute(
        path: '/nikah/profile/:id',
        builder: (context, state) => NikahProfileDetailScreen(profileId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/nikah/interests/:interestId/messages',
        builder: (context, state) => NikahMessagesScreen(interestId: int.parse(state.pathParameters['interestId']!)),
      ),
    ],
  );
});
