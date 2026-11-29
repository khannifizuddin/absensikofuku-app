import 'package:flutter_test/flutter_test.dart';
import 'package:absensisystem/main.dart';

void main() {
  testWidgets('App renders login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const AbsensiApp(isLoggedIn: false));
    expect(find.text('Login ke Akun Anda'), findsOneWidget);
  });
}