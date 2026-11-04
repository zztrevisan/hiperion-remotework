// Teste da atualizacao dos PCs, com um GitHub falso e banco temporario.
import { spawn } from 'node:child_process';
import http from 'node:http';
import { mkdtempSync, rmSync } from 'node:fs';
import { randomBytes, createHash, createHmac } from 'node:crypto';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import assert from 'node:assert/strict';

const SERVIDOR = fileURLToPath(new URL('../server.js', import.meta.url));
const REPO = 'hiperion/teste';
const TOKEN_GH = 'gh-token-teste';
const pasta = mkdtempSync(join(tmpdir(), 'painel-'));
const senha = randomBytes(12).toString('hex');
const segredo = randomBytes(16).toString('hex');
const porta = 18104;
const portaGh = 18105;
const portaSemToken = 18106;
const passou = [];
const ok = (t) => passou.push(t);

// GitHub falso: release com dois instaladores do RemoteWork e um arquivo de outro nome
const arquivos = { 11: Buffer.from('instalador novo'), 13: Buffer.from('instalador antigo') };
const sha = (b) => createHash('sha256').update(b).digest('hex');
const assets = [
  { id: 13, name: 'HiperionRemoteWork-1.5.0-x86_64.exe', size: arquivos[13].length, updated_at: '2026-10-01T10:00:00Z' },
  { id: 11, name: 'HiperionRemoteWork-1.5.1-x86_64.exe', size: arquivos[11].length, digest: `sha256:${sha(arquivos[11])}`, updated_at: '2026-11-04T10:00:00Z' },
  { id: 12, name: 'rustdesk-1.5.1-x86_64.exe', size: 5, updated_at: '2026-11-04T10:00:00Z' },
];
let variavel = null;
let semAutorizacao = 0;
const gh = http.createServer(async (req, res) => {
  const enviar = (codigo, corpo, cab = {}) => { res.writeHead(codigo, { 'Content-Type': 'application/json', ...cab }); res.end(corpo === undefined ? '' : JSON.stringify(corpo)); };
  const download = req.url.match(/^\/download\/(\d+)$/);
  if (download) { res.writeHead(200); return res.end(arquivos[download[1]]); }
  if (req.headers.authorization !== `Bearer ${TOKEN_GH}`) { semAutorizacao++; return enviar(401, {}); }
  let corpo = '';
  for await (const p of req) corpo += p;
  if (req.method === 'GET' && req.url === `/repos/${REPO}/releases/tags/hiperion`) return enviar(200, { assets });
  const asset = req.url.match(new RegExp(`^/repos/${REPO}/releases/assets/(\\d+)$`));
  if (asset && req.headers.accept === 'application/octet-stream') {
    return enviar(302, undefined, { Location: `http://127.0.0.1:${portaGh}/download/${asset[1]}` });
  }
  if (req.url === `/repos/${REPO}/actions/variables/HIPERION_LIBERADA`) {
    if (req.method === 'GET') return variavel === null ? enviar(404, {}) : enviar(200, { name: 'HIPERION_LIBERADA', value: variavel });
    if (req.method === 'PATCH') { if (variavel === null) return enviar(404, {}); variavel = JSON.parse(corpo).value; return enviar(204); }
  }
  if (req.method === 'POST' && req.url === `/repos/${REPO}/actions/variables`) { variavel = JSON.parse(corpo).value; return enviar(201, {}); }
  return enviar(404, {});
});
await new Promise((r) => gh.listen(portaGh, '127.0.0.1', r));

const iniciar = (p, env) => spawn(process.execPath, [SERVIDOR], {
  env: { ...process.env, PORTA: p, MONITOR_SEGREDO: segredo, PAINEL_SENHA: senha, BANCO: join(pasta, `${p}.db`), ...env }, stdio: 'ignore',
});
const srv = iniciar(porta, { ATUALIZACAO_GITHUB_TOKEN: TOKEN_GH, ATUALIZACAO_REPO: REPO, ATUALIZACAO_GITHUB_API: `http://127.0.0.1:${portaGh}` });
const srvSemToken = iniciar(portaSemToken, {});
const base = `http://127.0.0.1:${porta}`;

async function api(caminho, cookie, metodo = 'GET', corpo) {
  return fetch(base + caminho, {
    method: metodo, headers: { Cookie: cookie || '', 'Content-Type': 'application/json' },
    body: corpo !== undefined ? JSON.stringify(corpo) : undefined,
  });
}
const entrar = async (usuario, s) => (await api('/api/entrar', '', 'POST', { usuario, senha: s })).headers.get('set-cookie').split(';')[0];
const tokenAtualizacao = (pc) => createHmac('sha256', segredo).update(`atualizacao|${pc.toLowerCase()}`).digest('hex');
const tokenSinal = (pc) => createHmac('sha256', segredo).update(pc.toLowerCase()).digest('hex');
const pcApi = (caminho, pc, token, metodo = 'GET', corpo, alvo = base) => fetch(`${alvo}${caminho}${caminho.includes('?') ? '&' : '?'}pc=${pc}`, {
  method: metodo, headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
  body: corpo !== undefined ? JSON.stringify(corpo) : undefined,
});
async function esperar(url) {
  for (let i = 0; i < 50; i++) {
    try { if ((await fetch(`${url}/saude`)).ok) return; } catch { await new Promise((r) => setTimeout(r, 100)); }
  }
}

