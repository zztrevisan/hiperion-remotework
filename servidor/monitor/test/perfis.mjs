// Teste de perfis, almoco e justificativas, com banco temporario.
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
const porta = 18102;
const srv = spawn(process.execPath, [SERVIDOR], {
  env: { ...process.env, PORTA: porta, MONITOR_SEGREDO: segredo, PAINEL_SENHA: senha, BANCO: join(pasta, 'm.db'), MINUTOS_AUSENTE: '10' }, stdio: 'ignore',
});
const base = `http://127.0.0.1:${porta}`;
const passou = [];
const ok = (t) => passou.push(t);
const jpeg = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), randomBytes(500)]);
const url = (b) => `data:image/jpeg;base64,${b.toString('base64')}`;

async function api(caminho, cookie, metodo = 'GET', corpo) {
  return fetch(base + caminho, {
    method: metodo, headers: { Cookie: cookie || '', 'Content-Type': 'application/json' },
    body: corpo !== undefined ? JSON.stringify(corpo) : undefined,
  });
}
const entrar = async (usuario, s) => (await api('/api/entrar', '', 'POST', { usuario, senha: s })).headers.get('set-cookie').split(';')[0];
const json = async (...a) => (await api(...a)).json();
const sinal = (pc, conectado, ocioso) => fetch(`${base}/api/sinal`, {
  method: 'POST', headers: { Authorization: `Bearer ${createHmac('sha256', segredo).update(pc.toLowerCase()).digest('hex')}` },
  body: JSON.stringify({ pc, funcionario: pc, conectado, ocioso }),
}).then((r) => r.json());

