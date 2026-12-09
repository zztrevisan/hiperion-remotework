import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'painel_api.dart';
import 'sessao.dart';

const _anexoMaxBytes = 600 * 1024;

const _status = {
  'ativo': 'Ativo',
  'ausente': 'Ausente',
  'presencial': 'No escritório',
  'desconectado': 'Desconectado',
  'sem-sinal': 'Sem sinal',
  'almoco': 'Almoço',
};
const _situacao = {
  'pendente': 'Pendente',
  'aprovada': 'Aprovada',
  'recusada': 'Recusada',
};

String _tempo(dynamic seg) {
  final s = seg is num ? seg.toInt() : 0;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  return h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}min' : '${m}min';
}

String _hora(dynamic seg) {
  if (seg is! num) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(seg.toInt() * 1000);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String _formatarDia(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void abrirMonitor() {
  try {
    Get.find<DesktopTabController>().add(TabInfo(
        key: kTabMonitor,
        label: 'Monitor',
        selectedIcon: Icons.insights,
        unselectedIcon: Icons.insights_outlined,
        page: const HiperionMonitorPage(key: ValueKey(kTabMonitor))));
  } catch (e) {
    debugPrint('hiperion: nao abriu o monitor: $e');
  }
}

Future<void> _sair() async {
  try {
    Get.find<DesktopTabController>().closeBy(kTabMonitor);
  } catch (_) {}
  await HiperionSessao.sair();
}

/// Itens do painel da esquerda: abrir o monitor e sair.
class HiperionMenuLateral extends StatelessWidget {
  const HiperionMenuLateral({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (!HiperionSessao.necessaria) return const SizedBox.shrink();
    return Obx(() {
      final u = HiperionSessao.usuario.value;
      if (u == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 11, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: abrirMonitor,
              icon: const Icon(Icons.insights, size: 18),
              label: const Text('Monitor'),
            ),
            TextButton(
              onPressed: _sair,
              child: Text('Sair (${u.nome})', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      );
    });
  }
}

class HiperionMonitorPage extends StatefulWidget {
  const HiperionMonitorPage({Key? key}) : super(key: key);

  @override
  State<HiperionMonitorPage> createState() => _HiperionMonitorPageState();
}

class _HiperionMonitorPageState extends State<HiperionMonitorPage> {
  Timer? _timer;
  var _carregando = true;
  var _erro = '';
  Map<String, dynamic>? _meu;
  List<dynamic> _pcs = [];
  List<dynamic> _pendentes = [];

  UsuarioPainel? get _usuario => HiperionSessao.usuario.value;

  @override
  void initState() {
    super.initState();
    _atualizar();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _atualizar());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _atualizar() async {
    final u = _usuario;
    if (u == null) return;
    try {
      final meu = u.pc != null ? await PainelApi.meu() : null;
      final painel = u.admin ? await PainelApi.painel() : null;
      final pendentes = u.admin ? await PainelApi.pendentes() : <dynamic>[];
      if (!mounted) return;
      setState(() {
        _meu = meu;
        _pcs = painel == null ? [] : List<dynamic>.from(painel['pcs'] ?? []);
        _pendentes = pendentes;
        _erro = '';
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = '$e';
        _carregando = false;
      });
    }
  }

  Future<void> _acao(Future<void> Function() f, {String? sucesso}) async {
    try {
      await f();
      if (sucesso != null && mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(sucesso)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text('$e')));
      }
    }
    await _atualizar();
  }

  @override
  Widget build(BuildContext context) {
    final u = _usuario;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: u == null
          ? const SizedBox.shrink()
          : _carregando
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _atualizar,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text('Olá, ${u.nome}',
                              style: Theme.of(context).textTheme.titleLarge),
                        ),
                        if (u.admin)
                          TextButton.icon(
                            onPressed: () => launchUrl(Uri.parse(kPainelUrl)),
                            icon: const Icon(Icons.open_in_new, size: 18),
                            label: const Text('Abrir painel completo'),
                          ),
                        IconButton(
                          tooltip: 'Atualizar',
                          onPressed: _atualizar,
                          icon: const Icon(Icons.refresh),
                        ),
                      ]),
                      if (_erro.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(_erro,
                              style: const TextStyle(color: Colors.red)),
                        ),
                      if (u.pc == null && !u.admin)
                        const Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: Text(
                              'Seu usuário não está ligado a um PC. Peça ao administrador para vincular em Usuários.'),
                        ),
                      if (u.pc != null && _meu != null) ..._meuDia(context),
                      if (u.admin) ..._admin(context),
                    ],
                  ),
                ),
    );
  }

  Widget _titulo(BuildContext context, String texto) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(texto, style: Theme.of(context).textTheme.titleMedium),
      );

  List<Widget> _meuDia(BuildContext context) {
    final pc = _meu!['pc'] as Map<String, dynamic>?;
    final almocando = _meu!['almocando'] == true;
    final justificativas = List<dynamic>.from(_meu!['justificativas'] ?? []);
    return [
      _titulo(context, 'Meu dia'),
      if (pc == null)
        const Text('Nenhum sinal do seu PC hoje.')
      else
        Wrap(spacing: 24, runSpacing: 8, children: [
          _dado('Status', _status[pc['status']] ?? '${pc['status']}'),
          _dado('Ativo', _tempo(pc['ativo'])),
          _dado('Ausente', _tempo(pc['ausente'])),
          _dado('Justificado', _tempo(pc['justificado'])),
          _dado('Almoço', _tempo(pc['almoco'])),
          _dado('No escritório', _tempo(pc['presencial'])),
          _dado('Primeira conexão', _hora(pc['primeiraConexao'])),
          _dado('Última conexão', _hora(pc['ultimaConexao'])),
        ]),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: ElevatedButton.icon(
          onPressed: () => _acao(() => PainelApi.almoco(!almocando)),
          icon: Icon(almocando ? Icons.work_outline : Icons.restaurant),
          label: Text(almocando ? 'Voltar do almoço' : 'Sair para o almoço'),
        ),
      ),
      _titulo(context, 'Justificar ausência'),
      _FormJustificativa(
          enviar: (dia, minutos, motivo, anexo) => _acao(
              () => PainelApi.justificar(
                  dia: dia, minutos: minutos, motivo: motivo, anexo: anexo),
              sucesso: 'Justificativa enviada.')),
      if (justificativas.isNotEmpty) ...[
        _titulo(context, 'Minhas justificativas'),
        for (final j in justificativas)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${j['dia']} · ${j['minutos']} min · ${j['motivo']}'),
            subtitle: Text([
              _situacao[j['situacao']] ?? '${j['situacao']}',
              if (j['revisor'] != null) 'por ${j['revisor']}',
              if (j['observacao'] != null) '“${j['observacao']}”',
            ].join(' · ')),
          ),
      ],
    ];
  }

  List<Widget> _admin(BuildContext context) {
    return [
      _titulo(context, 'Justificativas pendentes'),
      if (_pendentes.isEmpty) const Text('Nenhuma justificativa pendente.'),
      for (final j in _pendentes)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${j['autor']} (${j['pc']}) · ${j['dia']} · ${j['minutos']} min'),
          subtitle: Text('${j['motivo']}'
              '${j['temAnexo'] == 1 || j['temAnexo'] == true ? ' · com anexo (veja no painel completo)' : ''}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton(
              onPressed: () => _acao(() => PainelApi.decidir(j['id'], true, ''),
                  sucesso: 'Aprovada.'),
              child: const Text('Aprovar'),
            ),
            TextButton(
              onPressed: () => _recusar(j['id']),
              child: const Text('Recusar'),
            ),
          ]),
        ),
      _titulo(context, 'PCs hoje'),
      if (_pcs.isEmpty) const Text('Nenhum PC mandou sinal ainda.'),
      if (_pcs.isNotEmpty)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('Funcionário')),
              DataColumn(label: Text('PC')),
              DataColumn(label: Text('Status')),
              DataColumn(label: Text('Ativo')),
              DataColumn(label: Text('Ausente')),
              DataColumn(label: Text('Almoço')),
              DataColumn(label: Text('Escritório')),
            ],
            rows: [
              for (final p in _pcs)
                DataRow(cells: [
                  DataCell(Text('${p['funcionario']}')),
                  DataCell(Text('${p['pc']}')),
                  DataCell(Text(_status[p['status']] ?? '${p['status']}')),
                  DataCell(Text(_tempo(p['ativo']))),
                  DataCell(Text(_tempo(p['ausente']))),
                  DataCell(Text(_tempo(p['almoco']))),
                  DataCell(Text(_tempo(p['presencial']))),
                ]),
            ],
          ),
        ),
    ];
  }

  Future<void> _recusar(int id) async {
    final obs = TextEditingController();
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recusar justificativa'),
        content: TextField(
          controller: obs,
          maxLength: 300,
          decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Recusar')),
        ],
      ),
    );
    final texto = obs.text.trim();
    obs.dispose();
    if (confirmou == true) {
      await _acao(() => PainelApi.decidir(id, false, texto), sucesso: 'Recusada.');
    }
  }

  Widget _dado(String rotulo, String valor) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(rotulo, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          Text(valor, style: const TextStyle(fontSize: 16)),
        ],
      );
}

