import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import 'coleta.dart';
import 'config.dart';
import 'estilo.dart';
import 'painel_api.dart';
import 'sessao.dart';

String get nomeDoApp =>
    Platform.resolvedExecutable.split(RegExp(r'[\\/]')).last.split('.').first;

String get _pasta => File(Platform.resolvedExecutable).parent.path;

/// O coletor roda dos arquivos do app em Arquivos de Programas, entao o app precisa estar instalado.
bool get _instalado => _pasta
    .toLowerCase()
    .startsWith((Platform.environment['ProgramFiles'] ?? '?').toLowerCase());

bool coletorLigado() =>
    Platform.isWindows &&
    File('${Platform.environment['ProgramData']}\\$nomeDoApp\\agente\\agente.json')
        .existsSync();

bool podeLigarColetor() =>
    Platform.isWindows && HiperionSessao.usuario.value?.acessoTotal == true;

/// Argumentos do instalador do coletor, que vem junto com o app.
List<String> argumentosColetor(Map<String, dynamic>? dados, String app) => [
      if (dados != null) ...[
        '-Dados',
        base64Encode(utf8.encode(jsonEncode(dados)))
      ] else ...[
        '-Remover',
        '-App',
        app
      ],
    ];

String comandoColetor(String script, List<String> args) {
  final linha =
      '-NoProfile -ExecutionPolicy Bypass -File "$script" ${args.join(' ')}'
          .replaceAll("'", "''");
  return "try { \$p = Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -Wait -PassThru "
      "-ArgumentList '$linha'; exit \$p.ExitCode } catch { exit 1223 }";
}

/// Formato do -EncodedCommand (base64 de UTF-16): as aspas do caminho com espaco nao se perdem.
String codificarComando(String comando) => base64Encode([
      for (final u in comando.codeUnits) ...[u & 0xff, u >> 8]
    ]);

/// Abre o instalador como administrador (o Windows pede a confirmacao) e espera terminar.
Future<String?> _rodar(Map<String, dynamic>? dados) async {
  final script = '$_pasta\\data\\flutter_assets\\assets\\coletor-instalar.ps1';
  final r = await Process.run('powershell.exe', [
    '-NoProfile',
    '-EncodedCommand',
    codificarComando(
        comandoColetor(script, argumentosColetor(dados, nomeDoApp))),
  ]);
  return switch (r.exitCode) {
    0 => null,
    1223 => 'A permissão de administrador do Windows não foi dada.',
    _ => 'O Windows não deixou instalar o coletor neste PC.',
  };
}

Future<void> monitorarEstePc(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const DialogoColetor());

class DialogoColetor extends StatefulWidget {
  const DialogoColetor({Key? key}) : super(key: key);

  @override
  State<DialogoColetor> createState() => _DialogoColetorState();
}

class _DialogoColetorState extends State<DialogoColetor> {
  final _pc = (Platform.environment['COMPUTERNAME'] ?? '').toUpperCase();
  List<Map<String, dynamic>>? _pessoas;
  int? _pessoa;
  late var _ligado = coletorLigado();
  var _etapa = '';
  var _erro = '';
  var _pronto = '';

  @override
  void initState() {
    super.initState();
    PainelApi.usuarios().then((l) {
      if (!mounted) return;
      setState(() {
        _pessoas = [
          for (final u in l)
            if (u['pc'] == null || u['pc'] == _pc)
              Map<String, dynamic>.from(u as Map)
        ];
        for (final u in _pessoas!) {
          if (u['pc'] == _pc) _pessoa = u['id'] as int;
        }
      });
    }, onError: (e) {
      if (mounted) setState(() => _erro = '$e');
    });
  }

  Future<void> _fazer(Future<void> Function() f) async {
    setState(() => _erro = '');
    try {
      await f();
    } catch (e) {
      _erro = '$e';
    }
    if (mounted) {
      setState(() {
        _etapa = '';
        _ligado = coletorLigado();
      });
    }
  }

  void _passo(String t) {
    if (mounted) setState(() => _etapa = t);
  }

  Future<void> _ligar() => _fazer(() async {
        _passo('Instalando o coletor…');
        final r = await PainelApi.ligarColetor(_pc, _pessoa!);
        final inicio = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final erro = await _rodar({
          'url': kPainelUrl,
          'token': r['token'],
          'pc': _pc,
          'funcionario': r['funcionario'],
          'app': nomeDoApp,
        });
        if (erro != null) throw PainelErro(erro);
        _passo('Esperando o primeiro registro chegar ao painel…');
        for (var i = 0; i < 18 && mounted; i++) {
          await Future.delayed(const Duration(seconds: 5));
          final s = await PainelApi.sinais(_pc, formatarDia(DateTime.now()));
          // folga pra diferenca entre o relogio deste PC e o do painel
          if (s.isNotEmpty && (s.last['ts'] as num) >= inicio - 60) {
            _pronto = 'Funcionando. O painel recebeu o registro deste PC às '
                '${horaSegundos(s.last['ts'])}.';
            return;
          }
        }
        throw PainelErro('O coletor foi instalado, mas nenhum registro chegou '
            'em 90 segundos. Confira a internet deste PC.');
      });

  Future<void> _desligar() => _fazer(() async {
        _passo('Desligando o coletor…');
        final erro = await _rodar(null);
        if (erro != null) throw PainelErro(erro);
        _pronto = 'Este PC não envia mais registros.';
      });

  @override
  Widget build(BuildContext context) {
    final pessoas = _pessoas;
    final ocupado = _etapa.isNotEmpty;
    return AlertDialog(
      title: const Text('Monitorar este PC'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('PC $_pc',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(
                'Use no PC da empresa. A cada minuto ele envia se há acesso '
                'remoto aberto e há quanto tempo o teclado e o mouse estão '
                'parados. Nada de tela, teclas, sites ou arquivos.',
                style: TextStyle(
                    fontSize: 13, height: 1.4, color: corSuave(context))),
            const SizedBox(height: 16),
            if (!_instalado)
              const Text('Instale o app neste PC antes de ativar.')
            else if (pessoas == null)
              const LinearProgressIndicator()
            else
              DropdownButtonFormField<int>(
                value: _pessoa,
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'Quem usa este PC'),
                items: [
                  for (final u in pessoas)
                    DropdownMenuItem(
                        value: u['id'] as int, child: Text('${u['nome']}'))
                ],
                onChanged: ocupado ? null : (v) => setState(() => _pessoa = v),
              ),
            if (ocupado) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(_etapa, style: const TextStyle(fontSize: 13)),
            ],
            if (_erro.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(_erro, style: const TextStyle(color: Colors.red)),
            ] else if (_pronto.isNotEmpty && !ocupado) ...[
              const SizedBox(height: 14),
              Row(children: [
                Icon(Icons.check_circle_outline,
                    size: 18, color: corStatus(context, 'presencial')),
                const SizedBox(width: 8),
                Expanded(child: Text(_pronto)),
              ]),
            ],
          ],
        ),
      ),
      actions: [
        if (_ligado)
          TextButton(
              onPressed: ocupado ? null : _desligar,
              child: const Text('Parar de monitorar')),
        TextButton(
            onPressed: ocupado ? null : () => Navigator.pop(context),
            child: const Text('Fechar')),
        ElevatedButton(
            onPressed:
                ocupado || !_instalado || _pessoa == null ? null : _ligar,
            child: Text(_ligado ? 'Reinstalar' : 'Ativar')),
      ],
    );
  }
}
