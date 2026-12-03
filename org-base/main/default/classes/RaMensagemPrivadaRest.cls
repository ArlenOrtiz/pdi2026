@RestResource(urlMapping='/ra/api/ticket/v1/tickets/message/private')
global with sharing class RaMensagemPrivadaRest {

    @HttpPost
    global static void enviar() {
        RestRequest requisicao = RestContext.request;
        RestResponse resposta = RestContext.response;
        resposta.addHeader('Content-Type', 'application/json');

        try {
            Map<String, String> campos = RaMultipartParser.ler(
                requisicao.headers.get('Content-Type'), requisicao.requestBody);
            RaTicketsEscritaService.enviarMensagemPrivada(campos.get('id'), campos.get('message'));
            RaRestResposta.sucesso(resposta);
        } catch (RaTicketsService.ErroRaException e) {
            RaRestResposta.erro(resposta, e);
        }
    }
}
