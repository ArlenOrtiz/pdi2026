trigger TicketRATrigger on CA_TicketRA__c (before insert, before update, after insert) {
    new TicketRATriggerHandler().executar();
}