import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siuntung/main.dart';

void main() {
  testWidgets('login screen displays SiUntung demo sign-in', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginPage(store: ShopStore())),
    );

    expect(find.text('SiUntung.'), findsOneWidget);
    expect(find.text('Masuk ke akun usaha'), findsOneWidget);
    expect(find.text('MASUK  →'), findsOneWidget);
  });
}
