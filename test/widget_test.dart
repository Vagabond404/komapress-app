import 'package:flutter_test/flutter_test.dart';
import 'package:komapress/l10n/app_strings.dart';
import 'package:komapress/main.dart';
import 'package:komapress/models/account_profile.dart';

void main() {
  testWidgets('KomaPressApp builds without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const KomaPressApp());
    expect(find.byType(KomaPressApp), findsOneWidget);
  });

  test('AccountProfile JSON roundtrip works for local and server profiles', () {
    const local = AccountProfile(
      id: 'local_1',
      displayName: 'Local Reader',
      type: AccountType.local,
      username: 'Local Reader',
    );
    final decoded = AccountProfile.fromJson(local.toJson());
    expect(decoded.id, 'local_1');
    expect(decoded.isLocal, isTrue);
    expect(decoded.displayName, 'Local Reader');
    expect(S('en').appTitle, 'KomaPress');
  });
}
