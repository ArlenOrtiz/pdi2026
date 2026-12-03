public with sharing class ReclameAquiTicketsIntegracaoFinalizer implements Finalizer {

    public void execute(FinalizerContext context) {
        // Sucesso, ou falha já tratada e logada pelo Service: nada a fazer
        if (context.getResult() != ParentJobResult.UNHANDLED_EXCEPTION) {
            return;
        }
        Exception excecao = context.getException();
        ReclameAquiTicketsService.registrarFalhaNaoTratada(excecao.getTypeName(), excecao.getMessage());
    }
}