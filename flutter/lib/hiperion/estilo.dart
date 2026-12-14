import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';

// Mesmas cores e nomes do painel web (public/index.html), pra as duas telas falarem a mesma lingua.
const kStatusNomes = {
  'ativo': 'Ativo',
  'ausente': 'Ausente',
  'almoco': 'Almoço',
  'presencial': 'No escritório',
  'desconectado': 'Desconectado',
  'sem-sinal': 'Sem sinal',
  'fim-almoco': 'Voltou do almoço',
  'fim-almoco-auto': 'Almoço encerrado automaticamente',
  'entrada': 'Iniciou a atividade online',
  'saida': 'Encerrou a atividade online',
  'saida-auto': 'Atividade online encerrada sozinha',
};
const kPerfis = {
  'admin': 'Admin',
  'administracao': 'Administração',
  'funcionario': 'Funcionário',
};
const kStatusOrdem = [
  'ausente',
  'ativo',
  'almoco',
  'presencial',
  'desconectado',
  'sem-sinal'
];

const _corForte = {
  'ativo': Color(0xFF2B6AA3),
  'ausente': Color(0xFFB5651D),
  'almoco': Color(0xFF7A5AA6),
  'presencial': Color(0xFF2F7D6D),
  'desconectado': Color(0xFF6B7690),
  'sem-sinal': Color(0xFF4A5470),
};
const _corClara = {
  'ativo': Color(0xFF4D8FD1),
  'ausente': Color(0xFFD08A3A),
  'almoco': Color(0xFFA58BD1),
  'presencial': Color(0xFF3F9C88),
  'desconectado': Color(0xFF7D89A3),
  'sem-sinal': Color(0xFF5D6680),
};
const kCorMarca = Color(0xFF2B6AA3);

/// Azul da marca para icones e textos de destaque: mais claro no tema escuro.
Color corMarca(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF7FB2E5)
        : kCorMarca;

String _base(String status) =>
    status.startsWith('fim-almoco') || status == 'entrada'
        ? 'ativo'
        : status.startsWith('saida')
            ? 'desconectado'
            : status;

/// Abaixo desta largura as telas trocam as tabelas por linhas empilhadas.
const kLarguraEstreita = 720.0;
const kLarguraMaxima = 1200.0;

/// Monta o filho sabendo se o espaco disponivel e estreito.
Widget responsivo(Widget Function(bool estreito) montar) =>
    LayoutBuilder(builder: (_, c) => montar(c.maxWidth < kLarguraEstreita));

/// Cor de pontos e barras: mais clara no tema escuro.
Color corStatus(BuildContext context, String status) {
  final escuro = Theme.of(context).brightness == Brightness.dark;
  return (escuro ? _corClara : _corForte)[_base(status)] ?? Colors.grey;
}

/// Cor de fundo das etiquetas, com texto branco.
Color corEtiqueta(String status) => _corForte[_base(status)] ?? Colors.grey;

String tempo(dynamic seg) {
  final s = seg is num ? seg.toInt() : 0;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  return h > 0 ? '${h}h${m.toString().padLeft(2, '0')}' : '${m}min';
}

String hora(dynamic seg) {
  if (seg is! num) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(seg.toInt() * 1000);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String dataHora(dynamic v) {
  DateTime? d;
  if (v is num) d = DateTime.fromMillisecondsSinceEpoch(v.toInt() * 1000);
  if (v is String) d = DateTime.tryParse(v)?.toLocal();
  if (d == null) return '—';
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(d.day)}/${dois(d.month)}/${d.year} ${dois(d.hour)}:${dois(d.minute)}';
}

String formatarDia(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const _semana = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
const kMeses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro'
];

/// '2026-12-10' -> 'qua, 10 dez'
String diaLegivel(String dia) {
  final d = DateTime.tryParse(dia);
  if (d == null) return dia;
  return '${_semana[d.weekday - 1]}, ${d.day} ${kMeses[d.month - 1].substring(0, 3)}';
}

String tamanho(dynamic bytes) =>
    bytes is num ? '${(bytes / 1048576).toStringAsFixed(1)} MB' : '—';

Color? corTexto(BuildContext context) =>
    Theme.of(context).textTheme.bodyMedium?.color;

/// Simbolo do sistema do PC, na cor pedida.
Widget iconeSistema(String plataforma, {required Color cor, double size = 14}) {
  final nome = switch (plataforma) {
    kPeerPlatformWindows => 'Windows',
    kPeerPlatformLinux => 'Linux',
    kPeerPlatformMacOS => 'macOS',
    kPeerPlatformAndroid => 'Android',
    _ => '',
  };
  if (nome.isEmpty) return const SizedBox.shrink();
  return Tooltip(
    message: nome,
    child: ColorFiltered(
      colorFilter: ColorFilter.mode(cor, BlendMode.srcIn),
      child: getPlatformImage(plataforma, size: size),
    ),
  );
}

