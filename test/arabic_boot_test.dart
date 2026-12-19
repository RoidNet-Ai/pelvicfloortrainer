import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pelvicfloortrainer/app.dart';
import 'package:pelvicfloortrainer/core/state/app_state.dart';

/// The app has to open in Arabic without throwing.
///
/// The delegate list named material and widgets only, so the framework threw
/// "this application's locale, ar, is not supported by all of its localization
/// delegates" on the Arabic boot and the app still drew. A capture logs and
/// swallows that; only a test that boots the app catches it.
///
/// This boots what main() boots: PelvicFloorApp inside the same ProviderScope
/// with the same prefs override.
void main() {
  testWidgets('boots in Arabic without throwing', (tester) async {
    SharedPreferences.setMockInitialValues({
      'pft_state_v1': '{"themeCode":"system","localeCode":"ar"}',
    });
    final prefs = await SharedPreferences.getInstance();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsProvider.overrideWithValue(prefs)],
        child: const PelvicFloorApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    final error = tester.takeException();
    expect(error, isNull, reason: 'the Arabic boot threw: $error');

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp).first);
    expect(app.supportedLocales.map((l) => l.languageCode), contains('ar'));
    expect(app.locale?.languageCode, 'ar');
    final context = tester.element(find.byType(Scaffold).first);
    expect(Localizations.localeOf(context).languageCode, 'ar');
    expect(MaterialLocalizations.of(context).okButtonLabel, 'حسنًا');
  });
}
