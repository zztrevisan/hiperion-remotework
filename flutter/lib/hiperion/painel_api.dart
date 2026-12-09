import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'sessao.dart';

class PainelErro implements Exception {
  final String mensagem;
  PainelErro(this.mensagem);
  @override
  String toString() => mensagem;
}

const _mensagens = {
  'dia-justificativa': 'Escolha um dia de hoje até 7 dias atrás.',
  'dados-justificativa': 'Informe os minutos (1 a 720) e o motivo.',
  'foto': 'A foto não foi aceita: use JPEG de até 600 KB.',
  'sem-pc': 'Seu usuário não está ligado a um PC. Peça ao administrador.',
  'admin': 'Só o administrador pode fazer isso.',
  'nao encontrado': 'Não encontrado.',
};

class PainelApi {
  static Future<dynamic> _pedir(String metodo, String caminho,
      [Object? corpo]) async {
    final url = Uri.parse('$kPainelUrl$caminho');
    final cab = HiperionSessao.cabecalhos;
    final http.Response r;
    try {
      r = await (metodo == 'GET'
              ? http.get(url, headers: cab)
              : http.post(url, headers: cab, body: jsonEncode(corpo ?? {})))
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw PainelErro('Sem conexão com o painel. Tente de novo em instantes.');
    }
    if (r.statusCode == 401) {
      await HiperionSessao.expirou();
      throw PainelErro('Seu login expirou. Entre de novo.');
    }
    final dados = r.body.isEmpty ? null : jsonDecode(r.body);
    if (r.statusCode >= 400) {
      final erro = dados is Map ? '${dados['erro']}' : '';
      throw PainelErro(_mensagens[erro] ?? 'O painel recusou o pedido ($erro).');
    }
    return dados;
  }

  static Future<Map<String, dynamic>> meu() async =>
      Map<String, dynamic>.from(await _pedir('GET', '/api/meu'));

  static Future<bool> almoco(bool iniciar) async =>
      (await _pedir('POST', '/api/almoco', {'iniciar': iniciar}))['almocando'] ==
      true;

  static Future<void> justificar(
      {required String dia,
      required int minutos,
      required String motivo,
      String? anexo}) async {
    await _pedir('POST', '/api/justificativas', {
      'dia': dia,
      'minutos': minutos,
      'motivo': motivo,
      if (anexo != null) 'anexo': anexo,
    });
  }

  static Future<Map<String, dynamic>> painel() async =>
      Map<String, dynamic>.from(await _pedir('GET', '/api/painel'));

  static Future<List<dynamic>> pendentes() async =>
      List<dynamic>.from((await _pedir('GET', '/api/justificativas'))['justificativas']);

  static Future<void> decidir(int id, bool aprovada, String observacao) async {
    await _pedir('POST', '/api/justificativas/$id/decisao',
        {'aprovada': aprovada, 'observacao': observacao});
  }
}
