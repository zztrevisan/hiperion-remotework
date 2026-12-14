import 'dart:convert';
import 'dart:io';

import 'package:flutter_hbb/hiperion/coletor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('o agente que vai no app e o mesmo do kit', () {
    expect(File('assets/coletor-agente.ps1').readAsStringSync(),
        File('../kit/agente/agente-atividade.ps1').readAsStringSync());
  });

  test('os dados do coletor chegam inteiros ao instalador', () {
    final dados = {'pc': 'PTM-01', 'funcionario': "João d'Ávila"};
    final args = argumentosColetor(dados, 'HiperionRemoteWork');
    expect(args.first, '-Dados');
    expect(jsonDecode(utf8.decode(base64Decode(args.last))), dados);
  });
}