class _FormJustificativa extends StatefulWidget {
  final Future<void> Function(String dia, int minutos, String motivo, String? anexo)
      enviar;
  const _FormJustificativa({required this.enviar});

  @override
  State<_FormJustificativa> createState() => _FormJustificativaState();
}

class _FormJustificativaState extends State<_FormJustificativa> {
  final _minutos = TextEditingController();
  final _motivo = TextEditingController();
  late String _dia = _dias.first;
  String? _anexo;
  var _enviando = false;
  var _aviso = '';

  // hoje e os 7 dias anteriores, como o painel aceita
  final List<String> _dias = [
    for (var i = 0; i <= 7; i++)
      _formatarDia(DateTime.now().subtract(Duration(days: i)))
  ];

  @override
  void dispose() {
    _minutos.dispose();
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _escolherFoto() async {
    final r = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png']);
    final caminho = r?.files.single.path;
    if (caminho == null) return;
    try {
      final anexo = await _reduzir(await File(caminho).readAsBytes());
      setState(() {
        _anexo = anexo;
        _aviso = anexo == null ? 'Não deu para usar essa imagem.' : '';
      });
    } catch (_) {
      setState(() => _aviso = 'Não deu para ler essa imagem.');
    }
  }

  // O painel so aceita JPEG de ate 600 KB: reduz para no maximo 1600 px
  static Future<String?> _reduzir(Uint8List bytes) async {
    final imagem = img.decodeImage(bytes);
    if (imagem == null) return null;
    final maior = imagem.width > imagem.height ? imagem.width : imagem.height;
    final reduzida = maior > 1600
        ? img.copyResize(imagem,
            width: imagem.width >= imagem.height ? 1600 : null,
            height: imagem.height > imagem.width ? 1600 : null)
        : imagem;
    for (final qualidade in [80, 60, 40]) {
      final jpeg = img.encodeJpg(reduzida, quality: qualidade);
      if (jpeg.length <= _anexoMaxBytes) {
        return 'data:image/jpeg;base64,${base64Encode(jpeg)}';
      }
    }
    return null;
  }

  Future<void> _enviar() async {
    final minutos = int.tryParse(_minutos.text.trim());
    final motivo = _motivo.text.trim();
    if (minutos == null || minutos < 1 || minutos > 720 || motivo.isEmpty) {
      setState(() => _aviso = 'Informe os minutos (1 a 720) e o motivo.');
      return;
    }
    setState(() {
      _enviando = true;
      _aviso = '';
    });
    await widget.enviar(_dia, minutos, motivo, _anexo);
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _minutos.clear();
      _motivo.clear();
      _anexo = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 16, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DropdownButton<String>(
            value: _dia,
            items: [
              for (final d in _dias) DropdownMenuItem(value: d, child: Text(d))
            ],
            onChanged: (d) => setState(() => _dia = d ?? _dia),
          ),
          SizedBox(
            width: 120,
            child: TextField(
              controller: _minutos,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Minutos'),
            ),
          ),
        ]),
        TextField(
          controller: _motivo,
          maxLength: 500,
          decoration: const InputDecoration(labelText: 'Motivo'),
        ),
        Row(children: [
          TextButton.icon(
            onPressed: _enviando ? null : _escolherFoto,
            icon: const Icon(Icons.attach_file, size: 18),
            label: Text(_anexo == null ? 'Anexar foto (opcional)' : 'Foto anexada'),
          ),
          if (_anexo != null)
            IconButton(
              tooltip: 'Tirar foto',
              onPressed: () => setState(() => _anexo = null),
              icon: const Icon(Icons.close, size: 18),
            ),
          const Spacer(),
          ElevatedButton(
            onPressed: _enviando ? null : _enviar,
            child: Text(_enviando ? 'Enviando…' : 'Enviar justificativa'),
          ),
        ]),
        if (_aviso.isNotEmpty)
          Text(_aviso, style: const TextStyle(color: Colors.red)),
      ],
    );
  }
}