try {
  for (let i = 0; i < 50; i++) {
    try { if ((await fetch(`${base}/saude`)).ok) break; } catch { await new Promise((r) => setTimeout(r, 100)); }
  }
  await sinal('PC-01', true, 5);
  await sinal('PC-02', true, 5);
  const admin = await entrar('admin', senha);
  const s1 = randomBytes(12).toString('hex');
  const s2 = randomBytes(12).toString('hex');
  await api('/api/usuarios', admin, 'POST', { usuario: 'ana', nome: 'Ana', senha: s1, pc: 'PC-01' });
  await api('/api/usuarios', admin, 'POST', { usuario: 'bia', nome: 'Bia', senha: s2, pc: 'PC-02' });
  await api('/api/usuarios', admin, 'POST', { usuario: 'sem', nome: 'Sem PC', senha: s2 });
  assert.equal((await api('/api/usuarios', admin, 'POST', { usuario: 'dup', nome: 'Dup', senha: s2, pc: 'PC-01' })).status, 409); ok('um PC por usuario');
  const ana = await entrar('ana', s1);
  const bia = await entrar('bia', s2);
  const sem = await entrar('sem', s2);
  const hoje = (await json('/api/meu', ana)).hoje;

  assert.equal((await api('/api/painel', ana)).status, 403); ok('funcionario nao ve todos');
  assert.equal((await api('/api/eventos?pc=PC-02', ana)).status, 403);
  assert.equal((await api('/api/foto?pc=PC-02', ana)).status, 403); ok('funcionario nao ve dados de outro');
  assert.equal((await api('/api/justificativas', ana)).status, 403); ok('funcionario nao lista pendentes');
  assert.equal((await json('/api/meu', ana)).pc.pc, 'PC-01'); ok('funcionario ve o proprio dia');
  assert.equal((await json('/api/meu', sem)).pc, null);
  assert.equal((await api('/api/almoco', sem, 'POST', { iniciar: true })).status, 400); ok('sem PC nao marca almoco');

  assert.equal((await json('/api/almoco', ana, 'POST', { iniciar: true })).almocando, true);
  assert.equal((await json('/api/almoco', ana, 'POST', { iniciar: true })).almocando, true); ok('clique duplo nao abre dois almocos');
  let painel = await json('/api/painel', admin);
  assert.equal(painel.pcs.find((p) => p.pc === 'PC-01').status, 'almoco'); ok('admin ve almoco');
  assert.equal((await sinal('PC-01', true, 3000)).status, 'almoco'); ok('agente nao marca ausente no almoco');
  assert.equal((await json('/api/almoco', ana, 'POST', { iniciar: false })).almocando, false);
  assert.equal((await sinal('PC-01', true, 5)).status, 'ativo'); ok('volta do almoco reativa');
  const eventos = (await json(`/api/eventos?pc=PC-01&dia=${hoje}`, ana)).eventos.map((e) => e.status);
  assert.ok(eventos.includes('almoco') && eventos.includes('fim-almoco')); ok('almoco fica registrado');

  const J = '/api/justificativas';
  assert.equal((await api(J, ana, 'POST', { dia: hoje, minutos: 30 })).status, 400); ok('motivo obrigatorio');
  assert.equal((await api(J, ana, 'POST', { dia: '2020-01-01', minutos: 30, motivo: 'x' })).status, 400); ok('dia fora do prazo recusado');
  assert.equal((await api(J, ana, 'POST', { dia: '2999-01-01', minutos: 30, motivo: 'x' })).status, 400); ok('dia futuro recusado');
  assert.equal((await api(J, ana, 'POST', { dia: hoje, minutos: 30, motivo: 'x', anexo: 'data:text/html;base64,PHNjcmlwdD4=' })).status, 400); ok('anexo falso recusado');
  assert.equal((await api(J, ana, 'POST', { dia: hoje, minutos: 30, motivo: 'Consulta', anexo: url(jpeg) })).status, 201);
  assert.equal((await api(J, bia, 'POST', { dia: hoje, minutos: 15, motivo: 'Internet' })).status, 201); ok('funcionario envia');

  const pendentes = (await json(J, admin)).justificativas;
  assert.equal(pendentes.length, 2);
  assert.ok(pendentes.every((j) => !('anexo' in j))); ok('lista nao carrega anexos');
  const da = pendentes.find((j) => j.pc === 'PC-01');
  const db = pendentes.find((j) => j.pc === 'PC-02');
  assert.equal((await api(`${J}/${da.id}/decisao`, ana, 'POST', { aprovada: true })).status, 403); ok('funcionario nao se aprova');
  assert.equal((await api(`${J}/${da.id}/anexo`, bia)).status, 403); ok('colega nao ve comprovante');
  const anexo = await api(`${J}/${da.id}/anexo`, ana);
  assert.equal(anexo.headers.get('content-type'), 'image/jpeg');
  assert.ok(Buffer.from(await anexo.arrayBuffer()).equals(jpeg));
  assert.equal((await api(`${J}/${da.id}/anexo`, admin)).status, 200); ok('dono e admin veem comprovante');

  assert.equal((await api(`${J}/${da.id}/decisao`, admin, 'POST', { aprovada: true })).status, 200);
  assert.equal((await api(`${J}/${db.id}/decisao`, admin, 'POST', { aprovada: false, observacao: 'Sem comprovante' })).status, 200);
  painel = await json('/api/painel', admin);
  assert.equal(painel.pcs.find((p) => p.pc === 'PC-01').justificado, 1800);
  assert.equal(painel.pcs.find((p) => p.pc === 'PC-02').justificado, 0); ok('so aprovada conta no painel');
  const minha = (await json('/api/meu', bia)).justificativas[0];
  assert.equal(minha.situacao, 'recusada'); assert.equal(minha.observacao, 'Sem comprovante'); ok('funcionario ve a decisao');
  assert.equal((await json(J, admin)).justificativas.length, 0); ok('pendentes zeram');

  console.log(`perfis: ${passou.length} ok`);
} finally {
  srv.kill();
  await new Promise((r) => setTimeout(r, 300));
  rmSync(pasta, { recursive: true, force: true });
}
