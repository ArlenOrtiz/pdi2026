@IsTest
private class ReclameAquiTicketsFinalizerTest {

    // Contexto falso: simula o resultado do Queueable sem precisar provocar um limite real
    private class ContextoFalso implements FinalizerContext {
        private ParentJobResult resultado;
        private Exception excecao;

        ContextoFalso(ParentJobResult resultado, Exception excecao) {
            this.resultado = resultado;
            this.excecao = excecao;
        }
        public Id getAsyncApexJobId() { return null; }
        public String getRequestId() { return null; }
        public ParentJobResult getResult() { return resultado; }
        public Exception getException() { return excecao; }
    }

    @IsTest
    static void deveRegistrarLogQuandoQueueTerminaComExcecaoNaoTratada() {
        Test.startTest();
        new ReclameAquiTicketsIntegracaoFinalizer().execute(
            new ContextoFalso(ParentJobResult.UNHANDLED_EXCEPTION, new TypeException('Erro inesperado')));
        Test.stopTest();

        List<CA_Log__c> logs = [SELECT CA_ErrorDescription__c FROM CA_Log__c];
        Assert.areEqual(1, logs.size(), 'A falha não tratada deve gerar exatamente 1 log');
        Assert.isTrue(logs[0].CA_ErrorDescription__c.startsWith(ReclameAquiTicketsService.TIPO_NAO_TRATADA),
            'O log deve identificar a falha como não tratada');
        Assert.isTrue(logs[0].CA_ErrorDescription__c.contains('Erro inesperado'),
            'O log deve conter a mensagem original da exceção');
    }

    @IsTest
    static void naoDeveRegistrarLogQuandoQueueTerminaComSucesso() {
        Test.startTest();
        new ReclameAquiTicketsIntegracaoFinalizer().execute(new ContextoFalso(ParentJobResult.SUCCESS, null));
        Test.stopTest();

        Assert.areEqual(0, [SELECT COUNT() FROM CA_Log__c],
            'Execução com sucesso não deve gerar log no Finalizer');
    }
}
