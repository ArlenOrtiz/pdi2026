public with sharing class TicketRATriggerHandler {

    private static final String TIPO_MANIFESTACAO = '1';
    private static final String STATUS_NAO_RESPONDIDO = '5';
    private static final String STATUS_AVALIADO_RESOLVIDO = '18';
    private static final String STATUS_AVALIADO_NAO_RESOLVIDO = '19';

    public void executar() {
        switch on Trigger.operationType {
            when BEFORE_INSERT {
                List<CA_TicketRA__c> tickets = (List<CA_TicketRA__c>) Trigger.new;
                definirStatusInicial(tickets);
                marcarModificacao(tickets);
            }
            when BEFORE_UPDATE {
                List<CA_TicketRA__c> tickets = (List<CA_TicketRA__c>) Trigger.new;
                marcarModificacao(tickets);
                aplicarAvaliacao(tickets, (Map<Id, CA_TicketRA__c>) Trigger.oldMap);
            }
            when AFTER_INSERT {
                criarManifestacao((List<CA_TicketRA__c>) Trigger.new);
            }
        }
    }

    private void definirStatusInicial(List<CA_TicketRA__c> tickets) {
        for (CA_TicketRA__c ticket : tickets) {
            if (String.isBlank(ticket.CA_Status__c)) {
                ticket.CA_Status__c = STATUS_NAO_RESPONDIDO;
            }
        }
    }

    private void marcarModificacao(List<CA_TicketRA__c> tickets) {
        Datetime agora = Datetime.now();
        for (CA_TicketRA__c ticket : tickets) {
            ticket.CA_DataUltimaModificacao__c = agora;
        }
    }
    
    private void aplicarAvaliacao(List<CA_TicketRA__c> tickets, Map<Id, CA_TicketRA__c> antigos) {
        for (CA_TicketRA__c ticket : tickets) {
            Boolean acabouDeAvaliar = ticket.CA_Nota__c != null
                && antigos.get(ticket.Id).CA_Nota__c == null;
            
            if (!acabouDeAvaliar) {
                continue;
            }
            ticket.CA_Status__c = ticket.CA_Resolvido__c
                ? STATUS_AVALIADO_RESOLVIDO 
                : STATUS_AVALIADO_NAO_RESOLVIDO;
            ticket.CA_PodeSolicitarAvaliacao__c = false;
        }
    }

    private void criarManifestacao(List<CA_TicketRA__c> tickets) {
        List<CA_InteracaoRA__c> manifestacoes = new List<CA_InteracaoRA__c>();
        for (CA_TicketRA__c ticket : tickets) {
            manifestacoes.add(new CA_InteracaoRA__c(
                CA_Ticket__c = ticket.Id,
                CA_Tipo__c = TIPO_MANIFESTACAO,
                CA_Mensagem__c = ticket.CA_Descricao__c
            ));
        }
        insert manifestacoes;
    }
}