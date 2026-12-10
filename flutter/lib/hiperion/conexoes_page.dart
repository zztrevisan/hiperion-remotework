import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/pages/connection_page.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';

import 'estilo.dart';

enum _Lista { recentes, favoritos, rede }

/// Tela de conexoes da Hiperion: campo do ID com as acoes a vista e a lista de PCs em linhas.
class HiperionConexoesPage extends StatefulWidget {
  const HiperionConexoesPage({Key? key}) : super(key: key);

  @override
  State<HiperionConexoesPage> createState() => _HiperionConexoesPageState();
}

class _HiperionConexoesPageState extends State<HiperionConexoesPage> {
  final _id = TextEditingController();
  final _busca = TextEditingController();
  var _lista = _Lista.recentes;
  var _grade = false;
  var _buscando = false;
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

  static String _nome(Peer p) {
    if (p.alias.isNotEmpty) return p.alias;
    if (p.username.isNotEmpty && p.hostname.isNotEmpty) {
      return '${p.username}@${p.hostname}';
    }
    if (p.hostname.isNotEmpty) return p.hostname;
    return p.id;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Conectar a um PC',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                const SizedBox(height: 10),
                _campoId(),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  _acao(Icons.folder_outlined, 'Arquivos',
                      () => _conectar(_idDigitado, arquivos: true)),
                  _acao(Icons.videocam_outlined, 'Câmera',
                      () => _conectar(_idDigitado, camera: true)),
                  _acao(Icons.terminal, 'Terminal',
                      () => _conectar(_idDigitado, terminal: true)),
                  _acao(Icons.swap_horiz, 'Túnel TCP',
                      () => _conectar(_idDigitado, tunel: true)),
                ]),
                const SizedBox(height: 18),
                _barraLista(),
                const SizedBox(height: 6),
                Expanded(child: _pcs()),
              ],
            ),
          ),
        ),
        if (!bind.isOutgoingOnly()) const Divider(height: 1),
        if (!bind.isOutgoingOnly()) const OnlineStatusWidget(),
      ],
    );
  }

  Widget _campoId() {
    return Row(children: [
      Expanded(
        child: TextField(
          controller: _id,
          style: const TextStyle(fontSize: 18),
          onSubmitted: (_) => _conectar(_idDigitado),
          decoration: InputDecoration(
            hintText: 'ID do PC remoto',
            isDense: true,
            filled: true,
            fillColor: corCaixa(context),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: corLinha(context))),
          ),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        height: 46,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
              backgroundColor: kCorMarca,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8))),
          onPressed: () => _conectar(_idDigitado),
          child: const Text('Conectar',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
        ),
      ),
    ]);
  }

  Widget _acao(IconData icone, String texto, VoidCallback aoTocar) {
    return Material(
      color: corCaixa(context),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icone, size: 16),
            const SizedBox(width: 6),
            Text(texto, style: const TextStyle(fontSize: 13)),
          ]),
        ),
      ),
    );
  }

  Widget _barraLista() {
    Widget pilula(_Lista l, String texto) {
      final sel = _lista == l;
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text(texto),
          selected: sel,
          showCheckmark: false,
          onSelected: (_) => _trocarLista(l),
        ),
      );
    }

    final pilulas = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        pilula(_Lista.recentes, 'Recentes'),
        pilula(_Lista.favoritos, 'Favoritos'),
        pilula(_Lista.rede, 'Na rede'),
      ]),
    );
    return Row(children: [
      if (_buscando)
        Flexible(flex: 2, child: pilulas)
      else
        Expanded(child: pilulas),
      if (_buscando)
        Flexible(
            flex: 3,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: TextField(
                controller: _busca,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Buscar por nome ou ID',
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() {
                      _busca.clear();
                      _buscando = false;
                    }),
                  ),
                ),
              ),
            ))
      else
        IconButton(
            tooltip: 'Buscar',
            icon: const Icon(Icons.search, size: 20),
            onPressed: () => setState(() => _buscando = true)),
      IconButton(
          tooltip: 'Lista',
          icon:
              Icon(Icons.view_list, size: 20, color: _grade ? null : kCorMarca),
          onPressed: () => setState(() => _grade = false)),
      IconButton(
          tooltip: 'Cartões',
          icon:
              Icon(Icons.grid_view, size: 20, color: _grade ? kCorMarca : null),
          onPressed: () => setState(() => _grade = true)),
    ]);
  }

  Widget _pcs() {
    return AnimatedBuilder(
      animation: _modelo,
      builder: (context, _) {
        final filtro = _busca.text.trim().toLowerCase().replaceAll(' ', '');
        final pcs = _modelo.peers
            .where((p) =>
                filtro.isEmpty ||
                p.id.contains(filtro) ||
                _nome(p).toLowerCase().replaceAll(' ', '').contains(filtro))
            .toList();
        if (pcs.isEmpty) {
          return Vazio(switch (_lista) {
            _Lista.recentes => filtro.isEmpty
                ? 'Os PCs que você acessar aparecem aqui.'
                : 'Nenhum PC encontrado.',
            _Lista.favoritos =>
              'Marque um PC com a estrela pra ele aparecer aqui.',
            _Lista.rede => 'Nenhum PC encontrado na rede local.',
          });
        }
        return LayoutBuilder(builder: (context, c) {
          if (_grade) {
            final colunas = (c.maxWidth / 210).floor().clamp(1, 8);
            final largura = (c.maxWidth - 10 * (colunas - 1)) / colunas;
            return SingleChildScrollView(
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                for (final p in pcs) _cartao(p, largura),
              ]),
            );
          }
          final estreito = c.maxWidth < 560;
          return ListView.separated(
            itemCount: pcs.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, color: corLinha(context)),
            itemBuilder: (_, i) => _linha(pcs[i], estreito),
          );
        });
      },
    );
  }

  Widget _status(Peer p) => Row(mainAxisSize: MainAxisSize.min, children: [
        Ponto(p.online ? corStatus(context, 'presencial') : Colors.grey),
        const SizedBox(width: 4),
        Text(p.online ? 'online' : 'offline',
            style: TextStyle(fontSize: 12, color: corSuave(context))),
      ]);

  Widget _linha(Peer p, bool estreito) {
    final fav = _favoritos.contains(p.id);
    return InkWell(
      onDoubleTap: () => _conectar(p.id),
      onTap: () => _id.text = p.id,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          SizedBox(width: 28, child: getPlatformImage(p.platform, size: 22)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_nome(p),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14)),
                Wrap(spacing: 8, children: [
                  if (estreito)
                    Text(p.id,
                        style:
                            TextStyle(fontSize: 12, color: corSuave(context))),
                  if (p.hostname.isNotEmpty && p.alias.isNotEmpty)
                    Text(p.hostname,
                        style:
                            TextStyle(fontSize: 12, color: corSuave(context))),
                  _status(p),
                ]),
              ],
            ),
          ),
          if (!estreito)
            SizedBox(
                width: 130,
                child: Text(p.id, style: const TextStyle(fontSize: 14))),
          IconButton(
              tooltip: 'Conectar',
              icon: const Icon(Icons.play_arrow, size: 20),
              onPressed: () => _conectar(p.id)),
          if (!estreito)
            IconButton(
                tooltip: 'Arquivos',
                icon: const Icon(Icons.folder_outlined, size: 20),
                onPressed: () => _conectar(p.id, arquivos: true)),
          IconButton(
              tooltip: fav ? 'Tirar dos favoritos' : 'Favoritar',
              icon: Icon(fav ? Icons.star : Icons.star_border,
                  size: 20, color: fav ? Colors.amber : null),
              onPressed: () => _favoritar(p.id)),
          _menu(p),
        ]),
      ),
    );
  }

  Widget _cartao(Peer p, double largura) {
    final fav = _favoritos.contains(p.id);
    return SizedBox(
      width: largura,
      child: Material(
        color: corCaixa(context),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onDoubleTap: () => _conectar(p.id),
          onTap: () => _id.text = p.id,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  getPlatformImage(p.platform, size: 26),
                  const Spacer(),
                  if (fav)
                    const Icon(Icons.star, size: 16, color: Colors.amber),
                  _menu(p),
                ]),
                const SizedBox(height: 6),
                Text(_nome(p),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14)),
                Text(p.id,
                    style: TextStyle(fontSize: 13, color: corSuave(context))),
                const SizedBox(height: 4),
                _status(p),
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
      icon: const Icon(Icons.more_vert, size: 18),
      onSelected: (v) {
        switch (v) {
          case 'conectar':
            _conectar(p.id);
          case 'arquivos':
            _conectar(p.id, arquivos: true);
          case 'camera':
            _conectar(p.id, camera: true);
          case 'terminal':
            _conectar(p.id, terminal: true);
          case 'tunel':
            _conectar(p.id, tunel: true);
          case 'copiar':
            Clipboard.setData(ClipboardData(text: p.id));
            showToast('ID copiado.');
          case 'favorito':
            _favoritar(p.id);
          case 'remover':
            _remover(p);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'conectar', child: Text('Conectar')),
        const PopupMenuItem(value: 'arquivos', child: Text('Arquivos')),
        const PopupMenuItem(value: 'camera', child: Text('Câmera')),
        const PopupMenuItem(value: 'terminal', child: Text('Terminal')),
        const PopupMenuItem(value: 'tunel', child: Text('Túnel TCP')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'copiar', child: Text('Copiar ID')),
        PopupMenuItem(
            value: 'favorito',
            child: Text(fav ? 'Tirar dos favoritos' : 'Favoritar')),
        if (_lista == _Lista.recentes)
          const PopupMenuItem(value: 'remover', child: Text('Tirar da lista')),
      ],
    );
  }
}
