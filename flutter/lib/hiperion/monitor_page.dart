import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import 'estilo.dart';
import 'painel_api.dart';
import 'sessao.dart';

const _anexoMaxBytes = 600 * 1024;

const kSituacao = {
  'pendente': 'Pendente',
  'aprovada': 'Aprovada',
  'recusada': 'Recusada',
};

Color corSituacao(String s) => switch (s) {
      'aprovada' => corEtiqueta('presencial'),
      'recusada' => const Color(0xFFA33A3A),
      _ => corEtiqueta('ausente'),
    };

String _hoje() => formatarDia(DateTime.now());

Widget dado(BuildContext context, String rotulo, String valor,
        {String? status}) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (status != null) ...[
            Ponto(corStatus(context, status)),
            const SizedBox(width: 5)
          ],
          Text(rotulo,
              style: TextStyle(fontSize: 12, color: corSuave(context))),
        ]),
        Text(valor, style: const TextStyle(fontSize: 15)),
      ],
    );

/// Os tempos do dia de um PC, como nos cartoes do painel web.
Widget temposDoDia(BuildContext context, Map<String, dynamic> pc) => Wrap(
      spacing: 24,
      runSpacing: 10,
      children: [
        dado(context, 'Online', tempo(pc['ponto'])),
        dado(context, 'Início', hora(pc['entrada'])),
        dado(context, 'Fim',
            pc['noPonto'] == true ? 'online' : hora(pc['saida'])),
        dado(context, 'Ativo', tempo(pc['ativo']), status: 'ativo'),
        dado(context, 'Ausente', tempo(pc['ausente']), status: 'ausente'),
        dado(context, 'Justificado', tempo(pc['justificado'])),
        dado(context, 'Escritório', tempo(pc['presencial']),
            status: 'presencial'),
        dado(context, 'Almoço', tempo(pc['almoco']), status: 'almoco'),
        dado(context, 'Primeira conexão', hora(pc['primeiraConexao'])),
        dado(context, 'Última conexão', hora(pc['ultimaConexao'])),
      ],
    );

/// Linha do tempo do dia de um PC, carregada quando a linha e aberta.
class EventosDoDia extends StatefulWidget {
  final String pc;
  final String dia;
  const EventosDoDia({Key? key, required this.pc, required this.dia})
      : super(key: key);

  @override
  State<EventosDoDia> createState() => _EventosDoDiaState();
}

class _EventosDoDiaState extends State<EventosDoDia> {
  List<dynamic>? _eventos;
  var _erro = '';

  @override
  void initState() {
    super.initState();
    PainelApi.eventos(widget.pc, widget.dia).then((e) {
      if (mounted) setState(() => _eventos = e);
    }, onError: (e) {
      if (mounted) setState(() => _erro = '$e');
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_erro.isNotEmpty) return Text(_erro);
    final eventos = _eventos;
    if (eventos == null) {
      return const Padding(
          padding: EdgeInsets.all(8),
          child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2)));
    }
    if (eventos.isEmpty) return const Text('Nenhum evento neste dia.');
    return Wrap(spacing: 14, runSpacing: 6, children: [
      for (final e in eventos)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text(hora(e['ts']),
              style: TextStyle(fontSize: 12, color: corSuave(context))),
          const SizedBox(width: 5),
          Ponto(corStatus(context, '${e['status']}')),
          const SizedBox(width: 4),
          Text(kStatusNomes['${e['status']}'] ?? '${e['status']}',
              style: const TextStyle(fontSize: 12)),
        ]),
    ]);
  }
}

// ---------------------------------------------------------------- Hoje (admin)

class HojePage extends StatefulWidget {
  const HojePage({Key? key}) : super(key: key);

  @override
  State<HojePage> createState() => _HojePageState();
}

class _HojePageState extends State<HojePage> {
  String _dia = _hoje();
  Map<String, dynamic>? _dados;
  var _erro = '';
  var _filtro = '';
  final _busca = TextEditingController();
  final Set<String> _abertos = {};
  Timer? _timer;

  bool get _eHoje => _dia == _hoje();

  @override
  void initState() {
    super.initState();
    _atualizar();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (_eHoje) _atualizar();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _busca.dispose();
    super.dispose();
  }

