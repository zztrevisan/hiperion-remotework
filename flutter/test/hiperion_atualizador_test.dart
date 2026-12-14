import 'package:flutter_hbb/hiperion/atualizador.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('so oferece versao liberada maior que a do app', () {
    expect(temVersaoNova({'numero': 7}, 6), true);
    expect(temVersaoNova({'numero': 6}, 6), false);
    expect(temVersaoNova({'numero': 5}, 6), false);
    expect(temVersaoNova(null, 6), false);
  });
}
