import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import 'coleta.dart';
import 'coletor.dart';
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
    return Column(children: [
      for (final (i, e) in eventos.indexed)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 44,
                child: Text(hora(e['ts']),
                    style: TextStyle(fontSize: 13, color: corSuave(context)))),
            Column(children: [
              const SizedBox(height: 4),
              Ponto(corStatus(context, '${e['status']}'), tamanho: 10),
              if (i < eventos.length - 1)
                Expanded(
                    child: Container(
                        width: 2,
                        margin: const EdgeInsets.only(top: 4),
                        color: corLinha(context))),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(kStatusNomes['${e['status']}'] ?? '${e['status']}',
                    style: const TextStyle(fontSize: 13)),
              ),
            ),
          ]),
        ),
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
  DateTime? _quando;
  var _erro = '';
  var _filtro = '';
  final _busca = TextEditingController();
  Timer? _timer;

  bool get _eHoje => _dia == _hoje();

  @override
  void initState() {
    super.initState();
    _atualizar();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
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
        _quando = DateTime.now();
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
    });
    _atualizar();
  }

  DateTime get _data => DateTime.tryParse(_dia) ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kLarguraMaxima),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                child: _cabecalho()),
            Expanded(child: _corpo()),
          ],
        ),
      ),
    );
  }

  Widget _cabecalho() {
    return Row(children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_eHoje ? 'Equipe hoje' : 'Equipe no dia',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(
                [
                  diaLegivel(_dia),
                  if (_eHoje && _quando != null)
                    'atualizado às ${hora(_quando!.millisecondsSinceEpoch ~/ 1000)}',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: corSuave(context))),
          ],
        ),
      ),
      if (!_eHoje)
        TextButton(
            style: TextButton.styleFrom(foregroundColor: corMarca(context)),
            onPressed: () => _irPara(DateTime.now()),
            child: const Text('Hoje')),
      _botaoDia('Dia anterior', Icons.chevron_left,
          () => _irPara(_data.subtract(const Duration(days: 1)))),
      _botaoDia('Escolher dia', Icons.calendar_today_outlined, () async {
        final d = await showDatePicker(
            context: context,
            initialDate: _data,
            firstDate: DateTime(2024),
            lastDate: DateTime.now());
        if (d != null) _irPara(d);
      }),
      _botaoDia('Próximo dia', Icons.chevron_right,
          _eHoje ? null : () => _irPara(_data.add(const Duration(days: 1)))),
      _botaoDia('Atualizar', Icons.refresh, _atualizar),
    ]);
  }

  Widget _botaoDia(String dica, IconData icone, VoidCallback? aoTocar) =>
      IconButton(
        tooltip: dica,
        visualDensity: VisualDensity.compact,
        icon: Icon(icone,
            size: 18,
            color: corSuave(context).withOpacity(aoTocar == null ? 0.3 : 0.7)),
        onPressed: aoTocar,
      );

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
    final semColeta = [
      for (final p in (dados['semColeta'] as List? ?? []))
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

    return LayoutBuilder(builder: (context, c) {
      const vao = 12.0;
      final util = c.maxWidth - 40;
      final colunas = (util / 250).floor().clamp(1, 4);
      final largura = (util - vao * (colunas - 1)) / colunas;
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          if (_erro.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_erro, style: const TextStyle(color: Colors.red)),
            ),
          if (pcs.isEmpty)
            AvisoColeta(
                'Nenhum PC está sendo monitorado ainda',
                'Abra o app no PC da empresa, entre com um usuário Admin e '
                    'escolha “Monitorar este PC” no menu da sua conta, no canto '
                    'de baixo. Os registros começam na hora.',
                botao: podeLigarColetor() ? 'Monitorar este PC' : null,
                aoTocar: () async {
              await monitorarEstePc(context);
              _atualizar();
            })
          else if (_eHoje) ...[
            _equipe(pcs, contagem),
            const SizedBox(height: 12),
          ],
          if (pcs.isNotEmpty)
            TextField(
              controller: _busca,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 14),
              decoration: decoracaoCampo(
                  context, 'Buscar pessoa ou PC', Icons.search,
                  fim: _busca.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpar',
                          icon: Icon(Icons.close,
                              size: 16, color: corSuave(context)),
                          onPressed: () => setState(_busca.clear))),
            ),
          if (pcs.isNotEmpty && visiveis.isEmpty)
            const Vazio('Ninguém com esse filtro.')
          else if (pcs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Wrap(spacing: vao, runSpacing: vao, children: [
                for (final p in visiveis) _cartao(p, largura),
              ]),
            ),
          if (semColeta.isNotEmpty && _filtro.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 10),
              child: Text('Sem coleta · ${semColeta.length}',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: corSuave(context))),
            ),
            Wrap(spacing: vao, runSpacing: vao, children: [
              for (final p in semColeta) _cartaoSemColeta(p, largura),
            ]),
          ],
        ],
      );
    });
  }

  /// A equipe numa barra so; a legenda filtra a lista.
  Widget _equipe(List<Map<String, dynamic>> pcs, Map<String, int> contagem) {
    final total = pcs.length;
    final ultimo =
        pcs.fold<num>(0, (m, p) => math.max(m, _seg(p, 'ultimoSinal')));
    final trabalhando =
        (contagem['ativo'] ?? 0) + (contagem['presencial'] ?? 0);
    final presentes = [
      for (final s in const [
        'ativo',
        'presencial',
        'almoco',
        'ausente',
        'desconectado',
        'sem-sinal'
      ])
        if ((contagem[s] ?? 0) > 0) (s, contagem[s] ?? 0)
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
          color: corMarca(context).withOpacity(0.1),
          borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(children: [
          TextSpan(
              text: '$trabalhando',
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: corTexto(context))),
          TextSpan(
              text: ' de $total trabalhando agora',
              style: TextStyle(fontSize: 15, color: corTexto(context))),
        ])),
        const SizedBox(height: 10),
        Row(children: [
          for (final (i, (s, n)) in presentes.indexed) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              flex: n,
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                    color: corStatus(context, s).withOpacity(
                        _filtro.isEmpty || _filtro == s ? 1 : 0.25),
                    borderRadius: BorderRadius.circular(5)),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 8),
        Transform.translate(
          offset: const Offset(-8, 0),
          child: Wrap(runSpacing: 2, children: [
            for (final (s, n) in presentes) _legenda(s, n),
          ]),
        ),
        const SizedBox(height: 4),
        Text('Último registro recebido às ${horaSegundos(ultimo)}',
            style: TextStyle(fontSize: 12, color: corSuave(context))),
      ]),
    );
  }

  Widget _legenda(String status, int n) {
    final sel = _filtro == status;
    return Material(
      color: sel ? corMarca(context).withOpacity(0.2) : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _filtro = sel ? '' : status),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Ponto(corStatus(context, status)),
            const SizedBox(width: 6),
            Text('${kStatusNomes[status] ?? status} ',
                style: TextStyle(fontSize: 13, color: corTexto(context))),
            Text('$n',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: corTexto(context))),
            if (sel) ...[
              const SizedBox(width: 4),
              Icon(Icons.close, size: 14, color: corSuave(context)),
            ],
          ]),
        ),
      ),
    );
  }

  static num _seg(Map<String, dynamic> p, String k) =>
      p[k] is num ? p[k] as num : 0;

  bool _fora(Map<String, dynamic> p) =>
      _eHoje && (p['status'] == 'sem-sinal' || p['status'] == 'desconectado');

  Widget _avatar(Map<String, dynamic> p) {
    final status = '${p['status']}';
    return AvatarPessoa('${p['funcionario']}',
        cor: _fora(p) ? corSuave(context) : corMarca(context),
        corPonto: _eHoje ? corStatus(context, status) : Colors.grey,
        dica: _eHoje ? kStatusNomes[status] ?? status : '${p['pc']}');
  }

  Widget _situacao(Map<String, dynamic> p) {
    final status = '${p['status']}';
    return Text(
        _eHoje
            ? '${kStatusNomes[status] ?? status} desde ${hora(p['desde'])}'
            : '${p['pc']}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: 12,
            color: !_eHoje || _fora(p)
                ? corSuave(context)
                : corStatus(context, status)));
  }

  Widget _cartao(Map<String, dynamic> p, double largura) {
    // quem passou o dia no escritorio nao tem tempo ativo no acesso remoto
    final escritorio = _seg(p, 'ativo') == 0 && _seg(p, 'presencial') > 0;
    final suave = TextStyle(fontSize: 12, color: corSuave(context));
    return SizedBox(
      width: largura,
      child: Material(
        color: corCaixa(context),
        shape: RoundedRectangleBorder(
            side: BorderSide(color: corLinha(context)),
            borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _detalhes(p),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  _avatar(p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p['funcionario']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: _fora(p)
                                    ? corSuave(context)
                                    : corTexto(context))),
                        const SizedBox(height: 2),
                        _situacao(p),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(tempo(p[escritorio ? 'presencial' : 'ativo']),
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: _fora(p)
                                  ? corSuave(context)
                                  : corTexto(context))),
                      const SizedBox(width: 5),
                      Text(escritorio ? 'no escritório' : 'ativo',
                          style: suave),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _eHoje
                            ? Text('${p['pc']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: suave)
                            : const SizedBox.shrink(),
                      ),
                    ]),
                const SizedBox(height: 8),
                BarraDia(p, altura: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cartaoSemColeta(Map<String, dynamic> p, double largura) {
    final suave = TextStyle(fontSize: 12, color: corSuave(context));
    return Container(
      width: largura,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          border: Border.all(color: corLinha(context)),
          borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        AvatarPessoa('${p['funcionario']}',
            cor: corSuave(context), corPonto: Colors.grey, dica: 'Sem coleta'),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${p['funcionario']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: corTexto(context))),
              const SizedBox(height: 2),
              Text('${p['pc']} nunca enviou dados', style: suave),
              if (p['entrada'] != null)
                Text(
                    'Marcou atividade: ${hora(p['entrada'])} até '
                    '${p['noPonto'] == true ? 'agora' : hora(p['saida'])}',
                    style: suave),
            ],
          ),
        ),
      ]),
    );
  }

  /// O dia da pessoa, num painel que entra pela direita.
  void _detalhes(Map<String, dynamic> p) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: Colors.black45,
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (_, anim, __, filho) => SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero)
              .animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
          child: filho),
      pageBuilder: (ctx, _, __) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: SizedBox(
            width: 360,
            height: double.infinity,
            child: _painelDetalhes(ctx, p),
          ),
        ),
      ),
    );
  }

  Widget _painelDetalhes(BuildContext ctx, Map<String, dynamic> p) {
    final suave = TextStyle(fontSize: 13, color: corSuave(context));
    Widget titulo(String t) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(t,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)));
    Widget linha(String rotulo, String valor, {String? status}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            if (status != null) ...[
              Ponto(corStatus(context, status)),
              const SizedBox(width: 8),
            ],
            Expanded(child: Text(rotulo, style: suave)),
            Text(valor,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          ]),
        );
    final fim = p['noPonto'] == true ? 'agora' : hora(p['saida']);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Row(children: [
          _avatar(p),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p['funcionario']}',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                _situacao(p),
              ],
            ),
          ),
          IconButton(
              tooltip: 'Fechar',
              icon: Icon(Icons.close, size: 20, color: corSuave(context)),
              onPressed: () => Navigator.pop(ctx)),
        ]),
        titulo('Tempo do dia'),
        BarraDia(p),
        const SizedBox(height: 8),
        linha('Ativo', tempo(p['ativo']), status: 'ativo'),
        linha('Ausente', tempo(p['ausente']), status: 'ausente'),
        linha('Almoço', tempo(p['almoco']), status: 'almoco'),
        linha('No escritório', tempo(p['presencial']), status: 'presencial'),
        if (_seg(p, 'justificado') > 0)
          linha('Justificado', tempo(p['justificado'])),
        titulo('Registros do PC'),
        RegistrosDoDia(pc: '${p['pc']}', dia: _dia, aoVivo: _eHoje),
        titulo('Atividade online'),
        if (p['entrada'] == null)
          Text('Não iniciou neste dia.', style: suave)
        else
          linha('Das ${hora(p['entrada'])} até $fim', tempo(p['ponto'])),
        titulo('PC'),
        linha('Nome', '${p['pc']}'),
        linha('Primeira conexão', hora(p['primeiraConexao'])),
        linha('Última conexão', hora(p['ultimaConexao'])),
        titulo('Linha do dia'),
        EventosDoDia(pc: '${p['pc']}', dia: _dia),
      ],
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
              const AvisoColeta(
                  'Seu PC ainda não é monitorado',
                  'Nenhum dado do seu PC da empresa foi recebido. Os tempos só '
                      'aparecem aqui depois que o administrador ativar o '
                      'monitoramento nele.')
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
              const SizedBox(height: 16),
              RegistrosDoDia(pc: '${pc['pc']}', dia: _hoje(), aoVivo: true),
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
