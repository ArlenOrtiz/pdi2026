public virtual class SelectorBase {
    public String baseQuery;
    public String fromQuery;
    public String whereQuery;
    public String query;
    
    protected List<String> subqueries;
    protected Map<String, Object> bindVars;

    protected SelectorBase(List<SObjectField> fields, Map<String, List<SObjectField>> relatedFieldsMap, String fromObject) {
        this.baseQuery = 'SELECT ' + buildFields(fields, relatedFieldsMap);
        this.fromQuery = ' FROM ' + fromObject + ' ';
        this.whereQuery = '';
        this.bindVars = new Map<String, Object>();
        this.subqueries = new List<String>();
        this.makeQueryString();
    }

    private String buildFields(List<SObjectField> fields, Map<String, List<SObjectField>> relatedFieldsMap) {
        List<String> fieldList = new List<String>();

        if (fields != null) {
            for (SObjectField f : fields) {
                fieldList.add(String.valueOf(f));
            }
        }
        if (relatedFieldsMap != null) {
            for (String relation : relatedFieldsMap.keySet()) {
                List<SObjectField> relFields = relatedFieldsMap.get(relation);
                if (relFields != null) {
                    for (SObjectField f : relFields) {
                        fieldList.add(relation + '.' + String.valueOf(f));
                    }
                }
            }
        }

        return String.join(fieldList, ', ');
    }
    
    protected void addSubquery(String subquery) {
    	if (String.isNotBlank(subquery)) {
        	this.subqueries.add('(' + subquery + ')');
    	}
	}

    public void makeQueryString() {
        if (!this.subQueries.isEmpty()){
            this.baseQuery += ', ' + String.join(this.subqueries, ', ');
        }
        this.query = this.baseQuery + this.fromQuery + this.whereQuery;
	}

    protected List<SObject> executeQuery() {
        return this.executeQuery(AccessLevel.USER_MODE);
    }

    protected List<SObject> executeQuery(AccessLevel accessLevel) {
        this.makeQueryString();
        return Database.queryWithBinds(this.query, this.bindVars, accessLevel);
    }
}