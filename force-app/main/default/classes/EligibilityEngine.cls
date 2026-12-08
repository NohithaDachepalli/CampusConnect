public with sharing class EligibilityEngine {
    public static EligibilityResult evaluate(String contextType, EligibilityContext ctx) {
        EligibilityResult combined = new EligibilityResult();
        List<Eligibility_Rule__mdt> rules = [
            SELECT Rule_Class_Name__c, Threshold_Value__c, Sequence__c, Programme_Code__c
            FROM Eligibility_Rule__mdt
            WHERE Is_Active__c = true AND Context_Type__c = :contextType
            ORDER BY Sequence__c ASC
        ];

        for (Eligibility_Rule__mdt mdt : rules) {
            Type ruleType = Type.forName(mdt.Rule_Class_Name__c);
            if (ruleType != null) {
                IEligibilityRule rule = (IEligibilityRule) ruleType.newInstance();
                rule.configure(mdt);
                combined.mergeResult(rule.evaluate(ctx));
            }
        }
        return combined;
    }
}