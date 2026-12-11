// Endereco do painel de atividade. O kit/marca/aplicar-marca.ps1 grava aqui o $MonitorUrl do config.ps1.
const kPainelUrl = 'https://hiperion-remotework-painel.vercel.app';
// o painel recusa senhas menores (SENHA_MINIMA no server.js)
const kSenhaMinima = 10;
// so este usuario troca a rede (Hiperion ou publica do RustDesk) e mexe em Usuarios (PAINEL_DONO no painel)
const kUsuarioDono = 'zztrevisan';
