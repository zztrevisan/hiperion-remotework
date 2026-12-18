import 'dart:io';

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

  test('servidor do painel: so aceita endereco e chave validos', () {
    const chave = 'OeVuKk5nlHiXp+APNn0Y3pC1Iwpwn44JGqrQCsWqmBw=';
    expect(servidorDoPainel({'host': 'remoto.empresa.com.br', 'chave': chave}),
        ('remoto.empresa.com.br', chave));
    expect(servidorDoPainel({'host': '177.196.42.196:21116', 'chave': chave}),
        ('177.196.42.196:21116', chave));
    expect(servidorDoPainel(null), ('', ''));
    expect(servidorDoPainel({'host': 'http://x.com', 'chave': chave}), isNull);
    expect(servidorDoPainel({'host': 'x.com', 'chave': 'curta='}), isNull);
    expect(servidorDoPainel('x.com'), isNull);
  });

  test('servidor do painel: so troca se o servidor responder', () async {
    final aberto = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    aberto.listen((c) => c.destroy());
    expect(await servidorResponde('127.0.0.1:${aberto.port}'), isTrue);
    final porta = aberto.port;
    await aberto.close();
    expect(await servidorResponde('127.0.0.1:$porta'), isFalse);
    expect(await servidorResponde('127.0.0.1:99999'), isFalse);
  });
}
