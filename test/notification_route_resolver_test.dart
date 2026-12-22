import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/core/push/notification_route_resolver.dart';

// Every notification must open exactly the item it is about, both from the
// system push (type + data, no url) and from the in-app list (owner,
// 22 Dec 2026).
void main() {
  String? r(String type, [Map<String, dynamic> data = const {}, String? url]) =>
      resolveNotificationRoute(type: type, data: data, url: url);

  test('wall comment opens the exact post with its comments', () {
    expect(r('wall_comment', {'comment_id': '9', 'wall_type': 'dua', 'wall_id': '5'}), '/wall/item/dua/5?comments=1');
    // An old row without the post id still lands on the Wall.
    expect(r('wall_comment', {'comment_id': '9'}), '/wall');
  });

  test('wall reaction opens the exact item, new and old payloads', () {
    expect(r('wall_reaction', {'wall_type': 'post', 'wall_id': '3'}), '/wall/item/post/3');
    expect(r('wall_reaction', {'reactable_type': r'App\Models\DuaRequest', 'reactable_id': '4'}), '/wall/item/dua/4');
    expect(r('wall_reaction', {'reactable_type': r'App\Models\CommunityPost', 'reactable_id': 6}), '/wall/item/post/6');
  });

  test('posts and announcements open the exact item', () {
    expect(r('wall_following_post', {'dua_id': '11'}), '/wall/item/dua/11');
    expect(r('community_post', {'community_post_id': '12'}), '/wall/item/post/12');
    expect(r('community_announcement', {'community_post_id': '13'}), '/wall/item/post/13');
    expect(r('community_announcement'), '/wall?tag=Announcement');
  });

  test('new matching profile lands by state', () {
    expect(r('nikah_new_match', {'profile_id': '77', 'state': 'can_view'}), '/nikah/profile/77');
    expect(r('nikah_new_match', {'profile_id': '77', 'state': 'needs_payment'}), '/nikah/payment');
    expect(r('nikah_new_match', {'profile_id': '77', 'state': 'awaiting_review'}), '/nikah');
  });

  test('quran fee opens that admission fee screen', () {
    expect(r('quran_fee_due', {'course_id': '2', 'admission_id': '8'}), '/quran-live/2/subscribe/8');
    expect(r('quran_fee_due', {'admission_id': '8'}), '/quran-live/my-class');
  });

  test('booking opens the member own booking only', () {
    expect(r('counseling_booking_confirmed', {'booking_id': '5', 'for_member': '1'}), '/counseling/bookings/5');
    expect(r('counseling_booking_reminder', {'booking_id': '5', 'for_member': '0'}), '/counseling/bookings');
    expect(r('counseling_booking_requested', {'booking_id': '5'}), '/counseling/bookings');
  });

  test('answered question opens My Questions on it', () {
    expect(r('question_answered', {'question_id': 14}), '/qa?question=14');
  });

  test('existing exact routes still work', () {
    expect(r('guardian_message', {'interest_id': '3'}), '/nikah/interests/3/messages');
    expect(r('lead_client_message', {'lead_id': '4'}), '/nikah/counselor/chat/4');
    expect(r('library_item', {'library_item_slug': 'abc'}), '/library/abc');
    expect(r('post_reviewed', {'post_id': '2'}), '/community/posts/2');
    expect(r('interest_accepted'), '/nikah/interests?tab=sent');
  });
}
