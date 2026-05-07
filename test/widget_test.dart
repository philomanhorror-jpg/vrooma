import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vrooma/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows registration screen when no account exists', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const CarSpotterApp());
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Vrooma'), findsOneWidget);
    expect(find.text('Erstelle deinen Vrooma Account'), findsOneWidget);
    expect(find.text('Registrieren'), findsOneWidget);
  });

  testWidgets('opens the feed when a stored account exists', (tester) async {
    final account = jsonEncode({
      'username': 'Alex',
      'email': 'alex@example.com',
      'password': 'secret123',
    });
    SharedPreferences.setMockInitialValues({'vrooma_account': account});

    await tester.pumpWidget(const CarSpotterApp());
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Feed'), findsWidgets);
    expect(find.text('Der Feed ist noch leer'), findsOneWidget);
    expect(
      find.text('Erstelle den ersten Spot, damit andere ihn sehen können.'),
      findsOneWidget,
    );
  });
}
