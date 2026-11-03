// Teste das fotos do painel, com banco temporario.
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { randomBytes, createHmac } from 'node:crypto';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import assert from 'node:assert/strict';

const SERVIDOR = fileURLToPath(new URL('../server.js', import.meta.url));

const pasta = mkdtempSync(join(tmpdir(), 'painel-'));
const senha = randomBytes(12).toString('hex');
const segredo = randomBytes(16).toString('hex');
const porta = 18101;
const srv = spawn(process.execPath, [SERVIDOR], {
  env: { ...process.env, PORTA: porta, MONITOR_SEGREDO: segredo, PAINEL_SENHA: senha, BANCO: join(pasta, 'm.db') }, stdio: 'ignore',
});
const base = `http://127.0.0.1:${porta}`;
const jpeg = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), randomBytes(500)]);
const url = (b) => `data:image/jpeg;base64,${b.toString('base64')}`;
const passou = [];
const ok = (t) => passou.push(t);

async function api(caminho, cookie, metodo = 'GET', corpo) {
  return fetch(base + caminho, {
    method: metodo, headers: { Cookie: cookie || '', 'Content-Type': 'application/json' },
    body: corpo !== undefined ? JSON.stringify(corpo) : undefined,
  });
}
const entrar = async (usuario, s) => {
  const r = await api('/api/entrar', '', 'POST', { usuario, senha: s });
  return r.headers.get('set-cookie').split(';')[0];
};

try {
  for (let i = 0; i < 50; i++) {
    try { if ((await fetch(`${base}/saude`)).ok) break; } catch { await new Promise((r) => setTimeout(r, 100)); }
  }
  const token = createHmac('sha256', segredo).update('pc-01').digest('hex');
  await fetch(`${base}/api/sinal`, {
    method: 'POST', headers: { Authorization: `Bearer ${token}` },
    body: JSON.stringify({ pc: 'PC-01', funcionario: 'Maria Eduarda', conectado: true, ocioso: 5 }),
  });
  const admin = await entrar('admin', senha);
  const senhaLeitor = randomBytes(12).toString('hex');
  await api('/api/usuarios', admin, 'POST', { usuario: 'leitor', nome: 'Leitor', senha: senhaLeitor, pc: 'PC-01' });
  const leitor = await entrar('leitor', senhaLeitor);
  const FOTO = '/api/foto?pc=PC-01';

  assert.equal((await api(FOTO, '')).status, 401); ok('sem login nao ve foto');
  assert.equal((await api(FOTO, leitor, 'POST', { foto: url(jpeg) })).status, 403); ok('leitor nao envia');
  assert.equal((await api(FOTO, admin, 'POST', { foto: 'data:text/html;base64,PHNjcmlwdD4=' })).status, 400); ok('outro tipo recusado');
  assert.equal((await api(FOTO, admin, 'POST', { foto: url(Buffer.from('<script>alert(1)</script>')) })).status, 400); ok('conteudo falso recusado');
  assert.equal((await api(FOTO, admin, 'POST', { foto: url(Buffer.concat([jpeg, randomBytes(150 * 1024)])) })).status, 400); ok('grande demais recusado');
  assert.equal((await api('/api/foto?pc=NAO-EXISTE', admin, 'POST', { foto: url(jpeg) })).status, 404); ok('pc inexistente recusado');
  assert.equal((await api(FOTO, admin, 'POST', { foto: url(jpeg) })).status, 200); ok('admin envia');

  const r = await api(FOTO, leitor);
  assert.equal(r.status, 200); assert.equal(r.headers.get('content-type'), 'image/jpeg');
  assert.ok(Buffer.from(await r.arrayBuffer()).equals(jpeg)); ok('leitor ve a mesma foto');
  let painel = await (await api('/api/painel', admin)).json();
  assert.ok(painel.pcs[0].foto > 0); ok('painel indica foto');

  assert.equal((await api(FOTO, leitor, 'DELETE', {})).status, 403); ok('leitor nao remove');
  assert.equal((await api(FOTO, admin, 'DELETE', {})).status, 200);
  assert.equal((await api(FOTO, leitor)).status, 404);
  painel = await (await api('/api/painel', admin)).json();
  assert.equal(painel.pcs[0].foto, null); ok('admin remove');

  console.log(`foto: ${passou.length} ok`);
} finally {
  srv.kill();
  await new Promise((r) => setTimeout(r, 300));
  rmSync(pasta, { recursive: true, force: true });
}
