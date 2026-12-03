/**
 * Base das chamadas de escrita da RA API: POST com corpo multipart/form-data.
 * O Content-Type vem do rótulo CA_ReclameAquiTipoConteudoEscrita: a RA real exige
 * multipart/form-data; o simulador na Org Base (Apex REST) recusa esse tipo com 415
 * e recebe o mesmo corpo como text/plain.
 */
public abstract class ReclameAquiMultipartApiBase extends ReclameAquiApiBase {

    private static final String QUEBRA = '\r\n';

    // Gerado uma vez por instância: a ApiBase chama getHeaders() mais de uma vez no send(),
    // e o boundary do header precisa ser o mesmo que separa as partes do corpo
    private final String boundary = 'RA' + EncodingUtil.convertToHex(Crypto.generateAesKey(128));

    public void enviar(Map<String, String> campos) {
        this.send(this.montarCorpo(campos));
    }

    private String montarCorpo(Map<String, String> campos) {
        String corpo = '';
        for (String nome : campos.keySet()) {
            corpo += '--' + this.boundary + QUEBRA
                + 'Content-Disposition: form-data; name="' + nome + '"' + QUEBRA + QUEBRA
                + (campos.get(nome) ?? '') + QUEBRA;
        }
        return corpo + '--' + this.boundary + '--' + QUEBRA;
    }

    protected override String getHttpMethod() {
        return 'POST';
    }

    protected override String getSourceObject() {
        return 'Case';
    }

    protected override Map<String, String> getHeaders() {
        return new Map<String, String>{
            'Content-Type' => System.Label.CA_ReclameAquiTipoConteudoEscrita + '; boundary=' + this.boundary,
            'Accept' => 'application/json'
        };
    }
}
