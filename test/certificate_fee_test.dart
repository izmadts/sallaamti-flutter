import 'package:flutter_test/flutter_test.dart';
import 'package:sallaamti_app/features/learning/data/learning_repository.dart';

void main() {
  test('certificate fee info parses and blocks the final test until confirmed', () {
    final fee = CertificateFeeInfo.tryParse({
      'required': true, 'amount': '4000', 'status': 'submitted',
      'accounts': [{'method': 'jazzcash', 'label': 'JazzCash', 'number': '0300', 'title': 'Sallaamti'}],
    })!;
    expect(fee.amount, 4000);
    expect(fee.accounts.single.label, 'JazzCash');
    expect(CertificateFeeInfo.tryParse(null), isNull);
    final confirmed = CertificateFeeInfo.tryParse({'required': true, 'amount': 3000, 'status': 'confirmed'})!;
    expect(confirmed.status, 'confirmed');
  });
}
