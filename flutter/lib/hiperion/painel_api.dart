import 'dart:convert';
import 'dart:typed_data';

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
  'dados':
      'Confira os dados: o nome e um usuário de 3 a 32 letras minúsculas, números, ponto, _ ou -.',
  'senha-curta': 'A senha precisa ter pelo menos $kSenhaMinima caracteres.',
  'senha-atual': 'A senha atual não confere.',
  'usuario-existe': 'Já existe um usuário com esse login.',
  'pc-ocupado': 'Esse PC já está ligado a outro usuário.',
  'proprio-usuario': 'Você não pode remover o seu próprio usuário.',
  'acesso-total': 'Só quem tem perfil Admin pode fazer isso.',
  'perfil': 'Perfil inválido.',
  'proprio-perfil': 'Você não pode mudar o seu próprio perfil.',
  'ultimo-admin': 'Precisa sobrar pelo menos um administrador.',
  'github': 'Não deu para falar com o GitHub agora. Tente de novo.',
  'atualizacao-desligada':
      'A atualização automática não está configurada no painel.',
  'mes': 'Mês inválido.',
  'dia': 'Dia inválido.',
};

String mensagemDoPainel(String erro) =>
    _mensagens[erro] ?? 'O painel recusou o pedido ($erro).';

class PainelApi {
  static Future<http.Response> _bruto(String metodo, String caminho,
      [Object? corpo]) async {
    final url = Uri.parse('$kPainelUrl$caminho');
    final cab = HiperionSessao.cabecalhos;
    final http.Response r;
    try {
      final corpoJson = jsonEncode(corpo ?? {});
      r = await (switch (metodo) {
        'GET' => http.get(url, headers: cab),
        'DELETE' => http.delete(url, headers: cab, body: corpoJson),
        _ => http.post(url, headers: cab, body: corpoJson),
      })
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw PainelErro('Sem conexão com o painel. Tente de novo em instantes.');
    }
    if (r.statusCode == 401) {
      await HiperionSessao.expirou();
      throw PainelErro('Seu login expirou. Entre de novo.');
    }
    if (r.statusCode >= 400) {
      var erro = '';
      try {
        final dados = jsonDecode(r.body);
        if (dados is Map) erro = '${dados['erro']}';
      } catch (_) {}
      throw PainelErro(mensagemDoPainel(erro));
    }
    return r;
  }

  static Future<dynamic> _pedir(String metodo, String caminho,
      [Object? corpo]) async {
    final r = await _bruto(metodo, caminho, corpo);
    return r.body.isEmpty ? null : jsonDecode(r.body);
  }

  static Map<String, dynamic> _mapa(dynamic v) =>
      Map<String, dynamic>.from(v as Map);

  static String _q(String v) => Uri.encodeQueryComponent(v);

  static Future<Map<String, dynamic>> meu({String? dia}) async =>
      _mapa(await _pedir(
          'GET', dia == null ? '/api/meu' : '/api/meu?dia=${_q(dia)}'));

  static Future<bool> almoco(bool iniciar) async =>
      (await _pedir(
          'POST', '/api/almoco', {'iniciar': iniciar}))['almocando'] ==
      true;

  static Future<bool> ponto(bool entrar) async =>
      (await _pedir('POST', '/api/ponto', {'entrar': entrar}))['noPonto'] ==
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

  static Future<Map<String, dynamic>> painel({String? dia}) async =>
      _mapa(await _pedir(
          'GET', dia == null ? '/api/painel' : '/api/painel?dia=${_q(dia)}'));

  static Future<List<dynamic>> eventos(String pc, String dia) async =>
      List<dynamic>.from((await _pedir(
              'GET', '/api/eventos?pc=${_q(pc)}&dia=${_q(dia)}'))['eventos'] ??
          []);

  static Future<Map<String, dynamic>?> versaoDoApp() async {
    final v = (await _pedir('GET', '/api/app/versao'))['versao'];
    return v == null ? null : _mapa(v);
  }

  static Future<String> linkDoApp(int id) async =>
      '${(await _pedir('GET', '/api/app/link?id=$id'))['url']}';

  static Future<void> contarVersao(String pc, int numero) async {
    await _pedir('POST', '/api/app/resultado', {'pc': pc, 'numero': numero});
  }

  /// Token do coletor de um PC; ja liga o PC a pessoa.
  static Future<Map<String, dynamic>> ligarColetor(
          String pc, int usuarioId) async =>
      _mapa(await _pedir(
          'POST', '/api/coletor', {'pc': pc, 'usuarioId': usuarioId}));

  static Future<List<dynamic>> sinais(String pc, String dia) async =>
      List<dynamic>.from((await _pedir(
              'GET', '/api/sinais?pc=${_q(pc)}&dia=${_q(dia)}'))['sinais'] ??
          []);

  static Future<List<dynamic>> pendentes() async => List<dynamic>.from(
      (await _pedir('GET', '/api/justificativas'))['justificativas']);

  static Future<void> decidir(int id, bool aprovada, String observacao) async {
    await _pedir('POST', '/api/justificativas/$id/decisao',
        {'aprovada': aprovada, 'observacao': observacao});
  }

  static Future<Uint8List> anexo(int id) async =>
      (await _bruto('GET', '/api/justificativas/$id/anexo')).bodyBytes;

  static Future<Map<String, dynamic>> relatorio(String mes) async =>
      _mapa(await _pedir('GET', '/api/relatorio?mes=${_q(mes)}'));

  static Future<Uint8List> relatorioCsv(String mes) async =>
      (await _bruto('GET', '/api/relatorio.csv?mes=${_q(mes)}')).bodyBytes;

  static Future<List<dynamic>> usuarios() async =>
      List<dynamic>.from((await _pedir('GET', '/api/usuarios'))['usuarios']);

  static Future<void> criarUsuario(
      {required String usuario,
      required String nome,
      required String senha,
      required String perfil,
      String? pc,
      bool redePublica = false}) async {
    await _pedir('POST', '/api/usuarios', {
      'redePublica': redePublica,
      'usuario': usuario,
      'nome': nome,
      'senha': senha,
      'perfil': perfil,
      'pc': (pc == null || pc.isEmpty) ? null : pc,
    });
  }

  /// Grava tudo de uma vez; o painel confere tudo antes de gravar.
  static Future<void> editarUsuario(int id,
      {required String nome,
      required String usuario,
      required String perfil,
      required String? pc,
      required bool redePublica,
      String senha = ''}) async {
    await _pedir('POST', '/api/usuarios/$id', {
      'nome': nome,
      'usuario': usuario,
      'perfil': perfil,
      'pc': (pc == null || pc.isEmpty) ? null : pc,
      'redePublica': redePublica,
      if (senha.isNotEmpty) 'senha': senha,
    });
  }

  static Future<void> removerUsuario(int id) async {
    await _pedir('DELETE', '/api/usuarios/$id');
  }

  static Future<Map<String, dynamic>> atualizacao() async =>
      _mapa(await _pedir('GET', '/api/admin/atualizacao'));

  static Future<void> liberar(String sistema, int? id) async {
    await _pedir('POST', '/api/admin/atualizacao/liberar',
        {'sistema': sistema, 'id': id});
  }
}
