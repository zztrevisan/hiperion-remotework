import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'config.dart';
import 'estilo.dart';
import 'navegacao.dart';
import 'painel_api.dart';
import 'sessao.dart';

int _int(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
bool _sim(dynamic v) => v == true || v == 1;

const _kPerfisDescritos = {
  'funcionario': 'Funcionário (vê só o próprio dia)',
  'administracao': 'Administração (controla a equipe)',
  'admin': 'Admin (acesso total)',
};

/// Base das telas de administrador: carrega uma vez, mostra erro e recarrega.
abstract class _TelaCarregada<T extends StatefulWidget, D> extends State<T> {
  D? dados;
  var erro = '';

  Future<D> buscar();

  @override
  void initState() {
    super.initState();
    recarregar();
  }

  Future<void> recarregar() async {
    try {
      final d = await buscar();
      if (!mounted) return;
      setState(() {
        dados = d;
        erro = '';
      });
    } catch (e) {
      if (mounted) setState(() => erro = '$e');
    }
  }

  Widget conteudo(Widget Function(D d) feito) {
    final d = dados;
    if (d != null) return feito(d);
    return erro.isEmpty
        ? const Carregando()
        : AvisoErro(erro, tentar: recarregar);
  }

  Future<void> executar(Future<void> Function() f, {String? sucesso}) async {
    try {
      await f();
      if (sucesso != null && mounted) avisar(context, sucesso);
    } catch (e) {
      if (mounted) avisar(context, '$e');
    }
    await recarregar();
  }

  Widget botaoAtualizar() => IconButton(
      tooltip: 'Atualizar',
      icon: const Icon(Icons.refresh),
      onPressed: recarregar);
}

Widget _cabecalhoTabela(BuildContext context, List<(String, int)> colunas) {
  final estilo = TextStyle(fontSize: 12, color: corSuave(context));
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: [
      for (final (texto, flex) in colunas)
        Expanded(flex: flex, child: Text(texto, style: estilo)),
    ]),
  );
}

BoxDecoration _linhaTopo(BuildContext context) =>
    BoxDecoration(border: Border(top: BorderSide(color: corLinha(context))));

// ---------------------------------------------------------------- Justificativas

class JustificativasPage extends StatefulWidget {
  const JustificativasPage({Key? key}) : super(key: key);

  @override
  State<JustificativasPage> createState() => _JustificativasPageState();
}

class _JustificativasPageState
    extends _TelaCarregada<JustificativasPage, List<dynamic>> {
  @override
  Future<List<dynamic>> buscar() async {
    final p = await PainelApi.pendentes();
    HiperionNav.pendentes.value = p.length;
    return p;
  }

  Future<void> _verAnexo(int id) async {
    try {
      final bytes = await PainelApi.anexo(id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: InteractiveViewer(child: Image.memory(bytes))),
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fechar')),
          ]),
        ),
      );
    } catch (e) {
      if (mounted) avisar(context, '$e');
    }
  }

  Future<void> _recusar(int id) async {
    final obs = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recusar justificativa'),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: obs,
            maxLength: 300,
            decoration:
                const InputDecoration(labelText: 'Motivo da recusa (opcional)'),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Recusar')),
        ],
      ),
    );
    final texto = obs.text.trim();
    obs.dispose();
    if (ok == true) {
      await executar(() => PainelApi.decidir(id, false, texto),
          sucesso: 'Justificativa recusada.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PaginaHiperion(
      titulo: 'Justificativas',
      subtitulo: 'para aprovar',
      acoes: [botaoAtualizar()],
      corpo: conteudo((lista) => lista.isEmpty
          ? const Vazio('Nenhuma justificativa esperando aprovação.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [for (final j in lista) _cartao(j)],
            )),
    );
  }

  Widget _cartao(dynamic j) {
    final id = _int(j['id']);
    final botoes = Row(mainAxisSize: MainAxisSize.min, children: [
      OutlinedButton(
          onPressed: () => _recusar(id), child: const Text('Recusar')),
      const SizedBox(width: 8),
      ElevatedButton(
        style: ElevatedButton.styleFrom(
            backgroundColor: corEtiqueta('presencial'),
            foregroundColor: Colors.white),
        onPressed: () => executar(() => PainelApi.decidir(id, true, ''),
            sucesso: 'Justificativa aprovada.'),
        child: const Text('Aprovar'),
      ),
    ]);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${j['autor']}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
        Text(
            '${j['pc']} · ${diaLegivel('${j['dia']}')} · ${j['minutos']} min · enviada ${dataHora(j['criada'])}',
            style: TextStyle(fontSize: 12, color: corSuave(context))),
        const SizedBox(height: 6),
        Text('${j['motivo']}'),
        if (_sim(j['temAnexo']))
          TextButton.icon(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => _verAnexo(id),
            icon: const Icon(Icons.image_outlined, size: 18),
            label: const Text('Ver comprovante'),
          ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: corCaixa(context), borderRadius: BorderRadius.circular(10)),
      child: responsivo((estreito) => estreito
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              info,
              const SizedBox(height: 10),
              Align(alignment: Alignment.centerRight, child: botoes),
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: info),
              const SizedBox(width: 12),
              botoes,
            ])),
    );
  }
}

