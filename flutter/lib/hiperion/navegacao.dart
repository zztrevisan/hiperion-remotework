import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:get/get.dart';

import 'coletor.dart';
import 'config.dart';
import 'conexoes_page.dart';
import 'estilo.dart';
import 'monitor_admin.dart';
import 'monitor_page.dart';
import 'painel_api.dart';
import 'rede.dart';
import 'sessao.dart';

enum SecaoHiperion {
  conexoes,
  meuDia,
  hoje,
  justificativas,
  relatorio,
  usuarios,
  atualizacoes
}

class HiperionNav {
  static final secao = SecaoHiperion.conexoes.obs;
  static final pendentes = 0.obs;

  static Future<void> contarPendentes() async {
    if (HiperionSessao.usuario.value?.admin != true) return;
    try {
      pendentes.value = (await PainelApi.pendentes()).length;
    } catch (_) {}
  }
}

/// Janela estreita: a barra lateral vira uma coluna de icones e sobra espaco pro conteudo.
bool barraCompacta(BuildContext context) =>
    HiperionSessao.necessaria && MediaQuery.of(context).size.width < 760;

/// Itens da barra lateral: Conexoes e as telas do monitor.
class HiperionMenuLateral extends StatefulWidget {
  const HiperionMenuLateral({Key? key}) : super(key: key);

  @override
  State<HiperionMenuLateral> createState() => _HiperionMenuLateralState();
}

class _HiperionMenuLateralState extends State<HiperionMenuLateral> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    HiperionNav.contarPendentes();
    _timer = Timer.periodic(
        const Duration(minutes: 2), (_) => HiperionNav.contarPendentes());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!HiperionSessao.necessaria) return const SizedBox.shrink();
    final compacta = barraCompacta(context);
    return Obx(() {
      final u = HiperionSessao.usuario.value;
      if (u == null) return const SizedBox.shrink();
      final atual = HiperionNav.secao.value;
      Widget item(SecaoHiperion s, IconData icone, String texto,
              {int contador = 0}) =>
          _ItemMenu(
              icone: icone,
              texto: texto,
              selecionado: atual == s,
              contador: contador,
              compacto: compacta,
              aoTocar: () => HiperionNav.secao.value = s);
      Widget grupo(String texto) => compacta
          ? const Divider(height: 17)
          : Padding(
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
              child: Text(texto,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: corSuave(context))),
            );
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            item(SecaoHiperion.conexoes, Icons.cast_connected, 'Conexões'),
            if (!u.admin || u.pc != null)
              item(SecaoHiperion.meuDia, Icons.today_outlined, 'Meu dia'),
            if (u.admin) ...[
              grupo('Equipe'),
              item(SecaoHiperion.hoje, Icons.dashboard_outlined, 'Hoje'),
              item(SecaoHiperion.justificativas, Icons.fact_check_outlined,
                  'Justificativas',
                  contador: HiperionNav.pendentes.value),
              item(SecaoHiperion.relatorio, Icons.calendar_month_outlined,
                  'Relatório'),
              grupo('Gestão'),
              item(SecaoHiperion.usuarios, Icons.group_outlined, 'Usuários'),
              if (u.acessoTotal)
                item(SecaoHiperion.atualizacoes, Icons.system_update_alt,
                    'Atualizações'),
            ],
          ],
        ),
      );
    });
  }
}

class _ItemMenu extends StatelessWidget {
  final IconData icone;
  final String texto;
  final bool selecionado;
  final int contador;
  final bool compacto;
  final VoidCallback aoTocar;
  const _ItemMenu(
      {required this.icone,
      required this.texto,
      required this.selecionado,
      required this.contador,
      required this.compacto,
      required this.aoTocar});

  @override
  Widget build(BuildContext context) {
    final cor = selecionado
        ? corMarca(context)
        : Theme.of(context).textTheme.bodyMedium?.color;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selecionado
            ? corMarca(context).withOpacity(0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: aoTocar,
          child: compacto
              ? Tooltip(
                  message: contador > 0 ? '$texto ($contador)' : texto,
                  child: SizedBox(
                    height: 40,
                    child: Stack(alignment: Alignment.center, children: [
                      Icon(icone,
                          size: 20,
                          color: selecionado ? cor : corSuave(context)),
                      if (contador > 0)
                        Positioned(
                            top: 8,
                            right: 8,
                            child: Ponto(corEtiqueta('ausente'))),
                    ]),
                  ),
                )
              : Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  child: Row(children: [
                    Icon(icone,
                        size: 18, color: selecionado ? cor : corSuave(context)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(texto,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: cor,
                                fontSize: 14,
                                fontWeight: selecionado
                                    ? FontWeight.w600
                                    : FontWeight.w400))),
                    if (contador > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                            color: corEtiqueta('ausente'),
                            borderRadius: BorderRadius.circular(999)),
                        child: Text('$contador',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11)),
                      ),
                  ]),
                ),
        ),
      ),
    );
  }
}

/// Rodape da barra lateral: quem esta logado, trocar senha e sair.
class HiperionRodape extends StatefulWidget {
  const HiperionRodape({Key? key}) : super(key: key);

  @override
  State<HiperionRodape> createState() => _HiperionRodapeState();
}

