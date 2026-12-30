import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/core/api/api_exception.dart';

void main() {
  test('the hosting firewall text becomes a clear message', () {
    const block = {'message': 'Access denied by Imunify360 bot-protection. IPs used for automation should be whitelisted'};
    final e = ApiException.fromResponseData(block, 403, urdu: true);
    expect(e.code, 'firewall_blocked');
    expect(e.message, isNot(contains('Imunify')));
    expect(isFirewallBlock('<html>Imunify360 bot-protection</html>'), isTrue);
    expect(ApiException.fromResponseData({'message': 'Wrong password'}, 422).message, 'Wrong password');
  });
}
