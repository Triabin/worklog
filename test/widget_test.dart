import 'package:flutter_test/flutter_test.dart';

import 'package:worklog/core/utils/money.dart';

void main() {
  test('Money 元转分', () {
    expect(Money.fromYuan(1), 100);
    expect(Money.fromYuan(0.35), 35);
    expect(Money.format(105), '1.05');
  });
}
