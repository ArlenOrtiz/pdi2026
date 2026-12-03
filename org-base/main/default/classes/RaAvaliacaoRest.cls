@RestResource(urlMapping='/ra/api/ticket/v1/tickets/evaluation')
global with sharing class RaAvaliacaoRest {

    @HttpPost
    global static void solicitar() {
        RestRequest requisicao = RestContext.request;
        RestResponse resposta = RestContext.response;
        resposta.addHeader('Content-Type', 'application/json');

        try {
            Map<String, String> campos = RaMultipartParser.ler(
                requisicao.headers.get('Content-Type'), requisicao.requestBody);
            RaTicketsEscritaService.solicitarAvaliacao(campos.get('id'));
            RaRestResposta.sucesso(resposta);
        } catch (RaTicketsService.ErroRaException e) {
            RaRestResposta.erro(resposta, e);
        }
    }
}