  Future<void> _atualizar() async {
    try {
      final d = await PainelApi.painel(dia: _dia);
      if (!mounted) return;
      setState(() {
        _dados = d;
        _erro = '';
      });
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  void _irPara(DateTime d) {
    final hoje = DateTime.now();
    if (d.isAfter(hoje)) return;
    setState(() {
      _dia = formatarDia(d);
      _dados = null;
      _filtro = '';
      _abertos.clear();
    });
    _atualizar();
  }

  DateTime get _data => DateTime.tryParse(_dia) ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    return PaginaHiperion(
      titulo: _eHoje ? 'Hoje' : 'Dia',
      subtitulo: diaLegivel(_dia),
      acoes: [
        IconButton(
            tooltip: 'Dia anterior',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _irPara(_data.subtract(const Duration(days: 1)))),
        IconButton(
          tooltip: 'Escolher dia',
          icon: const Icon(Icons.calendar_today, size: 18),
          onPressed: () async {
            final d = await showDatePicker(
                context: context,
                initialDate: _data,
                firstDate: DateTime(2024),
                lastDate: DateTime.now());
            if (d != null) _irPara(d);
          },
        ),
        IconButton(
            tooltip: 'Próximo dia',
            icon: const Icon(Icons.chevron_right),
            onPressed: _eHoje
                ? null
                : () => _irPara(_data.add(const Duration(days: 1)))),
        if (!_eHoje)
          TextButton(
              onPressed: () => _irPara(DateTime.now()),
              child: const Text('Hoje')),
        IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _atualizar),
      ],
      corpo: _corpo(),
    );
  }

  Widget _corpo() {
    final dados = _dados;
    if (dados == null) {
      return _erro.isEmpty
          ? const Carregando()
          : AvisoErro(_erro, tentar: _atualizar);
    }
    final pcs = [
      for (final p in (dados['pcs'] as List? ?? []))
        Map<String, dynamic>.from(p as Map)
    ];
    final contagem = <String, int>{};
    for (final p in pcs) {
      contagem['${p['status']}'] = (contagem['${p['status']}'] ?? 0) + 1;
    }
    final termo = _busca.text.trim().toLowerCase();
    final visiveis = pcs
        .where((p) =>
            (!_eHoje || _filtro.isEmpty || p['status'] == _filtro) &&
            (termo.isEmpty ||
                '${p['funcionario']} ${p['pc']}'.toLowerCase().contains(termo)))
        .toList()
      ..sort((a, b) {
        final oa = kStatusOrdem.indexOf('${a['status']}');
        final ob = kStatusOrdem.indexOf('${b['status']}');
        if (_eHoje && oa != ob) return oa.compareTo(ob);
        return '${a['funcionario']}'.compareTo('${b['funcionario']}');
      });

    Widget filtro(String chave, String texto, int n) => Padding(
          padding: const EdgeInsets.only(right: 6, bottom: 6),
          child: ChoiceChip(
            showCheckmark: false,
            selected: _filtro == chave,
            onSelected: (_) => setState(() => _filtro = chave),
            avatar: chave.isEmpty ? null : Ponto(corStatus(context, chave)),
            label: Text('$texto  $n'),
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        if (_erro.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_erro, style: const TextStyle(color: Colors.red)),
          ),
        if (_eHoje)
          Wrap(children: [
            filtro('', 'Todos', pcs.length),
            for (final s in kStatusOrdem)
              if ((contagem[s] ?? 0) > 0)
                filtro(s, kStatusNomes[s] ?? s, contagem[s] ?? 0),
          ]),
        const SizedBox(height: 4),
        TextField(
          controller: _busca,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Buscar por nome ou PC',
            prefixIcon: const Icon(Icons.search, size: 18),
            isDense: true,
            filled: true,
            fillColor: corCaixa(context),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 8),
        if (pcs.isEmpty)
          Vazio(_eHoje
              ? 'Nenhum PC mandou sinal ainda hoje.'
              : 'Nenhum PC teve atividade neste dia.')
        else if (visiveis.isEmpty)
          const Vazio('Nenhum PC com esse filtro.')
        else
          responsivo((estreito) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!estreito) _cabecalho(),
                  for (final p in visiveis) _linha(p, estreito),
                ],
              )),
      ],
    );
  }

  Widget _cabecalho() {
    final estilo = TextStyle(fontSize: 12, color: corSuave(context));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(flex: 3, child: Text('Funcionário', style: estilo)),
        if (_eHoje) SizedBox(width: 130, child: Text('Agora', style: estilo)),
        Expanded(flex: 4, child: Text('Tempo do dia', style: estilo)),
        SizedBox(
            width: 64,
            child: Text('Ativo', textAlign: TextAlign.right, style: estilo)),
      ]),
    );
  }

  Widget _linha(Map<String, dynamic> p, bool estreito) {
    final pc = '${p['pc']}';
    final aberto = _abertos.contains(pc);
    final status = '${p['status']}';
    final apagado =
        _eHoje && (status == 'sem-sinal' || status == 'desconectado');
    final momento = _eHoje
        ? '${status == 'sem-sinal' ? 'Último sinal às' : 'Desde'} ${hora(p['desde'])}'
        : pc;
    final ponto =
        p['noPonto'] == true ? ' · online desde ${hora(p['entrada'])}' : '';
    final nome = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${p['funcionario']}',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14)),
        Text('${_eHoje ? '$pc · $momento' : momento}$ponto',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: corSuave(context))),
      ],
    );
    final ativo = Text(tempo(p['ativo']),
        textAlign: TextAlign.right, style: const TextStyle(fontSize: 14));
    final Widget resumo = estreito
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: nome),
              if (_eHoje) ...[
                const SizedBox(width: 8),
                Etiqueta.status(status),
              ],
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: BarraDia(p)),
              const SizedBox(width: 10),
              ativo,
            ]),
          ])
        : Row(children: [
            Expanded(flex: 3, child: nome),
            if (_eHoje)
              SizedBox(
                  width: 130,
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: Etiqueta.status(status))),
            Expanded(flex: 4, child: BarraDia(p)),
            SizedBox(width: 64, child: ativo),
          ]);
    return Container(
      decoration: BoxDecoration(
          border: Border(top: BorderSide(color: corLinha(context)))),
      child: Column(children: [
        InkWell(
          onTap: () =>
              setState(() => aberto ? _abertos.remove(pc) : _abertos.add(pc)),
          child: Opacity(
            opacity: apagado ? 0.6 : 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: resumo,
            ),
          ),
        ),
        if (aberto)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                temposDoDia(context, p),
                const SizedBox(height: 12),
                EventosDoDia(key: ValueKey('$pc$_dia'), pc: pc, dia: _dia),
              ],
            ),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Meu dia (funcionario)