// ---------------------------------------------------------------- Relatorio

class RelatorioPage extends StatefulWidget {
  const RelatorioPage({Key? key}) : super(key: key);

  @override
  State<RelatorioPage> createState() => _RelatorioPageState();
}

class _RelatorioPageState
    extends _TelaCarregada<RelatorioPage, Map<String, dynamic>> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);

  String get _chave => '${_mes.year}-${_mes.month.toString().padLeft(2, '0')}';

  @override
  Future<Map<String, dynamic>> buscar() => PainelApi.relatorio(_chave);

  void _mudarMes(int delta) {
    final novo = DateTime(_mes.year, _mes.month + delta);
    final agora = DateTime.now();
    if (novo.isAfter(DateTime(agora.year, agora.month))) return;
    setState(() {
      _mes = novo;
      dados = null;
    });
    recarregar();
  }

  Future<void> _exportar() async {
    try {
      final bytes = await PainelApi.relatorioCsv(_chave);
      final caminho = await FilePicker.platform.saveFile(
          dialogTitle: 'Salvar planilha do relatório',
          fileName: 'relatorio-$_chave.csv',
          type: FileType.custom,
          allowedExtensions: ['csv']);
      if (caminho == null) return;
      await File(caminho).writeAsBytes(bytes);
      if (mounted) avisar(context, 'Planilha salva em $caminho');
    } catch (e) {
      if (mounted) avisar(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final agora = DateTime.now();
    final eAtual = _mes.year == agora.year && _mes.month == agora.month;
    return PaginaHiperion(
      titulo: 'Relatório mensal',
      subtitulo: '${kMeses[_mes.month - 1]} de ${_mes.year}',
      acoes: [
        IconButton(
            tooltip: 'Mês anterior',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _mudarMes(-1)),
        IconButton(
            tooltip: 'Próximo mês',
            icon: const Icon(Icons.chevron_right),
            onPressed: eAtual ? null : () => _mudarMes(1)),
        TextButton.icon(
            onPressed: _exportar,
            icon: const Icon(Icons.download, size: 18),
            label: const Text('Exportar planilha')),
        botaoAtualizar(),
      ],
      corpo: conteudo((d) {
        final linhas = List<dynamic>.from(d['linhas'] ?? []);
        if (linhas.isEmpty) return const Vazio('Nenhuma atividade neste mês.');
        int soma(String k) => linhas.fold(0, (s, l) => s + _int(l[k]));
        final colunas = [
          ('Funcionário', 4),
          ('Dias remotos', 2),
          ('Ativo', 2),
          ('Ausente', 2),
          ('Justificado', 2),
          ('No escritório', 2),
          ('Almoço', 2),
          ('Média de almoço', 2),
          ('Online', 2),
          ('Justificativas', 3),
        ];
        Widget linha(List<String> cel, {bool negrito = false}) => Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: _linhaTopo(context),
              child: Row(children: [
                for (var i = 0; i < cel.length; i++)
                  Expanded(
                      flex: colunas[i].$2,
                      child: Text(cel[i],
                          style: TextStyle(
                              fontWeight: negrito
                                  ? FontWeight.w500
                                  : FontWeight.normal))),
              ]),
            );
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(
                'Ausente conta depois de ${d['minutosAusente']} minutos sem uso. Gerado em ${dataHora(d['geradoEm'])}.',
                style: TextStyle(fontSize: 12, color: corSuave(context))),
            const SizedBox(height: 8),
            LayoutBuilder(builder: (context, c) {
              final tabela = Column(children: [
                _cabecalhoTabela(context, colunas),
                for (final l in linhas)
                  linha([
                    '${l['funcionario']}\n${l['pc']}',
                    '${l['diasRemotos']}',
                    tempo(l['ativo']),
                    tempo(l['ausente']),
                    tempo(l['justificado']),
                    tempo(l['presencial']),
                    tempo(l['almoco']),
                    _int(l['diasRemotos']) > 0
                        ? tempo(_int(l['almoco']) / _int(l['diasRemotos']))
                        : '—',
                    tempo(l['ponto']),
                    '${l['aprovadas']} aprovadas · ${l['pendentes']} pendentes · ${l['recusadas']} recusadas',
                  ]),
                linha([
                  'Total',
                  '${soma('diasRemotos')}',
                  tempo(soma('ativo')),
                  tempo(soma('ausente')),
                  tempo(soma('justificado')),
                  tempo(soma('presencial')),
                  tempo(soma('almoco')),
                  '',
                  tempo(soma('ponto')),
                  '${soma('aprovadas')} aprovadas',
                ], negrito: true),
              ]);
              const minima = 1000.0;
              if (c.maxWidth >= minima) return tabela;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: minima, child: tabela),
              );
            }),
          ],
        );
      }),
    );
  }
}

