import 'package:flutter_test/flutter_test.dart';
import 'package:photo_journal/main.dart';

void main() {
  testWidgets('shows the journal and switches to fitness', (tester) async {
    await tester.pumpWidget(const JournalApp());
    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('No entries yet'), findsOneWidget);

    await tester.tap(find.text('Fitness'));
    await tester.pump();
    expect(find.text('0.0 m'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
  });
}
