public class MinimumQualifyingRule extends ThresholdRule {
    public override EligibilityResult evaluate(EligibilityContext ctx) {
        EligibilityResult res = new EligibilityResult();
        Application__c app = ctx.getApplication();
        Programme__c prog = ctx.getProgramme();
        Decimal minReq = (prog != null && prog.Minimum_Qualifying__c != null) ? prog.Minimum_Qualifying__c : this.threshold;
        if (app == null || app.Qualifying_Exam__c == null || app.Qualifying_Exam__c < minReq) {
            res.addFailure('Qualifying score (' + (app != null ? String.valueOf(app.Qualifying_Exam__c) : 'null') + '%) is below required ' + minReq + '%.');
        }
        return res;
    }
}