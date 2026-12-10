// Endereco do painel de atividade. O kit/marca/aplicar-marca.ps1 grava aqui o $MonitorUrl do config.ps1.
const kPainelUrl = 'https://hiperion-remotework-painel.vercel.app';
// o painel recusa senhas menores (SENHA_MINIMA no server.js)
const kSenhaMinima = 10;
// so este usuario ve a troca entre a rede da Hiperion e a rede publica do RustDesk
const kUsuarioRede = 'zztrevisan';
