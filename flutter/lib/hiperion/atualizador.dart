import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'coletor.dart';
import 'estilo.dart';
import 'navegacao.dart';
import 'painel_api.dart';
import 'sessao.dart';

String get _pastaAtualizador =>
    '${Platform.environment['ProgramData']}\\$nomeDoApp\\atualizador';

/// Versao nova liberada pelo Admin, maior que a deste app. So no Windows.
class HiperionAtualizador {
  static final nova = Rx<Map<String, dynamic>?>(null);
  static Timer? _timer;
  static int _numero = 0;

  static void iniciar() {
    if (!Platform.isWindows || _timer != null) return;
    conferir();
    _timer = Timer.periodic(const Duration(minutes: 30), (_) => conferir());
  }

  static Future<void> conferir() async {
    if (!HiperionSessao.logado.value) return;
    try {
      _numero = int.tryParse(
              (await rootBundle.loadString('assets/hiperion-build.txt'))
                  .trim()) ??
          0;
      final v = await PainelApi.versaoDoApp();
      nova.value = temVersaoNova(v, _numero) ? v : null;
      final pc = Platform.environment['COMPUTERNAME'] ?? '';
      if (pc.isNotEmpty) await PainelApi.contarVersao(pc, _numero);
    } catch (e) {
      debugPrint('hiperion: nao deu pra conferir a versao: $e');
    }
  }

  /// Pede pro atualizador do sistema instalar e acompanha ate o app ser fechado por ele.
  /// Devolve o erro; se der certo, nao volta, porque o instalador encerra este processo.
  static Future<String?> instalar(void Function(String) aoMudar) async {
    final v = nova.value!;
    aoMudar('Preparando…');
    final inicio = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final link = await PainelApi.linkDoApp((v['id'] as num).toInt());
    try {
      await File('$_pastaAtualizador\\pedido\\link.txt').writeAsString(link);
    } on FileSystemException {
      return 'Este PC não tem o atualizador. Instale a versão nova uma vez pelo instalador.';
    }
    await _reabrirDepois(inicio);
    final r = await Process.run(
        'schtasks.exe', ['/run', '/tn', '$nomeDoApp Atualizador']);
    if (r.exitCode != 0) {
      return 'O Windows não deixou iniciar o atualizador.';
    }
    for (var i = 0; i < 900; i++) {
      await Future.delayed(const Duration(seconds: 1));
      final e = await _estado();
      if (e == null || (e['quando'] as num) < inicio - 2) continue;
      switch (e['etapa']) {
        case 'baixando':
          aoMudar('Baixando a versão nova…');
        case 'instalando':
          aoMudar('Instalando. O app vai fechar e abrir de novo sozinho…');
        case 'erro':
          return '${e['mensagem']}';
        case 'pronto':
          return null;
      }
    }
    return 'A atualização demorou demais. Tente de novo.';
  }

  static Future<Map<String, dynamic>?> _estado() async {
    try {
      return jsonDecode(
          await File('$_pastaAtualizador\\estado.json').readAsString());
    } catch (_) {
      return null; // ainda nao existe, ou o atualizador esta escrevendo
    }
  }

  // o instalador fecha o app; este ajudante fica de fora e abre de novo no fim
  static Future<void> _reabrirDepois(int inicio) => Process.start(
      'powershell.exe',
      [
        '-NoProfile',
        '-WindowStyle',
        'Hidden',
        '-EncodedCommand',
        codificarComando(comandoReabrir(Platform.resolvedExecutable,
            '$_pastaAtualizador\\estado.json', inicio)),
      ],
      mode: ProcessStartMode.detached);
}

bool temVersaoNova(Map<String, dynamic>? v, int numero) =>
    v != null && v['numero'] is num && (v['numero'] as num) > numero;

String comandoReabrir(String exe, String estado, int inicio) {
  String q(String s) => "'${s.replaceAll("'", "''")}'";
  return 'for (\$i = 0; \$i -lt 900; \$i++) { Start-Sleep 1; '
      'try { \$e = Get-Content ${q(estado)} -Raw | ConvertFrom-Json } catch { continue }; '
      'if (\$e.quando -lt ${inicio - 2}) { continue }; '
      "if (\$e.etapa -eq 'erro') { exit }; "
      "if (\$e.etapa -eq 'pronto') { Start-Sleep 2; Start-Process ${q(exe)}; exit } }";
}

/// Aviso na barra lateral, so quando ha versao nova.
class AvisoAtualizacao extends StatefulWidget {
  const AvisoAtualizacao({Key? key}) : super(key: key);

  @override
  State<AvisoAtualizacao> createState() => _AvisoAtualizacaoState();
}

class _AvisoAtualizacaoState extends State<AvisoAtualizacao> {
  @override
  void initState() {
    super.initState();
    HiperionAtualizador.iniciar();
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final v = HiperionAtualizador.nova.value;
        if (v == null) return const SizedBox.shrink();
        return CartaoAtualizacao(
            compacto: barraCompacta(context),
            aoTocar: () => showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) => DialogoAtualizar(v)));
      });
}

class CartaoAtualizacao extends StatelessWidget {
  final bool compacto;
  final VoidCallback aoTocar;
  const CartaoAtualizacao(
      {Key? key, required this.compacto, required this.aoTocar})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (compacto) {
      return IconButton(
          tooltip: 'Atualizar o app',
          icon: Icon(Icons.system_update_alt, color: corMarca(context)),
          onPressed: aoTocar);
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
          color: corMarca(context).withOpacity(0.14),
          borderRadius: BorderRadius.circular(10)),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Versão nova disponível',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: corTexto(context))),
            const SizedBox(height: 8),
            ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: kCorMarca,
                    foregroundColor: Colors.white,
                    elevation: 0),
                onPressed: aoTocar,
                child: const Text('Atualizar')),
          ]),
    );
  }
}

class DialogoAtualizar extends StatefulWidget {
  final Map<String, dynamic> versao;
  const DialogoAtualizar(this.versao, {Key? key}) : super(key: key);

  @override
  State<DialogoAtualizar> createState() => _DialogoAtualizarState();
}

class _DialogoAtualizarState extends State<DialogoAtualizar> {
  var _etapa = '';
  var _erro = '';

  Future<void> _atualizar() async {
    setState(() => _erro = '');
    String? erro;
    try {
      erro = await HiperionAtualizador.instalar((t) {
        if (mounted) setState(() => _etapa = t);
      });
    } catch (e) {
      erro = '$e';
    }
    if (!mounted) return;
    if (erro == null) {
      await HiperionAtualizador.conferir();
      if (mounted) Navigator.pop(context);
      return;
    }
    setState(() {
      _etapa = '';
      _erro = erro!;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ocupado = _etapa.isNotEmpty;
    return AlertDialog(
      title: const Text('Atualizar o app'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Versão h${widget.versao['numero']}, '
                '${tamanho(widget.versao['tamanho'])}. O app fecha, atualiza e '
                'abre de novo sozinho. As conexões abertas neste PC caem, então '
                'salve o que estiver fazendo.'),
            if (ocupado) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(_etapa, style: const TextStyle(fontSize: 13)),
            ],
            if (_erro.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(_erro, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: ocupado ? null : () => Navigator.pop(context),
            child: const Text('Agora não')),
        ElevatedButton(
            onPressed: ocupado ? null : _atualizar,
            child: const Text('Atualizar agora')),
      ],
    );
  }
}
