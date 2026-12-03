@RestResource(urlMapping='/ra/api/ticket/v1/tickets/message/public')
global with sharing class RaMensagemPublicaRest {

    @HttpPost
    global static void enviar() {
        RestRequest requisicao = RestContext.request;
        RestResponse resposta = RestContext.response;
        resposta.addHeader('Content-Type', 'application/json');

        try {
            Map<String, String> campos = RaMultipartParser.ler(
                requisicao.headers.get('Content-Type'), requisicao.requestBody);
            RaTicketsEscritaService.responderPublicamente(campos.get('id'), campos.get('message'));
            RaRestResposta.sucesso(resposta);
        } catch (RaTicketsService.ErroRaException e) {
            RaRestResposta.erro(resposta, e);
        }
    }
}