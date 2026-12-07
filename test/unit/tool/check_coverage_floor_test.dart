import 'package:flutter_test/flutter_test.dart';

import '../../../tool/check_coverage_floor.dart';

void main() {
  test('computeScopeCoverage aggregates only matching prefix', () {
    const sample = '''
SF:lib\\features\\checkout\\presentation\\checkout_cubit.dart
LF:100
LH:60
end_of_record
SF:lib/features/checkout/domain/checkout_usecase.dart
LF:50
LH:30
end_of_record
SF:lib/features/home/presentation/home_screen.dart
LF:200
LH:10
end_of_record
''';

    final summary = computeScopeCoverage(sample, 'lib/features/checkout/');
    expect(summary.linesHit, 90);
    expect(summary.linesFound, 150);
    expect(summary.percent, closeTo(60.0, 0.01));
  });

  test('computeScopeCoverage returns zero when prefix is absent', () {
    const sample = '''
SF:lib/features/home/presentation/home_screen.dart
LF:20
LH:20
end_of_record
''';

    final summary = computeScopeCoverage(sample, 'lib/features/checkout/');
    expect(summary.linesHit, 0);
    expect(summary.linesFound, 0);
    expect(summary.percent, 0.0);
  });
}
