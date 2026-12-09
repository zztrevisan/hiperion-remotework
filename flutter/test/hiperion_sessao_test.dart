import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/hiperion/sessao_regras.dart';

void main() {
  test('le o token do cookie de sessao do painel', () {
    expect(
        tokenDoSetCookie(
            'sessao=ab12cd34; Path=/; HttpOnly; SameSite=Strict; Max-Age=43200; Secure'),
        'ab12cd34');
    expect(tokenDoSetCookie('outro=1, sessao=ff00; Path=/'), 'ff00');
    expect(tokenDoSetCookie('sessao=; Path=/; Max-Age=0'), isNull);
    expect(tokenDoSetCookie(null), isNull);
  });

  test('sem rede, o login salvo vale ate expirar', () {
    final agora = DateTime(2026, 12, 9, 15);
    final daqui1h = agora.add(const Duration(hours: 1)).millisecondsSinceEpoch;
    final ha1min = agora.subtract(const Duration(minutes: 1)).millisecondsSinceEpoch;
    expect(sessaoAindaVale(daqui1h, agora), isTrue);
    expect(sessaoAindaVale(ha1min, agora), isFalse);
    expect(sessaoAindaVale(0, agora), isFalse);
  });
}