class MeuDiaPage extends StatefulWidget {
  const MeuDiaPage({Key? key}) : super(key: key);

  @override
  State<MeuDiaPage> createState() => _MeuDiaPageState();
}

class _MeuDiaPageState extends State<MeuDiaPage> {
  Map<String, dynamic>? _meu;
  var _erro = '';
  Timer? _timer;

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
    if (HiperionSessao.usuario.value?.pc == null) return;
    try {
      final meu = await PainelApi.meu();
      if (mounted) {
        setState(() {
          _meu = meu;
          _erro = '';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  Future<void> _acao(Future<void> Function() f, {String? sucesso}) async {
    try {
      await f();
      if (sucesso != null && mounted) avisar(context, sucesso);
    } catch (e) {
      if (mounted) avisar(context, '$e');
    }
    await _atualizar();
  }

  @override
  Widget build(BuildContext context) {
    final u = HiperionSessao.usuario.value;
    return PaginaHiperion(
      titulo: 'Meu dia',
      subtitulo: diaLegivel(_hoje()),
      acoes: [
        IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _atualizar),
      ],
      corpo: u?.pc == null
          ? const Vazio(
              'Seu usuário não está ligado a um PC. Peça ao administrador para ligar em Usuários.')
          : _meu == null
              ? (_erro.isEmpty
                  ? const Carregando()
                  : AvisoErro(_erro, tentar: _atualizar))
              : _corpo(context),
    );
  }

  Widget _titulo(String texto) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(texto,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
      );

  Widget _corpo(BuildContext context) {
    final meu = _meu!;
    final pc = meu['pc'] is Map ? Map<String, dynamic>.from(meu['pc']) : null;
    final almocando = meu['almocando'] == true;
    final justificativas = List<dynamic>.from(meu['justificativas'] ?? []);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        if (_erro.isNotEmpty)
          Text(_erro, style: const TextStyle(color: Colors.red)),
        const SizedBox(height: 8),
        _ponto(List<dynamic>.from(meu['pontos'] ?? [])),
        const SizedBox(height: 16),
        _cartao(
          icone: Icons.computer_outlined,
          titulo: 'Seu PC hoje',
          filhos: [
            if (pc == null)
              Text('Nenhum sinal do seu PC hoje.',
                  style: TextStyle(color: corSuave(context)))
            else ...[
              Row(children: [
                Etiqueta.status('${pc['status']}'),
                const SizedBox(width: 10),
                Text('desde ${hora(pc['desde'])}',
                    style: TextStyle(color: corSuave(context))),
              ]),
              const SizedBox(height: 12),
              BarraDia(pc),
              const SizedBox(height: 14),
              temposDoDia(context, pc),
            ],
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: corStatus(context, 'almoco'),
                  side: BorderSide(color: corStatus(context, 'almoco')),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
              onPressed: () => _acao(() => PainelApi.almoco(!almocando)),
              icon: Icon(
                  almocando ? Icons.work_outline : Icons.restaurant_outlined,
                  size: 18),
              label:
                  Text(almocando ? 'Voltar do almoço' : 'Sair para o almoço'),
            ),
          ],
        ),
        _titulo('Justificar ausência'),
        FormJustificativa(
            enviar: (dia, minutos, motivo, anexo) => _acao(
                () => PainelApi.justificar(
                    dia: dia, minutos: minutos, motivo: motivo, anexo: anexo),
                sucesso: 'Justificativa enviada para aprovação.')),
        _titulo('Minhas justificativas'),
        if (justificativas.isEmpty)
          const Vazio('Você ainda não mandou justificativas.')
        else
          for (final j in justificativas)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: corLinha(context)))),
              child: responsivo((estreito) => Row(children: [
                    if (!estreito) ...[
                      SizedBox(
                          width: 110, child: Text(diaLegivel('${j['dia']}'))),
                      SizedBox(width: 70, child: Text('${j['minutos']} min')),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (estreito)
                            Text(
                                '${diaLegivel('${j['dia']}')} · ${j['minutos']} min',
                                style: TextStyle(
                                    fontSize: 12, color: corSuave(context))),
                          Text('${j['motivo']}'),
                          if (j['observacao'] != null || j['revisor'] != null)
                            Text(
                                [
                                  if (j['revisor'] != null)
                                    'por ${j['revisor']}',
                                  if (j['observacao'] != null)
                                    '“${j['observacao']}”',
                                ].join(' · '),
                                style: TextStyle(
                                    fontSize: 12, color: corSuave(context))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Etiqueta(
                        kSituacao['${j['situacao']}'] ?? '${j['situacao']}',
                        corSituacao('${j['situacao']}')),
                  ])),
            ),
      ],
    );
  }
}

