/**
 * Nível 3 da hierarquia de APIs (IT-561 §4.2): a ação concreta.
 * Só informa endpoint, método HTTP e objeto de origem.
 */
public class ReclameAquiGetTicketsApi extends ReclameAquiApiBase {

    // GET não tem corpo, mas a ApiBase sempre chama req.setBody(payload),
    // e setBody(null) lança NullPointerException: o GET envia corpo vazio
    public static final String SEM_CORPO = '';
    public static final Integer TAMANHO_PAGINA = 50;

    private static final String FORMATO_DATA = 'yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'';

    private Datetime modificadosDesde;
    private Integer pagina = 1;

    public ReclameAquiGetTicketsApi(Datetime modificadosDesde) {
        this.modificadosDesde = modificadosDesde;
    }

    // Paginação da RA API: page[number] começa em 1
    public void irParaPagina(Integer numero) {
        this.pagina = numero;
    }

    protected override String getEndpointPath() {
        List<String> parametros = new List<String>();
        if (this.modificadosDesde != null) {
            parametros.add('last_modification_date[gte]='
                + EncodingUtil.urlEncode(this.modificadosDesde.formatGmt(FORMATO_DATA), 'UTF-8'));
        }
        parametros.add('sort[last_modification_date]=ASC');
        parametros.add('page[size]=' + TAMANHO_PAGINA);
        parametros.add('page[number]=' + this.pagina);
        return '/tickets?' + String.join(parametros, '&');
    }

    protected override String getHttpMethod() {
        return 'GET';
    }

    protected override String getSourceObject() {
        return 'Case';
    }
}