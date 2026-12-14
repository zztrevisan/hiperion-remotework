import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/pages/connection_page.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';

import 'estilo.dart';

enum _Lista { recentes, favoritos, rede }

/// Tela de conexoes da Hiperion: campo do ID e os PCs em cartoes, os online primeiro.
class HiperionConexoesPage extends StatefulWidget {
  const HiperionConexoesPage({Key? key}) : super(key: key);

  @override
  State<HiperionConexoesPage> createState() => _HiperionConexoesPageState();
}

class _HiperionConexoesPageState extends State<HiperionConexoesPage> {
  final _id = TextEditingController();
  final _busca = TextEditingController();
  var _lista = _Lista.recentes;
  var _grade = true;
  Set<String> _favoritos = {};
  Timer? _timer;

  Peers get _modelo => switch (_lista) {
        _Lista.recentes => gFFI.recentPeersModel,
        _Lista.favoritos => gFFI.favoritePeersModel,
        _Lista.rede => gFFI.lanPeersModel,
      };

  @override
  void initState() {
    super.initState();
    bind.mainGetLastRemoteId().then((id) {
      if (mounted && _id.text.isEmpty && id.isNotEmpty) {
        _id.text = id;
      }
    });
    _carregar();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _carregar());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _id.dispose();
    _busca.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    switch (_lista) {
      case _Lista.recentes:
        await bind.mainLoadRecentPeers();
      case _Lista.favoritos:
        await bind.mainLoadFavPeers();
      case _Lista.rede:
        await bind.mainLoadLanPeers();
        await bind.mainDiscover();
    }
    final favs = (await bind.mainGetFav()).toSet();
    if (mounted) setState(() => _favoritos = favs);
    final ids = _modelo.peers.map((p) => p.id).toList();
    if (ids.isNotEmpty) await bind.queryOnlines(ids: ids);
  }

  void _trocarLista(_Lista l) {
    setState(() => _lista = l);
    _carregar();
  }

  String get _idDigitado => _id.text.replaceAll(RegExp(r'\s'), '');

  void _conectar(String id,
      {bool arquivos = false,
      bool camera = false,
      bool terminal = false,
      bool tunel = false}) {
    if (id.isEmpty) {
      showToast('Digite o ID do PC remoto.');
      return;
    }
    connect(context, id,
        isFileTransfer: arquivos,
        isViewCamera: camera,
        isTerminal: terminal,
        isTcpTunneling: tunel);
  }

  Future<void> _favoritar(String id) async {
    final favs = (await bind.mainGetFav()).toList();
    if (!favs.remove(id)) favs.add(id);
    await bind.mainStoreFav(favs: favs);
    await _carregar();
  }

  Future<void> _remover(Peer p) async {
    if (!await confirmar(context, 'Tirar da lista',
        'Tirar ${_nome(p)} dos recentes? O PC não é afetado.', sim: 'Tirar'))
      return;
    await bind.mainRemovePeer(id: p.id);
    await _carregar();
  }

  /// A pessoa em destaque; sem ela, o nome do PC ou o ID.
  static String _nome(Peer p) {
    for (final n in [p.alias, p.username, p.hostname]) {
      if (n.trim().isNotEmpty) return n.trim();
    }
    return p.id;
  }

  static String _pc(Peer p) =>
      p.hostname.isEmpty || p.hostname == _nome(p) ? '' : p.hostname;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kLarguraMaxima),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Conectar a um PC',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    _campoId(),
                    const SizedBox(height: 24),
                    _barraLista(),
                    const SizedBox(height: 4),
                    Expanded(child: _pcs()),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!bind.isOutgoingOnly()) const Divider(height: 1),
        if (!bind.isOutgoingOnly()) const OnlineStatusWidget(),
      ],
    );
  }

  InputDecoration _decoracao(String dica, IconData icone, {Widget? fim}) {
    OutlineInputBorder borda(Color cor) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: cor));
    return InputDecoration(
      hintText: dica,
      isDense: true,
      filled: true,
      fillColor: corCaixa(context),
      hoverColor: Colors.transparent,
      prefixIcon: Icon(icone, size: 20, color: corSuave(context)),
      suffixIcon: fim,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: borda(corLinha(context)),
      enabledBorder: borda(corLinha(context)),
      focusedBorder: borda(corMarca(context)),
    );
  }

  Widget _campoId() {
    return Row(children: [
      Expanded(
        child: TextField(
          controller: _id,
          style: const TextStyle(fontSize: 17),
          onSubmitted: (_) => _conectar(_idDigitado),
          decoration:
              _decoracao('Digite o ID do PC', Icons.desktop_windows_outlined),
        ),
      ),
      const SizedBox(width: 10),
      SizedBox(
        height: 40,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
              backgroundColor: kCorMarca,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10))),
          onPressed: () => _conectar(_idDigitado),
          child: const Text('Conectar',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
        ),
      ),
      const SizedBox(width: 2),
      PopupMenuButton<String>(
        tooltip: 'Outras formas de conectar',
        icon: Icon(Icons.more_vert, size: 20, color: corSuave(context)),
        onSelected: (v) => _abrir(_idDigitado, v),
        itemBuilder: (_) => _formas(),
      ),
    ]);
  }

  void _abrir(String id, String forma) => _conectar(id,
      arquivos: forma == 'arquivos',
      camera: forma == 'camera',
      terminal: forma == 'terminal',
      tunel: forma == 'tunel');

  PopupMenuItem<String> _opcao(String valor, IconData icone, String texto) =>
      PopupMenuItem(
        value: valor,
        child: Row(children: [
          Icon(icone, size: 18, color: corSuave(context)),
          const SizedBox(width: 12),
          Text(texto),
        ]),
      );

  List<PopupMenuEntry<String>> _formas() => [
        _opcao('arquivos', Icons.folder_outlined, 'Transferir arquivos'),
        _opcao('camera', Icons.videocam_outlined, 'Ver a câmera'),
        _opcao('terminal', Icons.terminal_outlined, 'Abrir o terminal'),
        _opcao('tunel', Icons.swap_horiz_outlined, 'Túnel TCP'),
      ];

  Widget _barraLista() {
    Widget aba(_Lista l, IconData icone, String texto) {
      final sel = _lista == l;
      final cor = sel ? corMarca(context) : corSuave(context);
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _trocarLista(l),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
              color: sel ? cor.withOpacity(0.14) : null,
              borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icone, size: 18, color: cor),
            const SizedBox(width: 6),
            Text(texto,
                style: TextStyle(
                    fontSize: 14,
                    color: cor,
                    fontWeight: sel ? FontWeight.w600 : FontWeight.w400)),
          ]),
        ),
      );
    }

    Widget modo(bool grade, IconData icone, String dica) => IconButton(
        tooltip: dica,
        icon: Icon(icone,
            size: 20,
            color: _grade == grade ? corMarca(context) : corSuave(context)),
        onPressed: () => setState(() => _grade = grade));

    final abas = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        aba(_Lista.recentes, Icons.history, 'Recentes'),
        const SizedBox(width: 4),
        aba(_Lista.favoritos, Icons.star_outline, 'Favoritos'),
        const SizedBox(width: 4),
        aba(_Lista.rede, Icons.lan_outlined, 'Na rede'),
      ]),
    );
    final busca = TextField(
      controller: _busca,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(fontSize: 14),
      decoration: _decoracao('Buscar pessoa, PC ou ID', Icons.search,
          fim: _busca.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpar',
                  icon: Icon(Icons.close, size: 16, color: corSuave(context)),
                  onPressed: () => setState(_busca.clear))),
    );
    final modos = [
      modo(true, Icons.grid_view_outlined, 'Cartões'),
      modo(false, Icons.view_list_outlined, 'Lista'),
    ];
    return responsivo((estreito) => estreito
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: abas), ...modos]),
            const SizedBox(height: 8),
            busca,
          ])
        : Row(children: [
            Expanded(child: abas),
            SizedBox(width: 260, child: busca),
            const SizedBox(width: 6),
            ...modos,
          ]));
  }

  Widget _pcs() {
    return AnimatedBuilder(
      animation: _modelo,
      builder: (context, _) {
        final filtro = _busca.text.trim().toLowerCase().replaceAll(' ', '');
        final pcs = _modelo.peers
            .where((p) =>
                filtro.isEmpty ||
                [p.id, p.alias, p.username, p.hostname].any((t) =>
                    t.toLowerCase().replaceAll(' ', '').contains(filtro)))
            .toList();
        if (pcs.isEmpty) {
          return Vazio(filtro.isNotEmpty
              ? 'Nenhum PC encontrado.'
              : switch (_lista) {
                  _Lista.recentes => 'Os PCs que você acessar aparecem aqui.',
                  _Lista.favoritos =>
                    'Marque um PC com a estrela pra ele aparecer aqui.',
                  _Lista.rede => 'Nenhum PC encontrado na rede local.',
                });
        }
        final online = pcs.where((p) => p.online).toList();
        final offline = pcs.where((p) => !p.online).toList();
        return LayoutBuilder(builder: (context, c) {
          const vao = 12.0;
          final colunas = (c.maxWidth / 250).floor().clamp(1, 6);
          final largura = (c.maxWidth - vao * (colunas - 1)) / colunas;
          final estreito = c.maxWidth < 560;
          return ListView(
            padding: const EdgeInsets.only(bottom: 20),
            children: [
              for (final (titulo, grupo) in [
                ('Online agora', online),
                ('Offline', offline)
              ])
                if (grupo.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 10),
                    child: Text('$titulo · ${grupo.length}',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: corSuave(context))),
                  ),
                  if (_grade)
                    Wrap(spacing: vao, runSpacing: vao, children: [
                      for (final p in grupo) _cartao(p, largura),
                    ])
                  else
                    for (final p in grupo) _linha(p, estreito),
                ],
            ],
          );
        });
      },
    );
  }

  Widget _avatar(Peer p) {
    final iniciais = _nome(p)
        .split(RegExp(r'[\s._-]+'))
        .where((t) => t.isNotEmpty)
        .take(2)
        .map((t) => t.characters.first.toUpperCase())
        .join();
    final cor = p.online ? corMarca(context) : corSuave(context);
    return SizedBox(
      width: 42,
      height: 42,
      child: Stack(children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: cor.withOpacity(0.15),
          child: Text(iniciais,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, color: cor)),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                shape: BoxShape.circle),
            child: Tooltip(
              message: p.online ? 'Online' : 'Offline',
              child: Ponto(
                  p.online ? corStatus(context, 'presencial') : Colors.grey,
                  tamanho: 10),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _textos(Peer p, {bool comId = false}) {
    final suave = TextStyle(fontSize: 12, color: corSuave(context));
    final detalhe = [
      if (_pc(p).isNotEmpty) _pc(p),
      if (comId && p.id != _nome(p)) p.id,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_nome(p),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: p.online ? corTexto(context) : corSuave(context))),
        const SizedBox(height: 2),
        Row(children: [
          if (p.platform.isNotEmpty) ...[
            iconeSistema(p.platform, cor: corSuave(context), size: 12),
            const SizedBox(width: 5),
          ],
          Expanded(
            child: Text(detalhe,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: suave),
          ),
        ]),
      ],
    );
  }

  // o status pode estar atrasado, entao offline tambem deixa tentar
  Widget _botaoConectar(Peer p) {
    final forma =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
    return p.online
        ? ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: kCorMarca,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: forma),
            onPressed: () => _conectar(p.id),
            child: const Text('Conectar'))
        : OutlinedButton(
            style: OutlinedButton.styleFrom(
                foregroundColor: corSuave(context),
                side: BorderSide(color: corLinha(context)),
                shape: forma),
            onPressed: () => _conectar(p.id),
            child: const Text('Conectar'));
  }

  Widget _estrela(Peer p) {
    final fav = _favoritos.contains(p.id);
    return IconButton(
        tooltip: fav ? 'Tirar dos favoritos' : 'Favoritar',
        visualDensity: VisualDensity.compact,
        icon: Icon(fav ? Icons.star : Icons.star_outline,
            size: 20, color: fav ? corMarca(context) : corSuave(context)),
        onPressed: () => _favoritar(p.id));
  }

  Widget _linha(Peer p, bool estreito) {
    return InkWell(
      onDoubleTap: () => _conectar(p.id),
      onTap: () => _id.text = p.id,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
            border: Border(top: BorderSide(color: corLinha(context)))),
        child: Row(children: [
          _avatar(p),
          const SizedBox(width: 12),
          Expanded(child: _textos(p, comId: true)),
          const SizedBox(width: 8),
          if (!estreito) _estrela(p),
          _botaoConectar(p),
          _menu(p),
        ]),
      ),
    );
  }

  Widget _cartao(Peer p, double largura) {
    return SizedBox(
      width: largura,
      child: Material(
        color: corCaixa(context),
        shape: RoundedRectangleBorder(
            side: BorderSide(color: corLinha(context)),
            borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onDoubleTap: () => _conectar(p.id),
          onTap: () => _id.text = p.id,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  _avatar(p),
                  const SizedBox(width: 10),
                  Expanded(child: _textos(p)),
                  _estrela(p),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: Text('ID ${p.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            TextStyle(fontSize: 12, color: corSuave(context))),
                  ),
                  _botaoConectar(p),
                  _menu(p),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu(Peer p) {
    final fav = _favoritos.contains(p.id);
    return PopupMenuButton<String>(
      tooltip: 'Mais',
      icon: Icon(Icons.more_vert, size: 18, color: corSuave(context)),
      onSelected: (v) {
        switch (v) {
          case 'copiar':
            Clipboard.setData(ClipboardData(text: p.id));
            showToast('ID copiado.');
          case 'favorito':
            _favoritar(p.id);
          case 'remover':
            _remover(p);
          default:
            _abrir(p.id, v);
        }
      },
      itemBuilder: (_) => [
        ..._formas(),
        const PopupMenuDivider(),
        _opcao('copiar', Icons.copy_outlined, 'Copiar ID'),
        _opcao('favorito', fav ? Icons.star : Icons.star_outline,
            fav ? 'Tirar dos favoritos' : 'Favoritar'),
        if (_lista == _Lista.recentes)
          _opcao('remover', Icons.playlist_remove, 'Tirar da lista'),
      ],
    );
  }
}