extension on _MeuDiaPageState {
  Widget _cartao(
          {required IconData icone,
          required String titulo,
          required List<Widget> filhos}) =>
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            border: Border.all(color: corLinha(context)),
            borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icone, size: 20, color: corMarca(context)),
              const SizedBox(width: 8),
              Text(titulo,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w500)),
            ]),
            const SizedBox(height: 14),
            ...filhos,
          ],
        ),
      );

  Widget _ponto(List<dynamic> pontos) {
    final agora = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    int seg(dynamic v) => v is num ? v.toInt() : 0;
    final aberto = pontos.isNotEmpty && pontos.last['saida'] == null;
    final total = pontos.fold<int>(
        0,
        (s, p) =>
            s +
            (p['saida'] == null ? agora : seg(p['saida'])) -
            seg(p['entrada']));
    final verde = corStatus(context, 'presencial');
    final suave = corSuave(context);
    final vermelho = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFEF8A8A)
        : const Color(0xFFB3261E);
    final botao = aberto
        ? OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                foregroundColor: vermelho,
                side: BorderSide(color: vermelho),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
            onPressed: () async {
              if (!await confirmar(context, 'Encerrar a atividade online',
                  'Encerrar agora, às ${hora(agora)}? Lembre de bater o ponto de saída no Flash.',
                  sim: 'Encerrar')) return;
              await _acao(() => PainelApi.ponto(false),
                  sucesso: 'Atividade encerrada às ${hora(agora)}.');
            },
            icon: const Icon(Icons.stop_circle_outlined, size: 18),
            label: const Text('Encerrar atividade'),
          )
        : ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
                backgroundColor: kCorMarca,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
            onPressed: () => _acao(() => PainelApi.ponto(true),
                sucesso:
                    'Atividade iniciada às ${hora(agora)}. Lembre de bater o ponto no Flash.'),
            icon: const Icon(Icons.play_circle_outline, size: 18),
            label: const Text('Iniciar atividade'),
          );
    return _cartao(
      icone: Icons.timer_outlined,
      titulo: 'Atividade online',
      filhos: [
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tempo(total),
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Ponto(aberto ? verde : suave, tamanho: 9),
                  const SizedBox(width: 6),
                  Text(
                      aberto
                          ? 'Online desde ${hora(pontos.last['entrada'])}'
                          : pontos.isEmpty
                              ? 'Você ainda não iniciou hoje'
                              : 'Encerrada',
                      style: TextStyle(color: suave)),
                ]),
              ],
            ),
            botao,
          ],
        ),
        if (pontos.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final p in pontos)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: corCaixa(context),
                    borderRadius: BorderRadius.circular(999)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.schedule, size: 14, color: suave),
                  const SizedBox(width: 5),
                  Text(
                      '${hora(p['entrada'])} – ${p['saida'] == null ? 'agora' : hora(p['saida'])}${p['automatica'] == true ? ' (encerrada sozinha)' : ''}',
                      style: const TextStyle(fontSize: 12)),
                ]),
              ),
          ]),
        ],
        const SizedBox(height: 14),
        _avisoFlash(),
      ],
    );
  }

  Widget _avisoFlash() {
    final cor = corStatus(context, 'ausente');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: cor.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, size: 18, color: cor),
        const SizedBox(width: 10),
        const Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: 'Isto não é o seu ponto. ',
                style: TextStyle(fontWeight: FontWeight.w600)),
            TextSpan(
                text:
                    'Aqui é só o monitoramento da sua atividade no RemoteWork. Continue batendo o ponto no Flash, na entrada e na saída.'),
          ])),
        ),
      ]),
    );
  }
}

