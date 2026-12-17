
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:citizen_app/app.dart';
import 'package:citizen_app/features/auth/presentation/providers/auth_provider.dart';

void main() {
  testWidgets('Rescue Citizen app displays splash screen', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: const RescueCitizenApp(),
      ),
    );

    await tester.pump();

    expect(find.text('RESCUE 1122'), findsOneWidget);
    expect(
      find.text('Emergency Response at Your Fingertips'),
      findsOneWidget,
    );
  });
}