// ---------------------------------------------------------------- Usuarios

class UsuariosPage extends StatefulWidget {
  const UsuariosPage({Key? key}) : super(key: key);

  @override
  State<UsuariosPage> createState() => _UsuariosPageState();
}

class _UsuariosPageState extends _TelaCarregada<UsuariosPage, List<dynamic>> {
  // PCs que ja mandaram sinal hoje, pra sugerir ao ligar um usuario
  List<String> _pcs = [];

  @override
  Future<List<dynamic>> buscar() async {
    final usuarios = await PainelApi.usuarios();
    try {
      final painel = await PainelApi.painel();
      _pcs = [for (final p in (painel['pcs'] as List? ?? [])) '${p['pc']}']
        ..sort();
    } catch (_) {}
    return usuarios;
  }

  Future<void> _novo() async {
    final nome = TextEditingController();
    final usuario = TextEditingController();
    final senha = TextEditingController();
    final pc = TextEditingController();
    var perfil = 'funcionario';
    var rede = false;
    var erro = '';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
        Future<void> criar() async {
          try {
            await PainelApi.criarUsuario(
                usuario: usuario.text.trim().toLowerCase(),
                nome: nome.text.trim(),
                senha: senha.text,
                perfil: perfil,
                pc: pc.text.trim(),
                redePublica: rede);
            if (ctx.mounted) Navigator.pop(ctx);
            if (mounted) avisar(context, 'Usuário criado.');
          } catch (e) {
            setState(() => erro = '$e');
          }
        }

        return AlertDialog(
          title: const Text('Novo usuário'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: nome,
                  decoration: const InputDecoration(
                      labelText: 'Nome', hintText: 'Ana Souza')),
              TextField(
                  controller: usuario,
                  decoration: const InputDecoration(
                      labelText: 'Usuário (login)', hintText: 'ana.souza')),
              TextField(
                  controller: senha,
                  decoration: InputDecoration(
                      labelText: 'Senha inicial',
                      helperText:
                          'Pelo menos $kSenhaMinima caracteres. A pessoa troca depois.')),
              _campoPc(pc),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: perfil,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Perfil'),
                items: [
                  for (final p in _kPerfisDescritos.entries)
                    DropdownMenuItem(value: p.key, child: Text(p.value)),
                ],
                onChanged: (v) => setState(() => perfil = v ?? perfil),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: perfil == 'admin' || rede,
                onChanged:
                    perfil == 'admin' ? null : (v) => setState(() => rede = v),
                title: const Text('Pode usar a rede pública do RustDesk'),
              ),
              if (erro.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(erro, style: const TextStyle(color: Colors.red)),
                ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            ElevatedButton(
                onPressed: criar, child: const Text('Criar usuário')),
          ],
        );
      }),
    );
    for (final c in [nome, usuario, senha, pc]) {
      c.dispose();
    }
    await recarregar();
  }

  Widget _campoPc(TextEditingController pc) => Autocomplete<String>(
        initialValue: TextEditingValue(text: pc.text),
        optionsBuilder: (v) => _pcs.where(
            (p) => p.toLowerCase().contains(v.text.trim().toLowerCase())),
        onSelected: (v) => pc.text = v,
        fieldViewBuilder: (context, controle, foco, _) {
          return TextField(
            controller: controle,
            focusNode: foco,
            onChanged: (t) => pc.text = t,
            decoration: const InputDecoration(
                labelText: 'PC do funcionário (opcional)',
                helperText: 'Nome do Windows do PC, ex.: HIP-PC01'),
          );
        },
      );

  static String _perfil(dynamic u) =>
      kPerfis['${u['perfil']}'] ?? (_sim(u['admin']) ? 'Admin' : 'Funcionário');

  static bool _temRede(dynamic u) =>
      u['perfil'] == 'admin' || _sim(u['rede_publica']);

  Future<void> _editar(dynamic u) async {
    final proprio = u['usuario'] == HiperionSessao.usuario.value?.usuario;
    final nome = TextEditingController(text: '${u['nome']}');
    final login = TextEditingController(text: '${u['usuario']}');
    final pc = TextEditingController(text: u['pc'] is String ? u['pc'] : '');
    final senha = TextEditingController();
    var perfil = u['perfil'] is String ? u['perfil'] as String : 'funcionario';
    var rede = _sim(u['rede_publica']);
    var erro = '';
    var salvo = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
        Future<void> salvar() async {
          try {
            await PainelApi.editarUsuario(_int(u['id']),
                nome: nome.text.trim(),
                usuario: login.text.trim().toLowerCase(),
                perfil: perfil,
                pc: pc.text.trim(),
                redePublica: rede,
                senha: senha.text);
            salvo = true;
            if (ctx.mounted) Navigator.pop(ctx);
          } catch (e) {
            setState(() => erro = '$e');
          }
        }

        return AlertDialog(
          title: Text('Editar ${u['nome']}'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: nome,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Nome')),
                TextField(
                    controller: login,
                    decoration: const InputDecoration(
                        labelText: 'Usuário (login)',
                        helperText:
                            'Letras minúsculas, números, ponto, traço ou _.')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: perfil,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: 'Perfil',
                      helperText: proprio
                          ? 'Você não pode mudar o seu próprio perfil.'
                          : null),
                  items: [
                    for (final p in _kPerfisDescritos.entries)
                      DropdownMenuItem(value: p.key, child: Text(p.value)),
                  ],
                  onChanged: proprio
                      ? null
                      : (v) => setState(() => perfil = v ?? perfil),
                ),
                _campoPc(pc),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: perfil == 'admin' || rede,
                  onChanged: perfil == 'admin'
                      ? null
                      : (v) => setState(() => rede = v),
                  title: const Text('Pode usar a rede pública do RustDesk'),
                  subtitle: Text(perfil == 'admin'
                      ? 'Admin sempre pode.'
                      : 'Aparece no menu da conta, no rodapé do app.'),
                ),
                TextField(
                    controller: senha,
                    decoration: InputDecoration(
                        labelText: 'Nova senha (opcional)',
                        helperText:
                            'Deixe vazio pra manter. Se trocar: pelo menos $kSenhaMinima caracteres, e a pessoa sai de todos os PCs.')),
                if (erro.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child:
                        Text(erro, style: const TextStyle(color: Colors.red)),
                  ),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            ElevatedButton(onPressed: salvar, child: const Text('Salvar')),
          ],
        );
      }),
    );
    for (final c in [nome, login, pc, senha]) {
      c.dispose();
    }
    if (!salvo) return;
    if (mounted) avisar(context, 'Usuário atualizado.');
    // se foi o proprio usuario, o rodape pega nome, login e rede novos
    if (proprio) await HiperionSessao.validar();
    await recarregar();
  }

  Future<void> _remover(dynamic u) async {
    if (await confirmar(context, 'Remover usuário',
        'Remover ${u['nome']} (${u['usuario']})? O histórico do PC continua no painel.',
        sim: 'Remover')) {
      await executar(() => PainelApi.removerUsuario(_int(u['id'])),
          sucesso: 'Usuário removido.');
    }
  }

  Widget _iniciais(dynamic u) {
    final partes = '${u['nome']}'.trim().split(RegExp(r'\s+'));
    final txt = partes
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final cor = corMarca(context);
    return CircleAvatar(
      radius: 17,
      backgroundColor: cor.withOpacity(0.15),
      child: Text(txt.isEmpty ? '?' : txt,
          style:
              TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cor)),
    );
  }

  Widget _linhaUsuario(dynamic u, bool estreito, bool edita, String? eu) {
    final suave = corSuave(context);
    final semPc = u['pc'] is! String;
    final detalhes = [
      Icon(Icons.badge_outlined, size: 15, color: suave),
      const SizedBox(width: 4),
      Text(_perfil(u), style: TextStyle(fontSize: 12, color: suave)),
      const SizedBox(width: 14),
      Icon(Icons.computer_outlined, size: 15, color: suave),
      const SizedBox(width: 4),
      Flexible(
        child: Text(semPc ? 'sem PC' : '${u['pc']}',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: suave)),
      ),
      if (_temRede(u)) ...[
        const SizedBox(width: 14),
        Tooltip(
          message: 'Pode usar a rede pública do RustDesk',
          child: Icon(Icons.public, size: 15, color: corMarca(context)),
        ),
      ],
    ];
    return InkWell(
      onTap: edita ? () => _editar(u) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: _linhaTopo(context),
        child: Row(children: [
          _iniciais(u),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(TextSpan(children: [
                  TextSpan(
                      text: '${u['nome']}',
                      style: const TextStyle(fontWeight: FontWeight.w500)),
                  TextSpan(
                      text: '  ${u['usuario']}',
                      style: TextStyle(fontSize: 12, color: suave)),
                ])),
                const SizedBox(height: 3),
                Row(children: detalhes),
              ],
            ),
          ),
          if (edita) ...[
            if (estreito)
              IconButton(
                  tooltip: 'Editar',
                  onPressed: () => _editar(u),
                  icon: Icon(Icons.edit_outlined,
                      size: 18, color: corMarca(context)))
            else
              TextButton.icon(
                onPressed: () => _editar(u),
                style: TextButton.styleFrom(foregroundColor: corMarca(context)),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Editar'),
              ),
            if (u['usuario'] != eu)
              IconButton(
                tooltip: 'Remover',
                onPressed: () => _remover(u),
                icon: Icon(Icons.delete_outline, size: 18, color: suave),
              ),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eu = HiperionSessao.usuario.value?.usuario;
    final edita = HiperionSessao.usuario.value?.acessoTotal == true;
    return PaginaHiperion(
      titulo: 'Usuários',
      subtitulo: edita ? null : 'só para consulta',
      acoes: [
        if (edita)
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
                backgroundColor: kCorMarca, foregroundColor: Colors.white),
            onPressed: _novo,
            icon: const Icon(Icons.person_add_alt, size: 18),
            label: const Text('Novo usuário'),
          ),
        botaoAtualizar(),
      ],
      corpo: conteudo((lista) => lista.isEmpty
          ? const Vazio('Nenhum usuário.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                responsivo((estreito) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final u in lista)
                          _linhaUsuario(u, estreito, edita, eu),
                      ],
                    )),
              ],
            )),
    );
  }
}