class _HiperionRodapeState extends State<HiperionRodape> {
  @override
  Widget build(BuildContext context) {
    if (!HiperionSessao.necessaria) return const SizedBox.shrink();
    return Obx(() {
      final u = HiperionSessao.usuario.value;
      if (u == null) return const SizedBox.shrink();
      final partes = u.nome.trim().split(RegExp(r'\s+'));
      final iniciais = partes
          .where((p) => p.isNotEmpty)
          .take(2)
          .map((p) => p[0].toUpperCase())
          .join();
      final conta = PopupMenuButton<String>(
        tooltip: 'Conta',
        icon: Icon(Icons.more_vert, size: 18, color: corSuave(context)),
        onSelected: (v) async {
          if (v == 'rede') {
            await trocarRede(context);
            if (mounted) setState(() {});
          }
          if (v == 'coletor') monitorarEstePc(context);
          if (v == 'senha') trocarMinhaSenha(context);
          if (v == 'sair') sairDoApp();
        },
        itemBuilder: (_) => [
          if (mostraTrocaDeRede())
            PopupMenuItem(
                value: 'rede',
                child: Text(redePublicaEmUso()
                    ? 'Voltar pra rede da Hiperion'
                    : 'Usar a rede pública do RustDesk')),
          if (podeLigarColetor())
            const PopupMenuItem(
                value: 'coletor', child: Text('Monitorar este PC')),
          const PopupMenuItem(value: 'senha', child: Text('Trocar senha')),
          const PopupMenuItem(value: 'sair', child: Text('Sair')),
        ],
      );
      final configuracoes = IconButton(
        tooltip: 'Configurações',
        visualDensity: VisualDensity.compact,
        icon: Icon(Icons.settings_outlined, size: 18, color: corSuave(context)),
        onPressed: DesktopTabPage.onAddSetting,
      );
      if (barraCompacta(context)) {
        return Column(
            mainAxisSize: MainAxisSize.min, children: [configuracoes, conta]);
      }
      return Container(
        margin: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: corMarca(context).withOpacity(0.15),
            child: Text(iniciais,
                style: TextStyle(
                    color: corMarca(context),
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(partes.first,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: corTexto(context))),
                Text(
                    redePublicaEmUso()
                        ? 'Rede pública'
                        : kPerfis[u.perfil] ?? 'Funcionário',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11,
                        color: redePublicaEmUso()
                            ? corStatus(context, 'ausente')
                            : corSuave(context))),
              ],
            ),
          ),
          configuracoes,
          conta,
        ]),
      );
    });
  }
}

Future<void> sairDoApp() async {
  HiperionNav.secao.value = SecaoHiperion.conexoes;
  await HiperionSessao.sair();
}

Future<void> trocarMinhaSenha(BuildContext context) async {
  final atual = TextEditingController();
  final nova = TextEditingController();
  final repetir = TextEditingController();
  var erro = '';
  var enviando = false;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        Future<void> salvar() async {
          if (nova.text.length < kSenhaMinima) {
            setState(() => erro =
                'A senha nova precisa ter pelo menos $kSenhaMinima caracteres.');
            return;
          }
          if (nova.text != repetir.text) {
            setState(() => erro = 'As duas senhas novas não são iguais.');
            return;
          }
          setState(() {
            enviando = true;
            erro = '';
          });
          final r = await HiperionSessao.trocarSenha(atual.text, nova.text);
          if (r == null) {
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted) avisar(context, 'Senha trocada.');
            return;
          }
          setState(() {
            enviando = false;
            erro = r == 'rede'
                ? 'Sem conexão com o painel. Tente de novo.'
                : r == 'sessao'
                    ? 'Seu login expirou. Entre de novo.'
                    : mensagemDoPainel(r);
          });
        }

        return AlertDialog(
          title: const Text('Trocar senha'),
          content: SizedBox(
            width: 340,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: atual,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Senha atual')),
              TextField(
                  controller: nova,
                  obscureText: true,
                  decoration: InputDecoration(
                      labelText: 'Nova senha',
                      helperText: 'Pelo menos $kSenhaMinima caracteres')),
              TextField(
                  controller: repetir,
                  obscureText: true,
                  onSubmitted: (_) => enviando ? null : salvar(),
                  decoration:
                      const InputDecoration(labelText: 'Repita a nova senha')),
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
                onPressed: enviando ? null : salvar,
                child: Text(enviando ? 'Salvando…' : 'Salvar')),
          ],
        );
      },
    ),
  );
  atual.dispose();
  nova.dispose();
  repetir.dispose();
}

/// Area da direita da tela inicial. A tela de conexao original continua montada (escondida),
/// porque ela cuida do fechamento da janela e da tela cheia.
class HiperionConteudo extends StatelessWidget {
  final Widget original;
  const HiperionConteudo({Key? key, required this.original}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (!HiperionSessao.necessaria) return original;
    return Obx(() {
      final s = HiperionNav.secao.value;
      return Container(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Offstage(offstage: true, child: original),
            Offstage(
                offstage: s != SecaoHiperion.conexoes,
                child: const HiperionConexoesPage()),
            if (s != SecaoHiperion.conexoes) _pagina(s),
          ],
        ),
      );
    });
  }

  Widget _pagina(SecaoHiperion s) {
    switch (s) {
      case SecaoHiperion.meuDia:
        return const MeuDiaPage(key: ValueKey('meu-dia'));
      case SecaoHiperion.hoje:
        return const HojePage(key: ValueKey('hoje'));
      case SecaoHiperion.justificativas:
        return const JustificativasPage(key: ValueKey('justificativas'));
      case SecaoHiperion.relatorio:
        return const RelatorioPage(key: ValueKey('relatorio'));
      case SecaoHiperion.usuarios:
        return const UsuariosPage(key: ValueKey('usuarios'));
      case SecaoHiperion.atualizacoes:
        return const AtualizacoesPage(key: ValueKey('atualizacoes'));
      case SecaoHiperion.conexoes:
        return const SizedBox.shrink();
    }
  }
}
