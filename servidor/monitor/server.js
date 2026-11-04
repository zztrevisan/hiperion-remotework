// Painel de atividade do Hiperion RemoteWork.
// Recebe um sinal por minuto de cada PC da empresa e guarda so status e tempos:
// nada de tela, teclas, sites ou arquivos.
import http from 'node:http';
import { createHash, createHmac, randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';
import { promisify } from 'node:util';
import * as atualizacao from './atualizacao.js';

const PORTA = Number(process.env.PORTA || 8080);
const ENDERECO = process.env.ENDERECO || '127.0.0.1';  // so o Caddy (HTTPS) fala com o painel
const SEGREDO = process.env.MONITOR_SEGREDO;            // o mesmo $MonitorSegredo do config.ps1
const USUARIO = (process.env.PAINEL_USUARIO || 'admin').toLowerCase(); // primeiro administrador
const SENHA = process.env.PAINEL_SENHA;                 // so e lida enquanto nao existe nenhum usuario
const MINUTOS_AUSENTE = Number(process.env.MINUTOS_AUSENTE || 10);
const IPS_PERMITIDOS = (process.env.IPS_PERMITIDOS || '').split(',').map(s => s.trim()).filter(Boolean);
const FUSO = process.env.FUSO || 'America/Sao_Paulo';
const NA_VERCEL = Boolean(process.env.VERCEL);          // sem disco: o banco em /tmp some quando a funcao reinicia
const DEMO = process.env.DEMO === '1';                 // preenche com PCs de exemplo, so para teste
const BANCO = process.env.BANCO || (NA_VERCEL ? '/tmp/monitor.db' : './dados/monitor.db');

const SEM_SINAL_SEG = 180;   // sem sinal por 3 min = PC desligado ou ninguem logado
const MAX_CREDITO_SEG = 120; // um sinal atrasado nunca conta mais de 2 min
const SESSAO_SEG = 12 * 3600; // o login dura 12 horas
const MAX_ERROS = 5;          // erros de senha antes de bloquear por 15 min
const BLOQUEIO_SEG = 15 * 60;
const SENHA_MINIMA = 10;
const FOTO_MAX_BYTES = 150 * 1024; // o navegador reduz a foto para 256x256 antes de enviar
const ANEXO_MAX_BYTES = 600 * 1024; // comprovante: o navegador reduz para ate 1600px
const ALMOCO_MAX_SEG = 4 * 3600;   // almoco esquecido aberto fecha sozinho
const DIAS_JUSTIFICAR = 7;         // ate quantos dias para tras da para justificar
const USUARIO_VALIDO = /^[a-z0-9._-]{3,32}$/;

if (!SEGREDO) {
  console.error('Defina MONITOR_SEGREDO (veja o .env.exemplo).');
  process.exit(1);
}

const db = new DatabaseSync(BANCO);
db.exec(`
  PRAGMA journal_mode = WAL;
  CREATE TABLE IF NOT EXISTS pcs (
    pc TEXT PRIMARY KEY,
    funcionario TEXT NOT NULL,
    status TEXT NOT NULL,
    ocioso INTEGER NOT NULL,
    ultimo_sinal INTEGER NOT NULL,
    desde INTEGER NOT NULL
  );
  CREATE TABLE IF NOT EXISTS dias (
    pc TEXT NOT NULL,
    dia TEXT NOT NULL,
    ativo INTEGER NOT NULL DEFAULT 0,
    ausente INTEGER NOT NULL DEFAULT 0,
    presencial INTEGER NOT NULL DEFAULT 0,
    primeira_conexao INTEGER,
    ultima_conexao INTEGER,
    PRIMARY KEY (pc, dia)
  );
  CREATE TABLE IF NOT EXISTS eventos (
    id INTEGER PRIMARY KEY,
    pc TEXT NOT NULL,
    ts INTEGER NOT NULL,
    status TEXT NOT NULL
  );
  CREATE INDEX IF NOT EXISTS eventos_pc_ts ON eventos (pc, ts);
  CREATE TABLE IF NOT EXISTS pausas (
    id INTEGER PRIMARY KEY,
    pc TEXT NOT NULL,
    inicio INTEGER NOT NULL,
    fim INTEGER,
    automatica INTEGER NOT NULL DEFAULT 0
  );
  CREATE INDEX IF NOT EXISTS pausas_pc_inicio ON pausas (pc, inicio);
  CREATE TABLE IF NOT EXISTS justificativas (
    id INTEGER PRIMARY KEY,
    pc TEXT NOT NULL,
    usuario_id INTEGER,
    autor TEXT NOT NULL,
    dia TEXT NOT NULL,
    minutos INTEGER NOT NULL,
    motivo TEXT NOT NULL,
    anexo BLOB,
    situacao TEXT NOT NULL DEFAULT 'pendente',
    observacao TEXT,
    revisor TEXT,
    criada INTEGER NOT NULL
  );
  CREATE TABLE IF NOT EXISTS fotos (
    pc TEXT PRIMARY KEY,
    dados BLOB NOT NULL,
    atualizado INTEGER NOT NULL
  );
  CREATE TABLE IF NOT EXISTS usuarios (
    id INTEGER PRIMARY KEY,
    usuario TEXT NOT NULL UNIQUE,
    nome TEXT NOT NULL,
    senha TEXT NOT NULL,
    admin INTEGER NOT NULL DEFAULT 0
  );
  CREATE TABLE IF NOT EXISTS sessoes (
    token TEXT PRIMARY KEY,
    usuario_id INTEGER NOT NULL REFERENCES usuarios (id) ON DELETE CASCADE,
    expira INTEGER NOT NULL
  );
  CREATE TABLE IF NOT EXISTS versoes_pc (
    pc TEXT PRIMARY KEY,
    sha256 TEXT,
    ok INTEGER NOT NULL,
    mensagem TEXT,
    quando INTEGER NOT NULL
  );
  PRAGMA foreign_keys = ON;
`);
// bancos antigos: quem nao era administrador vira funcionario, sem PC vinculado
if (!db.prepare('PRAGMA table_info(usuarios)').all().some((c) => c.name === 'pc')) {
  db.exec('ALTER TABLE usuarios ADD COLUMN pc TEXT');
}
db.exec('CREATE UNIQUE INDEX IF NOT EXISTS usuarios_pc ON usuarios (pc) WHERE pc IS NOT NULL');

const sql = {
  pc: db.prepare('SELECT * FROM pcs WHERE pc = ?'),
  salvarPc: db.prepare(`INSERT INTO pcs (pc, funcionario, status, ocioso, ultimo_sinal, desde)
    VALUES (?, ?, ?, ?, ?, ?)
    ON CONFLICT (pc) DO UPDATE SET funcionario = excluded.funcionario, status = excluded.status,
      ocioso = excluded.ocioso, ultimo_sinal = excluded.ultimo_sinal, desde = excluded.desde`),
  garantirDia: db.prepare('INSERT OR IGNORE INTO dias (pc, dia) VALUES (?, ?)'),
  somar: {
    ativo: db.prepare('UPDATE dias SET ativo = ativo + ? WHERE pc = ? AND dia = ?'),
    ausente: db.prepare('UPDATE dias SET ausente = ausente + ? WHERE pc = ? AND dia = ?'),
    presencial: db.prepare('UPDATE dias SET presencial = presencial + ? WHERE pc = ? AND dia = ?'),
  },
  conexao: db.prepare(`UPDATE dias SET primeira_conexao = COALESCE(primeira_conexao, ?), ultima_conexao = ?
    WHERE pc = ? AND dia = ?`),
  evento: db.prepare('INSERT INTO eventos (pc, ts, status) VALUES (?, ?, ?)'),
  todos: db.prepare(`SELECT p.*, d.ativo, d.ausente, d.presencial, d.primeira_conexao, d.ultima_conexao, f.atualizado AS foto
    FROM pcs p LEFT JOIN dias d ON d.pc = p.pc AND d.dia = ?
    LEFT JOIN fotos f ON f.pc = p.pc ORDER BY p.funcionario`),
  foto: db.prepare('SELECT dados FROM fotos WHERE pc = ?'),
  salvarFoto: db.prepare(`INSERT INTO fotos (pc, dados, atualizado) VALUES (?, ?, ?)
    ON CONFLICT (pc) DO UPDATE SET dados = excluded.dados, atualizado = excluded.atualizado`),
  removerFoto: db.prepare('DELETE FROM fotos WHERE pc = ?'),
  relatorioDias: db.prepare(`SELECT p.pc, p.funcionario, SUM(d.ativo) AS ativo, SUM(d.ausente) AS ausente,
      SUM(d.presencial) AS presencial, SUM(d.primeira_conexao IS NOT NULL OR d.ativo + d.ausente > 0) AS dias_remotos
    FROM pcs p JOIN dias d ON d.pc = p.pc WHERE d.dia >= ? AND d.dia <= ? GROUP BY p.pc`),
  relatorioJustificativas: db.prepare(`SELECT pc, situacao, COUNT(*) AS n, SUM(minutos) AS minutos
    FROM justificativas WHERE dia >= ? AND dia <= ? GROUP BY pc, situacao`),
  eventosDia: db.prepare('SELECT ts, status FROM eventos WHERE pc = ? AND ts >= ? AND ts < ? ORDER BY ts'),
  usuarios: db.prepare('SELECT id, usuario, nome, admin, pc FROM usuarios ORDER BY nome'),
  contarUsuarios: db.prepare('SELECT COUNT(*) AS n FROM usuarios'),
  contarPcs: db.prepare('SELECT COUNT(*) AS n FROM pcs'),
  contarAdmins: db.prepare('SELECT COUNT(*) AS n FROM usuarios WHERE admin = 1'),
  usuarioPorNome: db.prepare('SELECT * FROM usuarios WHERE usuario = ?'),
  usuarioPorId: db.prepare('SELECT * FROM usuarios WHERE id = ?'),
  criarUsuario: db.prepare('INSERT INTO usuarios (usuario, nome, senha, admin, pc) VALUES (?, ?, ?, ?, ?)'),
  usuarioDoPc: db.prepare('SELECT id FROM usuarios WHERE pc = ?'),
  vincularPc: db.prepare('UPDATE usuarios SET pc = ? WHERE id = ?'),
  trocarSenha: db.prepare('UPDATE usuarios SET senha = ? WHERE id = ?'),
  removerUsuario: db.prepare('DELETE FROM usuarios WHERE id = ?'),
  criarSessao: db.prepare('INSERT INTO sessoes (token, usuario_id, expira) VALUES (?, ?, ?)'),
  sessao: db.prepare(`SELECT u.id, u.usuario, u.nome, u.admin, u.pc FROM sessoes s JOIN usuarios u ON u.id = s.usuario_id
    WHERE s.token = ? AND s.expira > ?`),
  apagarSessao: db.prepare('DELETE FROM sessoes WHERE token = ?'),
  apagarSessoesDe: db.prepare('DELETE FROM sessoes WHERE usuario_id = ?'),
  apagarVencidas: db.prepare('DELETE FROM sessoes WHERE expira <= ?'),
  pausaAberta: db.prepare('SELECT * FROM pausas WHERE pc = ? AND fim IS NULL'),
  pausasAbertas: db.prepare('SELECT pc FROM pausas WHERE fim IS NULL'),
  abrirPausa: db.prepare('INSERT INTO pausas (pc, inicio) VALUES (?, ?)'),
  fecharPausa: db.prepare('UPDATE pausas SET fim = ? WHERE id = ?'),
  fecharEsquecidas: db.prepare('UPDATE pausas SET fim = inicio + ?, automatica = 1 WHERE fim IS NULL AND inicio < ?'),
  pausasPeriodo: db.prepare('SELECT * FROM pausas WHERE inicio >= ? AND inicio < ? ORDER BY inicio'),
  justificado: db.prepare(`SELECT pc, SUM(minutos) AS minutos FROM justificativas
    WHERE dia = ? AND situacao = 'aprovada' GROUP BY pc`),
  criarJustificativa: db.prepare(`INSERT INTO justificativas (pc, usuario_id, autor, dia, minutos, motivo, anexo, criada)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?)`),
  justificativa: db.prepare('SELECT * FROM justificativas WHERE id = ?'),
  minhasJustificativas: db.prepare(`SELECT id, dia, minutos, motivo, situacao, observacao, revisor, criada, anexo IS NOT NULL AS temAnexo
    FROM justificativas WHERE pc = ? ORDER BY criada DESC LIMIT 30`),
  justificativasPendentes: db.prepare(`SELECT id, pc, autor, dia, minutos, motivo, situacao, criada, anexo IS NOT NULL AS temAnexo
    FROM justificativas WHERE situacao = 'pendente' ORDER BY criada`),
  decidir: db.prepare('UPDATE justificativas SET situacao = ?, observacao = ?, revisor = ? WHERE id = ?'),
  gravarVersaoPc: db.prepare(`INSERT INTO versoes_pc (pc, sha256, ok, mensagem, quando) VALUES (?, ?, ?, ?, ?)
    ON CONFLICT (pc) DO UPDATE SET sha256 = excluded.sha256, ok = excluded.ok, mensagem = excluded.mensagem, quando = excluded.quando`),
  versoesPc: db.prepare('SELECT pc, sha256, ok, mensagem, quando FROM versoes_pc ORDER BY pc'),
};

const formatoDia = new Intl.DateTimeFormat('en-CA', { timeZone: FUSO, year: 'numeric', month: '2-digit', day: '2-digit' });
const diaDe = (seg) => formatoDia.format(new Date(seg * 1000));
const agora = () => Math.floor(Date.now() / 1000);

// Token de cada PC = HMAC(segredo, nome do PC): um token vazado so serve para aquele PC
const tokenDoPc = (pc) => createHmac('sha256', SEGREDO).update(pc.toLowerCase()).digest('hex');
// Token do atualizador, separado: o PC de casa tem este mas nao consegue mandar sinal de atividade
const tokenAtualizacao = (pc) => createHmac('sha256', SEGREDO).update(`atualizacao|${pc.toLowerCase()}`).digest('hex');

function iguais(a, b) {
  const x = Buffer.from(String(a));
  const y = Buffer.from(String(b));
  return x.length === y.length && timingSafeEqual(x, y);
}

const scryptAsync = promisify(scrypt);

async function hashSenha(senha) {
  const sal = randomBytes(16);
  const chave = await scryptAsync(senha, sal, 32);
  return `${sal.toString('hex')}:${chave.toString('hex')}`;
}

async function senhaConfere(senha, guardada) {
  const [sal, chave] = guardada.split(':');
  const calculada = await scryptAsync(senha, Buffer.from(sal, 'hex'), 32);
  return timingSafeEqual(calculada, Buffer.from(chave, 'hex'));
}

if (sql.contarUsuarios.get().n === 0) {
  if (!SENHA) {
    console.error('Defina PAINEL_SENHA para criar o primeiro administrador (veja o .env.exemplo).');
    process.exit(1);
  }
  sql.criarUsuario.run(USUARIO, 'Administrador', await hashSenha(SENHA), 1, null);
}
// usuario inexistente gasta o mesmo tempo que senha errada
const HASH_FALSO = await hashSenha(randomBytes(16).toString('hex'));

// PCs de exemplo para testar o painel sem agentes
async function preencherDemo() {
  if (sql.contarPcs.get().n) return;
  const ts = agora();
  const dia = diaDe(ts);
  const status = ['ativo', 'ativo', 'ativo', 'ausente', 'presencial', 'ativo', 'desconectado', 'ativo'];
  for (let i = 1; i <= 24; i++) {
    const atual = status[i % status.length];
    const pc = `PC-${String(i).padStart(2, '0')}`;
    sql.salvarPc.run(pc, `Funcionário ${i}`, atual, atual === 'ausente' ? 900 : 20, ts, ts - (i * 7 % 180 + 5) * 60);
    sql.garantirDia.run(pc, dia);
    sql.somar.ativo.run((i * 13 % 300 + 30) * 60, pc, dia);
    sql.somar.ausente.run((i * 5 % 45) * 60, pc, dia);
    sql.somar.presencial.run((i % 4 === 0 ? 120 : 0) * 60, pc, dia);
    if (atual !== 'presencial' && atual !== 'desconectado') sql.conexao.run(ts - 4 * 3600, ts - 60, pc, dia);
    sql.evento.run(pc, ts - 4 * 3600, 'ativo');
    sql.evento.run(pc, ts - 60 * 60, atual);
  }
  for (let atras = 1; atras <= 21; atras++) {
    const data = new Date((ts - atras * 86400) * 1000);
    if ([0, 6].includes(data.getUTCDay())) continue;
    const outroDia = diaDe(ts - atras * 86400);
    for (let i = 1; i <= 24; i++) {
      const pc = `PC-${String(i).padStart(2, '0')}`;
      if ((i + atras) % 9 === 0) continue; // falta de vez em quando
      sql.garantirDia.run(pc, outroDia);
      sql.somar.ativo.run(((i * 17 + atras * 31) % 120 + 360) * 60, pc, outroDia);
      sql.somar.ausente.run(((i * 7 + atras * 11) % 50) * 60, pc, outroDia);
      sql.somar.presencial.run((i % 5 === 0 ? 90 : 0) * 60, pc, outroDia);
      const almoco = ts - atras * 86400 - 5 * 3600;
      sql.abrirPausa.run(pc, almoco);
      sql.fecharPausa.run(almoco + ((i + atras) % 30 + 45) * 60, db.prepare('SELECT last_insert_rowid() AS id').get().id);
    }
    if (atras % 4 === 0) {
      sql.criarJustificativa.run('PC-03', null, 'Funcionário 3', outroDia, 40, 'Queda de energia em casa.', null, ts - atras * 86400);
      sql.decidir.run('aprovada', null, 'Administrador', db.prepare('SELECT last_insert_rowid() AS id').get().id);
    }
  }
  sql.abrirPausa.run('PC-04', ts - 20 * 60);
  sql.criarJustificativa.run('PC-02', null, 'Funcionário 2', dia, 30, 'Consulta médica no fim da manhã.', null, ts - 3600);
  sql.criarJustificativa.run('PC-09', null, 'Funcionário 9', dia, 45, 'Internet caiu em casa.', null, ts - 1800);
  if (process.env.DEMO_SENHA_FUNCIONARIO) {
    sql.criarUsuario.run('funcionario', 'Funcionário 1', await hashSenha(process.env.DEMO_SENHA_FUNCIONARIO), 0, 'PC-01');
  }
}

function classificar(conectado, ocioso) {
  const usando = ocioso < MINUTOS_AUSENTE * 60;
  if (conectado) return usando ? 'ativo' : 'ausente';
  return usando ? 'presencial' : 'desconectado';
}

function fecharEsquecidas() {
  sql.fecharEsquecidas.run(ALMOCO_MAX_SEG, agora() - ALMOCO_MAX_SEG);
}

// limites do dia no fuso configurado: procura a meia-noite local
function limitesDoDia(dia) {
  const inicio = Math.floor(new Date(`${dia}T00:00:00Z`).getTime() / 1000) - 14 * 3600;
  return [inicio, inicio + 40 * 3600];
}

function pausasDoDia(dia) {
  return sql.pausasPeriodo.all(...limitesDoDia(dia)).filter((p) => diaDe(p.inicio) === dia);
}

function registrarSinal({ pc, funcionario, conectado, ocioso }) {
  const ts = agora();
  fecharEsquecidas();
  const status = sql.pausaAberta.get(pc) ? 'almoco' : classificar(conectado, ocioso);
  const anterior = sql.pc.get(pc);
  const continuo = anterior && ts - anterior.ultimo_sinal <= SEM_SINAL_SEG;

  // o tempo desde o ultimo sinal conta para o status que o PC tinha
  if (continuo && sql.somar[anterior.status]) {
    const dia = diaDe(anterior.ultimo_sinal);
    sql.garantirDia.run(pc, dia);
    sql.somar[anterior.status].run(Math.min(ts - anterior.ultimo_sinal, MAX_CREDITO_SEG), pc, dia);
  }
  if (conectado) {
    const dia = diaDe(ts);
    sql.garantirDia.run(pc, dia);
    sql.conexao.run(ts, ts, pc, dia);
  }

  const mudou = !continuo || anterior.status !== status;
  if (mudou && status !== 'almoco') sql.evento.run(pc, ts, status); // o almoco entra na linha do tempo pelas pausas
  sql.salvarPc.run(pc, funcionario, status, ocioso, ts, mudou ? ts : anterior.desde);
  return status;
}

function painel(dia) {
  fecharEsquecidas();
  const ts = agora();
  const eHoje = dia === diaDe(ts);
  const parado = (p) => !DEMO && ts - p.ultimo_sinal > SEM_SINAL_SEG;
  const abertas = new Set(sql.pausasAbertas.all().map((p) => p.pc));
  const almocos = {};
  for (const a of pausasDoDia(dia)) almocos[a.pc] = (almocos[a.pc] || 0) + (a.fim || ts) - a.inicio;
  const justificado = Object.fromEntries(sql.justificado.all(dia).map((j) => [j.pc, j.minutos]));
  return sql.todos.all(dia).map((p) => ({
    pc: p.pc,
    funcionario: p.funcionario,
    status: eHoje && abertas.has(p.pc) ? 'almoco' : eHoje && parado(p) ? 'sem-sinal' : p.status === 'almoco' ? 'desconectado' : p.status,
    desde: parado(p) ? p.ultimo_sinal : p.desde,
    ultimoSinal: p.ultimo_sinal,
    ativo: p.ativo || 0,
    ausente: p.ausente || 0,
    presencial: p.presencial || 0,
    almoco: almocos[p.pc] || 0,
    justificado: (justificado[p.pc] || 0) * 60,
    primeiraConexao: p.primeira_conexao,
    ultimaConexao: p.ultima_conexao,
    foto: p.foto,
  }));
}

function eventosDoDia(pc, dia) {
  const eventos = sql.eventosDia.all(pc, ...limitesDoDia(dia)).filter((e) => diaDe(e.ts) === dia);
  for (const a of pausasDoDia(dia).filter((x) => x.pc === pc)) {
    eventos.push({ ts: a.inicio, status: 'almoco' });
    if (a.fim) eventos.push({ ts: a.fim, status: a.automatica ? 'fim-almoco-auto' : 'fim-almoco' });
  }
  return eventos.sort((x, y) => x.ts - y.ts);
}

function lerCorpo(req, limite = 4096) {
  return new Promise((resolve, reject) => {
    let texto = '';
    req.on('data', (parte) => {
      texto += parte;
      if (texto.length > limite) { reject(new Error('corpo grande demais')); req.destroy(); }
    });
    req.on('end', () => resolve(texto));
    req.on('error', reject);
  });
}

function responder(res, codigo, corpo, tipo = 'application/json; charset=utf-8') {
  res.writeHead(codigo, { 'Content-Type': tipo, 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  res.end(typeof corpo === 'string' ? corpo : JSON.stringify(corpo));
}

const hashToken = (token) => createHash('sha256').update(token).digest('hex');

function cookieSessao(req) {
  const par = (req.headers.cookie || '').split(';').map((c) => c.trim()).find((c) => c.startsWith('sessao='));
  return par ? par.slice('sessao='.length) : '';
}

function sessaoDe(req) {
  const token = cookieSessao(req);
  return token ? sql.sessao.get(hashToken(token), agora()) : undefined;
}

function gravarCookie(res, req, valor, idade) {
  const seguro = req.headers['x-forwarded-proto'] === 'https' ? '; Secure' : '';
  res.setHeader('Set-Cookie', `sessao=${valor}; Path=/; HttpOnly; SameSite=Strict; Max-Age=${idade}${seguro}`);
}

function iniciarSessao(res, req, usuarioId) {
  const token = randomBytes(32).toString('hex');
  sql.apagarVencidas.run(agora());
  sql.criarSessao.run(hashToken(token), usuarioId, agora() + SESSAO_SEG);
  gravarCookie(res, req, token, SESSAO_SEG);
}

// erros de senha por IP + usuario, so em memoria
const erros = new Map();

function bloqueado(chave) {
  const e = erros.get(chave);
  if (e && e.ate && e.ate <= agora()) erros.delete(chave);
  return Boolean(erros.get(chave)?.ate);
}

function contarErro(chave) {
  const e = erros.get(chave) || { n: 0, ate: 0 };
  e.n += 1;
  if (e.n >= MAX_ERROS) e.ate = agora() + BLOQUEIO_SEG;
  erros.set(chave, e);
}

// so aceita JSON: um formulario de outro site nao consegue mandar esse tipo
async function lerJson(req, limite) {
  if (!(req.headers['content-type'] || '').startsWith('application/json')) throw new Error('tipo invalido');
  return JSON.parse(await lerCorpo(req, limite));
}

// aceita so JPEG: e o formato que o painel gera, e nada mais e servido como imagem
function decodificarJpeg(dados, limite) {
  const prefixo = 'data:image/jpeg;base64,';
  if (typeof dados !== 'string' || !dados.startsWith(prefixo)) return null;
  const imagem = Buffer.from(dados.slice(prefixo.length), 'base64');
  const jpeg = imagem.length > 3 && imagem[0] === 0xff && imagem[1] === 0xd8 && imagem[2] === 0xff;
  return jpeg && imagem.length <= limite ? imagem : null;
}

function enviarJpeg(res, dados, cache) {
  res.writeHead(200, { 'Content-Type': 'image/jpeg', 'Cache-Control': cache, 'X-Content-Type-Options': 'nosniff' });
  res.end(dados);
}

const senhaInvalida = (senha) => typeof senha !== 'string' || senha.length < SENHA_MINIMA || senha.length > 200;

function ipDe(req) {
  if (NA_VERCEL) return (req.headers['x-forwarded-for'] || '').split(',')[0].trim();
  const direto = (req.socket.remoteAddress || '').replace(/^::ffff:/, '');
  // atras do Caddy na mesma maquina: o IP real e o ultimo que o proxy acrescentou
  if ((direto === '127.0.0.1' || direto === '::1') && req.headers['x-forwarded-for']) {
    return req.headers['x-forwarded-for'].split(',').pop().trim();
  }
  return direto;
}

const HTML = readFileSync(new URL('./public/index.html', import.meta.url), 'utf8');
const HTML_LOGIN = readFileSync(new URL('./public/login.html', import.meta.url), 'utf8');
const HTML_RELATORIO = readFileSync(new URL('./public/relatorio.html', import.meta.url), 'utf8');
const HTML_ATUALIZACOES = readFileSync(new URL('./public/atualizacoes.html', import.meta.url), 'utf8');
// artes da marca: publicas, para aparecerem tambem na tela de login
const IMAGENS = Object.fromEntries(['icone.png', 'marca.png', 'marca-branco.png']
  .map((nome) => [`/${nome}`, readFileSync(new URL(`./public/${nome}`, import.meta.url))]));
const DIA_VALIDO = /^\d{4}-\d{2}-\d{2}$/;
const MES_VALIDO = /^\d{4}-(0[1-9]|1[0-2])$/;

// totais do mes por funcionario: tempos em segundos
function relatorio(mes) {
  const ultimoDia = new Date(Date.UTC(Number(mes.slice(0, 4)), Number(mes.slice(5, 7)), 0)).getUTCDate();
  const [de, ate] = [`${mes}-01`, `${mes}-${String(ultimoDia).padStart(2, '0')}`];
  const linhas = new Map(sql.relatorioDias.all(de, ate).map((r) => [r.pc, {
    pc: r.pc, funcionario: r.funcionario, diasRemotos: r.dias_remotos, ativo: r.ativo, ausente: r.ausente,
    presencial: r.presencial, almoco: 0, justificado: 0, aprovadas: 0, pendentes: 0, recusadas: 0,
  }]));
  const ts = agora();
  const [inicio] = limitesDoDia(de);
  const [, fim] = limitesDoDia(ate);
  for (const a of sql.pausasPeriodo.all(inicio, fim)) {
    const linha = linhas.get(a.pc);
    const dia = diaDe(a.inicio);
    if (linha && dia >= de && dia <= ate) linha.almoco += (a.fim || ts) - a.inicio;
  }
  const contagem = { aprovada: 'aprovadas', pendente: 'pendentes', recusada: 'recusadas' };
  for (const j of sql.relatorioJustificativas.all(de, ate)) {
    const linha = linhas.get(j.pc);
    if (!linha) continue;
    linha[contagem[j.situacao]] = j.n;
    if (j.situacao === 'aprovada') linha.justificado = j.minutos * 60;
  }
  return [...linhas.values()].sort((a, b) => a.funcionario.localeCompare(b.funcionario, 'pt-BR', { numeric: true }));
}

// planilha para o Excel em portugues: ponto e virgula, virgula decimal e BOM para os acentos
function relatorioCsv(mes) {
  const horas = (seg) => (seg / 3600).toFixed(2).replace('.', ',');
  // texto que comeca com = + - @ viraria formula no Excel
  const celula = (texto) => {
    const t = String(texto).replace(/^([=+\-@\t\r])/, "'$1");
    return /[;"\n]/.test(t) ? `"${t.replace(/"/g, '""')}"` : t;
  };
  const cabecalho = ['Funcionário', 'PC', 'Dias com acesso remoto', 'Ativo (h)', 'Ausente (h)', 'Ausência justificada (h)',
    'No escritório (h)', 'Almoço (h)', 'Justificativas aprovadas', 'Justificativas pendentes', 'Justificativas recusadas'];
  const linhas = relatorio(mes).map((r) => [celula(r.funcionario), celula(r.pc), r.diasRemotos, horas(r.ativo), horas(r.ausente),
    horas(r.justificado), horas(r.presencial), horas(r.almoco), r.aprovadas, r.pendentes, r.recusadas].join(';'));
  return '\ufeff' + [cabecalho.join(';'), ...linhas].join('\r\n') + '\r\n';
}

export async function tratar(req, res) {
  const url = new URL(req.url, 'http://local');
  try {
    if (req.method === 'POST' && url.pathname === '/api/sinal') {
      if (IPS_PERMITIDOS.length && !IPS_PERMITIDOS.includes(ipDe(req))) return responder(res, 403, { erro: 'ip' });
      const corpo = JSON.parse(await lerCorpo(req));
      const pc = String(corpo.pc || '').slice(0, 64);
      const token = (req.headers.authorization || '').replace(/^Bearer /, '');
      if (!pc || !iguais(token, tokenDoPc(pc))) return responder(res, 401, { erro: 'token' });
      const ocioso = Number(corpo.ocioso);
      if (typeof corpo.conectado !== 'boolean' || !Number.isFinite(ocioso) || ocioso < 0) {
        return responder(res, 400, { erro: 'dados' });
      }
      const status = registrarSinal({
        pc,
        funcionario: String(corpo.funcionario || pc).slice(0, 100),
        conectado: corpo.conectado,
        ocioso: Math.floor(ocioso),
      });
      return responder(res, 200, { status });
    }

    // atualizador dos PCs da empresa e de casa: token proprio por PC e sem filtro de IP
    const rotaAtualizador = url.pathname.match(/^\/api\/atualizacao(\/link|\/resultado)?$/);
    if (rotaAtualizador) {
      const pc = String(url.searchParams.get('pc') || '').slice(0, 64);
      const token = (req.headers.authorization || '').replace(/^Bearer /, '');
      if (!pc || !iguais(token, tokenAtualizacao(pc))) return responder(res, 401, { erro: 'token' });
      if (req.method === 'POST' && rotaAtualizador[1] === '/resultado') {
        const corpo = await lerJson(req);
        sql.gravarVersaoPc.run(pc, /^[0-9a-f]{64}$/.test(corpo.sha256) ? corpo.sha256 : null, corpo.ok === true ? 1 : 0,
          String(corpo.mensagem || '').slice(0, 300) || null, agora());
        return responder(res, 200, { ok: true });
      }
      if (req.method !== 'GET' || rotaAtualizador[1] === '/resultado') return responder(res, 404, { erro: 'nao encontrado' });
      if (!atualizacao.configurada()) return responder(res, 503, { erro: 'atualizacao-desligada' });
      try {
        const versao = await atualizacao.liberada();
        if (!rotaAtualizador[1]) {
          return responder(res, 200, { versao: versao && { id: versao.id, nome: versao.nome, tamanho: versao.tamanho, sha256: versao.sha256 } });
        }
        if (!versao || String(versao.id) !== url.searchParams.get('id')) return responder(res, 404, { erro: 'versao' });
        return responder(res, 200, { url: await atualizacao.link(versao.id) });
      } catch (erro) {
        console.error(erro);
        return responder(res, 502, { erro: 'github' });
      }
    }

    if (url.pathname === '/saude') return responder(res, 200, { ok: true });
    if (req.method === 'GET' && IMAGENS[url.pathname]) {
      res.writeHead(200, { 'Content-Type': 'image/png', 'Cache-Control': 'public, max-age=86400' });
      return res.end(IMAGENS[url.pathname]);
    }

    if (req.method === 'GET' && url.pathname === '/login') {
      if (sessaoDe(req)) { res.writeHead(302, { Location: '/' }); return res.end(); }
      return responder(res, 200, HTML_LOGIN, 'text/html; charset=utf-8');
    }
    if (req.method === 'POST' && url.pathname === '/api/entrar') {
      const corpo = await lerJson(req);
      const usuario = String(corpo.usuario || '').trim().toLowerCase().slice(0, 32);
      const senha = String(corpo.senha || '').slice(0, 200);
      const chave = `${ipDe(req)}|${usuario}`;
      if (bloqueado(chave)) return responder(res, 429, { erro: 'bloqueado' });
      const conta = sql.usuarioPorNome.get(usuario);
      const certa = await senhaConfere(senha, conta ? conta.senha : HASH_FALSO);
      if (!conta || !certa) {
        contarErro(chave);
        return responder(res, 401, { erro: 'credenciais' });
      }
      erros.delete(chave);
      iniciarSessao(res, req, conta.id);
      return responder(res, 200, { ok: true });
    }

    // tudo daqui para baixo e do painel e exige login
    const sessao = sessaoDe(req);
    if (!sessao) {
      if (req.method === 'GET' && url.pathname === '/') { res.writeHead(302, { Location: '/login' }); return res.end(); }
      return responder(res, 401, { erro: 'login' });
    }
    if (req.method === 'POST' && url.pathname === '/api/sair') {
      await lerJson(req);
      sql.apagarSessao.run(hashToken(cookieSessao(req)));
      gravarCookie(res, req, '', 0);
      return responder(res, 200, { ok: true });
    }
    if (req.method === 'GET' && url.pathname === '/api/eu') {
      return responder(res, 200, { usuario: sessao.usuario, nome: sessao.nome, admin: Boolean(sessao.admin), pc: sessao.pc, senhaMinima: SENHA_MINIMA, diasJustificar: DIAS_JUSTIFICAR, demo: DEMO });
    }
    if (req.method === 'POST' && url.pathname === '/api/senha') {
      const corpo = await lerJson(req);
      if (senhaInvalida(corpo.nova)) return responder(res, 400, { erro: 'senha-curta' });
      const conta = sql.usuarioPorId.get(sessao.id);
      if (!(await senhaConfere(String(corpo.atual || '').slice(0, 200), conta.senha))) return responder(res, 403, { erro: 'senha-atual' });
      sql.trocarSenha.run(await hashSenha(corpo.nova), conta.id);
      sql.apagarSessoesDe.run(conta.id);
      iniciarSessao(res, req, conta.id);
      return responder(res, 200, { ok: true });
    }
    if (req.method === 'GET' && url.pathname === '/api/meu') {
      if (!sessao.pc) return responder(res, 200, { dia: diaDe(agora()), hoje: diaDe(agora()), pc: null, justificativas: [] });
      const dia = url.searchParams.get('dia') || diaDe(agora());
      if (!DIA_VALIDO.test(dia)) return responder(res, 400, { erro: 'dia' });
      return responder(res, 200, {
        dia, hoje: diaDe(agora()), pc: painel(dia).find((p) => p.pc === sessao.pc) || null,
        almocando: Boolean(sql.pausaAberta.get(sessao.pc)), justificativas: sql.minhasJustificativas.all(sessao.pc),
      });
    }
    if (req.method === 'POST' && url.pathname === '/api/almoco') {
      if (!sessao.pc) return responder(res, 400, { erro: 'sem-pc' });
      const { iniciar } = await lerJson(req);
      fecharEsquecidas();
      const aberta = sql.pausaAberta.get(sessao.pc);
      if (iniciar === true && !aberta) sql.abrirPausa.run(sessao.pc, agora());
      if (iniciar === false && aberta) sql.fecharPausa.run(agora(), aberta.id);
      return responder(res, 200, { almocando: Boolean(sql.pausaAberta.get(sessao.pc)) });
    }
    if (url.pathname === '/api/justificativas') {
      if (req.method === 'GET') {
        if (!sessao.admin) return responder(res, 403, { erro: 'admin' });
        return responder(res, 200, { justificativas: sql.justificativasPendentes.all() });
      }
      if (req.method === 'POST') {
        if (!sessao.pc) return responder(res, 400, { erro: 'sem-pc' });
        const corpo = await lerJson(req, ANEXO_MAX_BYTES * 2);
        const hoje = diaDe(agora());
        const limite = diaDe(agora() - DIAS_JUSTIFICAR * 86400);
        const minutos = Number(corpo.minutos);
        const motivo = String(corpo.motivo || '').trim().slice(0, 500);
        if (!DIA_VALIDO.test(String(corpo.dia)) || corpo.dia > hoje || corpo.dia < limite) return responder(res, 400, { erro: 'dia-justificativa' });
        if (!Number.isInteger(minutos) || minutos < 1 || minutos > 720 || !motivo) return responder(res, 400, { erro: 'dados-justificativa' });
        const anexo = corpo.anexo ? decodificarJpeg(corpo.anexo, ANEXO_MAX_BYTES) : null;
        if (corpo.anexo && !anexo) return responder(res, 400, { erro: 'foto' });
        sql.criarJustificativa.run(sessao.pc, sessao.id, sessao.nome, corpo.dia, minutos, motivo, anexo, agora());
        return responder(res, 201, { ok: true });
      }
    }
    const rotaJust = url.pathname.match(/^\/api\/justificativas\/(\d+)\/(anexo|decisao)$/);
    if (rotaJust) {
      const just = sql.justificativa.get(Number(rotaJust[1]));
      if (!just) return responder(res, 404, { erro: 'nao encontrado' });
      if (req.method === 'GET' && rotaJust[2] === 'anexo') {
        if (!sessao.admin && just.pc !== sessao.pc) return responder(res, 403, { erro: 'admin' });
        if (!just.anexo) return responder(res, 404, { erro: 'nao encontrado' });
        return enviarJpeg(res, just.anexo, 'private, no-store');
      }
      if (req.method === 'POST' && rotaJust[2] === 'decisao') {
        if (!sessao.admin) return responder(res, 403, { erro: 'admin' });
        const corpo = await lerJson(req);
        if (typeof corpo.aprovada !== 'boolean') return responder(res, 400, { erro: 'dados' });
        sql.decidir.run(corpo.aprovada ? 'aprovada' : 'recusada', String(corpo.observacao || '').trim().slice(0, 300) || null, sessao.nome, just.id);
        return responder(res, 200, { ok: true });
      }
      return responder(res, 404, { erro: 'nao encontrado' });
    }
    if (url.pathname === '/api/foto') {
      const pc = url.searchParams.get('pc') || '';
      if (!pc) return responder(res, 400, { erro: 'parametros' });
      if (!sessao.admin && pc !== sessao.pc) return responder(res, 403, { erro: 'admin' });
      if (req.method === 'GET') {
        const foto = sql.foto.get(pc);
        if (!foto) return responder(res, 404, { erro: 'nao encontrado' });
        return enviarJpeg(res, foto.dados, 'private, max-age=86400');
      }
      if (!sessao.admin) return responder(res, 403, { erro: 'admin' });
      if (!sql.pc.get(pc)) return responder(res, 404, { erro: 'nao encontrado' });
      if (req.method === 'POST') {
        const corpo = await lerJson(req, FOTO_MAX_BYTES * 2);
        const foto = decodificarJpeg(corpo.foto, FOTO_MAX_BYTES);
        if (!foto) return responder(res, 400, { erro: 'foto' });
        sql.salvarFoto.run(pc, foto, agora());
        return responder(res, 200, { ok: true });
      }
      if (req.method === 'DELETE') {
        await lerJson(req);
        sql.removerFoto.run(pc);
        return responder(res, 200, { ok: true });
      }
      return responder(res, 404, { erro: 'nao encontrado' });
    }
    if (url.pathname.startsWith('/api/usuarios')) {
      if (!sessao.admin) return responder(res, 403, { erro: 'admin' });
      if (req.method === 'GET' && url.pathname === '/api/usuarios') return responder(res, 200, { usuarios: sql.usuarios.all() });
      if (req.method === 'POST' && url.pathname === '/api/usuarios') {
        const corpo = await lerJson(req);
        const usuario = String(corpo.usuario || '').trim().toLowerCase();
        const nome = String(corpo.nome || '').trim().slice(0, 100);
        if (!USUARIO_VALIDO.test(usuario) || !nome) return responder(res, 400, { erro: 'dados' });
        if (senhaInvalida(corpo.senha)) return responder(res, 400, { erro: 'senha-curta' });
        if (sql.usuarioPorNome.get(usuario)) return responder(res, 409, { erro: 'usuario-existe' });
        const pc = corpo.pc ? String(corpo.pc).slice(0, 64) : null;
        if (pc && sql.usuarioDoPc.get(pc)) return responder(res, 409, { erro: 'pc-ocupado' });
        sql.criarUsuario.run(usuario, nome, await hashSenha(corpo.senha), corpo.admin === true ? 1 : 0, pc);
        return responder(res, 201, { ok: true });
      }
      const rota = url.pathname.match(/^\/api\/usuarios\/(\d+)(\/senha|\/pc)?$/);
      const alvo = rota && sql.usuarioPorId.get(Number(rota[1]));
      if (!alvo) return responder(res, 404, { erro: 'nao encontrado' });
      if (req.method === 'POST' && rota[2] === '/pc') {
        const corpo = await lerJson(req);
        const pc = corpo.pc ? String(corpo.pc).slice(0, 64) : null;
        const dono = pc && sql.usuarioDoPc.get(pc);
        if (dono && dono.id !== alvo.id) return responder(res, 409, { erro: 'pc-ocupado' });
        sql.vincularPc.run(pc, alvo.id);
        return responder(res, 200, { ok: true });
      }
      if (req.method === 'POST' && rota[2]) {
        const corpo = await lerJson(req);
        if (senhaInvalida(corpo.senha)) return responder(res, 400, { erro: 'senha-curta' });
        sql.trocarSenha.run(await hashSenha(corpo.senha), alvo.id);
        sql.apagarSessoesDe.run(alvo.id);
        return responder(res, 200, { ok: true });
      }
      if (req.method === 'DELETE' && !rota[2]) {
        await lerJson(req);
        if (alvo.id === sessao.id) return responder(res, 400, { erro: 'proprio-usuario' });
        if (alvo.admin && sql.contarAdmins.get().n <= 1) return responder(res, 400, { erro: 'ultimo-admin' });
        sql.removerUsuario.run(alvo.id);
        return responder(res, 200, { ok: true });
      }
      return responder(res, 404, { erro: 'nao encontrado' });
    }
    if (req.method === 'GET' && url.pathname === '/') return responder(res, 200, HTML, 'text/html; charset=utf-8');
    if (req.method === 'GET' && ['/relatorio', '/api/relatorio', '/api/relatorio.csv'].includes(url.pathname)) {
      if (!sessao.admin) return responder(res, 403, { erro: 'admin' });
      if (url.pathname === '/relatorio') return responder(res, 200, HTML_RELATORIO, 'text/html; charset=utf-8');
      const mes = url.searchParams.get('mes') || diaDe(agora()).slice(0, 7);
      if (!MES_VALIDO.test(mes)) return responder(res, 400, { erro: 'mes' });
      if (url.pathname === '/api/relatorio') {
        return responder(res, 200, { mes, geradoEm: agora(), geradoPor: sessao.nome, minutosAusente: MINUTOS_AUSENTE, linhas: relatorio(mes) });
      }
      res.writeHead(200, {
        'Content-Type': 'text/csv; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff',
        'Content-Disposition': `attachment; filename="relatorio-${mes}.csv"`,
      });
      return res.end(relatorioCsv(mes));
    }
    if (['/atualizacoes', '/api/admin/atualizacao', '/api/admin/atualizacao/liberar'].includes(url.pathname)) {
      if (!sessao.admin) return responder(res, 403, { erro: 'admin' });
      if (req.method === 'GET' && url.pathname === '/atualizacoes') return responder(res, 200, HTML_ATUALIZACOES, 'text/html; charset=utf-8');
      const pcs = sql.versoesPc.all().map((p) => ({ ...p, ok: Boolean(p.ok) }));
      try {
        if (req.method === 'GET' && url.pathname === '/api/admin/atualizacao') {
          if (!atualizacao.configurada()) return responder(res, 200, { configurada: false, disponiveis: [], liberada: null, pcs });
          const [disponiveis, liberada] = await Promise.all([atualizacao.disponiveis(), atualizacao.liberada()]);
          return responder(res, 200, { configurada: true, disponiveis, liberada, pcs });
        }
        if (req.method === 'POST' && url.pathname === '/api/admin/atualizacao/liberar') {
          const { id } = await lerJson(req);
          if (id !== null && !Number.isSafeInteger(id)) return responder(res, 400, { erro: 'dados' });
          if (!atualizacao.configurada()) return responder(res, 503, { erro: 'atualizacao-desligada' });
          const liberada = await atualizacao.liberar(id, sessao.nome);
          if (liberada === undefined) return responder(res, 404, { erro: 'nao encontrado' });
          return responder(res, 200, { liberada });
        }
      } catch (erro) {
        if (erro.message === 'tipo invalido' || erro instanceof SyntaxError) throw erro;
        console.error(erro);
        return responder(res, 502, { erro: 'github' });
      }
      return responder(res, 404, { erro: 'nao encontrado' });
    }
    if (req.method === 'GET' && url.pathname === '/api/painel') {
      if (!sessao.admin) return responder(res, 403, { erro: 'admin' });
      const dia = url.searchParams.get('dia') || diaDe(agora());
      if (!DIA_VALIDO.test(dia)) return responder(res, 400, { erro: 'dia' });
      return responder(res, 200, { dia, hoje: diaDe(agora()), minutosAusente: MINUTOS_AUSENTE, pcs: painel(dia) });
    }
    if (req.method === 'GET' && url.pathname === '/api/eventos') {
      const dia = url.searchParams.get('dia') || diaDe(agora());
      const pc = url.searchParams.get('pc') || '';
      if (!DIA_VALIDO.test(dia) || !pc) return responder(res, 400, { erro: 'parametros' });
      if (!sessao.admin && pc !== sessao.pc) return responder(res, 403, { erro: 'admin' });
      return responder(res, 200, { pc, dia, eventos: eventosDoDia(pc, dia) });
    }
    return responder(res, 404, { erro: 'nao encontrado' });
  } catch (erro) {
    console.error(erro);
    return responder(res, 400, { erro: 'requisicao invalida' });
  }
}

if (DEMO) await preencherDemo();
if (!NA_VERCEL) {
  http.createServer(tratar).listen(PORTA, ENDERECO, () => console.log(`Painel de atividade em ${ENDERECO}:${PORTA}`));
}