// ---------------------------------------------------------------- Atualizacoes

class AtualizacoesPage extends StatefulWidget {
  const AtualizacoesPage({Key? key}) : super(key: key);

  @override
  State<AtualizacoesPage> createState() => _AtualizacoesPageState();
}

class _AtualizacoesPageState
    extends _TelaCarregada<AtualizacoesPage, Map<String, dynamic>> {
  @override
  Future<Map<String, dynamic>> buscar() => PainelApi.atualizacao();

  Future<void> _liberar(String sistema, int? id, String texto) async {
    if (await confirmar(context, 'Atualização dos PCs', texto)) {
      await executar(() => PainelApi.liberar(sistema, id),
          sucesso: id == null ? 'Liberação tirada.' : 'Versão liberada.');
    }
  }

  Widget _titulo(String texto) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(texto,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
      );

  @override
  Widget build(BuildContext context) {
    return PaginaHiperion(
      titulo: 'Atualizações',
      subtitulo: 'do RemoteWork nos PCs',
      acoes: [botaoAtualizar()],
      corpo: conteudo((d) {
        // painel antigo: so o Windows, com os campos fora da lista
        final sistemas = [
          for (final s in d['sistemas'] ??
              [
                {...d, 'sistema': 'windows'}
              ])
            Map<String, dynamic>.from(s)
        ];
        final liberadas = [for (final s in sistemas) _liberada(s)?['sha256']]
            .whereType<String>()
            .toSet();
        final pcs = List<dynamic>.from(d['pcs'] ?? []);
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            if (d['configurada'] != true)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: corEtiqueta('ausente').withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8)),
                child: const Text(
                    'Atualização desligada: o painel não tem o token do GitHub configurado.'),
              ),
            for (final sis in sistemas) ..._sistema(sis),
            _titulo('PCs'),
            if (pcs.isEmpty)
              Text('Nenhum PC conferiu ainda.',
                  style: TextStyle(color: corSuave(context)))
            else
              responsivo((estreito) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!estreito)
                          _cabecalhoTabela(context, [
                            ('PC', 4),
                            ('Situação', 5),
                            ('Última conferência', 3)
                          ]),
                        for (final p in pcs) _pc(p, liberadas, estreito),
                      ])),
          ],
        );
      }),
    );
  }

  Map<String, dynamic>? _liberada(Map<String, dynamic> sis) =>
      sis['liberada'] is Map
          ? Map<String, dynamic>.from(sis['liberada'])
          : null;

  List<Widget> _sistema(Map<String, dynamic> sis) {
    final lib = _liberada(sis);
    final disponiveis = List<dynamic>.from(sis['disponiveis'] ?? []);
    final linux = sis['sistema'] == 'linux';
    return [
      _titulo(linux ? 'PCs com Linux' : 'PCs com Windows'),
      if (lib == null)
        Text(
            linux
                ? 'Nenhuma versão liberada.'
                : 'Nenhuma versão liberada. Os PCs não instalam nada até você liberar uma.',
            style: TextStyle(color: corSuave(context)))
      else
        Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${lib['nome']}',
                      style: const TextStyle(fontWeight: FontWeight.w500)),
                  Text(
                      'Liberada em ${dataHora(lib['liberadaEm'])} por ${lib['liberadaPor']}',
                      style: TextStyle(fontSize: 12, color: corSuave(context))),
                ],
              ),
              OutlinedButton(
                onPressed: () => _liberar(
                    '${sis['sistema']}',
                    null,
                    linux
                        ? 'Tirar a liberação desta versão no Linux? Quem já instalou continua com ela.'
                        : 'Os PCs param de receber esta versão. Quem já instalou continua com ela. Confirmar?'),
                child: const Text('Tirar liberação'),
              ),
            ]),
      if (linux)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
              'No Linux a instalação é manual. Liberar aqui só marca a versão que deve ser usada.',
              style: TextStyle(fontSize: 12, color: corSuave(context))),
        ),
      _titulo('Versões no GitHub'),
      if (disponiveis.isEmpty)
        Text('Nenhum instalador do RemoteWork no release.',
            style: TextStyle(color: corSuave(context)))
      else
        responsivo((estreito) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!estreito)
                _cabecalhoTabela(context, [
                  ('Arquivo', 5),
                  ('Compilado em', 3),
                  ('Tamanho', 2),
                  ('', 3)
                ]),
              for (var i = 0; i < disponiveis.length; i++)
                _versao(
                    disponiveis[i], i == 0, lib, estreito, '${sis['sistema']}'),
            ])),
    ];
  }

  Widget _versao(dynamic v, bool maisNova, Map<String, dynamic>? lib,
      bool estreito, String sistema) {
    final liberada = lib != null && _int(lib['id']) == _int(v['id']);
    final linux = sistema == 'linux';
    final acao = liberada
        ? Etiqueta('liberada', corEtiqueta('presencial'))
        : TextButton(
            onPressed: () => _liberar(
                sistema,
                _int(v['id']),
                linux
                    ? 'Liberar ${v['nome']}? No Linux a instalação é manual: baixe o arquivo e instale em cada PC.'
                    : 'Quem tem versão anterior vai ver o botão Atualizar no app (Windows) pra instalar ${v['nome']}. Os PCs com o coletor também atualizam sozinhos, ao ligar ou às 3h. Confirmar?'),
            child: Text(linux ? 'Liberar' : 'Liberar para os PCs'));
    if (estreito) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: _linhaTopo(context),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${v['nome']}${maisNova ? '  (mais nova)' : ''}'),
                Text('${dataHora(v['criadoEm'])} · ${tamanho(v['tamanho'])}',
                    style: TextStyle(fontSize: 12, color: corSuave(context))),
              ],
            ),
          ),
          acao,
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: _linhaTopo(context),
      child: Row(children: [
        Expanded(
          flex: 5,
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '${v['nome']}'),
            if (maisNova)
              TextSpan(
                  text: '  mais nova',
                  style: TextStyle(fontSize: 11, color: corSuave(context))),
          ])),
        ),
        Expanded(flex: 3, child: Text(dataHora(v['criadoEm']))),
        Expanded(flex: 2, child: Text(tamanho(v['tamanho']))),
        Expanded(
          flex: 3,
          child: Align(alignment: Alignment.centerLeft, child: acao),
        ),
      ]),
    );
  }

  Widget _pc(dynamic p, Set<String> liberadas, bool estreito) {
    final Widget selo;
    if (!_sim(p['ok'])) {
      selo = const Etiqueta('falhou', Color(0xFFA33A3A));
    } else if (liberadas.contains(p['sha256'])) {
      selo = Etiqueta('atualizado', corEtiqueta('presencial'));
    } else {
      selo = Etiqueta('versão anterior', corEtiqueta('ausente'));
    }
    final mensagem = p['mensagem'] is String ? p['mensagem'] as String : '';
    if (estreito) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: _linhaTopo(context),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p['pc']}'),
                Text(
                    [dataHora(p['quando']), if (mensagem.isNotEmpty) mensagem]
                        .join(' · '),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: corSuave(context))),
              ],
            ),
          ),
          selo,
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: _linhaTopo(context),
      child: Row(children: [
        Expanded(flex: 4, child: Text('${p['pc']}')),
        Expanded(
          flex: 5,
          child: Row(children: [
            selo,
            if (p['mensagem'] is String && (p['mensagem'] as String).isNotEmpty)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text('${p['mensagem']}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: corSuave(context))),
                ),
              ),
          ]),
        ),
        Expanded(flex: 3, child: Text(dataHora(p['quando']))),
      ]),
    );
  }
}
