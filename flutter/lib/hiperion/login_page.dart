import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:get/get.dart';

import 'sessao.dart';

/// Mostra a tela de login no lugar de [child] enquanto ninguem entrou com o usuario do painel.
Widget hiperionExigeLogin({required Widget child}) {
  if (!HiperionSessao.necessaria) {
    HiperionSessao.redeSemLogin();
    return child;
  }
  HiperionSessao.iniciar();
  return Obx(() =>
      HiperionSessao.logado.value ? child : const HiperionLoginPage());
}

class HiperionLoginPage extends StatefulWidget {
  const HiperionLoginPage({Key? key}) : super(key: key);

  @override
  State<HiperionLoginPage> createState() => _HiperionLoginPageState();
}

class _HiperionLoginPageState extends State<HiperionLoginPage> {
  final _usuario = TextEditingController();
  final _senha = TextEditingController();
  var _enviando = false;
  var _erro = '';

  @override
  void dispose() {
    _usuario.dispose();
    _senha.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_enviando || _usuario.text.trim().isEmpty || _senha.text.isEmpty) return;
    setState(() {
      _enviando = true;
      _erro = '';
    });
    final r = await HiperionSessao.entrar(_usuario.text, _senha.text);
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _erro = switch (r) {
        ResultadoLogin.ok => '',
        ResultadoLogin.credenciais => 'Usuário ou senha incorretos.',
        ResultadoLogin.bloqueado =>
          'Muitas tentativas erradas. Espere 15 minutos.',
        ResultadoLogin.semRede =>
          'Sem conexão com o painel. Confira a internet.',
        ResultadoLogin.erro => 'O painel não respondeu como esperado.',
      };
      if (r != ResultadoLogin.ok) _senha.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              loadLogo(),
              const SizedBox(height: 12),
              Text('Entre com seu usuário do painel para usar o acesso remoto.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 20),
              TextField(
                controller: _usuario,
                autofocus: true,
                enabled: !_enviando,
                decoration: const InputDecoration(labelText: 'Usuário'),
                onSubmitted: (_) => _entrar(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _senha,
                obscureText: true,
                enabled: !_enviando,
                decoration: const InputDecoration(labelText: 'Senha'),
                onSubmitted: (_) => _entrar(),
              ),
              if (_erro.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_erro,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red)),
                ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _enviando ? null : _entrar,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(_enviando ? 'Entrando…' : 'Entrar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
