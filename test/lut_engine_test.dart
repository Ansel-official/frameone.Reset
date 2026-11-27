import 'package:flutter_test/flutter_test.dart';
import 'package:frameone/services/lut_engine.dart';

void main() {
  test('3D LUT interpolates red channel with red changing fastest', () {
    final lut = LutParser.parse('''TITLE "identity"
LUT_3D_SIZE 2
0 0 0
1 0 0
0 1 0
1 1 0
0 0 1
1 0 1
0 1 1
1 1 1
''');
    final midpoint = LutSampler(lut).sample(0.25, 0.5, 0.75);
    expect(midpoint[0], closeTo(0.25, 0.0001));
    expect(midpoint[1], closeTo(0.5, 0.0001));
    expect(midpoint[2], closeTo(0.75, 0.0001));
  });

  test('1D LUT and non-default domain are sampled correctly', () {
    final lut = LutParser.parse('''LUT_1D_SIZE 2
DOMAIN_MIN 0.2 0.2 0.2
DOMAIN_MAX 0.8 0.8 0.8
0 0 0
1 1 1
''');
    final sampler = LutSampler(lut);
    expect(sampler.sample(0.2, 0.5, 0.8)[0], closeTo(0, 0.0001));
    expect(sampler.sample(0.5, 0.5, 0.8)[1], closeTo(0.5, 0.0001));
    expect(sampler.sample(-5, 5, 0.8)[2], closeTo(1, 0.0001));
  });

  test('serialize and parse round trip', () {
    final original = LutParser.parse(
      'LUT_3D_SIZE 2\n${List.generate(8, (i) => '${i.isEven ? 0 : 1} 0 1').join('\n')}',
      name: 'Round trip',
    );
    final restored = LutParser.parse(LutParser.serialize(original));
    expect(restored.size, 2);
    expect(restored.data, original.data);
    expect(restored.name, original.name);
  });

  test('malformed files are rejected explicitly', () {
    expect(
      () => LutParser.parse('LUT_3D_SIZE 2\n0 0 0'),
      throwsA(isA<LutParseException>()),
    );
    expect(
      () => LutParser.parse('LUT_3D_SIZE 100\n'),
      throwsA(isA<LutParseException>()),
    );
    expect(
      () => LutParser.parse('LUT_3D_SIZE\n'),
      throwsA(isA<LutParseException>()),
    );
    expect(
      () => LutParser.parse(
        'LUT_1D_SIZE 2\nDOMAIN_MIN 1 0 0\nDOMAIN_MAX 0 1 1\n0 0 0\n1 1 1',
      ),
      throwsA(isA<LutParseException>()),
    );
  });

  test('identity perspective maps corners to themselves', () {
    final transform = PerspectiveTransform(width: 100, height: 80);
    expect(transform.map(0, 0), (0.0, 0.0));
    final corner = transform.map(99, 79);
    expect(corner.$1, closeTo(99, 0.0001));
    expect(corner.$2, closeTo(79, 0.0001));
    final center = PerspectiveTransform(
      width: 100,
      height: 80,
      yaw: 20,
      pitch: 10,
      roll: 5,
    ).map(50, 40);
    expect(center.$1, closeTo(50, 0.0001));
    expect(center.$2, closeTo(40, 0.0001));
    final perspective = PerspectiveTransform(width: 100, height: 80, yaw: 20);
    final left = perspective.map(0, 0).$1;
    final right = perspective.map(100, 0).$1;
    final middle = perspective.map(50, 0).$1;
    expect((middle - (left + right) / 2).abs(), greaterThan(0.1));
  });
}
