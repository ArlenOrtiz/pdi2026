@RestResource(urlMapping='/ra/api/ticket/v1/tickets')
global with sharing class RaTicketsRest {

    @HttpGet
    global static void consultar() {
        RestResponse resposta = RestContext.response;
        resposta.addHeader('Content-Type', 'application/json');

        try {
            Map<String, Object> corpo = RaTicketsService.buscar(RestContext.request.params);
            resposta.statusCode = 200;
            resposta.responseBody = Blob.valueOf(JSON.serialize(corpo));
        } catch (RaTicketsService.ErroRaException e) {
            resposta.statusCode = e.status;
            resposta.responseBody = Blob.valueOf(JSON.serialize(new Map<String, Object>{
                'message' => e.getMessage(),
                'code' => e.codigo,
                'success' => false
            }));
        }
    }
}