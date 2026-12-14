import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/hiperion/monitor_admin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  Map<String, dynamic> versao(int id, String nome) => {
        'id': id,
        'nome': nome,
        'tamanho': 1,
        'criadoEm': '2026-12-14T12:00:00Z'
      };

  testWidgets('liberar no Linux manda o sistema certo', (t) async {
    t.view.physicalSize = const Size(1200, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Map? enviado;
    final cliente = MockClient((r) async {
      if (r.method == 'POST') enviado = jsonDecode(r.body);
      return http.Response(
          jsonEncode({
            'configurada': true,
            'pcs': [],
            'sistemas': [
              {
                'sistema': 'windows',
                'disponiveis': [versao(1, 'app.exe')]
              },
              {
                'sistema': 'linux',
                'disponiveis': [versao(2, 'app.deb')]
              },
            ],
          }),
          200);
    });
    await http.runWithClient(() async {
      await t.pumpWidget(
          const MaterialApp(home: Scaffold(body: AtualizacoesPage())));
      await t.pumpAndSettle();
      expect(find.text('PCs com Windows'), findsOneWidget);
      expect(find.text('PCs com Linux'), findsOneWidget);
      await t.tap(find.text('Liberar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirmar'));
      await t.pumpAndSettle();
    }, () => cliente);
    expect(enviado, {'sistema': 'linux', 'id': 2});
    await t.pumpWidget(const SizedBox());
  });
}
