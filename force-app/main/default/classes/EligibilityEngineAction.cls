public with sharing class EligibilityEngineAction {
    public class Request {
        @InvocableVariable(label='Application ID' required=true)
        public Id applicationId;
    }

    public class Response {
        @InvocableVariable(label='Is Eligible')
        public Boolean isEligible;
        @InvocableVariable(label='Eligibility Result')
        public String eligibilityResult;
    }

    @InvocableMethod(label='Evaluate Application Eligibility (US-15)' description='Runs OOP Eligibility Engine against active CMDT rules')
    public static List<Response> evaluateApplications(List<Request> requests) {
        Set<Id> appIds = new Set<Id>();
        for (Request req : requests) {
            if (req.applicationId != null) appIds.add(req.applicationId);
        }

        Map<Id, Application__c> appMap = new Map<Id, Application__c>([
            SELECT Id, Qualifying_Exam__c, Entrance_Score__c, RecordType.DeveloperName,
                   Applicant__c, Applicant__r.Birthdate, Applicant__r.CGPA__c, Applicant__r.Active_Backlogs__c,
                   Programme__c, Programme__r.Name, Programme__r.Programme_Code__c, Programme__r.Minimum_Qualifying__c
            FROM Application__c
            WHERE Id IN :appIds
        ]);

        Map<Id, Integer> docCounts = new Map<Id, Integer>();
        for (AggregateResult ar : [
            SELECT Application__c appId, COUNT(Id) cnt
            FROM Application_Document__c
            WHERE Application__c IN :appIds AND Status__c = 'Verified'
            GROUP BY Application__c
        ]) {
            docCounts.put((Id) ar.get('appId'), (Integer) ar.get('cnt'));
        }

        List<Response> results = new List<Response>();
        for (Request req : requests) {
            Response res = new Response();
            Application__c app = appMap.get(req.applicationId);
            if (app != null) {
                EligibilityContext ctx = new EligibilityContext(
                    app, app.Applicant__r, app.Programme__r, docCounts.get(app.Id)
                );
                EligibilityResult evalRes = EligibilityEngine.evaluate('Admission', ctx);
                res.isEligible = evalRes.isEligible;
                res.eligibilityResult = evalRes.getSummary();
            } else {
                res.isEligible = false;
                res.eligibilityResult = 'Application record not found.';
            }
            results.add(res);
        }
        return results;
    }
}