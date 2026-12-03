# Evidências — Integração Reclame Aqui

A Org Base (`pdi-base`) simula a RA API e a SDO (`sdo`) consome por polling e grava em `Case`.
Subtasks na ADMIN-378: ADMIN-954 (A4/A5), ADMIN-955 (B7), ADMIN-956 (B8), ADMIN-957 (B9) e a da B10.

## 1. Validação dos pacotes (dry-run)

| Org | Manifest | Deploy id | Componentes | Resultado |
|---|---|---|---|---|
| SDO | `manifest/package-reclameaqui.xml` | 0Afbm00000qk3plCAA | 37/37 | Succeeded |
| Base | `manifest/package-reclameaqui-base.xml` | 0Afg700000MGiLPCA1 | 33/33 | Succeeded |

As duas orgs não executam testes no deploy (0 testes mesmo com `RunSpecifiedTests`), por isso os testes rodam à parte.

## 2. Testes Apex

| Org | Test run | Testes | Cobertura |
|---|---|---|---|
| SDO | 707bm00001bakWS | 58/58 | 100% nas 13 classes |
| Base | 707g700001G7JO5 | 32/32 | 100% em 11 classes; `TicketRATriggerHandler` 97% |

Arquivos: `sdo/` e `org-base/` (`test-result-*.json`, `*-junit.xml`, `*-codecoverage.json`, `validacao-deploy-*.json`).

## 3. Ponta a ponta (02 e 03/12/2026)

| # | Onde | Ação | Resultado |
|---|---|---|---|
| 1 | Base | Consumidor abre a reclamação (`CA_TicketRA__c` inserido) | RA-0000633, status 5, 1 interação tipo 1 |
| 2 | SDO | `System.enqueueJob(new ReclameAquiTicketsIntegracaoQueueable())` | Job 707bm00001baP2H Completed, 0 erros; Case 00001504 criado (status 5, João Pereira, joao.pereira@example.com); log GET 200 |
| 3 | SDO | Atendente usa "Responder no Reclame Aqui" no Case → Resposta pública → Revisar → Enviar | Tela "Enviado ao Reclame Aqui — Registrado no ticket RA-0000633"; log POST `/tickets/message/public` 200 |
| 4 | Base | Conferência do ticket | Interação tipo 2 com o texto enviado; status 6 (Respondido) |
| 5 | SDO | Nova importação (job 707bm00001bmSIx) | Case 00001504 com status 6; marca d'água avançou para 2026-12-02T19:29:19Z (último ticket gravado) |

Cenários de erro do Flow validados na tela em 02/12 (caso 00001429 / RA-0000210):
mensagem vazia bloqueada pelo campo obrigatório; mensagem privada antes da resposta pública → tela vermelha
"Ação indisponível..." (409/4093) com log 409 traduzido; "Voltar e corrigir" mantém a escolha e a mensagem.

## 4. Origem do Case e agendamento (03/12/2026, ADMIN-959)

- `Case.Origin` ganhou o valor "Reclame Aqui" (StandardValueSet `CaseOrigin` e record type `SDO_Service_Case`),
  gravado pelo `ReclameAquiTicketsService` em todo Case importado. Deploy 0Afbm00000qul38CAA (4/4).
- Testes SDO 707bm00001bpVxE: 58/58, 100% nas 13 classes (arquivos em `sdo-origin/`).
- Agendamento ativo: `Integracao Reclame Aqui Tickets` (CronTrigger 08ebm00001C8IEzAAN), cron `0 0 * * * ?`
  (a cada hora cheia). Importação de conferência (job 707bm00001bqBoN) Completed, 0 erros, log GET 200;
  Cases 00001504 e 00001505 com Origin "Reclame Aqui". Cases antigos mudam quando o ticket for alterado na RA.

## 5. Pendências conhecidas

- Pré-requisitos fora destes manifests: External Credential `CA_OrgBase` (`manifest/package.xml`) e o pacote CodeLogger na SDO.
