// Regras puras do login no painel, separadas para os testes nao dependerem do app.

/// Token do cookie `sessao` num cabecalho Set-Cookie do painel.
String? tokenDoSetCookie(String? setCookie) {
  if (setCookie == null) return null;
  final m = RegExp(r'(?:^|[;,]\s*)sessao=([0-9a-fA-F]+)').firstMatch(setCookie);
  return m?.group(1);
}

/// Um login salvo vale enquanto nao passar a hora em que expira.
bool sessaoAindaVale(int expiraMs, DateTime agora) =>
    expiraMs > 0 && agora.millisecondsSinceEpoch < expiraMs;

final _hostValido =
    RegExp(r'^[A-Za-z0-9](?:[A-Za-z0-9.-]{0,251}[A-Za-z0-9])?(?::\d{1,5})?$');
final _chaveValida = RegExp(r'^[A-Za-z0-9+/]{43}=$');

/// Servidor que veio do painel em /api/eu: (host, chave), ('', '') pra voltar ao
/// de fabrica, ou null quando o valor nao serve e nada deve mudar.
(String, String)? servidorDoPainel(dynamic rede) {
  if (rede == null) return ('', '');
  if (rede is! Map) return null;
  final host = '${rede['host'] ?? ''}'.trim();
  final chave = '${rede['chave'] ?? ''}'.trim();
  if (!_hostValido.hasMatch(host) || !_chaveValida.hasMatch(chave)) return null;
  return (host, chave);
}
