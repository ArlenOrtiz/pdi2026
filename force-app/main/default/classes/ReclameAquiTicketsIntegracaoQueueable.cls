public with sharing class ReclameAquiTicketsIntegracaoQueueable implements Queueable, Database.AllowsCallouts {

    // A RA permite 10 requisições por minuto. Cada rodada gasta até 9 (8 páginas + 1 token),
    // então esperar 1 minuto entre rodadas devolve o limite
    public static final Integer ATRASO_ENTRE_RODADAS_MINUTOS = 1;

    public void execute(QueueableContext context) {
        System.attachFinalizer(new ReclameAquiTicketsIntegracaoFinalizer());
        rodar();
    }

    // Separado do execute para ser testável: em teste, um Queueable já executado como job
    // não pode enfileirar outro (stack depth), mas o teste pode chamar este método direto
    @TestVisible
    private void rodar() {
        Boolean aindaHaPaginas = ReclameAquiTicketsService.importar();

        if (aindaHaPaginas) {
            AsyncOptions opcoes = new AsyncOptions();
            opcoes.minimumQueueableDelayInMinutes = ATRASO_ENTRE_RODADAS_MINUTOS;
            System.enqueueJob(new ReclameAquiTicketsIntegracaoQueueable(), opcoes);
        }
    }
}