class FormJustificativa extends StatefulWidget {
  final Future<void> Function(
      String dia, int minutos, String motivo, String? anexo) enviar;
  const FormJustificativa({Key? key, required this.enviar}) : super(key: key);

  @override
  State<FormJustificativa> createState() => _FormJustificativaState();
}

class _FormJustificativaState extends State<FormJustificativa> {
  final _minutos = TextEditingController();
  final _motivo = TextEditingController();
  late String _dia = _dias.first;
  String? _anexo;
  var _enviando = false;
  var _aviso = '';

  // hoje e os 7 dias anteriores, como o painel aceita
  final List<String> _dias = [
    for (var i = 0; i <= 7; i++)
      formatarDia(DateTime.now().subtract(Duration(days: i)))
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: corCaixa(context), borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<String>(
                    value: _dia,
                    decoration: const InputDecoration(labelText: 'Dia'),
                    items: [
                      for (final d in _dias)
                        DropdownMenuItem(value: d, child: Text(diaLegivel(d)))
                    ],
                    onChanged: (d) => setState(() => _dia = d ?? _dia),
                  ),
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
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  TextButton.icon(
                    onPressed: _enviando ? null : _escolherFoto,
                    icon: const Icon(Icons.attach_file, size: 18),
                    label: Text(_anexo == null
                        ? 'Comprovante (foto ou print, opcional)'
                        : 'Foto anexada'),
                  ),
                  if (_anexo != null)
                    IconButton(
                      tooltip: 'Remover foto',
                      onPressed: () => setState(() => _anexo = null),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                ]),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: kCorMarca,
                      foregroundColor: Colors.white),
                  onPressed: _enviando ? null : _enviar,
                  child:
                      Text(_enviando ? 'Enviando…' : 'Enviar para aprovação'),
                ),
              ]),
          if (_aviso.isNotEmpty)
            Text(_aviso, style: const TextStyle(color: Colors.red)),
        ],
      ),
    );
  }
}