try {
  await esperar(base);
  await esperar(`http://127.0.0.1:${portaSemToken}`);

  assert.equal((await pcApi('/api/atualizacao', 'CASA-ANA', 'errado')).status, 401);
  assert.equal((await pcApi('/api/atualizacao', 'CASA-ANA', tokenSinal('CASA-ANA'))).status, 401);
  assert.equal((await pcApi('/api/atualizacao', 'CASA-BIA', tokenAtualizacao('CASA-ANA'))).status, 401); ok('atualizador exige o token do proprio PC');
  const sinal = await fetch(`${base}/api/sinal`, {
    method: 'POST', headers: { Authorization: `Bearer ${tokenAtualizacao('CASA-ANA')}` },
    body: JSON.stringify({ pc: 'CASA-ANA', funcionario: 'Ana', conectado: true, ocioso: 0 }),
  });
  assert.equal(sinal.status, 401); ok('token do atualizador nao manda sinal de atividade');

  assert.equal((await pcApi('/api/atualizacao', 'PC-01', tokenAtualizacao('PC-01'), 'GET', undefined, `http://127.0.0.1:${portaSemToken}`)).status, 503);
  ok('sem token do GitHub o atualizador responde que esta desligado');

  assert.deepEqual(await (await pcApi('/api/atualizacao', 'PC-01', tokenAtualizacao('PC-01'))).json(), { versao: null });
  ok('sem versao liberada o PC nao instala nada');

  const admin = await entrar('admin', senha);
  const s1 = randomBytes(12).toString('hex');
  await api('/api/usuarios', admin, 'POST', { usuario: 'ana', nome: 'Ana', senha: s1, pc: 'PC-01' });
  const ana = await entrar('ana', s1);
  assert.equal((await api('/atualizacoes', ana)).status, 403);
  assert.equal((await api('/api/admin/atualizacao', ana)).status, 403);
  assert.equal((await api('/api/admin/atualizacao/liberar', ana, 'POST', { id: 11 })).status, 403); ok('so administrador ve e libera');
  assert.equal((await api('/atualizacoes', admin)).status, 200); ok('pagina abre para o administrador');

  const tela = await (await api('/api/admin/atualizacao', admin)).json();
  assert.equal(tela.configurada, true);
  assert.deepEqual(tela.disponiveis.map((v) => v.id), [11, 13]);
  assert.equal(tela.disponiveis[0].sha256, sha(arquivos[11]));
  assert.equal(tela.liberada, null); ok('lista so os instaladores do RemoteWork, do mais novo para o mais antigo');

  assert.equal((await api('/api/admin/atualizacao/liberar', admin, 'POST', { id: 12 })).status, 404);
  assert.equal((await api('/api/admin/atualizacao/liberar', admin, 'POST', { id: '11' })).status, 400); ok('recusa arquivo que nao e instalador');

  const lib = await (await api('/api/admin/atualizacao/liberar', admin, 'POST', { id: 13 })).json();
  assert.equal(lib.liberada.sha256, sha(arquivos[13])); ok('calcula o SHA-256 quando o GitHub nao informa');
  const lib2 = await (await api('/api/admin/atualizacao/liberar', admin, 'POST', { id: 11 })).json();
  assert.equal(lib2.liberada.sha256, sha(arquivos[11]));
  assert.equal(lib2.liberada.liberadaPor, 'Administrador');
  assert.equal(JSON.parse(variavel).id, 11); ok('liberacao fica gravada no GitHub');

  const versao = (await (await pcApi('/api/atualizacao', 'PC-01', tokenAtualizacao('PC-01'))).json()).versao;
  assert.deepEqual(versao, { id: 11, nome: assets[1].name, tamanho: arquivos[11].length, sha256: sha(arquivos[11]) });
  assert.equal((await pcApi('/api/atualizacao/link?id=13', 'PC-01', tokenAtualizacao('PC-01'))).status, 404);
  const { url } = await (await pcApi('/api/atualizacao/link?id=11', 'PC-01', tokenAtualizacao('PC-01'))).json();
  const baixado = Buffer.from(await (await fetch(url)).arrayBuffer());
  assert.equal(sha(baixado), versao.sha256); ok('PC recebe so o link da versao liberada e o arquivo confere');

  assert.equal((await pcApi('/api/atualizacao/resultado', 'PC-01', tokenAtualizacao('PC-01'), 'POST', { sha256: versao.sha256, ok: true, mensagem: 'atualizado' })).status, 200);
  await pcApi('/api/atualizacao/resultado', 'CASA-ANA', tokenAtualizacao('CASA-ANA'), 'POST', { sha256: 'x', ok: false, mensagem: 'falhou ao instalar' });
  const pcs = (await (await api('/api/admin/atualizacao', admin)).json()).pcs;
  assert.deepEqual(pcs.map((p) => [p.pc, p.ok, p.sha256]), [['CASA-ANA', false, null], ['PC-01', true, versao.sha256]]);
  ok('administrador ve o resultado de cada PC');

  await api('/api/admin/atualizacao/liberar', admin, 'POST', { id: null });
  assert.deepEqual(await (await pcApi('/api/atualizacao', 'PC-01', tokenAtualizacao('PC-01'))).json(), { versao: null });
  ok('tirar a liberacao para os PCs');

  assert.equal(semAutorizacao, 0); ok('todas as chamadas ao GitHub levam o token');
  console.log(`atualizacao: ${passou.length} testes passaram`);
} catch (erro) {
  console.error('FALHOU depois de:', passou);
  console.error(erro);
  process.exitCode = 1;
} finally {
  srv.kill();
  srvSemToken.kill();
  gh.close();
  setTimeout(() => rmSync(pasta, { recursive: true, force: true }), 300);
}
