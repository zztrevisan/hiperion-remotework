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
