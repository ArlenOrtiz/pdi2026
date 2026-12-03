public with sharing class RaRestResposta {

    public static void sucesso(RestResponse resposta) {
        resposta.statusCode = 200;
        resposta.responseBody = Blob.valueOf(JSON.serialize(new Map<String, Object>{ 'success' => true }));
    }

    public static void erro(RestResponse resposta, RaTicketsService.ErroRaException e) {
        resposta.statusCode = e.status;
        resposta.responseBody = Blob.valueOf(JSON.serialize(new Map<String, Object>{
            'message' => e.getMessage(),
            'code' => e.codigo,
            'success' => false
        }));
    }
}