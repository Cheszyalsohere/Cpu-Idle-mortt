import 'package:flutter_test/flutter_test.dart';
import 'package:silicon_rise/core/economy/format.dart';

void main() {
  test('money compact with 3 significant digits', () {
    expect(Fmt.money(50), '\$50');
    expect(Fmt.money(950), '\$950');
    expect(Fmt.money(9000), '\$9.00K');
    expect(Fmt.money(76700), '\$76.7K');
    expect(Fmt.money(129000), '\$129K');
    expect(Fmt.money(2840000), '\$2.84M');
    expect(Fmt.money(1.2e9), '\$1.20B');
    expect(Fmt.money(999999), '\$1.00M');
    expect(Fmt.money(0.12), '\$0.12');
    expect(Fmt.money(0.01), '\$0.010');
  });

  test('grouped, ghz, watts, duration', () {
    expect(Fmt.grouped(1940000), '1,940,000');
    expect(Fmt.grouped(84776), '84,776');
    expect(Fmt.ghz(4), '4.00 GHz');
    expect(Fmt.watts(950), '950 W');
    expect(Fmt.watts(12000), '12 kW');
    expect(Fmt.watts(1500), '1.5 kW');
    expect(Fmt.duration(45), '45s');
    expect(Fmt.duration(90), '1m 30s');
    expect(Fmt.duration(22 * 60), '22m');
    expect(Fmt.duration(6 * 3600 + 36 * 60), '6h 36m');
    expect(Fmt.duration(3 * 86400 + 13 * 3600), '3d 13h');
  });

  test('compact numbers for tokens', () {
    expect(Fmt.compact(1070), '1.07K');
    expect(Fmt.compact(74800), '74.8K');
    expect(Fmt.compact(7), '7');
  });
}
