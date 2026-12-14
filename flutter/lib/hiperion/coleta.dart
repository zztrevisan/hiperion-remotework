import 'dart:async';

import 'package:flutter/material.dart';

import 'estilo.dart';
import 'painel_api.dart';

String horaSegundos(dynamic seg) => seg is num
    ? '${hora(seg)}:${DateTime.fromMillisecondsSinceEpoch(seg.toInt() * 1000).second.toString().padLeft(2, '0')}'
    : '—';

/// Diz com todas as letras quando nao ha dados porque a coleta nao esta rodando.
class AvisoColeta extends StatelessWidget {
  final String titulo;
  final String texto;
  final String? botao;
  final VoidCallback? aoTocar;
  const AvisoColeta(this.titulo, this.texto,
      {Key? key, this.botao, this.aoTocar})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final cor = corStatus(context, 'ausente');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: cor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.sensors_off_outlined, size: 20, color: cor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: corTexto(context))),
              const SizedBox(height: 4),
              Text(texto,
                  style: TextStyle(
                      fontSize: 13, height: 1.4, color: corTexto(context))),
              if (botao != null) ...[
                const SizedBox(height: 12),
                ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: kCorMarca,
                        foregroundColor: Colors.white,
                        elevation: 0),
                    onPressed: aoTocar,
                    child: Text(botao!)),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}

/// Cada sinal que o painel recebeu do PC no dia: de onde saem os tempos mostrados.
class RegistrosDoDia extends StatefulWidget {
  final String pc;
  final String dia;
  final bool aoVivo;
  const RegistrosDoDia(
      {Key? key, required this.pc, required this.dia, required this.aoVivo})
      : super(key: key);

  @override
  State<RegistrosDoDia> createState() => _RegistrosDoDiaState();
}

class _RegistrosDoDiaState extends State<RegistrosDoDia> {
  List<Map<String, dynamic>>? _sinais;
  var _erro = '';
  var _aberto = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _carregar();
    if (widget.aoVivo) {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => _carregar());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final s = await PainelApi.sinais(widget.pc, widget.dia);
      if (!mounted) return;
      setState(() {
        _sinais = [for (final e in s) Map<String, dynamic>.from(e as Map)];
        _erro = '';
      });
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final suave = TextStyle(fontSize: 13, color: corSuave(context));
    final sinais = _sinais;
    if (sinais == null) {
      return Text(_erro.isEmpty ? 'Carregando…' : _erro, style: suave);
    }
    if (sinais.isEmpty) {
      return Text('Nenhum registro guardado neste dia.', style: suave);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(TextSpan(children: [
        TextSpan(
            text: '${sinais.length}',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: corTexto(context))),
        TextSpan(
            text: sinais.length == 1 ? ' registro' : ' registros recebidos',
            style: suave),
      ])),
      Text(
          'Primeiro às ${horaSegundos(sinais.first['ts'])}, '
          'último às ${horaSegundos(sinais.last['ts'])}',
          style: suave),
      const SizedBox(height: 10),
      FaixaDoDia(sinais),
      const SizedBox(height: 4),
      TextButton.icon(
        style: TextButton.styleFrom(
            foregroundColor: corMarca(context), padding: EdgeInsets.zero),
        onPressed: () => setState(() => _aberto = !_aberto),
        icon: Icon(_aberto ? Icons.expand_less : Icons.expand_more, size: 18),
        label: Text(_aberto ? 'Esconder registros' : 'Ver um por um'),
      ),
      if (_aberto)
        Container(
          height: 240,
          decoration: BoxDecoration(
              border: Border.all(color: corLinha(context)),
              borderRadius: BorderRadius.circular(10)),
          child: ListView.builder(
            itemCount: sinais.length,
            itemBuilder: (_, i) => _linha(sinais[sinais.length - 1 - i]),
          ),
        ),
    ]);
  }

  Widget _linha(Map<String, dynamic> s) {
    final ocioso = s['ocioso'] is num ? (s['ocioso'] as num).toInt() : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(children: [
        SizedBox(
            width: 64,
            child: Text(horaSegundos(s['ts']),
                style: TextStyle(fontSize: 12, color: corSuave(context)))),
        Ponto(corStatus(context, '${s['status']}')),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
              '${s['conectado'] == true ? 'Acesso remoto aberto' : 'Sem acesso remoto'}, '
              '${ocioso < 60 ? 'em uso' : 'parado há ${tempo(ocioso)}'}',
              style: TextStyle(fontSize: 12, color: corTexto(context))),
        ),
      ]),
    );
  }
}

/// O dia minuto a minuto: cor = status registrado, vazio = nenhum registro.
class FaixaDoDia extends StatelessWidget {
  final List<Map<String, dynamic>> sinais;
  const FaixaDoDia(this.sinais, {Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final inicio = (sinais.first['ts'] as num).toInt() ~/ 3600 * 3600;
    final fim = ((sinais.last['ts'] as num).toInt() ~/ 3600 + 1) * 3600;
    final suave = TextStyle(fontSize: 11, color: corSuave(context));
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Container(
          color: corCaixa(context),
          height: 18,
          width: double.infinity,
          child: CustomPaint(
              painter: _Faixa([
            for (final (i, s) in sinais.indexed)
              (
                ((s['ts'] as num) - inicio) / (fim - inicio),
                // um sinal vale ate o proximo, no maximo 2 minutos, como na conta do painel
                (i + 1 < sinais.length
                        ? ((sinais[i + 1]['ts'] as num) - (s['ts'] as num))
                            .clamp(0, 120)
                        : 60) /
                    (fim - inicio),
                corStatus(context, '${s['status']}'),
              )
          ])),
        ),
      ),
      const SizedBox(height: 4),
      Row(children: [
        Text(hora(inicio), style: suave),
        const Spacer(),
        Text(hora(fim), style: suave),
      ]),
    ]);
  }
}

class _Faixa extends CustomPainter {
  final List<(double, double, Color)> partes;
  _Faixa(this.partes);

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, largura, cor) in partes) {
      canvas.drawRect(
          Rect.fromLTWH(
              x * size.width, 0, largura * size.width + 0.5, size.height),
          Paint()
            ..color = cor
            ..isAntiAlias = false);
    }
  }

  @override
  bool shouldRepaint(_Faixa antiga) => true;
}
