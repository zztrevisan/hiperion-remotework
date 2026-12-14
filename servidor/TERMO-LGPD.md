# Aviso e termo de ciência — monitoramento de atividade no trabalho remoto

> **Modelo.** Preencha os campos entre colchetes e submeta à revisão do jurídico antes de
> usar. O texto descreve o que o painel de atividade coleta de fato; a adequação
> jurídica final é da empresa.

---

## 1. Quem trata os dados

**Controlador:** [RAZÃO SOCIAL], CNPJ [00.000.000/0001-00], com sede em
[ENDEREÇO].

**Encarregado pelo tratamento de dados pessoais (art. 41 da LGPD):**
[NOME], [CARGO] — [e-mail] — [telefone].

## 2. Por que você está recebendo este aviso

A empresa fornece o aplicativo **Hiperion RemoteWork**, que você instala no seu
computador pessoal para acessar remotamente o computador da empresa, onde o
trabalho é feito. Nesse computador da empresa há um agente que envia sinais de atividade a um
painel interno, para acompanhar a jornada e a disponibilidade. Este documento
informa o que é coletado,
para quê, por quanto tempo e quem tem acesso, conforme os arts. 6º, 9º e 18 da
Lei nº 13.709/2018 (LGPD).

## 3. O que é coletado

O agente roda **no computador da empresa**, não no seu. A cada minuto, enquanto há sessão iniciada nele, envia **somente**:

| Dado | O que é |
|---|---|
| Nome do computador da empresa | identificador do equipamento (ex.: `PC-01`), vinculado ao seu usuário no painel |
| Seu nome | o nome cadastrado para aquele computador |
| Sessão remota aberta | se há ou não acesso remoto em andamento |
| Segundos desde o último uso de teclado ou mouse | tempo de inatividade, **sem** registrar quais teclas ou cliques |
| Data e hora do sinal | momento do envio |

A partir desses sinais, o painel guarda:

- o **status** do momento (ativo, ausente, no escritório, desconectado, sem sinal);
- os **totais diários**: tempo ativo, ausente, presencial, primeira e última
  conexão do dia;
- o **histórico de mudanças de status**, com data e hora;
- **cada sinal recebido, minuto a minuto**, com a hora de chegada;
- as **pausas de almoço** que você marcar (início e fim);
- o **início e o fim da atividade online** que você marcar no aplicativo;
- as **justificativas de ausência** que você enviar: dia, minutos, motivo escrito,
  anexo opcional e a decisão do gestor;
- sua **foto de perfil**, se usada, e seu nome e usuário de acesso ao painel;
- o **resultado da atualização do aplicativo** em cada computador.

## 4. O que NÃO é coletado

Para que não haja dúvida, o agente e o painel **não** registram:

- conteúdo de teclas digitadas (não há keylogger);
- capturas ou gravações de tela;
- sites visitados, aplicativos usados ou arquivos abertos;
- áudio, imagem de câmera, localização geográfica;
- conteúdo de e-mails, mensagens ou documentos;
- **o que você faz no seu computador pessoal.** O agente é instalado somente no
  computador da empresa. No seu fica apenas o aplicativo de acesso remoto, que não
  mede o seu uso. Ele envia ao painel o seu login, o que você marcar ou escrever
  nele, o nome do computador e a versão instalada.

As únicas imagens no painel são a foto de perfil e o anexo que você mesmo
enviar.

## 5. Para que os dados são usados

- acompanhar a jornada e a disponibilidade no trabalho remoto;
- apurar e aprovar justificativas de ausência;
- gerar o relatório mensal de atividade por colaborador;
- dar suporte técnico remoto e manter os equipamentos atualizados.

Os dados **não** são usados para avaliação automatizada de desempenho, para
decisões disciplinares tomadas apenas por sistema, nem para finalidade diversa das acima. O painel **não substitui o controle de ponto oficial** da
empresa.

## 6. Base legal

O tratamento se apoia em:

- **execução de contrato de trabalho e cumprimento de obrigação legal**
  (art. 7º, V e II da LGPD), quanto aos dados de atividade, jornada e
  justificativas;
- **legítimo interesse** da empresa na gestão e na segurança do trabalho remoto
  (art. 7º, IX), limitado ao mínimo necessário descrito no item 3;
- **consentimento** (art. 7º, I), apenas quanto à **foto de perfil**, que é
  facultativa e pode ser retirada a qualquer momento; sem foto, o painel mostra
  apenas suas iniciais.

## 7. Quem tem acesso

- **Você** vê apenas o seu próprio dia, com login e senha individuais.
- **Administração** ([NOMES OU CARGOS]) vê todos os colaboradores, aprova
  justificativas, vê o relatório e consulta a lista de usuários.
- **Admin** ([NOMES OU CARGOS]) faz tudo isso e também gerencia usuários e
  atualizações.
- O acesso exige autenticação; a sessão expira em 12 horas e cinco senhas erradas
  bloqueiam o usuário, naquele endereço de internet (IP), por 15 minutos.
- Os dados ficam em **provedores contratados**: Vercel (hospedagem do painel) e
  Turso (banco de dados), com tráfego cifrado por HTTPS. A conexão remota usa, por
  enquanto, o servidor público do RustDesk, que faz um computador encontrar o outro.
  [JURÍDICO: confirmar o país dos servidores e as regras de transferência
  internacional.]
- Fora esses provedores, os dados **não são compartilhados com terceiros**, salvo
  exigência legal ou de autoridade competente.

## 8. Por quanto tempo

Cada sinal recebido, minuto a minuto, é apagado depois de **90 dias**.

Os totais diários, as mudanças de status, as pausas, a atividade online e as
justificativas são mantidos por **[PRAZO — JURÍDICO DEFINE]**. O relatório mensal é
gerado a partir deles e segue o mesmo prazo.

Encerrado o contrato, os dados são eliminados ou anonimizados ao fim desse prazo,
ressalvada a guarda exigida por lei.

## 9. Quando o monitoramento acontece

O agente mede o uso do computador da empresa — inclusive quando quem usa é você, de
casa, pelo acesso remoto. Com esse computador desligado, não há sinal algum. O
monitoramento se destina ao horário de trabalho, mas o agente não desliga sozinho
fora dele: se o computador da empresa for usado fora do expediente, esse uso também
é registrado.

## 10. Seus direitos

Você pode, a qualquer momento e sem custo, solicitar (art. 18 da LGPD):

confirmação de que há tratamento; acesso aos seus dados; correção de dados
incompletos ou desatualizados; anonimização ou eliminação de dados
desnecessários ou tratados em desconformidade; portabilidade; informação sobre
compartilhamento; e revogação do consentimento quanto à foto de perfil.

Para exercer esses direitos, procure o encarregado do item 1; a resposta vem em
até 15 dias. Você também pode peticionar à Autoridade
Nacional de Proteção de Dados (ANPD).

---

## Termo de ciência

Declaro que recebi, li e compreendi o aviso acima; que me foi explicado o que é coletado pelo painel, para qual finalidade, por
quanto tempo e quem tem acesso; e que pude esclarecer dúvidas com o encarregado.

Quanto à **foto de perfil** no painel (facultativa):

☐ autorizo o uso  ☐ não autorizo

Local e data: ______________________________, ____ / ____ / ________

Colaborador(a): ____________________________________________

Nome: ______________________  CPF: ________________  Cargo: ______________

Pela empresa: ______________________________________________

Nome: ______________________________  Cargo: ______________________
