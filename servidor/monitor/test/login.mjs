// Teste de ponta a ponta do login do painel: sobe o servidor com banco temporario e exercita a API.
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { randomBytes, createHmac } from 'node:crypto';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import assert from 'node:assert/strict';

const SERVIDOR = fileURLToPath(new URL('../server.js', import.meta.url));

const pasta = mkdtempSync(join(tmpdir(), 'painel-'));
const senhaAdmin = randomBytes(12).toString('hex');
const senhaLeitor = randomBytes(12).toString('hex');
const segredo = randomBytes(16).toString('hex');
const porta = 18099;
const srv = spawn(process.execPath, [SERVIDOR], {
  env: { ...process.env, PORTA: porta, MONITOR_SEGREDO: segredo, PAINEL_USUARIO: 'admin', PAINEL_SENHA: senhaAdmin, BANCO: join(pasta, 'm.db') },
  stdio: 'inherit',
});
const base = `http://127.0.0.1:${porta}`;
const passou = [];
const ok = (t) => passou.push(t);

async function api(caminho, { cookie, metodo = 'GET', corpo, tipo = 'application/json', cabecalhos = {} } = {}) {
  return fetch(base + caminho, {
    method: metodo, redirect: 'manual',
    headers: { ...(cookie ? { Cookie: cookie } : {}), ...(corpo !== undefined ? { 'Content-Type': tipo } : {}), ...cabecalhos },
    body: corpo !== undefined ? JSON.stringify(corpo) : undefined,
  });
}
async function entrar(usuario, senha) {
  const r = await api('/api/entrar', { metodo: 'POST', corpo: { usuario, senha } });
  return { status: r.status, cookie: (r.headers.get('set-cookie') || '').split(';')[0], bruto: r.headers.get('set-cookie') };
}

try {
  for (let i = 0; i < 50; i++) {
    try { if ((await fetch(`${base}/saude`)).ok) break; } catch { await new Promise((r) => setTimeout(r, 100)); }
  }
  let r = await api('/');
  assert.equal(r.status, 302); assert.equal(r.headers.get('location'), '/login'); ok('sem login redireciona');
  assert.equal((await api('/api/painel')).status, 401); ok('api bloqueada sem login');
  assert.equal((await api('/login')).status, 200); ok('tela de login abre');
  assert.equal((await api('/', { cabecalhos: { Authorization: 'Basic ' + Buffer.from('admin:' + senhaAdmin).toString('base64') } })).status, 302); ok('Basic antigo nao vale');
  assert.equal((await entrar('admin', 'errada-errada')).status, 401); ok('senha errada');

  const admin = await entrar('admin', senhaAdmin);
  assert.equal(admin.status, 200);
  assert.match(admin.bruto, /HttpOnly/); assert.match(admin.bruto, /SameSite=Strict/); ok('cookie HttpOnly e Strict');
  assert.equal((await api('/', { cookie: admin.cookie })).status, 200);
  assert.equal((await api('/api/painel', { cookie: admin.cookie })).status, 200); ok('admin ve painel');
  assert.equal((await api('/api/usuarios', { cookie: admin.cookie, metodo: 'POST', corpo: { usuario: 'amanda', nome: 'Amanda', senha: 'curta' } })).status, 400); ok('senha curta recusada');
  assert.equal((await api('/api/usuarios', { cookie: admin.cookie, metodo: 'POST', tipo: 'text/plain', corpo: { usuario: 'x' } })).status, 400); ok('sem JSON recusado');
  assert.equal((await api('/api/usuarios', { cookie: admin.cookie, metodo: 'POST', corpo: { usuario: 'amanda', nome: 'Amanda', senha: senhaLeitor } })).status, 201); ok('usuario criado');
  assert.equal((await api('/api/usuarios', { cookie: admin.cookie, metodo: 'POST', corpo: { usuario: 'amanda', nome: 'Outra', senha: senhaLeitor } })).status, 409); ok('duplicado recusado');

  const lista = await (await api('/api/usuarios', { cookie: admin.cookie })).json();
  assert.ok(lista.usuarios.every((u) => !('senha' in u))); ok('lista nao expoe senha');
  const amanda = lista.usuarios.find((u) => u.usuario === 'amanda');
  const eu = lista.usuarios.find((u) => u.usuario === 'admin');

  const leitor = await entrar('AMANDA', senhaLeitor);
  assert.equal(leitor.status, 200);
  assert.equal((await api('/api/painel', { cookie: leitor.cookie })).status, 403); ok('funcionario nao ve painel geral');
  assert.equal((await api('/api/usuarios', { cookie: leitor.cookie })).status, 403);
  assert.equal((await api('/api/usuarios', { cookie: leitor.cookie, metodo: 'POST', corpo: {} })).status, 403);
  assert.equal((await api(`/api/usuarios/${eu.id}`, { cookie: leitor.cookie, metodo: 'DELETE', corpo: {} })).status, 403); ok('leitor nao administra');
  assert.equal((await api('/api/senha', { cookie: leitor.cookie, metodo: 'POST', corpo: { atual: 'errada', nova: senhaLeitor + 'x' } })).status, 403); ok('troca exige senha atual');

  assert.equal((await api(`/api/usuarios/${eu.id}`, { cookie: admin.cookie, metodo: 'DELETE', corpo: {} })).status, 400); ok('nao remove a si mesmo');

  const nova = randomBytes(12).toString('hex');
  assert.equal((await api(`/api/usuarios/${amanda.id}/senha`, { cookie: admin.cookie, metodo: 'POST', corpo: { senha: nova } })).status, 200);
  assert.equal((await api('/api/eu', { cookie: leitor.cookie })).status, 401); ok('redefinir derruba sessoes');
  assert.equal((await entrar('amanda', senhaLeitor)).status, 401);
  const leitor2 = await entrar('amanda', nova);
  assert.equal(leitor2.status, 200); ok('senha nova vale');

  assert.equal((await api(`/api/usuarios/${amanda.id}`, { cookie: admin.cookie, metodo: 'DELETE', corpo: {} })).status, 200);
  assert.equal((await api('/api/eu', { cookie: leitor2.cookie })).status, 401); ok('remover usuario derruba sessao');

  assert.equal((await api('/api/sair', { cookie: admin.cookie, metodo: 'POST', corpo: {} })).status, 200);
  assert.equal((await api('/api/painel', { cookie: admin.cookie })).status, 401); ok('sair encerra sessao');

  for (let i = 0; i < 5; i++) await entrar('admin', 'errada-errada-' + i);
  assert.equal((await entrar('admin', senhaAdmin)).status, 429); ok('bloqueio apos 5 erros');

  const token = createHmac('sha256', segredo).update('pc-teste').digest('hex');
  r = await api('/api/sinal', { metodo: 'POST', corpo: { pc: 'pc-teste', funcionario: 'Teste', conectado: true, ocioso: 5 }, cabecalhos: { Authorization: `Bearer ${token}` } });
  assert.equal(r.status, 200); ok('agente segue enviando sem login');

  console.log(`login: ${passou.length} ok`);
} finally {
  srv.kill();
  await new Promise((r) => setTimeout(r, 300));
  rmSync(pasta, { recursive: true, force: true });
}
