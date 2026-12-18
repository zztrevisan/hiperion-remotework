import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';

import 'estilo.dart';
import 'sessao.dart';
import 'sessao_regras.dart';

// servidor publico do RustDesk (o padrao do RustDesk original)
const _hostPublico = 'rs-ny.rustdesk.com';
const _chavePublica = 'OeVuKk5nlHiXp+APNn0Y3pC1Iwpwn44JGqrQCsWqmBw=';
// a configuracao da rede da Hiperion fica guardada aqui enquanto a publica esta em uso
const _opcaoGuardada = 'hiperion-rede-propria';

bool podeTrocarRede() {
  final u = HiperionSessao.usuario.value;
  return u != null && (u.acessoTotal || u.redePublica);
}

/// Quem perdeu a permissao com a rede publica ligada ainda consegue voltar.
bool mostraTrocaDeRede() => podeTrocarRede() || redePublicaEmUso();

bool redePublicaEmUso() =>
    bind.mainGetOptionSync(key: 'custom-rendezvous-server') == _hostPublico;

Future<void> trocarRede(BuildContext context) async {
  final publica = redePublicaEmUso();
  if (!publica && !podeTrocarRede()) return;
  final ok = await confirmar(
      context,
      publica
          ? 'Voltar pra rede da Hiperion'
          : 'Usar a rede pública do RustDesk',
      publica
          ? 'O app volta a usar o servidor da Hiperion. As conexões abertas caem e o ID pode levar alguns segundos pra ficar online.'
          : 'O app passa a usar o servidor público do RustDesk (fora da Hiperion), até você voltar. As conexões abertas caem e o ID pode levar alguns segundos pra ficar online.',
      sim: publica ? 'Voltar' : 'Usar a pública');
  if (!ok) return;
  if (publica) {
    final guardada = bind.mainGetLocalOption(key: _opcaoGuardada);
    final config =
        guardada.isEmpty ? ServerConfig() : ServerConfig.decode(guardada);
    await setServerConfig(null, null, config);
    await bind.mainSetLocalOption(key: _opcaoGuardada, value: '');
  } else {
    final atual = ServerConfig.fromOptions(
        jsonDecode(await bind.mainGetOptions()) as Map<String, dynamic>);
    await bind.mainSetLocalOption(key: _opcaoGuardada, value: atual.encode());
    await setServerConfig(
        null, null, ServerConfig(idServer: _hostPublico, key: _chavePublica));
  }
  if (context.mounted) {
    avisar(
        context,
        publica
            ? 'Rede da Hiperion de volta.'
            : 'Usando a rede pública do RustDesk.');
  }
}

// ultimo servidor que veio do painel ("host chave"), pra so aplicar quando mudar
const _opcaoDoPainel = 'hiperion-rede-painel';

/// Aplica o servidor que o admin definiu no painel (campo "rede" de /api/eu).
/// So mexe quando o valor do painel muda; vazio volta ao servidor que veio no app.
/// Com a rede publica ligada, guarda pra quando a pessoa voltar.
Future<void> aplicarRedeDoPainel(dynamic rede) async {
  final servidor = servidorDoPainel(rede);
  if (servidor == null) return;
  final (host, chave) = servidor;
  final novo = host.isEmpty ? '' : '$host $chave';
  if (bind.mainGetLocalOption(key: _opcaoDoPainel) == novo) return;
  // com proxy o teste direto nao vale; sem proxy, so troca se o servidor responder
  if (host.isNotEmpty &&
      !await bind.mainGetProxyStatus() &&
      !await servidorResponde(host)) {
    debugPrint('hiperion: servidor do painel nao responde, mantendo o atual');
    return;
  }
  final config =
      host.isEmpty ? ServerConfig() : ServerConfig(idServer: host, key: chave);
  if (redePublicaEmUso()) {
    await bind.mainSetLocalOption(
        key: _opcaoGuardada, value: host.isEmpty ? '' : config.encode());
  } else {
    await setServerConfig(null, null, config);
  }
  await bind.mainSetLocalOption(key: _opcaoDoPainel, value: novo);
}
