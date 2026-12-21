import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'rede.dart';
import 'sessao_regras.dart';

const _kChave = 'hiperion-sessao';
// o painel encerra a sessao em 12 horas; sem rede, o login salvo vale ate la
const kDuracaoSessao = Duration(hours: 12);

class UsuarioPainel {
  final String usuario;
  final String nome;
  final bool admin;
  final String? pc;
  // admin (acesso total), administracao (controla a equipe) ou funcionario
  final String perfil;
  // pode trocar o app pra rede publica do RustDesk (admin sempre pode)
  final bool redePublica;

  UsuarioPainel(this.usuario, this.nome, this.admin, this.pc, this.perfil,
      [this.redePublica = false]);

  bool get acessoTotal => perfil == 'admin';

  factory UsuarioPainel.deJson(Map<String, dynamic> j) => UsuarioPainel(
      '${j['usuario'] ?? ''}',
      '${j['nome'] ?? ''}',
      j['admin'] == true,
      j['pc'] is String ? j['pc'] as String : null,
      j['perfil'] is String
          ? j['perfil'] as String
          : j['admin'] == true
              ? 'admin'
              : 'funcionario',
      j['redePublica'] == true);

  Map<String, dynamic> paraJson() => {
        'usuario': usuario,
        'nome': nome,
        'admin': admin,
        'pc': pc,
        'perfil': perfil,
        'redePublica': redePublica
      };
}

enum ResultadoLogin { ok, credenciais, bloqueado, semRede, erro }

class HiperionSessao {
  static final logado = false.obs;
  static final usuario = Rx<UsuarioPainel?>(null);
  static String _token = '';
  static int _expira = 0;
  static bool _carregado = false;
  static Timer? _timer;

  /// Login so e exigido no app de desktop; o Suporte (so recebe conexao) nao pede.
  static bool get necessaria => isDesktop && !bind.isIncomingOnly();

  static bool get liberado {
    if (!necessaria) return true;
    _carregar();
    return logado.value;
  }

  static Map<String, String> get cabecalhos =>
      {'Cookie': 'sessao=$_token', 'Content-Type': 'application/json'};

  // Le o login salvo. Funciona em qualquer janela, porque a opcao fica no config local.
  static void _carregar() {
    if (_carregado) return;
    _carregado = true;
    try {
      final salvo = bind.mainGetLocalOption(key: _kChave);
      if (salvo.isEmpty) return;
      final j = jsonDecode(salvo) as Map<String, dynamic>;
      _token = '${j['token'] ?? ''}';
      _expira = j['expira'] is int ? j['expira'] as int : 0;
      if (_token.isNotEmpty && sessaoAindaVale(_expira, DateTime.now())) {
        usuario.value =
            UsuarioPainel.deJson(j['usuario'] as Map<String, dynamic>);
        logado.value = true;
      }
    } catch (e) {
      debugPrint('hiperion: login salvo invalido: $e');
    }
  }

  /// Chamado na tela inicial: confere o login no painel e repete a cada 10 minutos.
  static void iniciar() {
    if (!necessaria || _timer != null) return;
    _carregar();
    validar();
    _timer = Timer.periodic(const Duration(minutes: 10), (_) => validar());
  }

  static var _redeSemLogin = false;

  /// O Suporte nao tem login: busca so o servidor de conexao, uma vez por abertura.
  static Future<void> redeSemLogin() async {
    if (!isDesktop || !bind.isIncomingOnly() || _redeSemLogin) return;
    _redeSemLogin = true;
    try {
      final r = await http
          .get(Uri.parse('$kPainelUrl/api/app/rede'))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) await _aplicarRede(jsonDecode(r.body));
    } catch (_) {
      // sem painel: fica no servidor que ja esta em uso
    }
  }

  static Future<void> validar() async {
    if (!logado.value) return;
    try {
      final r = await http
          .get(Uri.parse('$kPainelUrl/api/eu'), headers: cabecalhos)
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        final dados = jsonDecode(r.body);
        usuario.value = UsuarioPainel.deJson(dados);
        await _salvar();
        await _aplicarRede(dados);
      } else if (r.statusCode == 401) {
        await _limpar();
      }
    } catch (_) {
      // sem rede: vale o login salvo ate expirar
      if (!sessaoAindaVale(_expira, DateTime.now())) await _limpar();
    }
  }

  static Future<ResultadoLogin> entrar(String nome, String senha) async {
    try {
      final r = await http
          .post(Uri.parse('$kPainelUrl/api/entrar'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'usuario': nome.trim(), 'senha': senha}))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 401) return ResultadoLogin.credenciais;
      if (r.statusCode == 429) return ResultadoLogin.bloqueado;
      final token = tokenDoSetCookie(r.headers['set-cookie']);
      if (r.statusCode != 200 || token == null) return ResultadoLogin.erro;
      _token = token;
      final eu = await http
          .get(Uri.parse('$kPainelUrl/api/eu'), headers: cabecalhos)
          .timeout(const Duration(seconds: 20));
      if (eu.statusCode != 200) return ResultadoLogin.erro;
      final dados = jsonDecode(eu.body);
      usuario.value = UsuarioPainel.deJson(dados);
      _expira = DateTime.now().add(kDuracaoSessao).millisecondsSinceEpoch;
      await _salvar();
      logado.value = true;
      await _aplicarRede(dados);
      return ResultadoLogin.ok;
    } catch (_) {
      return ResultadoLogin.semRede;
    }
  }

  static Future<void> sair() async {
    try {
      await http
          .post(Uri.parse('$kPainelUrl/api/sair'),
              headers: cabecalhos, body: '{}')
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
    await _limpar();
  }

  /// Troca a propria senha. O painel encerra as outras sessoes e manda um cookie novo.
  /// Devolve null se deu certo, ou o codigo de erro do painel.
  static Future<String?> trocarSenha(String atual, String nova) async {
    try {
      final r = await http
          .post(Uri.parse('$kPainelUrl/api/senha'),
              headers: cabecalhos,
              body: jsonEncode({'atual': atual, 'nova': nova}))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 401) {
        await _limpar();
        return 'sessao';
      }
      if (r.statusCode != 200) {
        final dados = jsonDecode(r.body);
        return dados is Map ? '${dados['erro']}' : 'erro';
      }
      final token = tokenDoSetCookie(r.headers['set-cookie']);
      if (token != null) {
        _token = token;
        _expira = DateTime.now().add(kDuracaoSessao).millisecondsSinceEpoch;
        await _salvar();
      }
      return null;
    } catch (_) {
      return 'rede';
    }
  }

  // painel antigo nao manda "rede": nada muda
  static Future<void> _aplicarRede(Map<String, dynamic> dados) async {
    if (!dados.containsKey('rede')) return;
    try {
      await aplicarRedeDoPainel(dados['rede']);
    } catch (e) {
      debugPrint('hiperion: servidor do painel nao aplicado: $e');
    }
  }

  /// O painel respondeu 401: o login acabou.
  static Future<void> expirou() => _limpar();

  static Future<void> _salvar() => bind.mainSetLocalOption(
      key: _kChave,
      value: jsonEncode({
        'token': _token,
        'expira': _expira,
        'usuario': usuario.value?.paraJson(),
      }));

  static Future<void> _limpar() async {
    _token = '';
    _expira = 0;
    usuario.value = null;
    logado.value = false;
    await bind.mainSetLocalOption(key: _kChave, value: '');
  }
}
