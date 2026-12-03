public with sharing class InteracaoRATriggerHandler {

    private static final String TIPO_MANIFESTACAO = '1';
    private static final String TIPO_RESPOSTA_PUBLICA = '2';
    private static final String TIPO_REPLICA_CONSUMIDOR = '4';

    private static final String STATUS_RESPONDIDO = '6';
    private static final String STATUS_REPLICA_CONSUMIDOR = '7';
    private static final String STATUS_REPLICA_EMPRESA = '8';

    public void executar() {
        if (Trigger.operationType == System.TriggerOperation.AFTER_INSERT) {
            atualizarTickets((List<CA_InteracaoRA__c>) Trigger.new);
        }
    }

    private void atualizarTickets(List<CA_InteracaoRA__c> interacoes) {
        Set<Id> idsTickets = new Set<Id>();
        for (CA_InteracaoRA__c interacao : interacoes) {
            if (interacao.CA_Tipo__c != TIPO_MANIFESTACAO) {
                idsTickets.add(interacao.CA_Ticket__c);
            }
        }
        if (idsTickets.isEmpty()) {
            return;
        }

        Map<Id, CA_TicketRA__c> tickets = new Map<Id, CA_TicketRA__c>(
            [SELECT Id, CA_Status__c FROM CA_TicketRA__c WHERE Id IN :idsTickets]
        );

        for (CA_InteracaoRA__c interacao : interacoes) {
            CA_TicketRA__c ticket = tickets.get(interacao.CA_Ticket__c);
            if (ticket != null) {
                aplicarRegra(ticket, interacao.CA_Tipo__c);
            }
        }
        update tickets.values();
    }

    private void aplicarRegra(CA_TicketRA__c ticket, String tipo) {
        if (tipo == TIPO_RESPOSTA_PUBLICA) {
            ticket.CA_Status__c = ticket.CA_Status__c == STATUS_REPLICA_CONSUMIDOR
                ? STATUS_REPLICA_EMPRESA
                : STATUS_RESPONDIDO;
            ticket.CA_PodeSolicitarAvaliacao__c = true;
        } else if (tipo == TIPO_REPLICA_CONSUMIDOR) {
            ticket.CA_Status__c = STATUS_REPLICA_CONSUMIDOR;
            ticket.CA_PodeSolicitarAvaliacao__c = false;
        }
        // Tipos 3 e 6 (mensagens privadas) não mudam o status.
        // O update abaixo já dispara o before update do ticket, que atualiza a data.
    }
}