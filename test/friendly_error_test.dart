import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:anjezli_app/core/utils/friendly_error.dart';
import 'package:anjezli_app/data/models/service_catalog.dart';

void main() {
  test('friendlyError maps auth errors to Arabic text', () {
    final msg = friendlyError(FirebaseAuthException(code: 'user-disabled'));
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(msg), isTrue);
    expect(msg.contains('FirebaseAuthException'), isFalse);
  });

  test('friendlyError never leaks raw exception text', () {
    final msg = friendlyError(StateError('secret stack detail'));
    expect(msg.contains('secret'), isFalse);
  });

  test('friendlyError keeps our own Arabic exceptions', () {
    expect(friendlyError(Exception('أدخل رقماً صحيحاً')), 'أدخل رقماً صحيحاً');
  });

  test('service catalog ids are unique and titled', () {
    final ids = ServiceCatalog.all.map((e) => e.id).toSet();
    expect(ids.length, ServiceCatalog.all.length);
    expect(ServiceCatalog.titleOf('plumber'), isNotEmpty);
  });
}
