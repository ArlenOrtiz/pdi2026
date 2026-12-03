/**
 * Nível 2 da hierarquia de APIs (IT-561 §4.2): o padrão do sistema Reclame Aqui.
 * Tudo que é comum às chamadas a esse sistema fica aqui.
 */
public abstract class ReclameAquiApiBase extends ApiBase {

    public static final String NAMED_CREDENTIAL = 'callout:CA_ReclameAqui';
    public static final String SYSTEM_NAME = 'Reclame Aqui';

    protected override String getBaseUrl() {
        return NAMED_CREDENTIAL;
    }

    protected override String getSystemName() {
        return SYSTEM_NAME;
    }

    // virtual além de override: as APIs de escrita (multipart) trocam o Content-Type
    protected virtual override Map<String, String> getHeaders() {
        return new Map<String, String>{
            'Content-Type' => 'application/json',
            'Accept' => 'application/json'
        };
    }
}