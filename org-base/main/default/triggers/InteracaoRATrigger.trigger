trigger InteracaoRATrigger on CA_InteracaoRA__c (after insert) {
    new InteracaoRATriggerHandler().executar();
}