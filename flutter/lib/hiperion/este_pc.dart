import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';

import 'estilo.dart';

/// ID e senha deste computador, em cima do rodape da barra lateral.
class HiperionEstePc extends StatelessWidget {
  const HiperionEstePc({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final modelo = gFFI.serverModel;
    return AnimatedBuilder(
      animation:
          Listenable.merge([modelo, modelo.serverId, modelo.serverPasswd]),
      builder: (context, _) {
        final soAceite = modelo.approveMode == 'click';
        final soFixa = modelo.verificationMethod == kUsePermanentPassword;
        final temporaria = !soAceite && !soFixa;
        final id = modelo.serverId.text;
        return Container(
          margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
          decoration: BoxDecoration(
              color: corCaixa(context),
              border: Border.all(color: corLinha(context)),
              borderRadius: BorderRadius.circular(10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Tooltip(
                message: translate('desk_tip'),
                child: Row(children: [
                  iconeSistema(
                      isWindows
                          ? kPeerPlatformWindows
                          : isMacOS
                              ? kPeerPlatformMacOS
                              : kPeerPlatformLinux,
                      cor: corMarca(context),
                      size: 15),
                  const SizedBox(width: 7),
                  Text('Este PC',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: corTexto(context))),
                ]),
              ),
              const SizedBox(height: 8),
              _campo(context, 'ID', id, tamanho: 17, botoes: [
                _botao(context, Icons.copy_outlined, 'Copiar o ID',
                    () => _copiar(id.replaceAll(RegExp(r'\s'), ''), 'ID')),
              ]),
              const SizedBox(height: 6),
              _campo(
                  context,
                  'Senha de uso único',
                  soAceite
                      ? 'Só com aceite na tela'
                      : soFixa
                          ? 'Só a senha fixa'
                          : modelo.serverPasswd.text,
                  tamanho: temporaria ? 15 : 12,
                  botoes: [
                    if (temporaria) ...[
                      _botao(context, Icons.copy_outlined, 'Copiar a senha',
                          () => _copiar(modelo.serverPasswd.text, 'Senha')),
                      _botao(context, Icons.refresh, 'Gerar outra senha',
                          () => bind.mainUpdateTemporaryPassword()),
                    ],
                    if (!bind.isDisableSettings())
                      _botao(
                          context,
                          Icons.edit_outlined,
                          'Configurar a senha',
                          () => DesktopSettingPage.switch2page(
                              SettingsTabKey.safety)),
                  ]),
            ],
          ),
        );
      },
    );
  }

  static void _copiar(String texto, String nome) {
    Clipboard.setData(ClipboardData(text: texto));
    showToast(nome == 'ID' ? 'ID copiado.' : 'Senha copiada.');
  }

  Widget _campo(BuildContext context, String rotulo, String valor,
          {required double tamanho, required List<Widget> botoes}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(rotulo, style: TextStyle(fontSize: 11, color: corSuave(context))),
        Row(children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(valor,
                  style: TextStyle(
                      fontSize: tamanho,
                      fontWeight: FontWeight.w500,
                      color: corTexto(context))),
            ),
          ),
          ...botoes,
        ]),
      ]);

  Widget _botao(BuildContext context, IconData icone, String dica,
          VoidCallback aoTocar) =>
      IconButton(
        tooltip: dica,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 26, height: 26),
        splashRadius: 14,
        icon: Icon(icone, size: 16, color: corSuave(context)),
        onPressed: aoTocar,
      );
}