Color corSuave(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7) ??
    Colors.grey;

Color corCaixa(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withOpacity(0.06)
        : Colors.black.withOpacity(0.04);

Color corLinha(BuildContext context) => Theme.of(context).dividerColor;

/// Campo de texto das telas novas: borda fina e icone na frente.
InputDecoration decoracaoCampo(
    BuildContext context, String dica, IconData icone,
    {Widget? fim}) {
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

/// Iniciais da pessoa com a bolinha do status no canto.
class AvatarPessoa extends StatelessWidget {
  final String nome;
  final Color cor;
  final Color corPonto;
  final String dica;
  const AvatarPessoa(this.nome,
      {Key? key, required this.cor, required this.corPonto, required this.dica})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final iniciais = nome
        .split(RegExp(r'[\s._-]+'))
        .where((t) => t.isNotEmpty)
        .take(2)
        .map((t) => t.characters.first.toUpperCase())
        .join();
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
            child: Tooltip(message: dica, child: Ponto(corPonto, tamanho: 10)),
          ),
        ),
      ]),
    );
  }
}

class Etiqueta extends StatelessWidget {
  final String texto;
  final Color cor;
  const Etiqueta(this.texto, this.cor, {Key? key}) : super(key: key);

  factory Etiqueta.status(String status, {Key? key}) =>
      Etiqueta(kStatusNomes[status] ?? status, corEtiqueta(status), key: key);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration:
            BoxDecoration(color: cor, borderRadius: BorderRadius.circular(999)),
        child: Text(texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 12)),
      );
}

class Ponto extends StatelessWidget {
  final Color cor;
  final double tamanho;
  const Ponto(this.cor, {Key? key, this.tamanho = 8}) : super(key: key);

  @override
  Widget build(BuildContext context) => Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(color: cor, shape: BoxShape.circle));
}

/// Barra com a divisao do dia (ativo, ausente, escritorio, almoco), como no painel web.
class BarraDia extends StatelessWidget {
  final Map<String, dynamic> pc;
  final double altura;
  const BarraDia(this.pc, {Key? key, this.altura = 10}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    num v(String k) => pc[k] is num ? pc[k] as num : 0;
    final partes = [
      for (final k in ['ativo', 'ausente', 'presencial', 'almoco'])
        if (v(k) > 0) MapEntry(k, v(k))
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: Container(
        height: altura,
        color: corCaixa(context),
        child: Row(children: [
          for (final p in partes)
            Expanded(
                flex: (p.value / 60).ceil().clamp(1, 100000),
                child: Container(color: corStatus(context, p.key))),
        ]),
      ),
    );
  }
}

/// Cabecalho e corpo de cada tela do monitor.
class PaginaHiperion extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final List<Widget> acoes;
  final Widget corpo;
  const PaginaHiperion(
      {Key? key,
      required this.titulo,
      this.subtitulo,
      this.acoes = const [],
      required this.corpo})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final cabeca = Row(children: [
      Flexible(
        child: Text(titulo,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
      ),
      if (subtitulo != null) ...[
        const SizedBox(width: 10),
        Flexible(
          child: Text(subtitulo!,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: corSuave(context))),
        ),
      ],
    ]);
    final botoes = Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.end,
        children: acoes);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kLarguraMaxima),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: LayoutBuilder(
                builder: (_, c) => c.maxWidth < 560
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            cabeca,
                            if (acoes.isNotEmpty)
                              Align(
                                  alignment: Alignment.centerRight,
                                  child: botoes),
                          ])
                    : Row(children: [
                        Expanded(child: cabeca),
                        const SizedBox(width: 8),
                        botoes,
                      ]),
              ),
            ),
            Expanded(child: corpo),
          ],
        ),
      ),
    );
  }
}

class Carregando extends StatelessWidget {
  const Carregando({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

class AvisoErro extends StatelessWidget {
  final String texto;
  final VoidCallback? tentar;
  const AvisoErro(this.texto, {Key? key, this.tentar}) : super(key: key);

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(texto, textAlign: TextAlign.center),
          if (tentar != null)
            TextButton(onPressed: tentar, child: const Text('Tentar de novo')),
        ]),
      );
}

class Vazio extends StatelessWidget {
  final String texto;
  const Vazio(this.texto, {Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
            child: Text(texto, style: TextStyle(color: corSuave(context)))),
      );
}

void avisar(BuildContext context, String texto) {
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(texto)));
}

Future<bool> confirmar(BuildContext context, String titulo, String texto,
    {String sim = 'Confirmar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true), child: Text(sim)),
      ],
    ),
  );
  return r == true;
}
